#import "PCFrameInjector.h"
#import "PCFrameSource.h"
#import "PCConfig.h"
#import "PCShared.h"

#import <CoreVideo/CoreVideo.h>
#import <CoreImage/CoreImage.h>
#import <Metal/Metal.h>
#import <Accelerate/Accelerate.h>
#import <objc/message.h>

#pragma mark - camera position helper

static AVCaptureDevicePosition PCConnectionPosition(AVCaptureConnection *connection) {
    @try {
        for (AVCaptureInputPort *port in connection.inputPorts) {
            AVCaptureDevice *dev = [port performSelector:@selector(device)];
            if (dev) {
                AVCaptureDevicePosition pos = dev.position;
                if (pos != AVCaptureDevicePositionUnspecified) return pos;
            }
        }
    } @catch (NSException *e) {}
    return AVCaptureDevicePositionUnspecified;
}

#pragma mark - injector

@implementation PCFrameInjector {
    CIContext *_ciContext;
    NSLock *_poolLock;
    CVPixelBufferPoolRef _bgraPool;
    size_t _poolW, _poolH;
    NSLock *_convLock;
    vImage_ARGBToYpCbCr _argbToYcc;
    BOOL _convInfoReady;
}

+ (instancetype)shared {
    static PCFrameInjector *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [[self alloc] init]; });
    return s;
}

- (instancetype)init {
    if ((self = [super init])) {
        _poolLock = [NSLock new];
        _convLock = [NSLock new];
    }
    return self;
}

- (CIContext *)ciContext {
    if (!_ciContext) {
        @try {
            id<MTLDevice> dev = MTLCreateSystemDefaultDevice();
            if (dev) {
                _ciContext = [CIContext contextWithMTLDevice:dev options:nil];
            }
        } @catch (NSException *e) {}
        if (!_ciContext) _ciContext = [CIContext contextWithOptions:@{ kCIContextUseSoftwareRenderer : @YES }];
    }
    return _ciContext;
}

- (CVPixelBufferPoolRef)bgraPoolForWidth:(size_t)w height:(size_t)h {
    [_poolLock lock];
    if (!_bgraPool || _poolW != w || _poolH != h) {
        if (_bgraPool) { CFRelease(_bgraPool); _bgraPool = NULL; }
        NSDictionary *attrs = @{
            (id)kCVPixelBufferPixelFormatTypeKey : @(kCVPixelFormatType_32BGRA),
            (id)kCVPixelBufferWidthKey : @(w),
            (id)kCVPixelBufferHeightKey : @(h),
            (id)kCVPixelBufferCGImageCompatibilityKey : @YES,
            (id)kCVPixelBufferCGBitmapContextCompatibilityKey : @YES
        };
        CVPixelBufferPoolCreate(kCFAllocatorDefault, (__bridge CFDictionaryRef)attrs, NULL, &_bgraPool);
        _poolW = w; _poolH = h;
    }
    CVPixelBufferPoolRef pool = _bgraPool;
    CFRetain(pool);
    [_poolLock unlock];
    return pool;
}

- (BOOL)ensureConversionInfo {
    if (_convInfoReady) return YES;
    vImage_YpCbCrPixelRange range;
    range.Yp_bias = 16;   range.CbCr_bias = 128;
    range.YpRangeMax = 235; range.YpMin = 16;
    range.CbCrRangeMax = 240; range.CbCrMin = 16;
    range.YpMax = 235; range.CbCrMax = 240;
    vImage_Error err = vImageConvert_ARGBToYpCbCr_GenerateConversion(kvImage_ARGBToYpCbCrMatrix_ITU_R_601_4,
                                                                     &range,
                                                                     &_argbToYcc,
                                                                     kvImageARGB8888,
                                                                     kvImage420Yp8_CbCr8,
                                                                     kvImageNoFlags);
    _convInfoReady = (err == kvImageNoError);
    return _convInfoReady;
}

- (BOOL)renderImage:(CIImage *)image intoPixelBuffer:(CVPixelBufferRef)pb {
    if (!image || !pb) return NO;
    size_t w = CVPixelBufferGetWidth(pb);
    size_t h = CVPixelBufferGetHeight(pb);
    if (w < 2 || h < 2) return NO;

    OSType fmt = CVPixelBufferGetPixelFormatType(pb);

    if (fmt == kCVPixelFormatType_32BGRA || fmt == kCVPixelFormatType_32ARGB ||
        fmt == kCVPixelFormatType_32RGBA || fmt == kCVPixelFormatType_32ABGR) {
        // Direct render into the camera's own buffer (GPU, zero copy).
        @try {
            [[self ciContext] render:image toCVPixelBuffer:pb];
            return YES;
        } @catch (NSException *e) {
            return NO;
        }
    }

    if (fmt == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange ||
        fmt == kCVPixelFormatType_420YpCbCr8BiPlanarFullRange ||
        fmt == kCVPixelFormatType_420YpCbCr8Planar) {

        CVPixelBufferPoolRef pool = [self bgraPoolForWidth:w height:h];
        CVPixelBufferRef scratch = NULL;
        if (pool) {
            CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &scratch);
            CFRelease(pool);
        }
        if (!scratch) return NO;

        @try {
            [[self ciContext] render:image toCVPixelBuffer:scratch];
        } @catch (NSException *e) {
            CFRelease(scratch);
            return NO;
        }

        BOOL converted = [self convertBGRAto420:scratch destination:pb];
        CFRelease(scratch);
        return converted;
    }

    return NO; // unknown format -> pass through real frame
}

