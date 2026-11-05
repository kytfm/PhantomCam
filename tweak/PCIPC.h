#pragma once
#import <Foundation/Foundation.h>
#import "PCConfig.h"

// Tiny JSON-over-TCP client for PhantomCamHelper (127.0.0.1:47777).
// Works from inside sandboxed apps (loopback TCP is allowed by the sandbox),
// unlike direct file access to /var/mobile.
@interface PCIPC : NSObject

// Blocking helpers. Timeout ~0.7s. Return nil if helper is unreachable.
+ (PCConfig *)getConfig;
+ (PCConfig *)setConfig:(PCConfig *)cfg;   // merges + saves + posts reload notif

+ (BOOL)ping;

@end
