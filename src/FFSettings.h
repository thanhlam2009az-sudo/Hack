// FFSettings.h — lưu/tải toàn bộ lựa chọn của menu vào NSUserDefaults
#pragma once
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

@interface FFSettings : NSObject

@property (nonatomic, assign) BOOL   enabled;        // công tắc tổng
@property (nonatomic, assign) BOOL   menuVisible;

// ESP
@property (nonatomic, assign) BOOL   espEnabled;
@property (nonatomic, assign) BOOL   espBox;
@property (nonatomic, assign) BOOL   espName;
@property (nonatomic, assign) BOOL   espHealth;
@property (nonatomic, assign) BOOL   espDistance;
@property (nonatomic, assign) BOOL   espLine;
@property (nonatomic, assign) BOOL   espSkeleton;
@property (nonatomic, assign) BOOL   espSkipTeam;
@property (nonatomic, assign) BOOL   espSkipKnocked;   // bỏ qua người đang bị hạ
@property (nonatomic, assign) float  espMaxDist;       // 0 = không giới hạn (mét)

// AIM
@property (nonatomic, assign) BOOL   aimEnabled;
@property (nonatomic, assign) float  aimFov;           // bán kính vùng bắt, px
@property (nonatomic, assign) float  aimSmooth;        // 1 = giật tức thì, 20 = rất mượt
@property (nonatomic, assign) NSInteger aimBone;       // 0 đầu, 1 ngực, 2 gần tâm nhất
@property (nonatomic, assign) BOOL   aimVisibleCheck;  // chỉ khoá người đang hiện trên màn hình
@property (nonatomic, assign) BOOL   aimOnFireOnly;    // (tuỳ chọn) chỉ kéo khi giữ súng

// MISC
@property (nonatomic, assign) BOOL   streamGuard;      // tự ẩn menu khi bị quay/chụp màn hình
@property (nonatomic, assign) BOOL   patchNoRecoil;
@property (nonatomic, assign) BOOL   patchSpeed;
@property (nonatomic, assign) float  speedMul;

// vị trí nút nổi (toạ độ tương đối 0..1, để đổi máy vẫn đúng chỗ)
@property (nonatomic, assign) CGFloat btnX;
@property (nonatomic, assign) CGFloat btnY;

+ (instancetype)shared;
- (void)load;
- (void)save;
- (void)resetDefaults;
@end
