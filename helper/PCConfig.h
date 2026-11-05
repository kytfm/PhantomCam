#pragma once
#import <Foundation/Foundation.h>

// Thin wrapper around the config dictionary with defaults + merge.
@interface PCConfig : NSObject
@property (nonatomic, strong) NSMutableDictionary *dict;

+ (instancetype)defaultConfig;
+ (instancetype)configWithDictionary:(NSDictionary *)d;
- (void)mergeDictionary:(NSDictionary *)d;   // only overwrites keys present in d

- (BOOL)enabled;
- (NSString *)mode;
- (NSString *)videoPath;
- (NSString *)photoPath;
- (NSString *)streamURL;
- (CGFloat)intensity;
- (BOOL)coverFront;
- (BOOL)coverBack;

- (void)setEnabled:(BOOL)v;
- (void)setMode:(NSString *)m;
- (void)setVideoPath:(NSString *)p;
- (void)setPhotoPath:(NSString *)p;
- (void)setStreamURL:(NSString *)u;
- (void)setIntensity:(CGFloat)v;
- (void)setCoverFront:(BOOL)v;
- (void)setCoverBack:(BOOL)v;

// 1.1.0 framing & filters
- (CGFloat)offsetX;
- (CGFloat)offsetY;
- (CGFloat)zoom;
- (BOOL)mirror;
- (CGFloat)brightness;
- (CGFloat)contrast;
- (CGFloat)saturation;
- (BOOL)shake;
- (CGFloat)realism;
- (BOOL)hdrLook;

- (void)setOffsetX:(CGFloat)v;
- (void)setOffsetY:(CGFloat)v;
- (void)setZoom:(CGFloat)v;
- (void)setMirror:(BOOL)v;
- (void)setBrightness:(CGFloat)v;
- (void)setContrast:(CGFloat)v;
- (void)setSaturation:(CGFloat)v;
- (void)setShake:(BOOL)v;
- (void)setRealism:(CGFloat)v;
- (void)setHdrLook:(BOOL)v;

- (NSString *)jsonLine;   // one-line JSON for IPC
@end
