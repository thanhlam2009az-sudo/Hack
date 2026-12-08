#import "FFLog.h"
#import <os/lock.h>

static os_unfair_lock gLogLock = OS_UNFAIR_LOCK_INIT;
static NSString *gLogPath = nil;
static unsigned long long gLogSize = 0;
static const unsigned long long kLogCap = 512 * 1024; // 512KB cắt vòng

void FFLogInit(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        gLogPath = [NSTemporaryDirectory() stringByAppendingPathComponent:@"AudioSession.log"];
        NSDictionary *a = [[NSFileManager defaultManager] attributesOfItemAtPath:gLogPath error:nil];
        gLogSize = [a fileSize];
    });
}

void FFLogf(NSString *fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:ap];
    va_end(ap);

    NSLog(@"[AS] %@", msg);

    os_unfair_lock_lock(&gLogLock);
    if (!gLogPath) { os_unfair_lock_unlock(&gLogLock); return; }
    NSString *line = [NSString stringWithFormat:@"%@ %@\n", [NSDate date], msg];
    NSData *d = [line dataUsingEncoding:NSUTF8StringEncoding];
    NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:gLogPath];
    if (!fh) {
        [d writeToFile:gLogPath atomically:NO];
        gLogSize = d.length;
    } else {
        if (gLogSize + d.length > kLogCap) {   // cắt vòng, không để phình
            [fh truncateFileAtOffset:0];
            gLogSize = 0;
        }
        [fh seekToEndOfFile];
        [fh writeData:d];
        gLogSize += d.length;
        [fh closeFile];
    }
    os_unfair_lock_unlock(&gLogLock);
}
