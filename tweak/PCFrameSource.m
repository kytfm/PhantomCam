#import "PCFrameSource.h"
#import "PCShared.h"

#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>
#import <ImageIO/ImageIO.h>
#import <QuartzCore/QuartzCore.h>

#pragma mark - MJPEG client

@interface PCMJPEGClient : NSObject <NSURLSessionDataDelegate>
@property (nonatomic, copy) NSString *url;
@property (nonatomic, strong) NSURLSession *session;
@property (nonatomic, strong) NSMutableData *buf;
@property (nonatomic, strong) NSLock *lock;
@property (nonatomic, assign) CGImageRef latest;   // guarded by lock
@property (nonatomic, assign) BOOL stopped;
@property (nonatomic, assign) BOOL gotFrame;
- (void)startWithURL:(NSString *)url;
- (void)shutdown;
- (CGImageRef)copyLatest;   // caller owns
@end

@implementation PCMJPEGClient

- (instancetype)init {
    if ((self = [super init])) {
        _lock = [NSLock new];
        _buf = [NSMutableData data];
    }
    return self;
}

- (void)dealloc {
    [self shutdown];
    if (_latest) CFRelease(_latest);
}

- (void)startWithURL:(NSString *)url {
    [self shutdown];
    self.url = [url copy];
    self.stopped = NO;
    self.gotFrame = NO;
    self.buf = [NSMutableData data];
    NSURLSessionConfiguration *conf = [NSURLSessionConfiguration defaultSessionConfiguration];
    conf.timeoutIntervalForRequest = 10.0;
    conf.requestCachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
    self.session = [NSURLSession sessionWithConfiguration:conf delegate:self delegateQueue:[NSOperationQueue new]];
    NSURLRequest *req = [NSURLRequest requestWithURL:[NSURL URLWithString:self.url]];
    if (!req.URL) return;
    [[self.session dataTaskWithRequest:req] resume];
}

- (void)shutdown {
    self.stopped = YES;
    [self.session invalidateAndCancel];
    self.session = nil;
}

- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)dataTask
    didReceiveResponse:(NSURLResponse *)response
     completionHandler:(void (^)(NSURLSessionResponseDisposition))completionHandler {
    completionHandler(NSURLSessionResponseAllow);
}

- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)dataTask didReceiveData:(NSData *)data {
    [self.lock lock];
    @try {
        [self.buf appendData:data];
        if (self.buf.length > 24 * 1024 * 1024) [self.buf setLength:0]; // runaway guard

        // Extract complete JPEG frames (FFD8 ... FFD9)
        const uint8_t *bytes = self.buf.bytes;
        NSUInteger len = self.buf.length;
        NSUInteger start = NSNotFound;
        NSUInteger i = 0;
        while (i + 1 < len) {
            if (bytes[i] == 0xFF && bytes[i + 1] == 0xD8) {
                if (start == NSNotFound) start = i;
                // scan for end marker from here
                NSUInteger j = i + 2;
                BOOL found = NO;
                while (j + 1 < len) {
                    if (bytes[j] == 0xFF && bytes[j + 1] == 0xD9) { found = YES; break; }
                    j++;
                }
                if (!found) break;
                NSUInteger end = j + 2; // exclusive
                NSData *jpeg = [self.buf subdataWithRange:NSMakeRange(start, end - start)];
                CGImageSourceRef src = CGImageSourceCreateWithData((__bridge CFDataRef)jpeg, NULL);
                if (src) {
                    CGImageRef img = CGImageSourceCreateImageAtIndex(src, 0, NULL);
                    CFRelease(src);
                    if (img) {
                        if (self.latest) CFRelease(self.latest);
                        self.latest = img;
                        self.gotFrame = YES;
                    }
                }
                // drop consumed bytes
                [self.buf replaceBytesInRange:NSMakeRange(0, end) withBytes:NULL length:0];
                bytes = self.buf.bytes;
                len = self.buf.length;
                start = NSNotFound;
                i = 0;
            } else {
                i++;
            }
        }
        if (self.buf.length > 4 * 1024 * 1024) [self.buf setLength:0]; // no SOI yet, keep bounded
    } @catch (NSException *e) {
    } @finally {
        [self.lock unlock];
    }
}

- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error {
    if (self.stopped) return;
    __weak typeof(self) wself = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_global_queue(2, 0), ^{
        __strong typeof(wself) sself = wself;
        if (sself && !sself.stopped) [sself startWithURL:sself.url];
    });
}

