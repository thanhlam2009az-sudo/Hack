// FFLog.h — log ra NSLog (xem bằng idevicesyslog) + file nhỏ trong tmp
#pragma once
#import <Foundation/Foundation.h>

void FFLogInit(void);
void FFLogf(NSString *fmt, ...) NS_FORMAT_FUNCTION(1, 2);

#define FFLOG(fmt, ...) FFLogf((fmt), ##__VA_ARGS__)
