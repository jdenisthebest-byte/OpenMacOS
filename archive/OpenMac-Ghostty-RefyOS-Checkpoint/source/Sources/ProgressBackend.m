#import "AppKitDecl.h"
#include <stdint.h>
#include <math.h>
#include <stdlib.h>
@interface NSProgressIndicator : NSView
- (void)setMinValue:(double)value;
- (void)setMaxValue:(double)value;
- (void)setDoubleValue:(double)value;
- (void)setIndeterminate:(BOOL)value;
- (BOOL)isIndeterminate;
- (void)setDisplayedWhenStopped:(BOOL)value;
- (void)startAnimation:(id)sender;
- (void)stopAnimation:(id)sender;
@end
NSView *pd_sui_progress_create(void) {
    NSProgressIndicator *p=[[[NSProgressIndicator alloc] initWithFrame:NSMakeRect(0,0,120,16)] autorelease];
    [p setMinValue:0]; [p setMaxValue:1]; [p setDisplayedWhenStopped:YES];
    return p;
}
void pd_sui_progress_set(NSView *view,double value,int32_t determinate) {
    NSProgressIndicator *p=(NSProgressIndicator *)view;
    if (determinate) {
        [p stopAnimation:nil]; [p setIndeterminate:NO];
        [p setDoubleValue:isfinite(value)?fmin(1,fmax(0,value)):0];
    } else {
        [p setIndeterminate:YES]; [p startAnimation:nil];
    }
}
void pd_sui_progress_stop(NSView *view) {
    [(NSProgressIndicator *)view stopAnimation:nil];
}

#import <CoreFoundation/CFRunLoop.h>
#import <CoreFoundation/CFDate.h>
typedef void (*PDSUITick)(void *context);
static uint32_t liveTimelineTimers;
typedef struct {CFRunLoopTimerRef timer; void *context; PDSUITick callback; PDSUITick releaseContext;} PDTimer;
static void pd_timeline_tick(CFRunLoopTimerRef timer,void *info) {
    (void)timer;
    PDTimer *p=info;
    p->callback(p->context);
}
void *pd_sui_start_timer(double after,void *context,PDSUITick callback,PDSUITick releaseContext) {
    if (!context || !releaseContext) return NULL;
    if (!callback || !isfinite(after)) {releaseContext(context);return NULL;}
    PDTimer *p=calloc(1,sizeof(*p));
    if(!p){releaseContext(context);return NULL;}
    p->context=context;p->callback=callback;p->releaseContext=releaseContext;
    CFRunLoopTimerContext association={.info=p};
    p->timer=CFRunLoopTimerCreate(NULL,CFAbsoluteTimeGetCurrent()+fmax(after,0.008),0,0,0,pd_timeline_tick,&association);
    if (!p->timer) {releaseContext(context);free(p);return NULL;}
    liveTimelineTimers++;
    CFRunLoopAddTimer(CFRunLoopGetMain(),p->timer,kCFRunLoopCommonModes);
    return p;
}
void pd_sui_stop_timer(void *timer) {
    PDTimer *p=timer;
    if (p) {liveTimelineTimers--;CFRunLoopTimerInvalidate(p->timer);CFRelease(p->timer);p->releaseContext(p->context);free(p);}
}
int32_t pd_sui_view_has_visible_window(NSView *view) {
    return [[view window] isVisible] ? 1 : 0;
}
uint32_t pd_sui_test_live_timers(void) {return liveTimelineTimers;}
void pd_sui_test_pump(double seconds) {
    CFRunLoopRunInMode(kCFRunLoopDefaultMode,seconds,0);
}

extern NSString *const NSWindowWillCloseNotification;
@interface PDTimelineWindowWatch : NSObject {
@public
    NSView *view;
    void *context;
    PDSUITick callback;
    PDSUITick releaseContext;
}
- (void)windowClosing:(NSNotification *)note;
@end
@implementation PDTimelineWindowWatch
- (void)windowClosing:(NSNotification *)note {
    if ([note object] != [view window]) return;
    [self retain];
    callback(context);
    [self release];
}
- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self name:NSWindowWillCloseNotification object:nil];
    [view release];
    if(releaseContext)releaseContext(context);
    [super dealloc];
}
@end
void *pd_sui_watch_window_close(NSView *view,void *context,PDSUITick callback,PDSUITick releaseContext) {
    PDTimelineWindowWatch *watch=[[PDTimelineWindowWatch alloc] init];
    if(!watch){releaseContext(context);return NULL;}
    watch->view=[view retain];
    watch->context=context;watch->callback=callback;watch->releaseContext=releaseContext;
    [[NSNotificationCenter defaultCenter] addObserver:watch selector:@selector(windowClosing:)
                                              name:NSWindowWillCloseNotification object:nil];
    return watch;
}
void pd_sui_unwatch_window_close(void *watch) {[(PDTimelineWindowWatch *)watch release];}