- (CGImageRef)copyLatest {
    [self.lock lock];
    CGImageRef out = NULL;
    if (self.latest) { out = CGImageRetain(self.latest); }
    [self.lock unlock];
    return out;
}

@end

#pragma mark - frame source

@interface PCFrameSource ()
@property (nonatomic, strong) PCConfig *cfg;
@property (nonatomic, assign, getter=isReady) BOOL ready;
@property (nonatomic, strong) PCMJPEGClient *mjpeg;
@property (nonatomic, assign) CGImageRef photoImg;
@property (nonatomic, strong) NSLock *videoLock;
@property (nonatomic, strong) dispatch_queue_t decodeQueue;
@property (nonatomic, strong) dispatch_semaphore_t frameSem;
@property (nonatomic, strong) dispatch_semaphore_t slotSem;
@property (nonatomic, assign) CMSampleBufferRef nextBuf;
@property (nonatomic, strong) AVAssetReader *reader;
@property (nonatomic, strong) AVAssetReaderTrackOutput *trackOutput;
@property (nonatomic, strong) NSURL *videoURL;
@property (nonatomic, assign) NSUInteger videoSession;   // bumped on setup/teardown
@end

@implementation PCFrameSource

- (PCConfig *)currentConfig { return _cfg; }

+ (instancetype)shared {
    static PCFrameSource *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [[self alloc] init]; });
    return s;
}

- (instancetype)init {
    if ((self = [super init])) {
        _videoLock = [NSLock new];
        _frameSem = dispatch_semaphore_create(0);
        _slotSem = dispatch_semaphore_create(1);   // one slot of buffered decode
        _decodeQueue = dispatch_queue_create("com.phantomcam.decode", DISPATCH_QUEUE_SERIAL);
    }
    return self;
}

- (void)dealloc {
    [self teardownVideo];
    if (_photoImg) CFRelease(_photoImg);
}

- (void)applyConfig:(PCConfig *)cfg {
    if (!cfg) return;
    self.cfg = cfg;

    // MJPEG client
    if ([cfg.mode isEqualToString:PCModeStream] && cfg.enabled && cfg.streamURL.length) {
        if (![self.mjpeg.url isEqualToString:cfg.streamURL] || !self.mjpeg.session) {
            [self.mjpeg shutdown];
            self.mjpeg = [PCMJPEGClient new];
            [self.mjpeg startWithURL:cfg.streamURL];
        }
    } else {
        [self.mjpeg shutdown];
        self.mjpeg = nil;
    }

    // Photo
    if ([cfg.mode isEqualToString:PCModePhoto] && cfg.enabled) {
        [self loadPhoto:cfg.photoPath];
    } else if (self.photoImg) {
        CFRelease(self.photoImg);
        self.photoImg = NULL;
    }

    // Video
    if ([cfg.mode isEqualToString:PCModeVideo] && cfg.enabled && cfg.videoPath.length) {
        [self setupVideo:cfg.videoPath];
    } else {
        [self teardownVideo];
    }

    self.ready = cfg.enabled && ![cfg.mode isEqualToString:PCModeOff];
}

#pragma mark photo

- (void)loadPhoto:(NSString *)path {
    if (self.photoImg) { CFRelease(self.photoImg); self.photoImg = NULL; }
    if (!path.length) return;
    NSURL *u = [NSURL fileURLWithPath:path];
    CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)u, NULL);
    if (!src) return;
    self.photoImg = CGImageSourceCreateImageAtIndex(src, 0, NULL);
    CFRelease(src);
}

#pragma mark video

- (void)setupVideo:(NSString *)path {
    dispatch_async(self.decodeQueue, ^{
        @try {
            [self teardownVideo];
            self.videoSession++;
            NSUInteger session = self.videoSession;
            NSURL *u = [NSURL fileURLWithPath:path];
            if (![self startReaderWithURL:u]) return;
            self.videoURL = u;
            dispatch_async(self.decodeQueue, ^{ [self prefetchProducer:session]; });
        } @catch (NSException *e) { }
    });
}

