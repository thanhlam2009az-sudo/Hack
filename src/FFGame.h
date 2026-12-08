// FFGame.h — cầu nối il2cpp: tìm class, đọc player, chiếu world→screen, ghi rotation camera
#pragma once
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import "FFMath.h"

@interface FFPlayer : NSObject
@property (nonatomic, assign) void     *handle;      // Il2CppObject*
@property (nonatomic, assign) FFVec3    feet;
@property (nonatomic, assign) FFVec3    head;
@property (nonatomic, assign) float     distance;    // mét, tính từ camera
@property (nonatomic, assign) float     health;
@property (nonatomic, assign) int       team;
@property (nonatomic, assign) BOOL      isLocal;
@property (nonatomic, assign) BOOL      isDead;
@property (nonatomic, copy)   NSString *name;
@property (nonatomic, assign) CGPoint   screenFeet;
@property (nonatomic, assign) CGPoint   screenHead;
@property (nonatomic, assign) BOOL      onScreen;
@end

@interface FFGame : NSObject
+ (instancetype)shared;

- (BOOL)ready;
// Gọi trên thread nền. Trả YES khi đã bám được domain + class player.
- (BOOL)prepareWithTimeout:(NSTimeInterval)timeout;
- (void)refresh;                                // cập nhật danh sách + toạ độ
- (NSArray<FFPlayer *> *)players;
- (FFPlayer *)localPlayer;
- (FFVec3)cameraPosition;
- (BOOL)project:(FFVec3)world to:(CGPoint *)out;
- (BOOL)cameraRotation:(FFQuat *)out;
- (BOOL)setCameraRotation:(FFQuat)q;
- (CGSize)screenSize;
@end
