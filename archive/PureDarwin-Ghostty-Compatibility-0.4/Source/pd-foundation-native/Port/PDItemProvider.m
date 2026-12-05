#import "PDItemProvider.h"
#import <Foundation/NSDictionary.h>
#import <Foundation/NSLock.h>
#import <dispatch/dispatch.h>

static const NSUInteger pdMaxItemBytes = 16 * 1024 * 1024;
static const NSInteger pdMaxItemTypes = 128;
NSProgress *pd_create_item_progress(void) { return [NSProgress discreteProgressWithTotalUnitCount:1]; }

static NSError *itemError(NSInteger code, NSString *message) {
    return [NSError errorWithDomain:@"NSItemProviderErrorDomain" code:code
                           userInfo:@{NSLocalizedDescriptionKey: message}];
}
NSString *pd_item_identifier(const char *identifier) { return [NSString stringWithUTF8String:identifier]; }
NSError *pd_item_export_error(const char *message) { return itemError(-1, [NSString stringWithUTF8String:message]); }
static BOOL validIdentifier(NSString *identifier) {
    if (!identifier || identifier.length > 255) return NO;
    BOOL component = NO, hasDot = NO;
    for (NSUInteger i = 0; i < identifier.length; ++i) {
        unichar c = [identifier characterAtIndex:i];
        if (c == '.') {
            if (!component) return NO;
            component = NO;
            hasDot = YES;
        } else {
            if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
                  (c >= '0' && c <= '9') || c == '-')) return NO;
            component = YES;
        }
    }
    return component && hasDot;
}

@implementation NSItemProvider {
    NSLock *_lock;
    NSMutableArray<NSString *> *_types;
    NSMutableDictionary<NSString *, PDItemDataLoader> *_loaders;
}

- (instancetype)init {
    if ((self = [super init])) {
        _lock = [NSLock new];
        _types = [NSMutableArray new];
        _loaders = [NSMutableDictionary new];
    }
    return self;
}
- (NSArray<NSString *> *)registeredTypeIdentifiers {
    [_lock lock];
    NSArray *snapshot = [_types copy];
    [_lock unlock];
    return snapshot;
}
- (BOOL)hasItemConformingToTypeIdentifier:(NSString *)identifier {
    // This in-process subset supports exact registered types only.
    if (!validIdentifier(identifier)) return NO;
    NSString *key = [identifier lowercaseString];
    [_lock lock];
    BOOL found = _loaders[key] != nil;
    [_lock unlock];
    return found;
}
- (void)registerDataRepresentationForTypeIdentifier:(NSString *)identifier
                                         visibility:(NSItemProviderRepresentationVisibility)visibility
                                        loadHandler:(PDItemDataLoader)handler {
    // No cross-process transport. Even All stays within this object.
    (void)visibility;
    if (!validIdentifier(identifier) || !handler) return;
    NSString *key = [identifier lowercaseString];
    [_lock lock];
    PDItemDataLoader previous = _loaders[key];
    if (previous || _types.count < (NSUInteger)pdMaxItemTypes) {
        if (!previous) [_types addObject:key];
        _loaders[key] = [handler copy];
    }
    [_lock unlock];
}
- (NSProgress *)loadDataRepresentationForTypeIdentifier:(NSString *)identifier
                                     completionHandler:(PDItemDataCompletion)completion {
    NSProgress *progress = [NSProgress discreteProgressWithTotalUnitCount:1];
    NSString *key = validIdentifier(identifier) ? [identifier lowercaseString] : nil;
    [_lock lock];
    PDItemDataLoader handler = key ? _loaders[key] : nil;
    [_lock unlock];
    NSLock *finishLock = [NSLock new];
    __block BOOL done = NO;
    PDItemDataCompletion finish = ^(NSData *data, NSError *error) {
        [finishLock lock];
        BOOL first = !done;
        done = YES;
        [finishLock unlock];
        if (!first) return;
        if (progress.cancelled) {
            completion(nil, itemError(-1, @"Item transfer cancelled"));
        } else if (error) {
            completion(nil, error);
        } else if (![data isKindOfClass:[NSData class]]) {
            completion(nil, itemError(-1, @"No transferable data was supplied"));
        } else if (data.length > pdMaxItemBytes) {
            completion(nil, itemError(-1, @"Item representation exceeds the byte limit"));
        } else {
            progress.completedUnitCount = 1;
            completion([data copy], nil);
        }
    };
    // A pasteboard consumer may be blocked on the calling thread.
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        if (!handler) {
            finish(nil, itemError(-1000, @"No matching item representation"));
        } else if (progress.cancelled) {
            finish(nil, itemError(-1, @"Item transfer cancelled"));
        } else {
            // Providers are locally trusted. They must call their completion.
            // This subset does not relay cancellation into a provider's progress.
            (void)handler(finish);
        }
    });
    return progress;
}
@end
