#import "NativeEffectsDecl.h"
#include <limits.h>
#include <math.h>

#ifndef PD_SWIFTUI_SHAPE_DECL
#define PD_SWIFTUI_SHAPE_DECL
typedef struct {
    int32_t kind;
    double x, y, cx1, cy1, cx2, cy2;
} PDSUIPathElement;
#endif

@interface PDShapeView : NSView {
@public
    NSBezierPath *path;
    NSColor *paint;
    BOOL drawStroke;
}
@end

@implementation PDShapeView
- (BOOL)isFlipped { return YES; }
- (NSView *)hitTest:(NSPoint)point { return nil; }
- (void)drawRect:(NSRect)rect {
    [paint set];
    if (drawStroke) {
        if ([path lineWidth] <= 0) return;
        [path stroke];
    } else {
        [path fill];
    }
}
- (void)dealloc {
    [path release];
    [paint release];
    [super dealloc];
}
@end

NSView *pd_sui_make_shape(void) {
    return [[[PDShapeView alloc] initWithFrame:NSZeroRect] autorelease];
}
void pd_sui_shape_size(NSView *view, double *width, double *height) {
    NSRect bounds = [view bounds];
    *width = bounds.size.width;
    *height = bounds.size.height;
}
void pd_sui_update_shape(NSView *view, const PDSUIPathElement *pieces, intptr_t count,
                         double red, double green, double blue, double alpha,
                         double lineWidth, uint32_t lineCap, uint32_t lineJoin, double miterLimit,
                         const double *dash, intptr_t dashCount, double dashPhase, uint32_t evenOdd) {
    PDShapeView *shape = (PDShapeView *)view;
    NSBezierPath *path = [NSBezierPath bezierPath];
    [path setWindingRule:evenOdd ? NSEvenOddWindingRule : NSNonZeroWindingRule];
    shape->drawStroke = lineWidth >= 0;
    if (shape->drawStroke) {
        [path setLineWidth:lineWidth];
        [path setLineCapStyle:lineCap <= NSSquareLineCapStyle ? lineCap : NSButtLineCapStyle];
        [path setLineJoinStyle:lineJoin <= NSBevelLineJoinStyle ? lineJoin : NSMiterLineJoinStyle];
        [path setMiterLimit:miterLimit > 0 ? miterLimit : 10];
        BOOL validDash = dashCount > 0 && dashCount <= INT_MAX && isfinite(dashPhase);
        BOOL hasPositiveLength = NO;
        for (intptr_t i = 0; validDash && i < dashCount; i++) {
            validDash = isfinite(dash[i]) && dash[i] >= 0;
            hasPositiveLength |= dash[i] > 0;
        }
        if (validDash && hasPositiveLength) [path setLineDash:dash count:(int)dashCount phase:dashPhase];
    }
    for (intptr_t i = 0; i < count; i++) {
        PDSUIPathElement p = pieces[i];
        NSPoint point = NSMakePoint(p.x, p.y);
        switch (p.kind) {
        case 0: [path moveToPoint:point]; break;
        case 1: [path lineToPoint:point]; break;
        case 2:
            [path curveToPoint:point controlPoint1:NSMakePoint(p.cx1, p.cy1) controlPoint2:NSMakePoint(p.cx2, p.cy2)];
            break;
        case 3: [path closePath]; break;
        }
    }
    [shape->path release];
    shape->path = [path retain];
    [shape->paint release];
    shape->paint = [[NSColor colorWithCalibratedRed:red green:green blue:blue alpha:alpha] retain];
    [shape setNeedsDisplay:YES];
}

double pd_sui_cos(double value) { return cos(value); }
double pd_sui_sin(double value) { return sin(value); }

int32_t pd_sui_dark_appearance(void) {
    NSString *name = [[[NSApplication sharedApplication] effectiveAppearance] name];
    return [name rangeOfString:@"Dark"].location != NSNotFound && name != nil;
}
