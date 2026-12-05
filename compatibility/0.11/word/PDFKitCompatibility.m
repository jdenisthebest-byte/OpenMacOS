#import "PDFKitCompatibility.h"
#import <CoreGraphics/CGDataProvider.h>
#import <CoreGraphics/CGPDFPage.h>
#import <Foundation/NSData.h>
#import <Foundation/NSURL.h>
#include <string.h>

@interface PDFPage (OpenMacBacking)
- (instancetype)initWithPage:(CGPDFPageRef)page document:(CGPDFDocumentRef)document;
@end

@implementation PDFDocument {
    CGPDFDocumentRef _document;
    NSData *_sourceData;
    NSURL *_sourceURL;
}

- (instancetype)initWithData:(NSData *)data
{
    if (!(self = [super init])) {
        return nil;
    }
    /* Copy the byte source so subsequent edits to mutable input cannot change the parser's backing. */
    _sourceData = [data copy];
    const char *bytes = [_sourceData bytes];
    NSUInteger length = [_sourceData length];
    BOOL hasHeader = NO;
    for (NSUInteger offset = 0; offset < 1024 && offset + 5 <= length; ++offset) {
        if (memcmp(bytes + offset, "%PDF-", 5) == 0) {
            hasHeader = YES;
            break;
        }
    }
    if (hasHeader) {
        CGDataProviderRef provider = CGDataProviderCreateWithCFData((CFDataRef)_sourceData);
        if (provider != NULL) {
            _document = CGPDFDocumentCreateWithProvider(provider);
            CGDataProviderRelease(provider);
        }
    }
    if (_document == NULL) {
        [self release];
        return nil;
    }
    return self;
}

- (instancetype)initWithURL:(NSURL *)url
{
    self = [self initWithData:url != nil ? [NSData dataWithContentsOfURL:url] : nil];
    if (self != nil) {
        _sourceURL = [url copy];
    }
    return self;
}

- (NSData *)dataRepresentation { return _sourceData; }
- (NSURL *)documentURL { return _sourceURL; }
- (NSUInteger)pageCount { return _document != NULL ? CGPDFDocumentGetNumberOfPages(_document) : 0; }

- (PDFPage *)pageAtIndex:(NSUInteger)index
{
    if (index >= [self pageCount]) {
        return nil;
    }
    CGPDFPageRef page = CGPDFDocumentGetPage(_document, index + 1);
    return page != NULL ? [[[PDFPage alloc] initWithPage:page document:_document] autorelease] : nil;
}

- (void)dealloc
{
    if (_document != NULL) {
        CGPDFDocumentRelease(_document);
    }
    [_sourceData release];
    [_sourceURL release];
    [super dealloc];
}
@end

@implementation PDFPage {
    CGPDFPageRef _page;
    CGPDFDocumentRef _document;
}

- (instancetype)initWithPage:(CGPDFPageRef)page document:(CGPDFDocumentRef)document
{
    if ((self = [super init])) {
        _page = CGPDFPageRetain(page);
        _document = CGPDFDocumentRetain(document);
    }
    return self;
}

- (CGPDFPageRef)pageRef { return _page; }

- (CGRect)boundsForBox:(NSInteger)box
{
    if (_page == NULL || box < kCGPDFMediaBox || box > kCGPDFArtBox) {
        return CGRectZero;
    }
    return CGPDFPageGetBoxRect(_page, (CGPDFBox)box);
}

- (void)drawWithBox:(NSInteger)box toContext:(CGContextRef)context
{
    CGRect bounds = [self boundsForBox:box];
    if (context == NULL || CGRectIsEmpty(bounds)) {
        return;
    }
    CGContextSaveGState(context);
    CGContextClipToRect(context, bounds);
    CGContextDrawPDFPage(context, _page);
    CGContextRestoreGState(context);
}

- (void)dealloc
{
    if (_page != NULL) {
        CGPDFPageRelease(_page);
    }
    if (_document != NULL) {
        CGPDFDocumentRelease(_document);
    }
    [super dealloc];
}
@end
