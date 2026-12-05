#import "../Sources/ScrollDecl.h"
#import <Foundation/NSArray.h>
#import <Foundation/NSNotification.h>
#import <stdio.h>
extern NSString *const NSScrollViewWillStartLiveScrollNotification;
extern NSString *const NSScrollViewDidLiveScrollNotification;
extern NSString *const NSScrollViewDidEndLiveScrollNotification;

@interface ScrollRecorder : NSObject {
@public
    int steps[10];
    unsigned n;
}
- (void)record:(NSNotification *)event;
@end
@implementation ScrollRecorder
- (void)record:(NSNotification *)event {
    NSString *name = event.name;
    if (n < 10) steps[n++] = [name isEqualToString:NSScrollViewWillStartLiveScrollNotification] ? 1 :
                            [name isEqualToString:NSScrollViewDidLiveScrollNotification] ? 2 : 3;
}
@end
int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    NSScrollView *view = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, 0, 250, 160)];
    view.hasVerticalScroller = YES;
    view.documentView = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 230, 1000)];
    ScrollRecorder *r = [ScrollRecorder new];
    NSNotificationCenter *c = [NSNotificationCenter defaultCenter];
    for (NSString *n in @[ NSScrollViewWillStartLiveScrollNotification,
                            NSScrollViewDidLiveScrollNotification, NSScrollViewDidEndLiveScrollNotification ])
        [c addObserver:r selector:@selector(record:) name:n object:view];
    NSRect before = view.documentVisibleRect;
    for (int i = 0; i < 2; ++i) {
        NSEvent *scroll = [NSEvent mouseEventWithType:NSScrollWheel location:NSMakePoint(30, 30)
              modifierFlags:0 window:nil deltaY:i ? 6 : -6];
        if (!scroll) return 2;
        fprintf(stderr,"scroll delta %g\n",scroll.deltaY);
        [view scrollWheel:scroll];
        NSRect after = view.documentVisibleRect;
        if (!NSEqualRects(before,after)) break;
        r->n = 0;
    }
    if (r->n != 3 || r->steps[0] != 1 || r->steps[1] != 2 || r->steps[2] != 3) {
        fprintf(stderr,"Expected start movement end, got %u: %d %d %d\n",r->n,r->steps[0],r->steps[1],r->steps[2]);
        return 3;
    }
    [c removeObserver:r];
    puts("PD_APPKIT_LIVE_SCROLL_PASS stock clip view moved, start/movement/end from its scroll view");
  }
}
