#import "LocalOpenDirectory.h"
#include <errno.h>
#include <pwd.h>

NSString * const kODAttributeTypeAllAttributes = @"dsAttributesAll";
NSString * const kODAttributeTypeAltSecurityIdentities = @"dsAttrTypeStandard:AltSecurityIdentities";
NSString * const kODAttributeTypeMetaRecordName = @"dsAttrTypeStandard:MetaRecordName";
NSString * const kODAttributeTypeRecordName = @"dsAttrTypeStandard:RecordName";
NSString * const kODRecordTypeUsers = @"dsRecTypeStandard:Users";

static void setError(NSError **error, int code)
{
    if (error != NULL) *error = code == 0 ? nil : [NSError errorWithDomain:NSPOSIXErrorDomain code:code userInfo:nil];
}

@implementation ODSession
+ (instancetype)defaultSession
{
    static ODSession *session;
    @synchronized([ODSession class]) {
        if (session == nil) session = [ODSession new];
    }
    return session;
}
@end

@implementation ODNode
+ (instancetype)nodeWithSession:(ODSession *)session type:(uint32_t)type error:(NSError **)error
{
    if (type != kODNodeTypeLocalNodes && type != kODNodeTypeAuthentication) {
        setError(error, ENOTSUP);
        return nil;
    }
    if (session != nil && ![session isKindOfClass:[ODSession class]]) {
        setError(error, EINVAL);
        return nil;
    }
    setError(error, 0);
    return [[[self alloc] init] autorelease];
}
@end

@interface ODRecord (LocalAccount)
- (instancetype)initWithAccount:(NSString *)name;
@end

@implementation ODRecord {
    NSString *_name;
}

- (instancetype)initWithAccount:(NSString *)name
{
    if ((self = [super init])) _name = [name copy];
    return self;
}

- (void)dealloc
{
    [_name release];
    [super dealloc];
}

- (NSString *)recordName { return _name; }
- (NSString *)recordType { return kODRecordTypeUsers; }

- (NSArray *)valuesForAttribute:(NSString *)attribute error:(NSError **)error
{
    if ([attribute isEqualToString:kODAttributeTypeRecordName]) {
        setError(error, 0);
        return @[_name];
    }
    setError(error, ENOTSUP);
    return nil;
}
@end

@implementation ODQuery {
    NSString *_name;
}

+ (instancetype)queryWithNode:(ODNode *)node forRecordTypes:(id)types attribute:(NSString *)attribute
                  matchType:(uint32_t)match queryValues:(id)values returnAttributes:(id)attributes
              maximumResults:(NSInteger)maximum error:(NSError **)error
{
    (void)attributes;
    if (![node isKindOfClass:[ODNode class]] || ![values isKindOfClass:[NSString class]] || maximum < 0) {
        setError(error, EINVAL);
        return nil;
    }
    if (!([types isEqual:kODRecordTypeUsers] || [types isEqual:@[kODRecordTypeUsers]]) ||
        match != kODMatchEqualTo || ![attribute isEqualToString:kODAttributeTypeRecordName]) {
        setError(error, ENOTSUP);
        return nil;
    }
    ODQuery *query = [[[self alloc] init] autorelease];
    query->_name = [values copy];
    setError(error, 0);
    return query;
}

- (NSArray *)resultsAllowingPartial:(BOOL)partial error:(NSError **)error
{
    (void)partial;
    char storage[16384];
    struct passwd record;
    struct passwd *entry;
    const char *name = [_name UTF8String];
    if (name == NULL || *name == '\0') {
        setError(error, EINVAL);
        return nil;
    }
    int status = getpwnam_r(name, &record, storage, sizeof(storage), &entry);
    if (status != 0) {
        setError(error, status);
        return nil;
    }
    setError(error, 0);
    if (entry == NULL) return @[];
    NSString *account = [NSString stringWithUTF8String:entry->pw_name];
    if (account == nil) {
        setError(error, EILSEQ);
        return nil;
    }
    return @[[[[ODRecord alloc] initWithAccount:account] autorelease]];
}

- (void)dealloc
{
    [_name release];
    [super dealloc];
}
@end
