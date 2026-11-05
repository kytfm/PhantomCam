#import "PCGesture.h"
#import "PCPanel.h"

static float PCGesturePrevVolume = -1.0f;
static NSTimeInterval PCGestureLastUp = -999;
static NSTimeInterval PCGestureLastDown = -999;

@implementation PCGesture

+ (NSTimeInterval)now {
    return [NSDate date].timeIntervalSince1970;
}

+ (void)handleVolumeChangeTo:(float)volume {
    @try {
        float prev = PCGesturePrevVolume;
        PCGesturePrevVolume = volume;
        if (prev < 0) return;                 // first reading, no direction yet

        const float eps = 0.0005f;
        BOOL isUp = volume > prev + eps;
        BOOL isDown = volume < prev - eps;
        if (!isUp && !isDown) return;         // e.g. programmatic set to same value

        NSTimeInterval now = [self now];

        if (isUp) {
            if (now - PCGestureLastDown < 1.0 && PCGestureLastDown > PCGestureLastUp) {
                PCGestureLastUp = -999; PCGestureLastDown = -999;
                [[PCPanel shared] toggle];
                return;
            }
            PCGestureLastUp = now;
        } else {
            if (now - PCGestureLastUp < 1.0 && PCGestureLastUp > PCGestureLastDown) {
                PCGestureLastUp = -999; PCGestureLastDown = -999;
                [[PCPanel shared] toggle];
                return;
            }
            PCGestureLastDown = now;
        }
    } @catch (NSException *e) {}
}

@end
