#pragma once
#import <Foundation/Foundation.h>

// Manages the floating PhantomCam menu inside any app
// (opened with Vol Up -> Vol Down, closed with the same gesture or X).
@interface PCPanel : NSObject

+ (instancetype)shared;
- (void)toggle;
- (void)show;
- (void)hide;
- (BOOL)isVisible;

// Call after config changed externally (darwin reload) to refresh UI state.
- (void)refreshState;

@end
