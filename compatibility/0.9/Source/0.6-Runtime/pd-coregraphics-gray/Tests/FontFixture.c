#include <CoreGraphics/CGBitmapContext.h>
#include <CoreGraphics/CGContext.h>
#include <CoreGraphics/CGFont.h>
#include <CoreFoundation/CFString.h>
#include <stdio.h>
#include <stdint.h>

extern void CGContextSetAllowsFontSmoothing(CGContextRef,bool);
extern int PDLastFontSmoothingPolicy(CGContextRef);

static void glyph(CGContextRef ctx,CGGlyph code) {
    CGContextSetTextPosition(ctx,8,25);
    const CGSize advance={17,0};
    CGContextShowGlyphsWithAdvances(ctx,&code,&advance,1);
}

int main(void) {
    uint32_t pixels[64*64]={0}, second[64*64]={0};
    CGColorSpaceRef space=CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx=CGBitmapContextCreate(pixels,64,64,8,64*4,space,kCGImageAlphaPremultipliedLast);
    CGContextRef separate=CGBitmapContextCreate(second,64,64,8,64*4,space,kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(space);
    CGFontRef font=CGFontCreateWithFontName(CFSTR("SourceCodePro-Regular"));
    if (!font || !ctx || !separate) return 2;
    CGGlyph code=CGFontGetGlyphWithGlyphName(font,CFSTR("A"));
    if (!code) return 3;
    CGContextSetFont(ctx,font);
    CGContextSetFont(separate,font);
    CGContextSetFontSize(ctx,24);
    CGContextSetFontSize(separate,24);
    CGContextSetRGBFillColor(ctx,1,1,1,1);
    CGContextSetRGBFillColor(separate,1,1,1,1);
    CGContextSetAllowsAntialiasing(ctx,true);
    CGContextSetShouldAntialias(ctx,true);
    CGContextSetAllowsAntialiasing(separate,true);
    CGContextSetShouldAntialias(separate,true);
    CGContextSetShouldSmoothFonts(ctx,true);
    CGContextSetShouldSmoothFonts(separate,true);
    CGContextSetAllowsFontSmoothing(separate,true);
    CGContextSetAllowsFontSmoothing(ctx,false);
    glyph(ctx,code);
    if (PDLastFontSmoothingPolicy(ctx)!=0) return 4;
    glyph(separate,code);
    if (PDLastFontSmoothingPolicy(separate)!=1) return 5;
    CGContextSaveGState(ctx);
    CGContextSetAllowsFontSmoothing(ctx,true);
    CGContextSetShouldSmoothFonts(ctx,false);
    glyph(ctx,code);
    if (PDLastFontSmoothingPolicy(ctx)!=0) return 6;
    CGContextRestoreGState(ctx);
    glyph(ctx,code);
    if (PDLastFontSmoothingPolicy(ctx)!=1) return 7;
    CGContextSetAllowsAntialiasing(ctx,false);
    glyph(ctx,code);
    if (PDLastFontSmoothingPolicy(ctx)!=0) return 8;
    unsigned painted=0;
    for (unsigned i=0;i<64*64;++i) if(pixels[i]) ++painted;
    CGFontRelease(font);
    CGContextRelease(ctx);
    CGContextRelease(separate);
    if (!painted) return 9;
    printf("PD_COREGRAPHICS_FONT_POLICY_PASS independent contexts, save/restore, actual glyph pixels=%u\n",painted);
}
