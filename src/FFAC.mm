#import "FFAC.h"
#import "FFConfig.h"
#import "FFLog.h"

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <dlfcn.h>
#import <string.h>
#import <unistd.h>
#import <errno.h>
#import <sys/stat.h>
#import <sys/sysctl.h>
#import <sys/proc.h>
#import <mach-o/dyld.h>
#import <mach/mach.h>

#import <substrate.h>

// ───────── danh sách "dấu vết" cần giấu ─────────
static const char *kBadSubstrings[] = {
    "cydia", "sileo", "zebra", "installer", "substrate", "libhooker", "ellekit",
    "frida", "gadget", "sshd", "openssh", "/bin/bash", "/bin/sh", "/usr/sbin/sshd",
    "dpkg", "/etc/apt", "/var/lib/dpkg", "/var/jb", "trollstore", "amfid",
    "AudioSessionFix", "ffvn", "FFVNMenu", "ffvnmenu", "zakanokey",
    "igamegod", "gamegem", "cycript", "objection",
};
static const size_t kBadCount = sizeof(kBadSubstrings) / sizeof(kBadSubstrings[0]);

@implementation FFAC

+ (BOOL)isSuspiciousName:(const char *)name {
    if (!name) return NO;
    for (size_t i = 0; i < kBadCount; i++) {
        if (strcasestr(name, kBadSubstrings[i])) return YES;
    }
    return NO;
}

+ (BOOL)isSuspiciousPath:(NSString *)path {
    if (!path.length) return NO;
    return [self isSuspiciousName:path.UTF8String];
}

+ (BOOL)screenIsCaptured {
    if (@available(iOS 11.0, *)) return [UIScreen mainScreen].isCaptured;
    return NO;
}

#pragma mark - C function hooks

// ── stat / lstat / access / fopen / opendir ──
static int (*o_stat)(const char *, struct stat *);
static int (*o_lstat)(const char *, struct stat *);
static int (*o_access)(const char *, int);
static FILE *(*o_fopen)(const char *, const char *);
static void *(*o_opendir)(const char *);

static int h_stat(const char *p, struct stat *b) {
    if ([FFAC isSuspiciousName:p]) { errno = ENOENT; return -1; }
    return o_stat ? o_stat(p, b) : -1;
}
static int h_lstat(const char *p, struct stat *b) {
    if ([FFAC isSuspiciousName:p]) { errno = ENOENT; return -1; }
    return o_lstat ? o_lstat(p, b) : -1;
}
static int h_access(const char *p, int m) {
    if ([FFAC isSuspiciousName:p]) { errno = ENOENT; return -1; }
    return o_access ? o_access(p, m) : -1;
}
static FILE *h_fopen(const char *p, const char *m) {
    if ([FFAC isSuspiciousName(p)]) { errno = ENOENT; return NULL; }
    return o_fopen ? o_fopen(p, m) : NULL;
}
static void *h_opendir(const char *p) {
    if ([FFAC isSuspiciousName(p)]) { errno = ENOENT; return NULL; }
    return o_opendir ? o_opendir(p) : NULL;
}

// ── ptrace: chặn PT_DENY_ATTACH (game hay gọi để chống debugger) ──
static int (*o_ptrace)(int, pid_t, caddr_t, int);
static int h_ptrace(int req, pid_t pid, caddr_t addr, int data) {
    if (req == 31 /* PT_DENY_ATTACH */) return 0;
    return o_ptrace ? o_ptrace(req, pid, addr, data) : -1;
}

// ── sysctl: xoá cờ P_TRACED khỏi kết quả trả về ──
static void strip_traced(void *oldp, size_t *oldlenp) {
    if (!oldp || !oldlenp) return;
    if (*oldlenp < sizeof(struct kinfo_proc)) return;
    struct kinfo_proc *kp = (struct kinfo_proc *)oldp;
    kp->kp_proc.p_flag &= ~P_TRACED;
}

static int (*o_sysctl)(int *, u_int, void *, size_t *, void *, size_t);
static int h_sysctl(int *name, u_int namelen, void *oldp, size_t *oldlenp, void *newp, size_t newlen) {
    int r = o_sysctl ? o_sysctl(name, namelen, oldp, oldlenp, newp, newlen) : -1;
    if (r == 0 && name && namelen >= 4 && name[0] == CTL_KERN && name[1] == KERN_PROC) {
        strip_traced(oldp, oldlenp);
    }
    return r;
}

static int (*o_sysctlbyname)(const char *, void *, size_t *, void *, size_t);
static int h_sysctlbyname(const char *n, void *oldp, size_t *oldlenp, void *newp, size_t newlen) {
    int r = o_sysctlbyname ? o_sysctlbyname(n, oldp, oldlenp, newp, newlen) : -1;
    if (r == 0 && n && strncmp(n, "kern.proc", 9) == 0) strip_traced(oldp, oldlenp);
    return r;
}

// ── task_for_pid(self): luôn fail (dấu hiệu bị debug) ──
static kern_return_t (*o_task_for_pid)(mach_port_name_t, int, mach_port_t *);
static kern_return_t h_task_for_pid(mach_port_name_t tn, int pid, mach_port_t *tp) {
    if (pid == getpid()) return KERN_FAILURE;
    return o_task_for_pid ? o_task_for_pid(tn, pid, tp) : KERN_FAILURE;
}

// ── _dyld_image_*: ẩn image lạ (substrate/frida/dylib của mình) ──
static uint32_t (*o_dyld_count)(void);
static const char *(*o_dyld_name)(uint32_t);
static const struct mach_header *(*o_dyld_header)(uint32_t);

