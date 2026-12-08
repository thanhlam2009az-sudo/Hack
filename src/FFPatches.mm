#import "FFPatches.h"
#import "FFOffsets.h"
#import "FFSettings.h"
#import "FFConfig.h"
#import "FFLog.h"
#import <mach/mach.h>
#import <mach-o/dyld.h>
#import <mach-o/loader.h>
#import <string.h>

typedef struct {
    const char *key;
    const char *module;      // NULL = main executable
    uint64_t    offset;
    const uint8_t *bytes;    // NULL + isFloat=YES → ghi float
    uint8_t     len;
    BOOL        isFloat;
    float       floatValue;
    uint8_t     saved[16];
    uint8_t     savedLen;
    BOOL        applied;
} FFPatchEntry;

// NOP trên arm64
static const uint8_t kNOP[4] = { 0x1F, 0x20, 0x03, 0xD5 };

static FFPatchEntry gPatches[] = {
    // key            module                 offset                bytes   len float  value  saved savedLen applied
    { "no_recoil", OFF_NORECOIL_MODULE, OFF_NORECOIL_OFFSET, kNOP, 4, NO, 0, {0}, 0, NO },
    { "speed",     OFF_SPEED_MODULE,    OFF_SPEED_OFFSET,    NULL, 0, YES, 1.15f, {0}, 0, NO },
};

static const size_t gPatchCount = sizeof(gPatches) / sizeof(gPatches[0]);

static uintptr_t FFImageBase(const char *module) {
    uint32_t count = _dyld_image_count();
    for (uint32_t i = 0; i < count; i++) {
        const char *name = _dyld_get_image_name(i);
        if (!name) continue;
        const struct mach_header *hdr = _dyld_get_image_header(i);
        if (!hdr) continue;
        intptr_t slide = _dyld_get_image_vmaddr_slide(i);

        if (!module) {                       // main executable = ảnh đầu tiên
            if (i == 0) return (uintptr_t)hdr;
            continue;
        }
        // so khớp kiểu "chứa tên", chấp nhận cả đường dẫn dài
        if (strstr(name, module)) return (uintptr_t)hdr + slide;
    }
    return 0;
}

static BOOL FFMakeWritable(void *addr, size_t len) {
    uintptr_t page = (uintptr_t)addr & ~(uintptr_t)(vm_page_size - 1);
    uintptr_t end = ((uintptr_t)addr + len + vm_page_size - 1) & ~(uintptr_t)(vm_page_size - 1);
    kern_return_t kr = vm_protect(mach_task_self_, (vm_address_t)page,
                                  (vm_size_t)(end - page), false,
                                  VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY);
    return kr == KERN_SUCCESS;
}

@implementation FFPatches

+ (FFPatchEntry *)entryForKey:(NSString *)key {
    for (size_t i = 0; i < gPatchCount; i++)
        if (strcmp(gPatches[i].key, key.UTF8String) == 0) return &gPatches[i];
    return NULL;
}

+ (BOOL)setKey:(NSString *)key enabled:(BOOL)on {
    FFPatchEntry *e = [self entryForKey:key];
    if (!e) return NO;

    if (e->offset == 0) {                    // chưa cấu hình offset
        FFLOG(@"patch[%s]: chưa có offset — sửa FFOffsets.h", e->key);
        return NO;
    }

    uintptr_t base = FFImageBase(e->module);
    if (!base) {
        FFLOG(@"patch[%s]: không tìm thấy module %s", e->key, e->module ?: "(main)");
        return NO;
    }
    uint8_t *target = (uint8_t *)(base + e->offset);

    size_t len = e->isFloat ? sizeof(float) : e->len;
    if (on == e->applied) return YES;

    if (!FFMakeWritable(target, len)) {
        FFLOG(@"patch[%s]: không set được quyền ghi", e->key);
        return NO;
    }

    if (on) {
        memcpy(e->saved, target, len);
        e->savedLen = (uint8_t)len;
        if (e->isFloat) {
            float v = e->floatValue;
            memcpy(target, &v, sizeof(float));
        } else {
            memcpy(target, e->bytes, e->len);
        }
        e->applied = YES;
        FFLOG(@"patch[%s]: BẬT @ %p (base %p + 0x%llx)", e->key, target, (void *)base, e->offset);
    } else {
        if (e->savedLen == len) memcpy(target, e->saved, len);
        e->applied = NO;
        FFLOG(@"patch[%s]: TẮT, đã khôi phục", e->key);
    }
    return YES;
}

+ (void)syncWithSettings:(FFSettings *)s {
    // speed dùng giá trị người dùng kéo, ghi thẳng vào entry
    FFPatchEntry *sp = [self entryForKey:@"speed"];
    if (sp) sp->floatValue = s.speedMul;

    [self setKey:@"no_recoil" enabled:s.patchNoRecoil];
    [self setKey:@"speed" enabled:s.patchSpeed];
}

+ (void)revertAll {
    for (size_t i = 0; i < gPatchCount; i++) {
        if (!gPatches[i].applied) continue;
        [self setKey:[NSString stringWithUTF8String:gPatches[i].key] enabled:NO];
    }
}

@end
