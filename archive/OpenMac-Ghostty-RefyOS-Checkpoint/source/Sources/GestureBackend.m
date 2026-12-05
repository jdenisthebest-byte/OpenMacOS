#import "NativeEffectsDecl.h"
#include <math.h>
#include <stdint.h>

typedef void (*PDDragUpdate)(void *, int32_t, double, double, double, double);

@interface PDDragView : NSView {
@public
    id monitor;
    void *context;
    PDDragUpdate callback;
    double threshold;
    BOOL global, tracking, began;
    NSPoint origin;
}
- (void)watchPointer;
- (void)stopWatchingPointer;
@end

@implementation PDDragView
- (BOOL)isFlipped { return YES; }
- (NSPoint)pointForEvent:(NSEvent *)event {
    NSPoint point = [event locationInWindow];
    if (global) {
        NSRect screen = [[self window] convertRectToScreen:NSMakeRect(point.x, point.y, 0, 0)];
        return screen.origin;
    }
    return [self convertPoint:point fromView:nil];
}
- (void)handlePointer:(NSEvent *)event {
    if (!callback || !context || [event window] != [self window]) return;
    NSEventType type = [event type];
    NSPoint point = [self pointForEvent:event];
    if (type == NSLeftMouseDown) {
        NSPoint local = [self convertPoint:[event locationInWindow] fromView:nil];
        tracking = NSPointInRect(local, [self bounds]);
        began = NO;
        origin = point;
    } else if (tracking && type == NSLeftMouseDragged) {
        if (began || hypot(point.x - origin.x, point.y - origin.y) >= threshold) {
            began = YES;
            callback(context, 0, origin.x, origin.y, point.x, point.y);
        }
    } else if (tracking && type == NSLeftMouseUp) {
        tracking = NO;
        if (began) {
            began = NO;
            callback(context, 1, origin.x, origin.y, point.x, point.y);
        }
    }
}
- (void)watchPointer {
    if (monitor || ![self window] || !callback) return;
    __block PDDragView *unretained = self;
    monitor = [[NSEvent addLocalMonitorForEventsMatchingMask:NSLeftMouseDownMask | NSLeftMouseUpMask | NSLeftMouseDraggedMask
        handler:^NSEvent *(NSEvent *event) {
            [unretained handlePointer:event];
            return event;
        }] retain];
}
- (void)stopWatchingPointer {
    if (monitor) [NSEvent removeMonitor:monitor];
    [monitor release];
    monitor = nil;
    tracking = NO;
    began = NO;
}
- (void)viewDidMoveToWindow {
    [super viewDidMoveToWindow];
    if ([self window]) [self watchPointer];
    else [self stopWatchingPointer];
}
- (void)dealloc {
    [self stopWatchingPointer];
    [super dealloc];
}
@end

NSView *pd_sui_drag_new(void) { return [[[PDDragView alloc] initWithFrame:NSZeroRect] autorelease]; }
void pd_sui_drag_attach(NSView *container, NSView *content) {
    if ([content superview] != container) [container addSubview:content];
    [content setAutoresizingMask:NSViewWidthSizable | NSViewHeightSizable];
    [content setFrame:[container bounds]];
}
void pd_sui_drag_configure(NSView *container, double threshold, int32_t global, void *context, PDDragUpdate callback) {
    PDDragView *view = (PDDragView *)container;
    view->threshold = threshold;
    view->global = global != 0;
    view->context = context;
    view->callback = callback;
    if (callback) [view watchPointer];
    else [view stopWatchingPointer];
}
