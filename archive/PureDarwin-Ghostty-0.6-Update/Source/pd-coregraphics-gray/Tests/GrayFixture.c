#include <CoreGraphics/CGColor.h>
#include <CoreGraphics/CGColorSpace.h>
#include <CoreFoundation/CFBase.h>
#include <math.h>
#include <stdio.h>
extern CGColorRef CGColorCreateGenericGrayGamma2_2(CGFloat, CGFloat);

int main(void) {
    CGColorRef color = CGColorCreateGenericGrayGamma2_2(0.25, 0.75);
    if (!color) { puts("named gray color space is unavailable"); return 2; }
    size_t count = CGColorGetNumberOfComponents(color);
    const CGFloat *values = CGColorGetComponents(color);
    CGColorSpaceRef space = CGColorGetColorSpace(color);
    CFStringRef name = CGColorSpaceGetName(space);
    int good = count == 2 && values && fabs(values[0]-0.25) < 1e-6 &&
               fabs(CGColorGetAlpha(color)-0.75) < 1e-6 &&
               CGColorSpaceGetModel(space) == kCGColorSpaceModelMonochrome &&
               name && CFEqual(name,kCGColorSpaceGenericGrayGamma2_2);
    CGColorRelease(color);
    if (!good || CGColorCreateGenericGrayGamma2_2(NAN,0.5)) return 3;
    puts("PD_COREGRAPHICS_GAMMA_GRAY_PASS native named grayscale, components and alpha");
}
