// FFAim.h — aimbot (xoay camera về mục tiêu, có smoothing)
#pragma once
#import <UIKit/UIKit.h>

@interface FFAim : NSObject
+ (instancetype)shared;
- (void)start;
- (void)stop;
@end