- (BOOL)startReaderWithURL:(NSURL *)u {
    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:u options:nil];
    AVAssetTrack *track = [[asset tracksWithMediaType:AVMediaTypeVideo] firstObject];
    if (!track) return NO;
    AVAssetReader *reader = [AVAssetReader assetReaderWithAsset:asset error:nil];
    if (!reader) return NO;
    NSDictionary *outSettings = @{
        (id)kCVPixelBufferPixelFormatTypeKey : @(kCVPixelFormatType_32BGRA)
    };
    AVAssetReaderTrackOutput *outp =
        [AVAssetReaderTrackOutput assetReaderTrackOutputWithTrack:track outputSettings:outSettings];
    outp.alwaysCopiesSampleData = NO;
    [reader addOutput:outp];
    if (![reader startReading]) return NO;
    self.reader = reader;
    self.trackOutput = outp;
    return YES;
}

- (void)teardownVideo {
    self.videoSession++;                    // tell any running producer to stop
    [self.videoLock lock];
    if (self.nextBuf) {
        CFRelease(self.nextBuf);
        self.nextBuf = NULL;
        dispatch_semaphore_signal(self.slotSem);   // free the buffered slot
    }
    [self.videoLock unlock];
    self.trackOutput = nil;
    [self.reader cancelReading];
    self.reader = nil;
}

// Producer: decodes exactly one frame ahead of the consumer (slot semaphore
// pacing, so the video plays at the app's camera framerate, never faster).
- (void)prefetchProducer:(NSUInteger)session {
    for (;;) {
        if (session != self.videoSession || !self.trackOutput) {
            dispatch_semaphore_signal(self.slotSem);
            return;
        }

        CMSampleBufferRef sb = [self.trackOutput copyNextSampleBuffer];
        if (!sb) {
            // End of file -> seamless loop: start a fresh reader from second 0.
            NSURL *u = self.videoURL;
            if (session != self.videoSession || !u || ![self startReaderWithURL:u]) {
                if (session == self.videoSession) self.ready = NO;
                dispatch_semaphore_signal(self.slotSem);
                return;
            }
            continue;
        }

        BOOL stored = NO;
        [self.videoLock lock];
        if (session == self.videoSession && !self.nextBuf) {
            self.nextBuf = sb;              // transfer ownership
            stored = YES;
        }
        [self.videoLock unlock];
        if (!stored) CFRelease(sb);

        if (stored) dispatch_semaphore_signal(self.frameSem);

        // wait until the consumer frees the decode slot
        dispatch_semaphore_wait(self.slotSem, DISPATCH_TIME_FOREVER);
    }
}

- (CIImage *)acquireVideoFrame {
    dispatch_time_t when = dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC));
    if (dispatch_semaphore_wait(self.frameSem, when) != 0) return nil;

    CMSampleBufferRef sb = NULL;
    [self.videoLock lock];
    sb = self.nextBuf;
    self.nextBuf = NULL;
    [self.videoLock unlock];
    if (!sb) return nil;

    CVPixelBufferRef pb = CMSampleBufferGetImageBuffer(sb);
    CIImage *img = pb ? [CIImage imageWithCVPixelBuffer:pb] : nil;
    CFRelease(sb);
    dispatch_semaphore_signal(self.slotSem);   // producer may decode the next frame
    return img;
}

- (CIImage *)acquireSourceImage {
    if (!self.cfg) return nil;
    NSString *mode = self.cfg.mode;
    if ([mode isEqualToString:PCModeVideo]) {
        return [self acquireVideoFrame];
    }
    if ([mode isEqualToString:PCModePhoto]) {
        if (!self.photoImg) [self loadPhoto:self.cfg.photoPath];
        if (!self.photoImg) return nil;
        return [CIImage imageWithCGImage:self.photoImg];
    }
    if ([mode isEqualToString:PCModeStream]) {
        CGImageRef g = self.mjpeg ? [self.mjpeg copyLatest] : NULL;
        if (!g) return nil;
        CIImage *img = [CIImage imageWithCGImage:g];
        CFRelease(g);
        return img;
    }
    return nil;
}

