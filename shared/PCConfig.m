#import "PCConfig.h"
#import "PCShared.h"

NSString * const PCModeOff    = @"off";
NSString * const PCModeVideo  = @"video";
NSString * const PCModePhoto  = @"photo";
NSString * const PCModeStream = @"stream";

@implementation PCConfig

+ (instancetype)defaultConfig {
    PCConfig *c = [[self alloc] init];
    c.dict = [NSMutableDictionary dictionaryWithDictionary:@{
        PC_KEY_ENABLED:   @NO,
        PC_KEY_MODE:      PCModeOff,
        PC_KEY_VIDEO:     @(PC_DEFAULT_VIDEO_MP4),
        PC_KEY_PHOTO:     @(PC_DEFAULT_PHOTO_JPG),
        PC_KEY_STREAM:    @"",
        PC_KEY_INTENSITY: @0.35,
        PC_KEY_FRONT:     @YES,
        PC_KEY_BACK:      @YES,
        PC_KEY_OFFSET_X:  @0.0,
        PC_KEY_OFFSET_Y:  @0.0,
        PC_KEY_ZOOM:      @1.0,
        PC_KEY_MIRROR:    @NO,
        PC_KEY_BRIGHTNESS: @0.0,
        PC_KEY_CONTRAST:  @1.0,
        PC_KEY_SATURATION: @1.0,
        PC_KEY_SHAKE:     @YES,
        PC_KEY_REALISM:   @0.3,
        PC_KEY_HDR:       @YES
    }];
    return c;
}

+ (instancetype)configWithDictionary:(NSDictionary *)d {
    PCConfig *c = [self defaultConfig];
    if (d) [c mergeDictionary:d];
    return c;
}

- (void)mergeDictionary:(NSDictionary *)d {
    for (NSString *k in d) {
        if ([self.dict objectForKey:k] != nil) {
            [self.dict setObject:[d objectForKey:k] forKey:k];
        }
    }
}

- (BOOL)enabled          { return [self.dict[PC_KEY_ENABLED] boolValue]; }
- (NSString *)mode       { NSString *m = self.dict[PC_KEY_MODE]; return m ?: PCModeOff; }
- (NSString *)videoPath  { return self.dict[PC_KEY_VIDEO]; }
- (NSString *)photoPath  { return self.dict[PC_KEY_PHOTO]; }
- (NSString *)streamURL  { return self.dict[PC_KEY_STREAM]; }
- (CGFloat)intensity     { return [self.dict[PC_KEY_INTENSITY] doubleValue]; }
- (BOOL)coverFront       { return [self.dict[PC_KEY_FRONT] boolValue]; }
- (BOOL)coverBack        { return [self.dict[PC_KEY_BACK] boolValue]; }

- (void)setEnabled:(BOOL)v       { self.dict[PC_KEY_ENABLED]   = @(v); }
- (void)setMode:(NSString *)m    { self.dict[PC_KEY_MODE]      = m ?: PCModeOff; }
- (void)setVideoPath:(NSString *)p { if (p) self.dict[PC_KEY_VIDEO] = p; }
- (void)setPhotoPath:(NSString *)p { if (p) self.dict[PC_KEY_PHOTO] = p; }
- (void)setStreamURL:(NSString *)u { self.dict[PC_KEY_STREAM] = u ?: @""; }
- (void)setIntensity:(CGFloat)v  { self.dict[PC_KEY_INTENSITY] = @(v); }
- (void)setCoverFront:(BOOL)v    { self.dict[PC_KEY_FRONT]     = @(v); }
- (void)setCoverBack:(BOOL)v     { self.dict[PC_KEY_BACK]      = @(v); }

- (CGFloat)offsetX     { return [self.dict[PC_KEY_OFFSET_X] doubleValue]; }
- (CGFloat)offsetY     { return [self.dict[PC_KEY_OFFSET_Y] doubleValue]; }
- (CGFloat)zoom        { CGFloat z = [self.dict[PC_KEY_ZOOM] doubleValue]; return z > 0.01 ? z : 1.0; }
- (BOOL)mirror         { return [self.dict[PC_KEY_MIRROR] boolValue]; }
- (CGFloat)brightness  { return [self.dict[PC_KEY_BRIGHTNESS] doubleValue]; }
- (CGFloat)contrast    { CGFloat c = [self.dict[PC_KEY_CONTRAST] doubleValue]; return c > 0.01 ? c : 1.0; }
- (CGFloat)saturation  { CGFloat s = [self.dict[PC_KEY_SATURATION] doubleValue]; return s > 0.01 ? s : 1.0; }
- (BOOL)shake          { return [self.dict[PC_KEY_SHAKE] boolValue]; }
- (CGFloat)realism     { return [self.dict[PC_KEY_REALISM] doubleValue]; }
- (BOOL)hdrLook        { return [self.dict[PC_KEY_HDR] boolValue]; }

- (void)setOffsetX:(CGFloat)v    { self.dict[PC_KEY_OFFSET_X] = @(v); }
- (void)setOffsetY:(CGFloat)v    { self.dict[PC_KEY_OFFSET_Y] = @(v); }
- (void)setZoom:(CGFloat)v       { self.dict[PC_KEY_ZOOM] = @(v); }
- (void)setMirror:(BOOL)v        { self.dict[PC_KEY_MIRROR] = @(v); }
- (void)setBrightness:(CGFloat)v { self.dict[PC_KEY_BRIGHTNESS] = @(v); }
- (void)setContrast:(CGFloat)v   { self.dict[PC_KEY_CONTRAST] = @(v); }
- (void)setSaturation:(CGFloat)v { self.dict[PC_KEY_SATURATION] = @(v); }
- (void)setShake:(BOOL)v         { self.dict[PC_KEY_SHAKE] = @(v); }
- (void)setRealism:(CGFloat)v    { self.dict[PC_KEY_REALISM] = @(v); }
- (void)setHdrLook:(BOOL)v       { self.dict[PC_KEY_HDR] = @(v); }

- (NSString *)jsonLine {
    NSError *err = nil;
    NSData *d = [NSJSONSerialization dataWithJSONObject:self.dict options:0 error:&err];
    if (!d || err) return nil;
    NSString *s = [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding];
    return [s stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
}

@end
