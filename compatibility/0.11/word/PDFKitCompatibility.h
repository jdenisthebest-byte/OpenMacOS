#import <CoreFoundation/CFURL.h>
#import <CoreGraphics/CGContext.h>
#import <CoreGraphics/CGPDFDocument.h>
#import <Foundation/NSObject.h>

@class NSData, NSURL, PDFPage;

@interface PDFDocument : NSObject
- (instancetype)initWithData:(NSData *)data;
- (instancetype)initWithURL:(NSURL *)url;
- (NSData *)dataRepresentation;
- (NSURL *)documentURL;
- (NSUInteger)pageCount;
- (PDFPage *)pageAtIndex:(NSUInteger)index;
@end

@interface PDFPage : NSObject
- (CGPDFPageRef)pageRef;
- (CGRect)boundsForBox:(NSInteger)box;
- (void)drawWithBox:(NSInteger)box toContext:(CGContextRef)context;
@end
