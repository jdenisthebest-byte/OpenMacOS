#import <AppKit/AppKit.h>
#include <math.h>
#include <stdio.h>

@interface NSColor (PDTestNamedColors)
+ (NSColor *)colorNamed:(NSString *)name bundle:(NSBundle *)bundle;
@end

int main(void) {
    @autoreleasepool {
        NSBundle *bundle = [NSBundle bundleWithPath:@"/Applications/Itsycal.app"];
        NSColor *color = [NSColor colorNamed:@"TodayCellColor" bundle:bundle];
        BOOL pass = color && fabs([color redComponent] - 0.25) < 0.001 &&
                    fabs([color greenComponent] - 0.60) < 0.001 && fabs([color blueComponent] - 1) < 0.001 &&
                    [NSColor colorNamed:@"ThisNamedColorDoesNotExist" bundle:bundle] == nil;
        puts(pass ? "PD_NAMED_COLOR_PASS original Itsycal CoreUI color decoded" : "PD_NAMED_COLOR_FAIL catalog lookup");
        return pass ? 0 : 1;
    }
}
