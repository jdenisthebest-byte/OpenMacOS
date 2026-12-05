#import "ScrollDecl.h"
#import <Foundation/NSNotification.h>
#import <objc/runtime.h>
#include <math.h>

NSString *const NSScrollViewWillStartLiveScrollNotification = @"NSScrollViewWillStartLiveScrollNotification";
NSString *const NSScrollViewDidLiveScrollNotification = @"NSScrollViewDidLiveScrollNotification";
NSString *const NSScrollViewDidEndLiveScrollNotification = @"NSScrollViewDidEndLiveScrollNotification";

static char trackedGesture;
static void (*originalScroll)(NSScrollView *, SEL, NSEvent *);

static void notify(NSScrollView *view, NSString *name) {
    [[NSNotificationCenter defaultCenter] postNotificationName:name object:view];
}
static BOOL moveClip(NSScrollView *view, NSEvent *event) {
    NSClipView *clip = view.contentView;
    if (!clip || !view.documentView) return NO;
    BOOL precise = [event respondsToSelector:@selector(hasPreciseScrollingDeltas)] && event.hasPreciseScrollingDeltas;
    CGFloat x = 0, y = 0;
    if (view.hasHorizontalScroller) x = precise ? event.scrollingDeltaX : event.deltaX * fmax(1,view.horizontalLineScroll);
    if (view.hasVerticalScroller) y = precise ? event.scrollingDeltaY : event.deltaY * fmax(1,view.verticalLineScroll);
    if (!isfinite(x) || !isfinite(y) || (x == 0 && y == 0)) return NO;
    NSPoint before = clip.bounds.origin;
    NSPoint target = NSMakePoint(before.x - x, before.y + (clip.isFlipped ? -y : y));
    target = [clip constrainScrollPoint:target];
    if (NSEqualPoints(target,before)) return NO;
    [clip scrollToPoint:target];
    [view reflectScrolledClipView:clip];
    return !NSEqualPoints(before,clip.bounds.origin);
}
static void scroll(NSScrollView *view, SEL sel, NSEvent *event) {
    if (event.type != NSScrollWheel) { originalScroll(view, sel, event); return; }
    NSEventPhase phase = [event respondsToSelector:@selector(phase)] ? event.phase : NSEventPhaseNone;
    NSEventPhase momentum = [event respondsToSelector:@selector(momentumPhase)] ? event.momentumPhase : NSEventPhaseNone;
    BOOL active = objc_getAssociatedObject(view, &trackedGesture) != nil;
    BOOL single = phase == NSEventPhaseNone && momentum == NSEventPhaseNone && !active;
    BOOL start = single || (!active && ((phase | momentum) & (NSEventPhaseBegan | NSEventPhaseChanged)));
    BOOL end = single || ((active || start) && ((phase | momentum) & (NSEventPhaseEnded | NSEventPhaseCancelled)));
    NSRect before = view.documentVisibleRect;
    if (start) {
        if (!single) objc_setAssociatedObject(view, &trackedGesture, view, OBJC_ASSOCIATION_ASSIGN);
        notify(view, NSScrollViewWillStartLiveScrollNotification);
    }
    if (!moveClip(view,event)) originalScroll(view, sel, event);
    if ((active || start) && !NSEqualRects(before, view.documentVisibleRect))
        notify(view, NSScrollViewDidLiveScrollNotification);
    if (end) {
        objc_setAssociatedObject(view, &trackedGesture, nil, OBJC_ASSOCIATION_ASSIGN);
        notify(view, NSScrollViewDidEndLiveScrollNotification);
    }
}

@implementation NSScrollView (PDLiveScroll)
+ (void)load {
    SEL sel = @selector(scrollWheel:);
    Method found = class_getInstanceMethod(self, sel);
    if (!found || originalScroll) return;
    IMP impl = method_getImplementation(found);
    originalScroll = (void (*)(NSScrollView *, SEL, NSEvent *))impl;
    // If inherited, add on NSScrollView rather than altering NSResponder.
    if (!class_addMethod(self, sel, (IMP)scroll, method_getTypeEncoding(found)))
        method_setImplementation(found, (IMP)scroll);
}
@end
