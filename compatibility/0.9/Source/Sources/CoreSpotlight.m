#import "CoreSpotlight.h"
#include <errno.h>
#include <fcntl.h>
#include <sys/file.h>
#include <unistd.h>

@interface NSObject (PDSpotlightContentType)
- (NSString *)identifier;
@end

@implementation CSSearchableItemAttributeSet
- (instancetype)initWithContentType:(id)type {
    return [self initWithItemContentType:[type isKindOfClass:[NSString class]] ? type : [type identifier]];
}
- (instancetype)initWithItemContentType:(NSString *)type {
    if (!(self = [super init])) return nil;
    _contentType = [type copy];
    return self;
}
- (NSDictionary *)pd_values {
    NSMutableDictionary *values = [NSMutableDictionary dictionary];
    [values setValue:self.contentType forKey:@"contentType"];
    [values setValue:self.title forKey:@"title"];
    [values setValue:self.displayName forKey:@"displayName"];
    [values setValue:self.contentDescription forKey:@"contentDescription"];
    [values setValue:self.keywords forKey:@"keywords"];
    [values setValue:self.thumbnailData forKey:@"thumbnailData"];
    [values setValue:[self.contentURL absoluteString] forKey:@"contentURL"];
    [values setValue:self.contentCreationDate forKey:@"contentCreationDate"];
    [values setValue:self.contentModificationDate forKey:@"contentModificationDate"];
    return values;
}
- (void)dealloc {
    [_contentType release]; [_title release]; [_displayName release]; [_contentDescription release];
    [_keywords release]; [_thumbnailData release]; [_contentURL release]; [_contentCreationDate release];
    [_contentModificationDate release];
    [super dealloc];
}
@end

@implementation CSSearchableItem
- (instancetype)initWithUniqueIdentifier:(NSString *)uniqueIdentifier
                        domainIdentifier:(NSString *)domainIdentifier
                            attributeSet:(CSSearchableItemAttributeSet *)attributes {
    if (!(self = [super init])) return nil;
    self.uniqueIdentifier = uniqueIdentifier ?: [[NSUUID UUID] UUIDString];
    self.domainIdentifier = domainIdentifier;
    self.attributeSet = attributes;
    return self;
}
- (void)dealloc {
    [_uniqueIdentifier release]; [_domainIdentifier release]; [_attributeSet release]; [_expirationDate release];
    [super dealloc];
}
@end

static NSError *IndexError(NSInteger code, NSString *message) {
    return [NSError errorWithDomain:@"CSIndexErrorDomain" code:code
                            userInfo:@{NSLocalizedDescriptionKey: message}];
}

static NSString *EscapePathComponent(NSString *name) {
    NSData *utf8 = [name dataUsingEncoding:NSUTF8StringEncoding];
    if (![utf8 length] || [utf8 length] > 120) return nil;
    const unsigned char *bytes = [utf8 bytes];
    NSMutableString *nameInHex = [NSMutableString string];
    for (NSUInteger i = 0; i < [utf8 length]; i++) [nameInHex appendFormat:@"%02x", bytes[i]];
    return nameInHex;
}

static dispatch_queue_t IndexQueue(void) {
    static dispatch_queue_t queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ queue = dispatch_queue_create("org.puredarwin.CoreSpotlight", DISPATCH_QUEUE_SERIAL); });
    return queue;
}

