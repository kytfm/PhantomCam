#pragma once
#import <Foundation/Foundation.h>
#import <CoreImage/CoreImage.h>
#import "PCConfig.h"

// Produces full-bleed CIImages for the requested size from the configured
// source (gallery video loop / still photo with motion / MJPEG PC stream).
// All methods are thread-safe; never throws; returns nil on any failure so
// the caller can fall back to the real camera frame.
@interface PCFrameSource : NSObject

+ (instancetype)shared;

// Re-applies config; tears down / spins up the chosen source.
- (void)applyConfig:(PCConfig *)cfg;

// The config the engine is currently running with.
@property (nonatomic, readonly, strong) PCConfig *currentConfig;

// Returns a CIImage already scaled (aspect-fill), motion-wobbled and cropped
// to `size` (even numbers enforced), or nil.
- (CIImage *)nextFrameForSize:(CGSize)size time:(double)t;

- (BOOL)isReady;
- (NSString *)statusText;

@end