#define FF_MAP_MAX 2048
static uint32_t gMap[FF_MAP_MAX];
static uint32_t gMapCount = 0;

static void ff_build_map(void) {
    if (!o_dyld_count || !o_dyld_name) return;
    uint32_t n = o_dyld_count();
    if (n > FF_MAP_MAX) n = FF_MAP_MAX;
    gMapCount = 0;
    for (uint32_t i = 0; i < n; i++) {
        const char *nm = o_dyld_name(i);
        if (nm && [FFAC isSuspiciousName:nm]) continue;
        gMap[gMapCount++] = i;
    }
}

static uint32_t h_dyld_count(void) {
    ff_build_map();
    return gMapCount;
}
static const char *h_dyld_name(uint32_t idx) {
    if (idx >= gMapCount) return NULL;
    return o_dyld_name ? o_dyld_name(gMap[idx]) : NULL;
}
static const struct mach_header *h_dyld_header(uint32_t idx) {
    if (idx >= gMapCount) return NULL;
    return o_dyld_header ? o_dyld_header(gMap[idx]) : NULL;
}

// ── strstr: chặn quét chuỗi (so ở phía needle nên rất nhẹ) ──
static char *(*o_strstr)(const char *, const char *);
static char *(*o_strcasestr)(const char *, const char *);
static char *h_strstr(const char *h, const char *n) {
    if (!h || !n) return NULL;
    if ([FFAC isSuspiciousName:n]) return NULL;
    return o_strstr ? o_strstr(h, n) : NULL;
}
static char *h_strcasestr(const char *h, const char *n) {
    if (!h || !n) return NULL;
    if ([FFAC isSuspiciousName:n]) return NULL;
    return o_strcasestr ? o_strcasestr(h, n) : NULL;
}

// ── getenv: giấu biến môi trường inject ──
static char *(*o_getenv)(const char *);
static char *h_getenv(const char *k) {
    if (k && (strcasestr(k, "DYLD_INSERT") || strcasestr(k, "MSSafeMode") ||
              strcasestr(k, "FRIDA") || strcasestr(k, "SUBSTRATE")))
        return NULL;
    return o_getenv ? o_getenv(k) : NULL;
}

#pragma mark - ObjC swizzle

// ── NSFileManager fileExistsAtPath: ──
static BOOL (*o_fileExists)(id, SEL, NSString *);
static BOOL h_fileExists(id self, SEL _cmd, NSString *path) {
    if ([FFAC isSuspiciousPath:path]) return NO;
    return o_fileExists ? o_fileExists(self, _cmd, path) : NO;
}
static BOOL (*o_fileExistsDir)(id, SEL, NSString *, BOOL *);
static BOOL h_fileExistsDir(id self, SEL _cmd, NSString *path, BOOL *isDir) {
    if ([FFAC isSuspiciousPath:path]) { if (isDir) *isDir = NO; return NO; }
    return o_fileExistsDir ? o_fileExistsDir(self, _cmd, path, isDir) : NO;
}

static void swizzle_class(const char *clsName, SEL sel, IMP newImp, IMP *outOrig) {
    Class cls = objc_getClass(clsName);
    if (!cls) return;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return;
    if (outOrig) *outOrig = method_setImplementation(m, newImp);
}

#pragma mark - install

+ (void)install {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        FFLogInit();
        FFLOG(@"AC: cài lớp chống phát hiện");

        // file system
        MSHookFunction((void *)stat, (void *)h_stat, (void **)&o_stat);
        MSHookFunction((void *)lstat, (void *)h_lstat, (void **)&o_lstat);
        MSHookFunction((void *)access, (void *)h_access, (void **)&o_access);
        MSHookFunction((void *)fopen, (void *)h_fopen, (void **)&o_fopen);
        MSHookFunction((void *)opendir, (void *)h_opendir, (void **)&o_opendir);

        // debugger
        MSHookFunction((void *)ptrace, (void *)h_ptrace, (void **)&o_ptrace);
        MSHookFunction((void *)sysctl, (void *)h_sysctl, (void **)&o_sysctl);
        MSHookFunction((void *)sysctlbyname, (void *)h_sysctlbyname, (void **)&o_sysctlbyname);
        MSHookFunction((void *)task_for_pid, (void *)h_task_for_pid, (void **)&o_task_for_pid);

        // dyld
        MSHookFunction((void *)_dyld_image_count, (void *)h_dyld_count, (void **)&o_dyld_count);
        MSHookFunction((void *)_dyld_get_image_name, (void *)h_dyld_name, (void **)&o_dyld_name);
        MSHookFunction((void *)_dyld_get_image_header, (void *)h_dyld_header, (void **)&o_dyld_header);

        // string scan
        MSHookFunction((void *)strstr, (void *)h_strstr, (void **)&o_strstr);
        MSHookFunction((void *)strcasestr, (void *)h_strcasestr, (void **)&o_strcasestr);
        MSHookFunction((void *)getenv, (void *)h_getenv, (void **)&o_getenv);

        // ObjC
        SEL selExists = @selector(fileExistsAtPath:);
        swizzle_class("NSFileManager", selExists, (IMP)h_fileExists, (IMP *)&o_fileExists);
        swizzle_class("__NSCFFileManager", selExists, (IMP)h_fileExists, NULL);

        SEL selExistsDir = @selector(fileExistsAtPath:isDirectory:);
        swizzle_class("NSFileManager", selExistsDir, (IMP)h_fileExistsDir, (IMP *)&o_fileExistsDir);
        swizzle_class("__NSCFFileManager", selExistsDir, (IMP)h_fileExistsDir, NULL);

        FFLOG(@"AC: xong (%zu mẫu dấu vết bị giấu)", kBadCount);
    });
}

@end