- (BOOL)convertBGRAto420:(CVPixelBufferRef)srcBGRA destination:(CVPixelBufferRef)dst {
    if (![self ensureConversionInfo]) return NO;

    if (CVPixelBufferLockBaseAddress(srcBGRA, kCVPixelBufferLock_ReadOnly) != kCVReturnSuccess) return NO;
    if (CVPixelBufferLockBaseAddress(dst, 0) != kCVReturnSuccess) {
        CVPixelBufferUnlockBaseAddress(srcBGRA, kCVPixelBufferLock_ReadOnly);
        return NO;
    }

    BOOL result = NO;
    void *srcBase = CVPixelBufferGetBaseAddress(srcBGRA);
    size_t srcStride = CVPixelBufferGetBytesPerRow(srcBGRA);
    size_t w = CVPixelBufferGetWidth(srcBGRA);
    size_t h = CVPixelBufferGetHeight(srcBGRA);

    void *yBase = CVPixelBufferGetBaseAddressOfPlane(dst, 0);
    size_t yStride = CVPixelBufferGetBytesPerRowOfPlane(dst, 0);
    size_t yH = CVPixelBufferGetHeightOfPlane(dst, 0);

    void *ccBase = CVPixelBufferGetBaseAddressOfPlane(dst, 1);
    size_t ccStride = CVPixelBufferGetBytesPerRowOfPlane(dst, 1);
    size_t ccW = CVPixelBufferGetWidthOfPlane(dst, 1);
    size_t ccH = CVPixelBufferGetHeightOfPlane(dst, 1);

    if (srcBase && yBase && ccBase && w > 0 && h > 0 && yH > 0 && ccW > 0 && ccH > 0) {
        vImage_Buffer src  = { srcBase, (vImagePixelCount)h,   (vImagePixelCount)w,   srcStride };
        vImage_Buffer dstY = { yBase,   (vImagePixelCount)yH,  (vImagePixelCount)w,   yStride };
        vImage_Buffer dstC = { ccBase,  (vImagePixelCount)ccH, (vImagePixelCount)ccW, ccStride };

        const uint8_t permuteMap[4] = { 3, 2, 1, 0 }; // source is BGRA8888
        [_convLock lock];
        vImage_Error err = vImageConvert_ARGB8888To420Yp8_CbCr8(&src, &dstY, &dstC,
                                                                &_argbToYcc, permuteMap, kvImageNoFlags);
        [_convLock unlock];
        result = (err == kvImageNoError);
    }

    CVPixelBufferUnlockBaseAddress(dst, 0);
    CVPixelBufferUnlockBaseAddress(srcBGRA, kCVPixelBufferLock_ReadOnly);
    return result;
}

@end

#pragma mark - proxy delegate

@implementation PCProxyDelegate

- (BOOL)shouldReplaceForConnection:(AVCaptureConnection *)connection {
    PCFrameSource *src = [PCFrameSource shared];
    if (!src.isReady) return NO;

    PCConfig *live = src.currentConfig;
    if (!live || !live.enabled || [live.mode isEqualToString:PCModeOff]) return NO;

    AVCaptureDevicePosition pos = PCConnectionPosition(connection);
    if (pos == AVCaptureDevicePositionFront && !live.coverFront) return NO;
    if (pos == AVCaptureDevicePositionBack && !live.coverBack) return NO;
    return YES;
}

- (void)captureOutput:(AVCaptureOutput *)output didOutputSampleBuffer:(CMSampleBufferRef)sampleBuffer fromConnection:(AVCaptureConnection *)connection {
    @try {
        if ([self shouldReplaceForConnection:connection]) {
            CVPixelBufferRef pb = CMSampleBufferGetImageBuffer(sampleBuffer);
            if (pb) {
                CGSize size = CGSizeMake(CVPixelBufferGetWidth(pb), CVPixelBufferGetHeight(pb));
                double t = CACurrentMediaTime();
                CIImage *img = [[PCFrameSource shared] nextFrameForSize:size time:t];
                if (img) {
                    [[PCFrameInjector shared] renderImage:img intoPixelBuffer:pb];
                }
            }
        }
    } @catch (NSException *e) {}

    @try {
        if (self.realDelegate && [self.realDelegate respondsToSelector:@selector(captureOutput:didOutputSampleBuffer:fromConnection:)]) {
            [self.realDelegate captureOutput:output didOutputSampleBuffer:sampleBuffer fromConnection:connection];
        }
    } @catch (NSException *e) {}
}

- (void)captureOutput:(AVCaptureOutput *)output didDropSampleBuffer:(CMSampleBufferRef)sampleBuffer fromConnection:(AVCaptureConnection *)connection {
    @try {
        if (self.realDelegate && [self.realDelegate respondsToSelector:@selector(captureOutput:didDropSampleBuffer:fromConnection:)]) {
            [self.realDelegate captureOutput:output didDropSampleBuffer:sampleBuffer fromConnection:connection];
        }
    } @catch (NSException *e) {}
}

- (BOOL)respondsToSelector:(SEL)sel {
    if (self.realDelegate && [self.realDelegate respondsToSelector:sel]) return YES;
    return [super respondsToSelector:sel];
}

- (NSMethodSignature *)methodSignatureForSelector:(SEL)sel {
    NSMethodSignature *sig = [super methodSignatureForSelector:sel];
    if (!sig && self.realDelegate) sig = [(id)self.realDelegate methodSignatureForSelector:sel];
    return sig;
}

- (void)forwardInvocation:(NSInvocation *)invocation {
    if (self.realDelegate && [self.realDelegate respondsToSelector:invocation.selector]) {
        [invocation invokeWithTarget:self.realDelegate];
    } else {
        [super forwardInvocation:invocation];
    }
}

@end