static NSError *UpdateFile(NSString *file, void (^change)(NSMutableDictionary *)) {
    if (!file) return IndexError(-1002, @"The local search index name is invalid.");
    NSFileManager *fm = [NSFileManager defaultManager];
    NSError *error = nil;
    if (![fm createDirectoryAtPath:[file stringByDeletingLastPathComponent] withIntermediateDirectories:YES
                        attributes:@{NSFilePosixPermissions: @0700} error:&error]) return error;

    NSString *lockPath = [file stringByAppendingString:@".lock"];
    int lock = open([lockPath fileSystemRepresentation], O_CREAT | O_CLOEXEC | O_NOFOLLOW | O_RDWR, 0600);
    if (lock < 0) return [NSError errorWithDomain:NSPOSIXErrorDomain code:errno userInfo:nil];
    int status;
    do { status = flock(lock, LOCK_EX); } while (status < 0 && errno == EINTR);
    if (status < 0) {
        int cause = errno;
        close(lock);
        return [NSError errorWithDomain:NSPOSIXErrorDomain code:cause userInfo:nil];
    }
    @try {
        NSMutableDictionary *index = nil;
        if ([fm fileExistsAtPath:file]) {
            NSData *data = [NSData dataWithContentsOfFile:file options:0 error:&error];
            if (!data) return error ?: IndexError(-1000, @"The local search index could not be read.");
            id old = [NSPropertyListSerialization propertyListWithData:data
                        options:NSPropertyListImmutable format:NULL error:&error];
            if (![old isKindOfClass:[NSDictionary class]])
                return error ?: IndexError(-1000, @"The local search index is corrupt.");
            index = [[old mutableCopy] autorelease];
        } else {
            index = [NSMutableDictionary dictionary];
        }
        NSDate *now = [NSDate date];
        for (NSString *key in [index allKeys]) {
            NSDictionary *record = [index objectForKey:key];
            if (![record isKindOfClass:[NSDictionary class]])
                return IndexError(-1000, @"The local search index contains an invalid record.");
            NSDate *date = [record objectForKey:@"expiration"];
            if ([date isKindOfClass:[NSDate class]] && [date compare:now] != NSOrderedDescending)
                [index removeObjectForKey:key];
        }
        change(index);
        NSData *data = [NSPropertyListSerialization dataWithPropertyList:index format:NSPropertyListBinaryFormat_v1_0
                                                                  options:0 error:&error];
        if (!data || ![data writeToFile:file options:NSDataWritingAtomic error:&error])
            return error ?: IndexError(-1000, @"The local search index could not be written.");
        return nil;
    } @finally {
        close(lock);
    }
}

@implementation CSSearchableIndex {
    NSString *_file;
}
+ (BOOL)isIndexingAvailable { return YES; }
+ (instancetype)defaultSearchableIndex {
    static CSSearchableIndex *index;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ index = [[self alloc] initWithName:@"default"]; });
    return index;
}
- (instancetype)initWithName:(NSString *)name {
    if (!(self = [super init])) return nil;
    NSString *identity = [[NSBundle mainBundle] bundleIdentifier] ?: [[NSProcessInfo processInfo] processName];
    NSString *app = EscapePathComponent(identity);
    NSString *leaf = EscapePathComponent(name);
    if (app && leaf) {
        NSString *directory = [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support/PureDarwin/CoreSpotlight"];
        _file = [[[directory stringByAppendingPathComponent:app] stringByAppendingPathComponent:
                  [leaf stringByAppendingPathExtension:@"plist"]] copy];
    }
    return self;
}
- (void)dealloc {
    [_file release];
    [super dealloc];
}
- (void)pd_change:(void (^)(NSMutableDictionary *))change completion:(CSSearchableIndexCompletion)completion {
    dispatch_async(IndexQueue(), ^{
        @autoreleasepool {
            NSError *error = UpdateFile(_file, change);
            if (completion) completion(error);
        }
    });
}
- (void)indexSearchableItems:(NSArray *)items completionHandler:(CSSearchableIndexCompletion)completion {
    NSMutableDictionary *records = [NSMutableDictionary dictionary];
    for (CSSearchableItem *item in items) {
        if (![item.uniqueIdentifier length] || !item.attributeSet) {
            if (completion) dispatch_async(IndexQueue(), ^{
                completion(IndexError(-1002, @"A search item is missing its identifier or attributes."));
            });
            return;
        }
        NSMutableDictionary *record = [NSMutableDictionary dictionaryWithObject:[item.attributeSet pd_values] forKey:@"attributes"];
        [record setValue:item.domainIdentifier forKey:@"domain"];
        [record setValue:item.expirationDate forKey:@"expiration"];
        [records setObject:record forKey:item.uniqueIdentifier];
    }
    [self pd_change:^(NSMutableDictionary *index) {
        [index addEntriesFromDictionary:records];
    } completion:completion];
}
- (void)deleteSearchableItemsWithIdentifiers:(NSArray *)items completionHandler:(CSSearchableIndexCompletion)completion {
    NSArray *ids = [[items copy] autorelease];
    [self pd_change:^(NSMutableDictionary *index) {
        [index removeObjectsForKeys:ids];
    } completion:completion];
}
- (void)deleteSearchableItemsWithDomainIdentifiers:(NSArray *)domains completionHandler:(CSSearchableIndexCompletion)completion {
    NSSet *selected = [NSSet setWithArray:domains];
    [self pd_change:^(NSMutableDictionary *index) {
        for (NSString *key in [index allKeys]) {
            NSString *domain = [[index objectForKey:key] objectForKey:@"domain"];
            if (domain && [selected containsObject:domain]) [index removeObjectForKey:key];
        }
    } completion:completion];
}
- (void)deleteAllSearchableItemsWithCompletionHandler:(CSSearchableIndexCompletion)completion {
    [self pd_change:^(NSMutableDictionary *index) {
        [index removeAllObjects];
    } completion:completion];
}
@end
