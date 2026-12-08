// FFPatches.h — áp/gỡ các đoạn patch bộ nhớ (no recoil, speed…)
#pragma once
#import <Foundation/Foundation.h>

@class FFSettings;

@interface FFPatches : NSObject
+ (void)syncWithSettings:(FFSettings *)s;         // gọi mỗi khi user đổi công tắc
+ (BOOL)setKey:(NSString *)key enabled:(BOOL)on;
+ (void)revertAll;
@end
