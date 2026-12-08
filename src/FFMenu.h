// FFMenu.h — cửa sổ overlay: nút nổi + bảng điều khiển
#pragma once
#import <UIKit/UIKit.h>

@interface FFMenu : NSObject
+ (instancetype)shared;
- (void)attach;      // tạo window + ESP + aim (gọi trên main thread)
- (void)detach;
- (void)showPanel:(BOOL)show;
@end
