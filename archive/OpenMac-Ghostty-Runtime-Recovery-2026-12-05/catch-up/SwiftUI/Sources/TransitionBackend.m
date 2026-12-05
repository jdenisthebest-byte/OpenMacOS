#import "NativeEffectsDecl.h"
#include <math.h>
#include <time.h>
@interface NSView (PDTransitionDrawing)
- (NSRect)frame;
- (void)setFrameSize:(NSSize)size;
- (void)setBoundsSize:(NSSize)size;
- (CGFloat)alphaValue;
- (void)setAlphaValue:(CGFloat)alpha;
@end
@interface PDTransitionView : NSView {
@public
    NSView *canvas;
    NSView *inner;
    double dx,dy,scale,anchorX,anchorY,alpha;
}
- (void)updateStage;
@end
@implementation PDTransitionView
- (instancetype)initWithFrame:(NSRect)rect {
    if ((self=[super initWithFrame:rect])) {
        scale=alpha=1;
        anchorX=anchorY=.5;
        canvas=[[NSView alloc] initWithFrame:rect];
        [self addSubview:canvas];
    }
    return self;
}
- (void)dealloc { [canvas release];[super dealloc]; }
- (void)updateStage {
    NSSize size=[self bounds].size;
    const double w=size.width,h=size.height;
    [canvas setFrame:NSMakeRect(dx*w+(1-scale)*anchorX*w,dy*h+(1-scale)*(1-anchorY)*h,w*scale,h*scale)];
    if (w>0 && h>0) [canvas setBoundsSize:size];
    [canvas setAlphaValue:alpha];
    [self setNeedsDisplay:YES];
}
- (void)setFrameSize:(NSSize)size {
    [super setFrameSize:size];
    [inner setFrame:NSMakeRect(0,0,size.width,size.height)];
    [self updateStage];
}
@end
NSView *pd_sui_transition_create(void) {
    return [[[PDTransitionView alloc] initWithFrame:NSZeroRect] autorelease];
}
void pd_sui_transition_content(NSView *view,NSView *content) {
    PDTransitionView *v=(PDTransitionView *)view;
    if (v->inner==content) return;
    [v->inner removeFromSuperview];v->inner=content;
    if (content) {
        [v->canvas addSubview:content];
        NSSize size=[v bounds].size;
        [content setFrame:NSMakeRect(0,0,size.width,size.height)];
    }
    [v updateStage];
}
void pd_sui_transition_apply(NSView *view,double dx,double dy,double scale,double ax,double ay,double opacity) {
    PDTransitionView *v=(PDTransitionView *)view;
    v->dx=isfinite(dx)?dx:0;v->dy=isfinite(dy)?dy:0;
    v->scale=isfinite(scale)?fmin(8,fmax(.001,scale)):1;
    v->anchorX=isfinite(ax)?ax:.5;v->anchorY=isfinite(ay)?ay:.5;
    v->alpha=isfinite(opacity)?fmin(1,fmax(0,opacity)):1;
    [v updateStage];
}
double pd_sui_native_clock(void) {
    struct timespec time;
    return !clock_gettime(CLOCK_MONOTONIC,&time) ? time.tv_sec+time.tv_nsec/1000000000.0 : 0;
}
int32_t pd_sui_transition_probe(NSView *view,double *x,double *alpha) {
    if (![view isKindOfClass:[PDTransitionView class]]) return 0;
    PDTransitionView *v=(PDTransitionView *)view;
    *x=[v->canvas frame].origin.x;*alpha=[v->canvas alphaValue];return 1;
}
