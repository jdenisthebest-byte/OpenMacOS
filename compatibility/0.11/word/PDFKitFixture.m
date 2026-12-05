#import "PDFKitCompatibility.h"
#import <CoreGraphics/CGBitmapContext.h>
#import <CoreGraphics/CGColorSpace.h>
#import <Foundation/NSData.h>
#import <Foundation/NSString.h>
#import <Foundation/NSURL.h>
#include <stdio.h>

int main(int argc, char *argv[])
{
    if (argc != 2) {
        return 64;
    }
    @autoreleasepool {
        NSString *path = [NSString stringWithUTF8String:argv[1]];
        NSURL *url = [NSURL fileURLWithPath:path];
        PDFDocument *doc = [[PDFDocument alloc] initWithURL:url];
        if (doc == nil || [doc pageCount] != 1 || ![[doc documentURL] isEqual:url] ||
            ![[doc dataRepresentation] isEqual:[NSData dataWithContentsOfURL:url]] ||
            [doc pageAtIndex:1] != nil) {
            return 1;
        }
        PDFPage *page = [[doc pageAtIndex:0] retain];
        [doc release];
        CGRect bounds = [page boundsForBox:0];
        if ([page pageRef] == NULL || bounds.size.width != 32 || bounds.size.height != 32) {
            return 2;
        }
        unsigned char pixels[32 * 32 * 4] = {0};
        CGColorSpaceRef rgb = CGColorSpaceCreateDeviceRGB();
        CGContextRef ctx = CGBitmapContextCreate(pixels, 32, 32, 8, 32 * 4, rgb,
                                                  kCGImageAlphaPremultipliedLast);
        CGColorSpaceRelease(rgb);
        if (ctx == NULL) {
            return 3;
        }
        [page drawWithBox:0 toContext:ctx];
        CGContextRelease(ctx);
        [page release];
        size_t center = (16 * 32 + 16) * 4;
        if (pixels[center] < 240 || pixels[center + 1] > 12 ||
            pixels[center + 2] > 12 || pixels[center + 3] < 240) {
            printf("Unexpected PDF pixel %u %u %u %u\n",
                   pixels[center], pixels[center + 1], pixels[center + 2], pixels[center + 3]);
            return 4;
        }
        if ([[PDFDocument alloc] initWithData:[NSData dataWithBytes:"invalid" length:7]] != nil) {
            return 5;
        }
    }
    puts("OPENMAC_PDFKIT_RENDER_PASS");
    return 0;
}
