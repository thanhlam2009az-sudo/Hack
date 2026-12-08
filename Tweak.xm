#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

#import "src/FFConfig.h"
#import "src/FFLog.h"
#import "src/FFAC.h"
#import "src/FFGame.h"
#import "src/FFMenu.h"
#import "src/FFSettings.h"
#import "src/FFPatches.h"

// Tweak chỉ làm việc khi đang chạy trong game. Inject nhầm app khác thì im lặng.
static BOOL gBoot = NO;
static int  gTries = 0;

static void FFBegin(void) {
    if (gBoot) return;
    NSString *bid = [NSBundle mainBundle].bundleIdentifier ?: @"";
    if (![FF_GAME_BUNDLE_IDS containsObject:bid]) return;

    gBoot = YES;
    FFLogInit();
    FFLOG(@"boot %@ — v%@ (%@)", bid, FF_VERSION, FF_BUILD);

    [FFAC install];          // giấu dấu vết trước khi game kịp quét
    (void)[FFSettings shared];

    // Bám vào il2cpp bằng timer ngắn, không block main thread.
    __block NSTimer *t = [NSTimer scheduledTimerWithTimeInterval:0.6 repeats:YES block:^(NSTimer *timer) {
        gTries++;
        if ([[FFGame shared] prepareWithTimeout:0.05]) {
            [timer invalidate];
            [[FFMenu shared] attach];
            [FFPatches syncWithSettings:[FFSettings shared]];
            FFLOG(@"sẵn sàng sau %d lần thử", gTries);
            return;
        }
        if (gTries >= 60) {   // ~36 giây
            [timer invalidate];
            FFLOG(@"bỏ cuộc sau %d lần thử — xem log để biết thiếu gì", gTries);
        }
    }];
    (void)t;
}

%ctor {
    @autoreleasepool {
        FFLogInit();
        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
        [nc addObserverForName:UIApplicationDidFinishLaunchingNotification
                        object:nil queue:[NSOperationQueue mainQueue]
                    usingBlock:^(NSNotification *n) { FFBegin(); }];
        [nc addObserverForName:UIApplicationDidBecomeActiveNotification
                        object:nil queue:[NSOperationQueue mainQueue]
                    usingBlock:^(NSNotification *n) { FFBegin(); }];
        // trường hợp inject muộn (app đã chạy rồi mới nạp dylib)
        FFBegin();
    }
}