- (CIImage *)nextFrameForSize:(CGSize)size time:(double)t {
    @try {
        CIImage *src = [self acquireSourceImage];
        if (!src) return nil;

        CGFloat sw = src.extent.size.width;
        CGFloat sh = src.extent.size.height;
        if (sw < 2.0 || sh < 2.0) return nil;

        CGFloat tw = floorf(size.width / 2.0) * 2.0;
        CGFloat th = floorf(size.height / 2.0) * 2.0;
        if (tw < 2.0 || th < 2.0) return nil;

        PCConfig *cfg = self.cfg;
        CGFloat intensity = cfg.intensity;
        if (intensity < 0) intensity = 0;
        if (intensity > 1) intensity = 1;
        BOOL shake = cfg.shake && intensity > 0.01;

        // Overscan so pans, zoom=1 and wobble never reveal the frame edge.
        CGFloat pad    = shake ? (0.004 + 0.030 * intensity) : 0.0;
        CGFloat rotAmp = shake ? (0.010 * intensity) : 0.0;
        CGFloat trAmp  = shake ? (0.020 * intensity) : 0.0;
        CGFloat overscan = 0.15 + pad;

        CGFloat zoom = cfg.zoom;
        if (zoom < 1.0) zoom = 1.0;
        if (zoom > 3.0) zoom = 3.0;

        CGFloat scale = MAX(tw / sw, th / sh) * (1.0 + overscan) * zoom;

        // user pan (fractions of frame, clamped to the overscan margin)
        CGFloat ox = cfg.offsetX;
        CGFloat oy = cfg.offsetY;
        if (ox < -0.12) ox = -0.12; if (ox > 0.12) ox = 0.12;
        if (oy < -0.12) oy = -0.12; if (oy > 0.12) oy = 0.12;
        CGFloat dx = ox * tw;
        CGFloat dy = -oy * th;   // UI "up" = +Y in CI space

        // handheld wobble ("Live Motion" shake)
        CGFloat wx  = shake ? (sinf(t * 0.90f) + 0.35f * sinf(t * 1.71f)) * trAmp * tw : 0.0f;
        CGFloat wy  = shake ? (cosf(t * 1.13f) + 0.30f * sinf(t * 0.63f)) * trAmp * th : 0.0f;
        CGFloat ang = shake ? sinf(t * 0.61f) * rotAmp : 0.0f;

        CGAffineTransform tr = CGAffineTransformIdentity;
        tr = CGAffineTransformTranslate(tr, tw / 2.0 + dx + wx, th / 2.0 + dy + wy);
        tr = CGAffineTransformRotate(tr, ang);
        if (cfg.mirror) tr = CGAffineTransformScale(tr, -1.0, 1.0);
        tr = CGAffineTransformScale(tr, scale, scale);
        tr = CGAffineTransformTranslate(tr, -sw / 2.0, -sh / 2.0);

        CIImage *img = [src imageByApplyingTransform:tr];
        img = [img imageByCroppingToRect:CGRectMake(0, 0, tw, th)];
        img = [self applyFilters:img size:CGSizeMake(tw, th)];
        return img;
    } @catch (NSException *e) {
        return nil;
    }
}

#pragma mark filters

static CIImage *PCGrayNoise(CGPoint origin, CGFloat amp, CGSize sz) {
    CIFilter *gen = [CIFilter filterWithName:@"CIRandomGenerator"];
    CIImage *n = [gen outputImage];
    if (!n) return nil;
    n = [n imageByCroppingToRect:CGRectMake(origin.x, origin.y, sz.width, sz.height)];
    n = [n imageByApplyingFilter:@"CIColorMatrix" withInputParameters:@{
        @"inputRVector"  : [CIVector vectorWithX:0.334f Y:0.334f Z:0.334f],
        @"inputGVector"  : [CIVector vectorWithX:0.334f Y:0.334f Z:0.334f],
        @"inputBVector"  : [CIVector vectorWithX:0.334f Y:0.334f Z:0.334f],
        @"inputBiasVector": [CIVector vectorWithX:-0.5f Y:-0.5f Z:-0.5f W:0]   // centered noise, alpha untouched
    }];
    if (amp != 1.0f) {
        n = [n imageByApplyingFilter:@"CIColorMatrix" withInputParameters:@{
            @"inputRVector": [CIVector vectorWithX:amp Y:0 Z:0],
            @"inputGVector": [CIVector vectorWithX:0 Y:amp Z:0],
            @"inputBVector": [CIVector vectorWithX:0 Y:0 Z:amp],
            @"inputAVector": [CIVector vectorWithX:0 Y:0 Z:0 W:1]
        }];
    }
    return n;
}

static CIImage *PCColorNoise(CGPoint origin, CGFloat amp, CGSize sz) {
    CIFilter *gen = [CIFilter filterWithName:@"CIRandomGenerator"];
    CIImage *n = [gen outputImage];
    if (!n) return nil;
    n = [n imageByCroppingToRect:CGRectMake(origin.x, origin.y, sz.width, sz.height)];
    n = [n imageByApplyingFilter:@"CIColorMatrix" withInputParameters:@{
        @"inputBiasVector": [CIVector vectorWithX:-0.5f Y:-0.5f Z:-0.5f W:0]
    }];
    n = [n imageByApplyingFilter:@"CIColorMatrix" withInputParameters:@{
        @"inputRVector": [CIVector vectorWithX:amp Y:0 Z:0],
        @"inputGVector": [CIVector vectorWithX:0 Y:amp Z:0],
        @"inputBVector": [CIVector vectorWithX:0 Y:0 Z:amp],
        @"inputAVector": [CIVector vectorWithX:0 Y:0 Z:0 W:1]
    }];
    return n;
}

