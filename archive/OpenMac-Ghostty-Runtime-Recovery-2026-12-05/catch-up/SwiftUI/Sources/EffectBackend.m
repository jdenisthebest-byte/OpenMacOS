#import "AppKitDecl.h"
#import <CoreGraphics/CGBitmapContext.h>
#import <CoreGraphics/CGColorSpace.h>
#import <CoreGraphics/CGPath.h>
#import <CoreGraphics/CGImage.h>
#import <CoreGraphics/CGDataProvider.h>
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
typedef struct {
    double offsetX,offsetY,clockwise,anchorX,anchorY,opacity;
    double shadowRadius,shadowX,shadowY,shadowR,shadowG,shadowB,shadowAlpha;
    int32_t blend;
} PDSUIComposite;
static double unit(double d) {return isfinite(d)?fmin(1,fmax(0,d)):0;}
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
    BOOL compositeOn;
    PDSUIComposite composite;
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
    CGImageRef image=NULL, shadowImage=NULL;
    CGContextRef shadowCtx=NULL;
    uint8_t *shadowPixels=NULL;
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
        if (!image) return;
        CGContextSaveGState(dst);
        @try {
            if (compositeOn) {
                const double dx=isfinite(composite.offsetX)?composite.offsetX:0;
                const double dy=isfinite(composite.offsetY)?-composite.offsetY:0;
                const double angle=isfinite(composite.clockwise)?-composite.clockwise:0;
                const double ax=unit(composite.anchorX)*b.size.width;
                const double ay=(1-unit(composite.anchorY))*b.size.height;
                CGContextTranslateCTM(dst,dx+ax,dy+ay);
                if(angle) CGContextRotateCTM(dst,angle);
                CGContextTranslateCTM(dst,-ax,-ay);
                CGContextSetAlpha(dst,unit(composite.opacity));
                if (composite.blend>=0 && composite.blend<=kCGBlendModePlusLighter)
                    CGContextSetBlendMode(dst,(CGBlendMode)composite.blend);
                if (composite.shadowAlpha>0) {
                    shadowPixels=malloc(w*h*4);
                    if (shadowPixels) {
                        const double r=unit(composite.shadowR),g=unit(composite.shadowG),blue=unit(composite.shadowB);
                        const double opacity=unit(composite.shadowAlpha);
                        for(size_t i=0;i<w*h*4;i+=4) {
                            const unsigned a=(unsigned)lrint(pixels[i+3]*opacity);
                            shadowPixels[i]=(uint8_t)lrint(a*r);
                            shadowPixels[i+1]=(uint8_t)lrint(a*g);
                            shadowPixels[i+2]=(uint8_t)lrint(a*blue);
                            shadowPixels[i+3]=(uint8_t)a;
                        }
                        const unsigned sr=(unsigned)ceil(fmin(128, fmax(0,isfinite(composite.shadowRadius)?composite.shadowRadius:0)));
                        if(pd_blur_rgba(shadowPixels,w,h,w*4,sr,0))
                            shadowCtx=bitmap(shadowPixels,w,h);
                        if(shadowCtx) shadowImage=CGBitmapContextCreateImage(shadowCtx);
                        if(shadowImage)
                            CGContextDrawImage(dst,CGRectMake(b.origin.x+composite.shadowX,b.origin.y-composite.shadowY,b.size.width,b.size.height),shadowImage);
                    }
                }
            }
            CGContextDrawImage(dst,CGRectMake(b.origin.x,b.origin.y,b.size.width,b.size.height),image);
        } @finally {CGContextRestoreGState(dst);}
    } @finally {
        if (shadowImage) CGImageRelease(shadowImage);
        if (shadowCtx) CGContextRelease(shadowCtx);
        free(shadowPixels);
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

void pd_sui_effect_composite(NSView *view,PDSUIComposite settings) {
    PDEffectView *host=(PDEffectView *)view;
    host->composite=settings;
    host->compositeOn=YES;
    [host setNeedsDisplay:YES];
}

@interface NSImage : NSObject
- (id)initWithCGImage:(CGImageRef)image size:(NSSize)size;
@end
static void pd_free_image_data(void *info,const void *data,size_t size) {
    (void)info;(void)size;free((void *)data);
}
CGImageRef pd_sui_host_cgimage(NSView *view,double width,double height,double scale) {
    if (!view || !isfinite(width) || !isfinite(height) || !isfinite(scale) ||
        width<=0 || height<=0 || scale<=0 || width*scale>4096 || height*scale>4096) return NULL;
    const size_t w=(size_t)ceil(width*scale), h=(size_t)ceil(height*scale);
    uint8_t *pixels=calloc(w*h,4);
    if (!pixels) return NULL;
    CGContextRef off=bitmap(pixels,w,h);
    if (!off) {free(pixels);return NULL;}
    CGImageRef image=NULL;
    NSWindow *window=nil;
    @try {
        NSRect rect=NSMakeRect(0,0,width,height);
        // A private, never shown window provides the same NSView drawing
        // associations as an installed view without changing app focus.
        [NSApplication sharedApplication];
        window=[[NSWindow alloc] initWithContentRect:rect styleMask:0 backing:NSBackingStoreBuffered defer:YES];
        if (window) {
            [window setReleasedWhenClosed:NO];
            [window setContentView:view];
            [view setFrameSize:rect.size];
        }
        CGContextScaleCTM(off,scale,scale);
        render(view,off,rect,NO);
        CGContextRelease(off); off=NULL;
        CGDataProviderRef provider=CGDataProviderCreateWithData(NULL,pixels,w*h*4,pd_free_image_data);
        if(provider) {
            pixels=NULL;
            CGColorSpaceRef rgb=CGColorSpaceCreateDeviceRGB();
            if(rgb) {
                image=CGImageCreate(w,h,8,32,w*4,rgb,
                        kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big,provider,NULL,0,kCGRenderingIntentDefault);
                CGColorSpaceRelease(rgb);
            }
            CGDataProviderRelease(provider);
        }
    } @finally {
        [window release];
        if(off)CGContextRelease(off);
        free(pixels);
    }
    return image;
}
NSImage *pd_sui_host_nsimage(NSView *view,double width,double height,double scale) {
    CGImageRef image=pd_sui_host_cgimage(view,width,height,scale);
    if(!image)return nil;
    NSImage *result=[[[NSImage alloc] initWithCGImage:image size:NSMakeSize(width,height)] autorelease];
    CGImageRelease(image);
    return result;
}
uint32_t pd_sui_test_image_pixel(CGImageRef image,int32_t x,int32_t y) {
    int w=(int)CGImageGetWidth(image),h=(int)CGImageGetHeight(image);
    if(x<0 || y<0 || x>=w || y>=h)return 0;
    uint8_t pixels[4]={0};
    CGContextRef out=bitmap(pixels,1,1);
    if(!out)return 0;
    CGContextDrawImage(out,CGRectMake(-x,-y,w,h),image);
    CGContextRelease(out);
    return ((uint32_t)pixels[0]<<24)|((uint32_t)pixels[1]<<16)|((uint32_t)pixels[2]<<8)|pixels[3];
}

typedef struct {double location,r,g,b,a;} PDSUIGradientStop;
typedef struct {int32_t kind;double x0,y0,x1,y1,r0,r1,angle;} PDSUIGradientStyle;
@interface PDGradientView:NSView {
@public
    PDSUIGradientStyle style;
    PDSUIGradientStop stops[64];
    intptr_t count;
}
@end
static double mix(double a,double b,double t) {return a+(b-a)*t;}
@implementation PDGradientView
- (void)drawRect:(NSRect)dirty {
    (void)dirty;
    NSRect b=[self bounds];
    if(!count || !(b.size.width>0 && b.size.height>0) || b.size.width>2048 || b.size.height>2048)return;
    CGContextRef dst=[[NSGraphicsContext currentContext] graphicsPort];
    if(!dst)return;
    const size_t w=(size_t)ceil(b.size.width),h=(size_t)ceil(b.size.height);
    uint8_t *pixels=malloc(w*h*4);
    if(!pixels)return;
    const double x0=unit(style.x0)*w,y0=unit(style.y0)*h;
    const double dx=unit(style.x1)*w-x0,dy=unit(style.y1)*h-y0;
    const double length=dx*dx+dy*dy;
    for(size_t row=0;row<h;row++)for(size_t x=0;x<w;x++) {
        const double a=(double)x+.5-x0,z=(double)row+.5-y0;
        double t=0;
        switch(style.kind) {
        case 1: if(style.r1>style.r0)t=(hypot(a,z)-style.r0)/(style.r1-style.r0);break;
        case 2: {
            const double turn=6.2831853071795864769;
            t=(atan2(z,a)-style.angle)/turn;
            t-=floor(t);
            break;
        }
        default: if(length>0)t=(a*dx+z*dy)/length;break;
        }
        t=unit(t);
        intptr_t j=0;
        while(j+1<count && t>stops[j+1].location)j++;
        PDSUIGradientStop p=stops[j],q=stops[j+1<count?j+1:j];
        double k=q.location>p.location ? unit((t-p.location)/(q.location-p.location)) : 0;
        const double alpha=mix(p.a,q.a,k);
        size_t dest=(row*w+x)*4;
        pixels[dest]=(uint8_t)lrint(255*mix(p.r*p.a,q.r*q.a,k));
        pixels[dest+1]=(uint8_t)lrint(255*mix(p.g*p.a,q.g*q.a,k));
        pixels[dest+2]=(uint8_t)lrint(255*mix(p.b*p.a,q.b*q.a,k));
        pixels[dest+3]=(uint8_t)lrint(255*alpha);
    }
    CGDataProviderRef provider=CGDataProviderCreateWithData(NULL,pixels,w*h*4,pd_free_image_data);
    if(!provider){free(pixels);return;}
    CGColorSpaceRef space=CGColorSpaceCreateDeviceRGB();
    if(space) {
        CGImageRef image=CGImageCreate(w,h,8,32,w*4,space,
              kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big,provider,NULL,0,kCGRenderingIntentDefault);
        if(image){CGContextDrawImage(dst,CGRectMake(b.origin.x,b.origin.y,b.size.width,b.size.height),image);CGImageRelease(image);}
        CGColorSpaceRelease(space);
    }
    CGDataProviderRelease(provider);
}
@end
NSView *pd_sui_gradient_view(void) {return [[[PDGradientView alloc] initWithFrame:NSZeroRect] autorelease];}
void pd_sui_gradient_configure(NSView *view,PDSUIGradientStyle style,const PDSUIGradientStop *stops,intptr_t count) {
    PDGradientView *v=(PDGradientView *)view;
    v->style=style;
    v->count=stops && count>0 ? (count<64?count:64):0;
    for(intptr_t i=0;i<v->count;i++) {
        PDSUIGradientStop s=stops[i];
        v->stops[i]=(PDSUIGradientStop){unit(s.location),unit(s.r),unit(s.g),unit(s.b),unit(s.a)};
    }
    [view setNeedsDisplay:YES];
}
