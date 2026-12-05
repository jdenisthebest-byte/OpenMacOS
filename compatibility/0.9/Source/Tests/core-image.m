#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#include <stdio.h>

@interface CIImage : NSObject
@property (readonly) CGRect extent;
+ (instancetype)imageWithCGImage:(CGImageRef)image;
- (CIImage *)imageByCroppingToRect:(CGRect)rect;
- (CIImage *)imageByApplyingTransform:(CGAffineTransform)transform;
@end

@interface CIContext : NSObject
+ (instancetype)contextWithOptions:(NSDictionary *)options;
- (CGImageRef)createCGImage:(CIImage *)image fromRect:(CGRect)rect;
@end

int main(void) {
    @autoreleasepool {
        uint8_t pixels[] = { 255, 0, 0, 255, 0, 255, 0, 255 };
        CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
        CFDataRef data = CFDataCreate(NULL, pixels, sizeof(pixels));
        CGDataProviderRef provider = CGDataProviderCreateWithCFData(data);
        CGImageRef input = CGImageCreate(2, 1, 8, 32, 8, space, kCGImageAlphaPremultipliedLast,
                                        provider, NULL, false, kCGRenderingIntentDefault);
        CGDataProviderRelease(provider);
        CFRelease(data);
        CGColorSpaceRelease(space);
        if (!input) return 1;

        CIImage *image = [CIImage imageWithCGImage:input];
        CGImageRelease(input);
        CIImage *trimmed = [image imageByCroppingToRect:CGRectMake(1, 0, 1, 1)];
        CFDataRef crop = NULL;
        CGImageRef output = [[CIContext contextWithOptions:nil] createCGImage:trimmed fromRect:[trimmed extent]];
        if (output) crop = CGDataProviderCopyData(CGImageGetDataProvider(output));
        const uint8_t *color = crop ? CFDataGetBytePtr(crop) : NULL;
        CIImage *scaled = [trimmed imageByApplyingTransform:CGAffineTransformMakeScale(3, 2)];
        BOOL ok = color && CFDataGetLength(crop) >= 4 && color[0] == 0 && color[1] == 255 && color[2] == 0 &&
                  [scaled extent].size.width == 3 && [scaled extent].size.height == 2;
        if (crop) CFRelease(crop);
        if (output) CGImageRelease(output);
        puts(ok ? "PD_CORE_IMAGE_PASS native crop, green pixel, transformed dimensions" : "PD_CORE_IMAGE_FAIL image fixture");
        return ok ? 0 : 1;
    }
}
