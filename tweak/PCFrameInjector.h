#pragma once
#import <Foundation/Foundation.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>

// Wraps every AVCaptureVideoDataOutput delegate so we can swap the frame
// contents in-place before the host app sees it.
@interface PCFrameInjector : NSObject

+ (instancetype)shared;

// Renders `image` into the given pixel buffer, converting color space as
// needed (BGRA passthrough or 420v/420f via vImage). Safe to call from any
// thread. Returns NO if nothing was written (caller should pass real frame).
- (BOOL)renderImage:(CIImage *)image intoPixelBuffer:(CVPixelBufferRef)pb;

@end

// Installed by the logos hook in place of the app's delegate.
@interface PCProxyDelegate : NSObject
@property (nonatomic, strong) id realDelegate;
@property (nonatomic, strong) dispatch_queue_t realQueue;
@end
