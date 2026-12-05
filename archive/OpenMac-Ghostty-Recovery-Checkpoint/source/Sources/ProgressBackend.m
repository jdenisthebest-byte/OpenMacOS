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
typedef struct {CFRunLoopTimerRef timer; void *context; PDSUITick callback;} PDTimer;
static void pd_timeline_tick(CFRunLoopTimerRef timer,void *info) {
    (void)timer;
    PDTimer *p=info;
    p->callback(p->context);
}
void *pd_sui_start_timer(double after,void *context,PDSUITick callback) {
    if (!context || !callback || !isfinite(after)) return NULL;
    PDTimer *p=calloc(1,sizeof(*p));
    if(!p)return NULL;
    p->context=context;p->callback=callback;
    CFRunLoopTimerContext association={.info=p};
    p->timer=CFRunLoopTimerCreate(NULL,CFAbsoluteTimeGetCurrent()+fmax(after,0.008),0,0,0,pd_timeline_tick,&association);
    if (!p->timer) {free(p);return NULL;}
    CFRunLoopAddTimer(CFRunLoopGetMain(),p->timer,kCFRunLoopCommonModes);
    return p;
}
void pd_sui_stop_timer(void *timer) {
    PDTimer *p=timer;
    if (p) {CFRunLoopTimerInvalidate(p->timer);CFRelease(p->timer);free(p);}
}
void pd_sui_test_pump(double seconds) {
    CFRunLoopRunInMode(kCFRunLoopDefaultMode,seconds,0);
}
