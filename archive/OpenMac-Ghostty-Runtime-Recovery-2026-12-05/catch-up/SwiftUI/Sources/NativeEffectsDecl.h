#pragma once
/* These are existing PureDarwin AppKit declarations, kept narrow because the
   SDK's generated Mach headers are not installed inside the preview image. */
#import "AppKitDecl.h"

enum {
    NSMiterLineJoinStyle, NSRoundLineJoinStyle, NSBevelLineJoinStyle,
    NSButtLineCapStyle=0, NSRoundLineCapStyle, NSSquareLineCapStyle,
    NSNonZeroWindingRule=0, NSEvenOddWindingRule,
    NSViewWidthSizable=2, NSViewHeightSizable=16
};
typedef NSUInteger NSEventType;
enum {NSLeftMouseDown=1,NSLeftMouseUp=2,NSLeftMouseDragged=6};
enum {NSLeftMouseDownMask=1<<1,NSLeftMouseUpMask=1<<2,NSLeftMouseDraggedMask=1<<6};

@interface NSBezierPath : NSObject
+ (NSBezierPath *)bezierPath;
- (void)setWindingRule:(int)value;
- (void)setLineWidth:(CGFloat)value;
- (CGFloat)lineWidth;
- (void)setLineCapStyle:(int)value;
- (void)setLineJoinStyle:(int)value;
- (void)setMiterLimit:(CGFloat)value;
- (void)setLineDash:(const CGFloat *)pattern count:(int)count phase:(CGFloat)phase;
- (void)moveToPoint:(NSPoint)point;
- (void)lineToPoint:(NSPoint)point;
- (void)curveToPoint:(NSPoint)point controlPoint1:(NSPoint)first controlPoint2:(NSPoint)second;
- (void)closePath;
- (void)fill;
- (void)stroke;
@end
@interface NSColor : NSObject
+ (NSColor *)colorWithCalibratedRed:(CGFloat)r green:(CGFloat)g blue:(CGFloat)b alpha:(CGFloat)a;
- (void)set;
@end
@interface NSAppearance : NSObject
- (NSString *)name;
@end
@interface NSApplication (PDDeclarations)
- (NSAppearance *)effectiveAppearance;
@end
@interface NSView (PDDeclarations)
- (NSView *)superview;
- (NSRect)bounds;
- (NSPoint)convertPoint:(NSPoint)point fromView:(NSView *)view;
- (void)setNeedsDisplay:(BOOL)value;
- (void)viewDidMoveToWindow;
@end
@interface NSWindow (PDDeclarations)
- (NSRect)convertRectToScreen:(NSRect)rect;
@end
@interface NSEvent : NSObject
+ (id)addLocalMonitorForEventsMatchingMask:(uint64_t)mask handler:(NSEvent * (^)(NSEvent *))handler;
+ (void)removeMonitor:(id)monitor;
- (NSWindow *)window;
- (NSEventType)type;
- (NSPoint)locationInWindow;
@end
