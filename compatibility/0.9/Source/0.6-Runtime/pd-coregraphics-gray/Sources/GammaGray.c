#include <CoreGraphics/CGColor.h>
#include <CoreGraphics/CGColorSpace.h>
#include <math.h>

CGColorRef CGColorCreateGenericGrayGamma2_2(CGFloat gray, CGFloat alpha) {
    if (!isfinite(gray) || !isfinite(alpha)) return NULL;
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceGenericGrayGamma2_2);
    if (!space) return NULL;
    CGFloat values[2] = { fmin(1.0,fmax(0.0,gray)), fmin(1.0,fmax(0.0,alpha)) };
    CGColorRef color = CGColorCreate(space, values);
    CGColorSpaceRelease(space);
    return color;
}
