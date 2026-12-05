#import <Foundation/NSObject.h>
typedef struct CGPoint { double x, y; } CGPoint;
typedef struct CGSize { double width, height; } CGSize;
typedef struct CGRect { CGPoint origin; CGSize size; } CGRect;
typedef const struct __attribute__((objc_bridge(id))) CGColor *CGColorRef;
typedef struct __attribute__((objc_bridge(id))) CGContext *CGContextRef;
typedef struct __attribute__((objc_bridge(id))) CGImage *CGImageRef;
CGColorRef _Nonnull CGColorCreateGenericRGB(double red, double green, double blue, double alpha);
double CGColorGetAlpha(CGColorRef _Nonnull color);
CGRect CGContextGetClipBoundingBox(CGContextRef _Nonnull context);
void CGContextDrawImage(CGContextRef _Nonnull context, CGRect rect, CGImageRef _Nonnull image);
