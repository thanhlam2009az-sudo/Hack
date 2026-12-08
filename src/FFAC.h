// FFAC.h — lớp chống phát hiện: giấu jailbreak / debugger / dylib / chuỗi lạ
#pragma once
#import <Foundation/Foundation.h>

@interface FFAC : NSObject
+ (void)install;                       // gọi sớm, trước khi game khởi động xong
+ (BOOL)isSuspiciousPath:(NSString *)path;
+ (BOOL)isSuspiciousName:(const char *)name;
+ (BOOL)screenIsCaptured;              // đang quay/chụp màn hình?
@end
