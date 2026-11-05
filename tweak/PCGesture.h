#pragma once
#import <Foundation/Foundation.h>

// Detects the Vol Up -> Vol Down (or Down -> Up) gesture within 1 second
// and toggles the floating panel.
//
// Primary source: AVSystemController -setVolumeTo:forCategory: (Celestial)
// hooked from Tweak.x, which fires on every hardware volume press.
@interface PCGesture : NSObject

// Called with the new volume whenever the hooked setter runs.
+ (void)handleVolumeChangeTo:(float)volume;

@end
