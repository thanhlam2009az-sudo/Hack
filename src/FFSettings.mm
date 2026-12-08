#import "FFSettings.h"
#import "FFConfig.h"
#import "FFLog.h"

static NSString *const kStoreKey = @"as.settings.v1";

static NSArray<NSString *> *FFSettingKeys(void) {
    return @[ @"enabled", @"menuVisible",
              @"espEnabled", @"espBox", @"espName", @"espHealth", @"espDistance",
              @"espLine", @"espSkeleton", @"espSkipTeam", @"espSkipKnocked", @"espMaxDist",
              @"aimEnabled", @"aimFov", @"aimSmooth", @"aimBone", @"aimVisibleCheck", @"aimOnFireOnly",
              @"streamGuard", @"patchNoRecoil", @"patchSpeed", @"speedMul",
              @"btnX", @"btnY" ];
}

@implementation FFSettings

+ (instancetype)shared {
    static FFSettings *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        s = [[FFSettings alloc] init];
        [s resetDefaults];
        [s load];
    });
    return s;
}

- (void)resetDefaults {
    _enabled = YES;
    _menuVisible = NO;

    _espEnabled = FF_DEF_ESP;
    _espBox = YES;
    _espName = YES;
    _espHealth = YES;
    _espDistance = YES;
    _espLine = NO;
    _espSkeleton = NO;
    _espSkipTeam = YES;
    _espSkipKnocked = YES;
    _espMaxDist = 0.0f;

    _aimEnabled = FF_DEF_AIM;
    _aimFov = FF_DEF_AIM_FOV;
    _aimSmooth = FF_DEF_AIM_SMOOTH;
    _aimBone = FF_DEF_AIM_BONE;
    _aimVisibleCheck = YES;
    _aimOnFireOnly = NO;

    _streamGuard = YES;
    _patchNoRecoil = NO;
    _patchSpeed = NO;
    _speedMul = 1.15f;

    _btnX = 0.06;
    _btnY = 0.32;
}

- (void)load {
    NSDictionary *d = [[NSUserDefaults standardUserDefaults] dictionaryForKey:kStoreKey];
    if (!d.count) { FFLOG(@"settings: chưa có gì lưu, dùng mặc định"); return; }
    for (NSString *k in FFSettingKeys()) {
        id v = d[k];
        if (!v) continue;
        @try { [self setValue:v forKey:k]; }
        @catch (NSException *e) { FFLOG(@"settings: bỏ qua key %@ (%@)", k, e.reason); }
    }
    FFLOG(@"settings: đã tải (%lu key)", (unsigned long)d.count);
}

- (void)save {
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    for (NSString *k in FFSettingKeys()) {
        id v = [self valueForKey:k];
        if (v) d[k] = v;
    }
    [[NSUserDefaults standardUserDefaults] setObject:d forKey:kStoreKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

@end
