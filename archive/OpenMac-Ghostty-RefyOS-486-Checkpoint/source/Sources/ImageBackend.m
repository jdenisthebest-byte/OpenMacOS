#import "AppKitDecl.h"
#import <Foundation/NSBundle.h>
#import <CoreGraphics/CGGeometry.h>
#include <math.h>
@class NSDictionary;
@interface NSImage : NSObject
+ (NSImage *)imageNamed:(NSString *)name;
+ (NSImage *)imageWithSystemSymbolName:(NSString *)name accessibilityDescription:(NSString *)description;
- (id)initWithContentsOfFile:(NSString *)path;
- (NSSize)size;
- (void)drawInRect:(NSRect)destination fromRect:(NSRect)source operation:(NSUInteger)operation
          fraction:(CGFloat)fraction respectFlipped:(BOOL)respect hints:(NSDictionary *)hints;
@end
@interface NSView (PDImageBasic)
- (NSRect)bounds;
- (void)setNeedsDisplay:(BOOL)flag;
@end

NSImage *pd_sui_load_image(const char *name,NSBundle *bundle) {
    if(!name)return nil;
    NSString *key=[NSString stringWithUTF8String:name];
    if(!key || [key length]>512 || [key rangeOfString:@"/"].location!=NSNotFound) return nil;
    bundle=bundle ?: [NSBundle mainBundle];
    NSString *path=[bundle pathForResource:key ofType:nil];
    if(!path)path=[bundle pathForResource:key ofType:@"png"];
    if(!path)path=[bundle pathForResource:key ofType:@"pdf"];
    return path ? [[[NSImage alloc] initWithContentsOfFile:path] autorelease] : [NSImage imageNamed:key];
}
NSImage *pd_sui_load_symbol(const char *name) {
    if(!name)return nil;
    NSString *key=[NSString stringWithUTF8String:name];
    if(!key || [key length]>512)return nil;
    if([NSImage respondsToSelector:@selector(imageWithSystemSymbolName:accessibilityDescription:)])
        return [NSImage imageWithSystemSymbolName:key accessibilityDescription:nil];
    if([key isEqualToString:@"folder"])return [NSImage imageNamed:@"NSFolder"];
    if([key isEqualToString:@"exclamationmark.triangle"])return [NSImage imageNamed:@"NSCaution"];
    return nil;
}
@interface PDImageView : NSView {
@public
    NSImage *image;
    int32_t sizing;
    double top,left,bottom,right;
}
@end
static double inset(double value,double maximum) {return isfinite(value)?fmin(maximum,fmax(0,value)):0;}
static void slice(NSImage *img,NSRect dest,NSRect src) {
    if(dest.size.width>0 && dest.size.height>0 && src.size.width>0 && src.size.height>0)
        [img drawInRect:dest fromRect:src operation:2 fraction:1 respectFlipped:YES hints:nil];
}
@implementation PDImageView
- (void)dealloc {[image release];[super dealloc];}
- (void)drawRect:(NSRect)area {
    (void)area;
    NSRect b=[self bounds];
    NSSize size=[image size];
    if(!image || size.width<=0 || size.height<=0 || b.size.width<=0 || b.size.height<=0)return;
    if(!sizing) {
        const double ratio=fmin(1,fmin(b.size.width/size.width,b.size.height/size.height));
        const double w=size.width*ratio,h=size.height*ratio;
        slice(image,NSMakeRect((b.size.width-w)/2,(b.size.height-h)/2,w,h),NSMakeRect(0,0,size.width,size.height));
        return;
    }
    const double l=inset(left,size.width),r=inset(right,size.width-l);
    const double d=inset(bottom,size.height),t=inset(top,size.height-d);
    const double xs[]={0,l,size.width-r,size.width}, ys[]={0,d,size.height-t,size.height};
    const double dl=inset(l,b.size.width), dr=inset(r,b.size.width-dl);
    const double dd=inset(d,b.size.height),dt=inset(t,b.size.height-dd);
    const double xd[]={0,dl,b.size.width-dr,b.size.width}, yd[]={0,dd,b.size.height-dt,b.size.height};
    for(int i=0;i<3;i++) for(int j=0;j<3;j++) {
        const NSRect source=NSMakeRect(xs[i],ys[j],xs[i+1]-xs[i],ys[j+1]-ys[j]);
        const NSRect dest=NSMakeRect(xd[i],yd[j],xd[i+1]-xd[i],yd[j+1]-yd[j]);
        if(sizing==2 && i==1 && j==1 && source.size.width>=1 && source.size.height>=1) {
            unsigned tiles=0;
            for(double y=0;y<dest.size.height && tiles<4096;y+=source.size.height)
                for(double x=0;x<dest.size.width && tiles<4096;x+=source.size.width,tiles++) {
                    const double w=fmin(source.size.width,dest.size.width-x),h=fmin(source.size.height,dest.size.height-y);
                    slice(image,NSMakeRect(dest.origin.x+x,dest.origin.y+y,w,h),NSMakeRect(source.origin.x,source.origin.y,w,h));
                }
        } else {slice(image,dest,source);}
    }
}
@end
NSView *pd_sui_image_view(void) {return [[[PDImageView alloc] initWithFrame:NSZeroRect] autorelease];}
void pd_sui_image_configure(NSView *view,NSImage *image,int32_t sizing,double top,double left,double bottom,double right) {
    PDImageView *v=(PDImageView *)view;
    if(v->image!=image){[image retain];[v->image release];v->image=image;}
    v->sizing=sizing;v->top=top;v->left=left;v->bottom=bottom;v->right=right;
    [view setNeedsDisplay:YES];
}
