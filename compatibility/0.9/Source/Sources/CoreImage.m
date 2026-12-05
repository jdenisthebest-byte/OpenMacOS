#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ImageIO/ImageIO.h>
#include <math.h>

NSString *const kCIContextCacheIntermediates = @"kCIContextCacheIntermediates";
NSString *const kCIContextOutputColorSpace = @"kCIContextOutputColorSpace";
NSString *const kCIContextUseSoftwareRenderer = @"kCIContextUseSoftwareRenderer";
NSString *const kCIContextWorkingColorSpace = @"kCIContextWorkingColorSpace";
NSString *const kCIImageAutoAdjustRedEye = @"kCIImageAutoAdjustRedEye";
NSString *const kCIImageColorSpace = @"kCIImageColorSpace";
NSString *const kCIInputAspectRatioKey = @"inputAspectRatio";
NSString *const kCIInputBackgroundImageKey = @"inputBackgroundImage";
NSString *const kCIInputImageKey = @"inputImage";
NSString *const kCIInputMaskImageKey = @"inputMaskImage";
NSString *const kCIInputRadiusKey = @"inputRadius";
NSString *const kCIInputScaleKey = @"inputScale";
NSString *const kCIInputTargetImageKey = @"inputTargetImage";
const int kCIFormatBGRA8 = 1;
const int kCIFormatRGBA8 = 2;

static CGContextRef Bitmap(size_t width, size_t height, void *bytes, size_t rowBytes, CGColorSpaceRef supplied,
                           CGBitmapInfo layout) {
    if (!width || !height || width > 16384 || height > 16384 || width * height > 64000000) return NULL;
    if (bytes && rowBytes < width * 4) return NULL;
    CGColorSpaceRef space = supplied ? CGColorSpaceRetain(supplied) : CGColorSpaceCreateDeviceRGB();
    if (!space) return NULL;
    CGContextRef context = CGBitmapContextCreate(bytes, width, height, 8, rowBytes ? rowBytes : width * 4, space, layout);
    CGColorSpaceRelease(space);
    return context;
}

@interface CIImage : NSObject
@property (readonly) CGImageRef CGImage;
@property (readonly) CGRect extent;
- (instancetype)initWithCGImage:(CGImageRef)image;
- (CIImage *)imageByCroppingToRect:(CGRect)rect;
- (CIImage *)imageByApplyingTransform:(CGAffineTransform)transform;
@end

@implementation CIImage
- (instancetype)initWithCGImage:(CGImageRef)image {
    if (!(self = [super init])) return nil;
    if (!image) {
        [self release];
        return nil;
    }
    _CGImage = CGImageRetain(image);
    _extent = CGRectMake(0, 0, CGImageGetWidth(image), CGImageGetHeight(image));
    return self;
}
- (instancetype)initWithCGImage:(CGImageRef)image options:(NSDictionary *)options { return [self initWithCGImage:image]; }
+ (instancetype)imageWithCGImage:(CGImageRef)image { return [[[self alloc] initWithCGImage:image] autorelease]; }
+ (instancetype)imageWithCGImage:(CGImageRef)image options:(NSDictionary *)options { return [self imageWithCGImage:image]; }
- (instancetype)initWithContentsOfURL:(NSURL *)url options:(NSDictionary *)options {
    CGImageSourceRef source = url ? CGImageSourceCreateWithURL((CFURLRef)url, NULL) : NULL;
    CGImageRef decoded = source ? CGImageSourceCreateImageAtIndex(source, 0, NULL) : NULL;
    if (source) CFRelease(source);
    self = [self initWithCGImage:decoded];
    if (decoded) CGImageRelease(decoded);
    return self;
}
- (instancetype)initWithContentsOfURL:(NSURL *)url { return [self initWithContentsOfURL:url options:nil]; }
+ (instancetype)imageWithContentsOfURL:(NSURL *)url { return [[[self alloc] initWithContentsOfURL:url] autorelease]; }
+ (instancetype)imageWithContentsOfURL:(NSURL *)url options:(NSDictionary *)options {
    return [[[self alloc] initWithContentsOfURL:url options:options] autorelease];
}
- (CIImage *)imageByCroppingToRect:(CGRect)rect {
    CGRect clipped = CGRectIntersection(_extent, CGRectIntegral(rect));
    if (CGRectIsEmpty(clipped)) return nil;
    CGRect region = CGRectMake(CGRectGetMinX(clipped) - CGRectGetMinX(_extent), CGRectGetMaxY(_extent) - CGRectGetMaxY(clipped),
                               clipped.size.width, clipped.size.height);
    CGImageRef pixels = CGImageCreateWithImageInRect(_CGImage, region);
    CIImage *image = [[self class] imageWithCGImage:pixels];
    if (pixels) CGImageRelease(pixels);
    if (image) image->_extent = clipped;
    return image;
}
- (CIImage *)imageByApplyingTransform:(CGAffineTransform)transform {
    CGRect bounds = CGRectIntegral(CGRectApplyAffineTransform(_extent, transform));
    if (!isfinite(bounds.size.width) || !isfinite(bounds.size.height) ||
        CGRectIsEmpty(bounds) || bounds.size.width > 16384 || bounds.size.height > 16384) return nil;
    CGContextRef context = Bitmap(bounds.size.width, bounds.size.height, NULL, 0, NULL, kCGImageAlphaPremultipliedLast);
    if (!context) return nil;
    CGContextTranslateCTM(context, -bounds.origin.x, -bounds.origin.y);
    CGContextConcatCTM(context, transform);
    CGContextSetInterpolationQuality(context, kCGInterpolationHigh);
    CGContextDrawImage(context, _extent, _CGImage);
    CGImageRef pixels = CGBitmapContextCreateImage(context);
    CGContextRelease(context);
    CIImage *image = [[self class] imageWithCGImage:pixels];
    if (pixels) CGImageRelease(pixels);
    if (image) image->_extent = bounds;
    return image;
}
- (void)dealloc { CGImageRelease(_CGImage); [super dealloc]; }
@end

