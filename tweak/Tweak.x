// PhantomCam — virtual camera tweak for jailbroken iOS (Dopamine / rootful)
// Hooks AVCaptureVideoDataOutput delegate installation globally and swaps
// frames in-place; adds a Vol Up->Vol Down floating menu inside every app.

#import <Foundation/Foundation.h>
#import <AVFoundation/AVFoundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

#import "PCFrameSource.h"
#import "PCFrameInjector.h"
#import "PCGesture.h"
#import "PCPanel.h"
#import "PCBubble.h"
#import "PCConfig.h"
#import "PCIPC.h"
#import "PCShared.h"

@interface AVSystemController : NSObject
- (float)setVolumeTo:(float)volume forCategory:(NSString *)category;
@end

%hook AVCaptureVideoDataOutput

- (void)setSampleBufferDelegate:(id<AVCaptureVideoDataOutputSampleBufferDelegate>)sampleBufferDelegate queue:(dispatch_queue_t)sampleBufferCallbackQueue {
    @try {
        if (sampleBufferDelegate) {
            PCProxyDelegate *proxy = [[PCProxyDelegate alloc] init];
            proxy.realDelegate = sampleBufferDelegate;
            proxy.realQueue = sampleBufferCallbackQueue;
            %orig((id<AVCaptureVideoDataOutputSampleBufferDelegate>)proxy, sampleBufferCallbackQueue);
            return;
        }
    } @catch (NSException *e) {}
    %orig;
}

%end

%group CelestialVolume
%hook AVSystemController

- (float)setVolumeTo:(float)volume forCategory:(NSString *)category {
    float r = %orig;
    @try {
        if ([category isEqualToString:@"Audio/Video"]) {
            [PCGesture handleVolumeChangeTo:r];
        }
    } @catch (NSException *e) {}
    return r;
}

%end
%end

static void pc_install_volume_hook(void) {
    if (!objc_getClass("AVSystemController")) {
        // Celestial may not be loaded yet in some apps — retry lazily.
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ pc_install_volume_hook(); });
        return;
    }
    %init(CelestialVolume);
}

static void pc_on_darwin_reload(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    dispatch_async(dispatch_get_global_queue(2, 0), ^{
        @try {
            PCConfig *cfg = [PCIPC getConfig];
            if (cfg) [[PCFrameSource shared] applyConfig:cfg];
            [[PCPanel shared] refreshState];
        } @catch (NSException *e) {}
    });
}

%ctor {
    NSString *bid = [[NSBundle mainBundle] bundleIdentifier] ?: @"";
    if ([bid isEqualToString:@PC_APP_BUNDLE_ID]) return;   // our controller app: no hooks needed
    if (NSClassFromString(@"SpringBoard")) return;         // leave SpringBoard alone

    %init;

    pc_install_volume_hook();
    [[PCBubble shared] installWhenReady];   // always-on settings bubble

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_global_queue(2, 0), ^{
        @try {
            PCConfig *cfg = [PCIPC getConfig];
            if (cfg) [[PCFrameSource shared] applyConfig:cfg];
        } @catch (NSException *e) {}
    });

    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                    NULL,
                                    &pc_on_darwin_reload,
                                    CFSTR(PC_DARWIN_RELOAD),
                                    NULL,
                                    CFNotificationSuspensionBehaviorDeliverImmediately);
}
