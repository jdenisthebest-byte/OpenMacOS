// A context-wide permission separate from Onyx2D's saved should-smooth bit.
// This gates policy at native glyph submission. The current FreeType bitmap
// path still uses grayscale coverage; this is not an Apple LCD renderer.
#include <CoreGraphics/CGContext.h>
#include <objc/runtime.h>
#import <Foundation/NSObject.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>

extern id O2ContextCurrentGState(CGContextRef);
typedef void (*GlyphDraw)(id,SEL,const void *,const void *,int);
static GlyphDraw nativeDraw;
static Ivar smoothBit;
static Ivar antialiasBit;
static Ivar allowsAntialiasBit;
static Class builtin;
static char denyKey;
static char effectiveKey;
static char sawDrawKey;

static signed char *signedFlag(id obj, Ivar field) {
    if (!obj || !field) return NULL;
    return (signed char *)((uint8_t *)(__bridge void *)obj + ivar_getOffset(field));
}
static Ivar checkedBool(Class cls,const char *name) {
    Ivar found = class_getInstanceVariable(cls,name);
    return found && (strcmp(ivar_getTypeEncoding(found),"c")==0 ||
                     strcmp(ivar_getTypeEncoding(found),"B")==0) ? found : NULL;
}

static void drawWithCurrentPolicy(id obj,SEL sel,const void *glyphs,const void *advances,int count) {
    CGContextRef ctx = (__bridge CGContextRef)obj;
    id state = O2ContextCurrentGState(ctx);
    signed char *should = signedFlag(state,smoothBit);
    signed char *antialias = signedFlag(state,antialiasBit);
    signed char *canAntialias = signedFlag(obj,allowsAntialiasBit);
    if (!should || !antialias || !canAntialias || count <= 0) {
        nativeDraw(obj,sel,glyphs,advances,count);
        return;
    }
    const signed char saved=*should;
    const bool effective = saved && *antialias && *canAntialias &&
                           objc_getAssociatedObject(obj,&denyKey) == nil;
    *should = effective;
    @try {
        nativeDraw(obj,sel,glyphs,advances,count);
    } @finally {
        *should = saved;
    }
    objc_setAssociatedObject(obj,&sawDrawKey,obj,OBJC_ASSOCIATION_ASSIGN);
    objc_setAssociatedObject(obj,&effectiveKey,effective ? obj : nil,OBJC_ASSOCIATION_ASSIGN);
}

__attribute__((constructor))
static void registerPolicy(void) {
    builtin=objc_getClass("O2Context_builtin");
    Class state=objc_getClass("O2GState");
    if (!builtin || !state) return;
    smoothBit=checkedBool(state,"_shouldSmoothFonts");
    antialiasBit=checkedBool(state,"_shouldAntialias");
    allowsAntialiasBit=checkedBool(builtin,"_allowsAntialiasing");
    SEL sel=sel_registerName("showGlyphs:advances:count:");
    Method draw=class_getInstanceMethod(builtin,sel);
    if (!smoothBit || !antialiasBit || !allowsAntialiasBit || !draw || method_getNumberOfArguments(draw)!=5) return;
    // Onyx2D caches this IMP when it creates a context. Install before
    // the application does so, leaving other CGFloat or PDF paths alone.
    nativeDraw=(GlyphDraw)method_setImplementation(draw,(IMP)drawWithCurrentPolicy);
}
void CGContextSetAllowsFontSmoothing(CGContextRef ctx,bool allowed) {
    if (!ctx || !nativeDraw) return;
    id obj=(__bridge id)ctx;
    if (![obj isKindOfClass:builtin]) return;
    objc_setAssociatedObject(obj,&denyKey,allowed ? nil : obj,OBJC_ASSOCIATION_ASSIGN);
}
// Diagnostic SPI reports the policy actually passed to the native draw.
// -1 means the context has not used the instrumented bitmap glyph path.
int PDLastFontSmoothingPolicy(CGContextRef ctx) {
    if (!ctx) return -1;
    id obj=(__bridge id)ctx;
    if (!objc_getAssociatedObject(obj,&sawDrawKey)) return -1;
    return objc_getAssociatedObject(obj,&effectiveKey)!=nil;
}
