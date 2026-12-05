/* Exercise the actual AppKit view and CoreGraphics bitmap path headlessly. */
#import "../Sources/EffectBackend.m"
#include <stdio.h>
#include <string.h>

@interface PDTestScene : NSView
@end
@implementation PDTestScene
- (void)drawRect:(NSRect)dirty {
    (void)dirty;
    CGContextRef draw=[[NSGraphicsContext currentContext] graphicsPort];
    CGContextSetRGBFillColor(draw,1,0,0,1);
    CGContextFillRect(draw,CGRectMake(6,2,20,28));
}
- (void)displayRectIgnoringOpacity:(NSRect)rect inContext:(NSGraphicsContext *)context {
    (void)context;
    [self drawRect:rect];
}
@end

@interface PDTestMask : PDTestScene
@end
@implementation PDTestMask
- (void)drawRect:(NSRect)dirty {
    (void)dirty;
    CGContextRef draw=[[NSGraphicsContext currentContext] graphicsPort];
    CGContextSetRGBFillColor(draw,1,1,1,.5);
    CGContextFillRect(draw,CGRectMake(12,2,10,28));
}
@end

static int paint(PDEffectView *view,uint8_t *pixels) {
    memset(pixels,0,32*32*4);
    CGContextRef ctx=bitmap(pixels,32,32);
    if(!ctx)return 0;
    [NSGraphicsContext setCurrentContext:[NSGraphicsContext graphicsContextWithGraphicsPort:ctx flipped:NO]];
    [view drawRect:[view bounds]];
    [NSGraphicsContext setCurrentContext:nil];
    CGContextRelease(ctx);
    return 1;
}
#define R(x,y) px[(y)*32*4+(x)*4]
#define A(x,y) px[(y)*32*4+(x)*4+3]
int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        PDEffectView *view=(id)pd_sui_effect_create();
        NSRect frame=NSMakeRect(0,0,32,32);
        [view setFrame:frame];
        PDTestScene *scene=[[[PDTestScene alloc] initWithFrame:frame] autorelease];
        PDTestMask *mask=[[[PDTestMask alloc] initWithFrame:frame] autorelease];
        uint8_t px[32*32*4];
        pd_sui_effect_content(view,scene,nil);
        pd_sui_effect_style(view,2,0,NULL,0,0,0,1);
        if(!paint(view,px))return 1;
        printf("PD_NATIVE_BLUR center=%u edge=%u outside=%u\n",R(16,16),R(5,16),R(0,16));
        if(!(R(16,16)>240 && R(5,16)>30 && R(5,16)<220 && R(0,16)<10))return 2;
        PDSUIPathElement path[]={{.kind=0,.x=9,.y=8},{.kind=1,.x=23,.y=8},{.kind=1,.x=23,.y=24},{.kind=1,.x=9,.y=24},{.kind=3}};
        pd_sui_effect_style(view,0,0,path,5,1,0,0);
        if(!paint(view,px))return 3;
        printf("PD_NATIVE_CLIP center=%u outside=%u\n",A(16,16),A(8,16));
        if(!(A(16,16)>240 && A(8,16)<10))return 4;
        pd_sui_effect_content(view,scene,mask);
        pd_sui_effect_style(view,0,0,NULL,0,0,0,1);
        if(!paint(view,px))return 5;
        printf("PD_NATIVE_MASK center=%u outside=%u\n",A(16,16),A(8,16));
        if(!(A(16,16)>100 && A(16,16)<150 && A(8,16)<10))return 6;
        pd_sui_effect_content(view,scene,nil);
        PDSUIComposite settings={.offsetX=5,.anchorX=.5,.anchorY=.5,.opacity=.5};
        pd_sui_effect_composite(view,settings);
        if(!paint(view,px))return 7;
        printf("PD_NATIVE_COMPOSITE moved=%u original-edge=%u\n",A(16,16),A(7,16));
        if(!(A(16,16)>105 && A(16,16)<150 && A(7,16)<10))return 8;
        puts("PD_NATIVE_RASTER_EFFECTS_PASS");
        return 0;
    }
}
