#import <AppKit/AppKit.h>

@interface QLThumbnailGenerationRequest : NSObject
@property (readonly, retain) NSURL *fileURL;
@property (readonly) CGSize size;
@property (readonly) CGFloat scale;
@property (readonly) NSUInteger representationTypes;
- (instancetype)initWithFileAtURL:(NSURL *)URL size:(CGSize)size scale:(CGFloat)scale representationTypes:(NSUInteger)types;
@end
@implementation QLThumbnailGenerationRequest
- (instancetype)initWithFileAtURL:(NSURL *)URL size:(CGSize)size scale:(CGFloat)scale representationTypes:(NSUInteger)types {
    if (!(self = [super init])) return nil;
    _fileURL = [URL retain];
    _size = size;
    _scale = scale;
    _representationTypes = types;
    return self;
}
- (void)dealloc {
    [_fileURL release];
    [super dealloc];
}
@end

@interface QLThumbnailRepresentation : NSObject
@property (readonly, retain) NSImage *NSImage;
@property (readonly) CGImageRef CGImage;
@property (readonly) NSInteger type;
- (instancetype)initWithImage:(NSImage *)image;
@end
@implementation QLThumbnailRepresentation
- (instancetype)initWithImage:(NSImage *)image {
    if (!(self = [super init])) return nil;
    _NSImage = [image retain];
    return self;
}
- (CGImageRef)CGImage {
    return [_NSImage CGImageForProposedRect:NULL context:nil hints:nil];
}
- (NSInteger)type { return 2; }
- (void)dealloc {
    [_NSImage release];
    [super dealloc];
}
@end

typedef void (^QLCompletion)(QLThumbnailRepresentation *, NSError *);

@interface QLThumbnailGenerator : NSObject
+ (instancetype)sharedGenerator;
- (void)generateBestRepresentationForRequest:(QLThumbnailGenerationRequest *)request completionHandler:(QLCompletion)completion;
@end

@implementation QLThumbnailGenerator
+ (instancetype)sharedGenerator {
    static QLThumbnailGenerator *shared;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ shared = [self new]; });
    return shared;
}
- (void)generateBestRepresentationForRequest:(QLThumbnailGenerationRequest *)request completionHandler:(QLCompletion)completion {
    if (!completion) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        NSImage *image = nil;
        if ([request.fileURL isFileURL] && request.size.width > 0 && request.size.height > 0) {
            NSImage *source = [[[NSImage alloc] initWithContentsOfFile:[request.fileURL path]] autorelease];
            NSSize original = [source size];
            if (source && original.width > 0 && original.height > 0) {
                CGFloat scale = MIN(1, MIN(request.size.width / original.width, request.size.height / original.height));
                image = [[[NSImage alloc] initWithSize:NSMakeSize(original.width * scale, original.height * scale)] autorelease];
                [image lockFocus];
                [source drawInRect:NSMakeRect(0, 0, original.width * scale, original.height * scale)
                           fromRect:NSZeroRect operation:NSCompositeSourceOver fraction:1];
                [image unlockFocus];
            }
        }
        if (image) {
            completion([[[QLThumbnailRepresentation alloc] initWithImage:image] autorelease], nil);
        } else {
            completion(nil, [NSError errorWithDomain:@"QLThumbnailErrorDomain" code:2
                              userInfo:@{NSLocalizedDescriptionKey: @"A thumbnail is unavailable for this file."}]);
        }
    });
}
@end