- (CIImage *)applyFilters:(CIImage *)img size:(CGSize)sz {
    @try {
        PCConfig *cfg = self.cfg;

        // --- brightness / contrast / saturation
        CGFloat bright = cfg.brightness;
        CGFloat contrast = cfg.contrast;
        CGFloat sat = cfg.saturation;
        BOOL colorChanged = fabs(bright) > 0.004 || fabs(contrast - 1.0) > 0.01 || fabs(sat - 1.0) > 0.01;
        if (colorChanged) {
            img = [img imageByApplyingFilter:@"CIColorControls" withInputParameters:@{
                @"inputBrightness": @(bright),
                @"inputContrast":   @(contrast),
                @"inputSaturation": @(sat)
            }];
        }

        // --- Smart HDR-ish tone curve (lifted shadows, soft highlight rolloff)
        if (cfg.hdrLook) {
            img = [img imageByApplyingFilter:@"CIToneCurve" withInputParameters:@{
                @"inputPoint0": [CIVector vectorWithX:0.0f  Y:0.02f],
                @"inputPoint1": [CIVector vectorWithX:0.25f Y:0.30f],
                @"inputPoint2": [CIVector vectorWithX:0.5f  Y:0.565f],
                @"inputPoint3": [CIVector vectorWithX:0.75f Y:0.80f],
                @"inputPoint4": [CIVector vectorWithX:1.0f  Y:0.965f]
            }];
        }

        // --- camera realism: per-frame luma grain, faint chroma noise and a
        //     fixed-pattern (PRNU-like) noise layer that never changes.
        CGFloat realism = cfg.realism;
        if (realism > 0.01) {
            if (realism > 1) realism = 1;

            // dynamic grain — re-crop the noise field at a random offset each frame
            CGFloat rx = (CGFloat)(arc4random_uniform(1000)) ;
            CGFloat ry = (CGFloat)(arc4random_uniform(1000));
            CIImage *grain = PCGrayNoise(CGPointMake(rx, ry), 0.085f * realism, sz);
            if (grain) {
                img = [img imageByApplyingFilter:@"CIAdditionComposite"
                                   withInputParameters:@{ @"inputBackgroundImage": grain }];
            }

            // faint chroma (color) sensor noise
            CIImage *chroma = PCColorNoise(CGPointMake(ry + 17.0f, rx + 91.0f), 0.022f * realism, sz);
            if (chroma) {
                img = [img imageByApplyingFilter:@"CIAdditionComposite"
                                   withInputParameters:@{ @"inputBackgroundImage": chroma }];
            }

            // fixed pattern noise — same crop origin every frame (PRNU-like)
            CIImage *prnu = PCGrayNoise(CGPointMake(312.7f, 177.3f), 0.016f * realism, sz);
            if (prnu) {
                img = [img imageByApplyingFilter:@"CIAdditionComposite"
                                   withInputParameters:@{ @"inputBackgroundImage": prnu }];
            }
        }

        // --- subtle lens vignette with the HDR look
        if (cfg.hdrLook) {
            img = [img imageByApplyingFilter:@"CIVignette" withInputParameters:@{
                @"inputIntensity": @0.28,
                @"inputRadius":    @1.7
            }];
        }

        return img;
    } @catch (NSException *e) {
        return img;
    }
}

- (NSString *)statusText {
    if (!self.cfg || !self.cfg.enabled || [self.cfg.mode isEqualToString:PCModeOff]) return @"Off";
    if ([self.cfg.mode isEqualToString:PCModeVideo]) {
        return (self.reader && self.reader.status == AVAssetReaderStatusReading) ? @"Video loop active" : @"Video (waiting for file)";
    }
    if ([self.cfg.mode isEqualToString:PCModePhoto]) return @"Photo mode";
    if ([self.cfg.mode isEqualToString:PCModeStream]) {
        return (self.mjpeg && self.mjpeg.gotFrame) ? @"PC stream live" : @"PC stream connecting...";
    }
    return @"Off";
}

@end