@interface CIContext : NSObject
@end
@implementation CIContext
+ (instancetype)contextWithOptions:(NSDictionary *)options { return [[[self alloc] init] autorelease]; }
- (instancetype)initWithOptions:(NSDictionary *)options { return [self init]; }
- (CGImageRef)createCGImage:(CIImage *)image fromRect:(CGRect)rect {
    CGImageRef cropped = [[image imageByCroppingToRect:rect] CGImage];
    return cropped ? CGImageRetain(cropped) : NULL;
}
- (void)render:(CIImage *)image toBitmap:(void *)bytes rowBytes:(size_t)rowBytes bounds:(CGRect)bounds
        format:(int)format colorSpace:(CGColorSpaceRef)space {
    if (!bytes || (format != kCIFormatBGRA8 && format != kCIFormatRGBA8) ||
        !isfinite(bounds.size.width) || !isfinite(bounds.size.height) || bounds.size.width <= 0 || bounds.size.height <= 0 ||
        bounds.size.width > 16384 || bounds.size.height > 16384) return;
    CGBitmapInfo layout = format == kCIFormatBGRA8 ? kCGBitmapByteOrder32Little | kCGImageAlphaPremultipliedFirst
                                                  : kCGBitmapByteOrder32Big | kCGImageAlphaPremultipliedLast;
    CGContextRef context = Bitmap(bounds.size.width, bounds.size.height, bytes, rowBytes, space, layout);
    if (!context) return;
    CGContextTranslateCTM(context, -bounds.origin.x, -bounds.origin.y);
    CGContextClearRect(context, bounds);
    if (image.CGImage) CGContextDrawImage(context, image.extent, image.CGImage);
    CGContextRelease(context);
}
@end

@interface CIColor : NSObject
@property (readonly) CGFloat red, green, blue, alpha;
@end
@implementation CIColor
- (instancetype)initWithRed:(CGFloat)red green:(CGFloat)green blue:(CGFloat)blue alpha:(CGFloat)alpha {
    if ((self = [super init])) { _red = red; _green = green; _blue = blue; _alpha = alpha; }
    return self;
}
+ (instancetype)colorWithRed:(CGFloat)red green:(CGFloat)green blue:(CGFloat)blue alpha:(CGFloat)alpha {
    return [[[self alloc] initWithRed:red green:green blue:blue alpha:alpha] autorelease];
}
@end

@interface CIVector : NSObject
@property (readonly) CGFloat X, Y, Z, W;
@end
@implementation CIVector
- (instancetype)initWithX:(CGFloat)x Y:(CGFloat)y Z:(CGFloat)z W:(CGFloat)w {
    if ((self = [super init])) { _X = x; _Y = y; _Z = z; _W = w; }
    return self;
}
+ (instancetype)vectorWithX:(CGFloat)x Y:(CGFloat)y Z:(CGFloat)z W:(CGFloat)w {
    return [[[self alloc] initWithX:x Y:y Z:z W:w] autorelease];
}
+ (instancetype)vectorWithX:(CGFloat)x Y:(CGFloat)y { return [self vectorWithX:x Y:y Z:0 W:0]; }
+ (instancetype)vectorWithCGRect:(CGRect)rect {
    return [self vectorWithX:rect.origin.x Y:rect.origin.y Z:rect.size.width W:rect.size.height];
}
- (CGRect)CGRectValue { return CGRectMake(_X, _Y, _Z, _W); }
@end

@interface CIFilter : NSObject
@property (retain) CIImage *inputImage;
@property (retain) CIVector *inputRectangle;
@property (retain) NSNumber *inputScale, *inputAspectRatio;
@end
@implementation CIFilter {
    NSString *_name;
}
+ (instancetype)filterWithName:(NSString *)name {
    if (![name isEqualToString:@"CICrop"] && ![name isEqualToString:@"CILanczosScaleTransform"]) return nil;
    CIFilter *filter = [[[self alloc] init] autorelease];
    filter->_name = [name copy];
    [filter setDefaults];
    return filter;
}
- (void)setDefaults { self.inputScale = @1; self.inputAspectRatio = @1; }
- (CIImage *)outputImage {
    if ([_name isEqualToString:@"CICrop"]) return [self.inputImage imageByCroppingToRect:[self.inputRectangle CGRectValue]];
    if (![_name isEqualToString:@"CILanczosScaleTransform"]) return nil;
    double size = [self.inputScale doubleValue];
    double aspect = [self.inputAspectRatio doubleValue];
    if (!isfinite(size) || !isfinite(aspect) || size <= 0 || aspect <= 0) return nil;
    return [self.inputImage imageByApplyingTransform:CGAffineTransformMakeScale(size * aspect, size)];
}
- (void)dealloc {
    [_name release]; [_inputImage release]; [_inputRectangle release]; [_inputScale release]; [_inputAspectRatio release];
    [super dealloc];
}
@end

@interface CIColorKernel : NSObject
@end
@implementation CIColorKernel
+ (instancetype)kernelWithString:(NSString *)source { return nil; }
@end
