#import "AppKitDecl.h"
#import <CoreGraphics/CGBitmapContext.h>
#import <CoreGraphics/CGColorSpace.h>
#import <CoreGraphics/CGPath.h>
#import <CoreGraphics/CGImage.h>
#include "EffectPixels.h"
#include <math.h>
#include <stdlib.h>

@interface NSGraphicsContext : NSObject
+ (NSGraphicsContext *)graphicsContextWithGraphicsPort:(CGContextRef)context flipped:(BOOL)flipped;
+ (NSGraphicsContext *)currentContext;
+ (void)setCurrentContext:(NSGraphicsContext *)context;
+ (void)saveGraphicsState;
+ (void)restoreGraphicsState;
- (CGContextRef)graphicsPort;
@end

typedef struct { int32_t kind; double x,y,cx1,cy1,cx2,cy2; } PDSUIPathElement;
@interface NSView (PDSUIEffectDrawing)
- (NSRect)bounds;
- (void)setFrameSize:(NSSize)size;
- (void)setNeedsDisplay:(BOOL)flag;
- (void)displayRectIgnoringOpacity:(NSRect)rect inContext:(NSGraphicsContext *)context;
@end

static CGContextRef bitmap(void *pixels,size_t w,size_t h) {
    CGColorSpaceRef rgb = CGColorSpaceCreateDeviceRGB();
    if (!rgb) return NULL;
    CGContextRef ctx = CGBitmapContextCreate(pixels,w,h,8,w*4,rgb,
                              kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(rgb);
    return ctx;
}
static void render(NSView *view, CGContextRef ctx, NSRect rect, BOOL flipped) {
    NSGraphicsContext *graphics=[NSGraphicsContext graphicsContextWithGraphicsPort:ctx flipped:flipped];
    if (!graphics) return;
    [NSGraphicsContext saveGraphicsState];
    @try {
        [NSGraphicsContext setCurrentContext:graphics];
        [view displayRectIgnoringOpacity:rect inContext:graphics];
    } @finally {
        [NSGraphicsContext restoreGraphicsState];
    }
}
@interface PDEffectView : NSView {
@public
    NSView *content;
    NSView *mask;
    CGPathRef clip;
    unsigned radius;
    BOOL extend,clipping,evenOdd,antialias;
}
@end
@implementation PDEffectView
- (void)dealloc {
    [content release];
    [mask release];
    if (clip) CGPathRelease(clip);
    [super dealloc];
}
- (void)setFrameSize:(NSSize)size {
    [super setFrameSize:size];
    [content setFrameSize:size];
    [mask setFrameSize:size];
    [self setNeedsDisplay:YES];
}
- (void)drawRect:(NSRect)dirty {
    (void)dirty;
    NSRect b=[self bounds];
    if (!content || !(b.size.width>0 && b.size.height>0) || b.size.width>4096 || b.size.height>4096) return;
    size_t w=(size_t)ceil(b.size.width),h=(size_t)ceil(b.size.height);
    CGContextRef dst=[[NSGraphicsContext currentContext] graphicsPort];
    if (!dst) return;
    uint8_t *pixels=calloc(w*h,4);
    if (!pixels) return;
    CGContextRef off=bitmap(pixels,w,h);
    if (!off) {free(pixels);return;}
    uint8_t *maskPixels=NULL;
    CGContextRef maskCtx=NULL;
    CGImageRef image=NULL;
    @try {
        if (clipping) {
            if (!clip || CGPathIsEmpty(clip)) return;
            CGContextSetShouldAntialias(off, antialias);
            CGContextAddPath(off,clip);
            if (evenOdd) CGContextEOClip(off); else CGContextClip(off);
        }
        render(content,off,b,NO);
        if (radius && !pd_blur_rgba(pixels,w,h,w*4,radius,extend)) return;
        if (mask) {
            maskPixels=calloc(w*h,4);
            if (!maskPixels || !(maskCtx=bitmap(maskPixels,w,h))) return;
            render(mask,maskCtx,b,NO);
            pd_mask_rgba(pixels,w*4,maskPixels,w*4,w,h);
        }
        image=CGBitmapContextCreateImage(off);
        if (image) CGContextDrawImage(dst,CGRectMake(b.origin.x,b.origin.y,b.size.width,b.size.height),image);
    } @finally {
        if (image) CGImageRelease(image);
        if (maskCtx) CGContextRelease(maskCtx);
        free(maskPixels);
        CGContextRelease(off);
        free(pixels);
    }
}
@end

NSView *pd_sui_effect_create(void) {
    return [[[PDEffectView alloc] initWithFrame:NSMakeRect(0,0,0,0)] autorelease];
}
void pd_sui_effect_content(NSView *view,NSView *content,NSView *mask) {
    PDEffectView *host=(PDEffectView *)view;
    if (host->content!=content) {[content retain];[host->content release];host->content=content;}
    if (host->mask!=mask) {[mask retain];[host->mask release];host->mask=mask;}
    [host setFrameSize:[host bounds].size];
}
void pd_sui_effect_style(NSView *view, double radius, int32_t extend,
                         const PDSUIPathElement *pieces, intptr_t count,
                         int32_t useClip,int32_t evenOdd,int32_t antialias) {
    PDEffectView *host=(PDEffectView *)view;
    host->radius=isfinite(radius) && radius>0 ? (unsigned)ceil(fmin(radius,128.0)) : 0;
    host->extend=extend!=0;
    host->clipping=useClip!=0;
    host->evenOdd=evenOdd!=0;
    host->antialias=antialias!=0;
    if (host->clip) {CGPathRelease(host->clip);host->clip=NULL;}
    if (useClip && pieces && count>0 && count<=65536) {
        CGMutablePathRef path=CGPathCreateMutable();
        const double h=[view bounds].size.height;
        if (path) {
            for (intptr_t i=0;i<count;i++) {
                PDSUIPathElement p=pieces[i];
                switch (p.kind) {
                    case 0: CGPathMoveToPoint(path,NULL,p.x,h-p.y); break;
                    case 1: CGPathAddLineToPoint(path,NULL,p.x,h-p.y); break;
                    case 2: CGPathAddCurveToPoint(path,NULL,p.cx1,h-p.cy1,p.cx2,h-p.cy2,p.x,h-p.y); break;
                    case 3: CGPathCloseSubpath(path); break;
                }
            }
            host->clip=path;
        }
    }
    [host setNeedsDisplay:YES];
}
