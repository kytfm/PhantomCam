#pragma once
// PhantomCam shared constants (tweak + helper + controller app)

#define PC_PORT                  47777
#define PC_DARWIN_RELOAD         "com.phantomcam.reload"
#define PC_URL_SCHEME            "phantomcam"
#define PC_MEDIA_DIR             "/var/mobile/Library/PhantomCam"
#define PC_CONFIG_PATH           "/var/mobile/Library/PhantomCam/config.plist"
#define PC_DEFAULT_VIDEO_MP4     "/var/mobile/Library/PhantomCam/clip.mp4"
#define PC_DEFAULT_PHOTO_JPG     "/var/mobile/Library/PhantomCam/photo.jpg"
#define PC_APP_BUNDLE_ID         "com.phantomcam.app"

// Config keys (plist)
#define PC_KEY_ENABLED           @"Enabled"
#define PC_KEY_MODE              @"Mode"          // off | video | photo | stream
#define PC_KEY_VIDEO             @"VideoPath"
#define PC_KEY_PHOTO             @"PhotoPath"
#define PC_KEY_STREAM            @"StreamURL"
#define PC_KEY_INTENSITY         @"Intensity"     // 0..1  (shake strength)
#define PC_KEY_FRONT             @"CoverFront"
#define PC_KEY_BACK              @"CoverBack"

// 1.1.0 — framing & filters
#define PC_KEY_OFFSET_X          @"OffsetX"       // -0.12..0.12 (fraction of frame)
#define PC_KEY_OFFSET_Y          @"OffsetY"       // -0.12..0.12
#define PC_KEY_ZOOM              @"Zoom"          // 1.0..3.0
#define PC_KEY_MIRROR            @"Mirror"        // bool, flip left/right
#define PC_KEY_BRIGHTNESS        @"Brightness"    // -0.3..0.3
#define PC_KEY_CONTRAST          @"Contrast"      // 0.6..1.4 (1 = neutral)
#define PC_KEY_SATURATION        @"Saturation"    // 0..2    (1 = neutral)
#define PC_KEY_SHAKE             @"Shake"         // bool, handheld wobble
#define PC_KEY_REALISM           @"Realism"       // 0..1, sensor grain strength
#define PC_KEY_HDR               @"HDRLook"       // bool, Smart HDR style tone curve

extern NSString * const PCModeOff;
extern NSString * const PCModeVideo;
extern NSString * const PCModePhoto;
extern NSString * const PCModeStream;
