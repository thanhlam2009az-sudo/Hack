#import "FFAim.h"
#import "FFConfig.h"
#import "FFSettings.h"
#import "FFGame.h"
#import "FFMath.h"
#import "FFLog.h"

@interface FFAim () {
    CADisplayLink *_link;
    NSUInteger _frame;
}
@end

@implementation FFAim

+ (instancetype)shared {
    static FFAim *a;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ a = [[FFAim alloc] init]; });
    return a;
}

- (void)start {
    if (_link) return;
    _link = [CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)];
    _link.preferredFramesPerSecond = 60;
    [_link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    FFLOG(@"AIM: bật");
}

- (void)stop {
    [_link invalidate];
    _link = nil;
    FFLOG(@"AIM: tắt");
}

- (FFVec3)aimPointFor:(FFPlayer *)p bone:(NSInteger)bone {
    switch (bone) {
        case 0: return p.head;                                        // đầu
        case 2: return ff_lerp3(p.feet, p.head, 0.55f);               // thân trên
        default: return ff_lerp3(p.feet, p.head, 0.72f);              // ngực
    }
}

- (void)tick:(CADisplayLink *)l {
    FFSettings *s = [FFSettings shared];
    if (!s.enabled || !s.aimEnabled) return;
    if ([UIApplication sharedApplication].applicationState != UIApplicationStateActive) return;

    FFGame *g = [FFGame shared];
    if (!g.ready) return;

    // đọc dữ liệu game ~20Hz là đủ, 60Hz thì nặng vô ích
    if ((_frame++ % 3) != 0 && [g players].count) { /* dùng snapshot cũ */ }
    else [g refresh];

    NSArray<FFPlayer *> *players = [g players];
    if (!players.count) return;

    FFPlayer *local = [g localPlayer];
    CGSize ss = [g screenSize];
    CGPoint center = CGPointMake(ss.width * 0.5, ss.height * 0.5);

    FFPlayer *best = nil;
    CGFloat bestD2 = s.aimFov * s.aimFov;
    CGPoint bestScreen = CGPointZero;

    for (FFPlayer *p in players) {
        if (p.isLocal || p.isDead) continue;
        if (local && p.team == local.team) continue;
        if (s.aimVisibleCheck && !p.onScreen) continue;

        FFVec3 world = [self aimPointFor:p bone:s.aimBone];
        CGPoint sp;
        if (![g project:world to:&sp]) continue;

        CGFloat dx = sp.x - center.x, dy = sp.y - center.y;
        CGFloat d2 = dx * dx + dy * dy;
        if (d2 > bestD2) continue;
        bestD2 = d2;
        best = p;
        bestScreen = sp;
    }

    if (!best) return;

    FFVec3 aimWorld = [self aimPointFor:best bone:s.aimBone];
    FFVec3 camPos = [g cameraPosition];
    FFVec3 dir = ff_sub(aimWorld, camPos);
    if (ff_len(dir) < 0.5f) return;

    FFQuat target = ff_look_rotation(ff_norm(dir), FFV3(0, 1, 0));
    FFQuat cur;
    if (![g cameraRotation:&cur]) return;

    // smoothing: 1 = bám dính tức thì, 20 = kéo rất chậm (giống người)
    float t = ff_clampf(1.0f / MAX(1.0f, s.aimSmooth), 0.02f, 1.0f);
    FFQuat next = ff_slerp(cur, target, t);
    [g setCameraRotation:next];
}

@end
