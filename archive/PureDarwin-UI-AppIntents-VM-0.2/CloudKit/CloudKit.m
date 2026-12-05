#include "CloudKit.h"

NSString *const CKErrorDomain = @"CKErrorDomain";
NSString *const CKAccountChangedNotification = @"CKAccountChangedNotification";
NSString *const CKCurrentUserDefaultName = @"__defaultOwner__";
NSString *const CKErrorRetryAfterKey = @"CKErrorRetryAfterKey";
NSString *const CKPartialErrorsByItemIDKey = @"CKPartialErrorsByItemIDKey";
const NSUInteger CKQueryOperationMaximumResults = 0;

static NSError *NoService(void) {
    return [NSError errorWithDomain:CKErrorDomain code:CKErrorNotAuthenticated
                          userInfo:@{NSLocalizedDescriptionKey:
                             @"Apple iCloud authentication and CloudKit service are not available on PureDarwin."}];
}

@implementation CKRecordZoneID
- (instancetype)initWithZoneName:(NSString *)zoneName ownerName:(NSString *)ownerName {
    if (!zoneName || !ownerName) return nil;
    if ((self = [super init])) { _zoneName = [zoneName copy]; _ownerName = [ownerName copy]; }
    return self;
}
- (id)copyWithZone:(NSZone *)zone { (void)zone; return self; }
- (NSUInteger)hash { return [self.zoneName hash] * 31 + [self.ownerName hash]; }
- (BOOL)isEqual:(id)other {
    if (self == other) return YES;
    if (![other isKindOfClass:[CKRecordZoneID class]]) return NO;
    CKRecordZoneID *zone = other;
    return [self.zoneName isEqualToString:zone.zoneName] && [self.ownerName isEqualToString:zone.ownerName];
}
@end

@implementation CKRecordZone
+ (CKRecordZone *)defaultRecordZone {
    static PDOnce once;
    static CKRecordZone *zone;
    dispatch_once(&once, ^{ zone = [[CKRecordZone alloc] initWithZoneName:@"_defaultZone"]; });
    return zone;
}
- (instancetype)initWithZoneName:(NSString *)zoneName {
    return [self initWithZoneID:[[CKRecordZoneID alloc] initWithZoneName:zoneName ownerName:CKCurrentUserDefaultName]];
}
- (instancetype)initWithZoneID:(CKRecordZoneID *)zoneID {
    if (!zoneID) return nil;
    if ((self = [super init])) _zoneID = [zoneID copy];
    return self;
}
@end

@implementation CKRecordID
- (instancetype)initWithRecordName:(NSString *)recordName {
    return [self initWithRecordName:recordName zoneID:[CKRecordZone defaultRecordZone].zoneID];
}
- (instancetype)initWithRecordName:(NSString *)recordName zoneID:(CKRecordZoneID *)zoneID {
    if (!recordName || !zoneID) return nil;
    if ((self = [super init])) { _recordName = [recordName copy]; _zoneID = [zoneID copy]; }
    return self;
}
- (id)copyWithZone:(NSZone *)zone { (void)zone; return self; }
- (NSUInteger)hash { return [self.recordName hash] * 31 + [self.zoneID hash]; }
- (BOOL)isEqual:(id)other {
    if (self == other) return YES;
    if (![other isKindOfClass:[CKRecordID class]]) return NO;
    CKRecordID *record = other;
    return [self.recordName isEqualToString:record.recordName] && [self.zoneID isEqual:record.zoneID];
}
@end

@implementation CKRecord {
    NSMutableDictionary *_fields;
}
- (instancetype)initWithRecordType:(NSString *)recordType {
    return [self initWithRecordType:recordType zoneID:[CKRecordZone defaultRecordZone].zoneID];
}
- (instancetype)initWithRecordType:(NSString *)recordType zoneID:(CKRecordZoneID *)zoneID {
    return [self initWithRecordType:recordType
                         recordID:[[CKRecordID alloc] initWithRecordName:[NSUUID UUID].UUIDString zoneID:zoneID]];
}
- (instancetype)initWithRecordType:(NSString *)recordType recordID:(CKRecordID *)recordID {
    if (!recordType || !recordID) return nil;
    if ((self = [super init])) {
        _recordType = [recordType copy]; _recordID = [recordID copy];
        _fields = [[NSMutableDictionary alloc] init];
    }
    return self;
}
- (NSArray *)allKeys { return [_fields allKeys]; }
- (id)objectForKey:(NSString *)key { return [_fields objectForKey:key]; }
- (void)setObject:(id)object forKey:(NSString *)key {
    if (object) [_fields setObject:object forKey:key]; else [_fields removeObjectForKey:key];
}
- (id)objectForKeyedSubscript:(NSString *)key { return [self objectForKey:key]; }
- (void)setObject:(id)object forKeyedSubscript:(NSString *)key { [self setObject:object forKey:key]; }
@end

@implementation CKReference
- (instancetype)initWithRecordID:(CKRecordID *)recordID action:(CKReferenceAction)action {
    if (!recordID) return nil;
    if ((self = [super init])) { _recordID = [recordID copy]; _referenceAction = action; }
    return self;
}
- (instancetype)initWithRecord:(CKRecord *)record action:(CKReferenceAction)action {
    return [self initWithRecordID:record.recordID action:action];
}
@end

@implementation CKQuery
- (instancetype)initWithRecordType:(NSString *)recordType predicate:(NSPredicate *)predicate {
    if (!recordType || !predicate) return nil;
    if ((self = [super init])) { _recordType = [recordType copy]; _predicate = [(id)predicate copy]; }
    return self;
}
@end

@implementation CKFetchRecordZoneChangesConfiguration
- (id)copyWithZone:(NSZone *)zone {
    (void)zone;
    CKFetchRecordZoneChangesConfiguration *config = [[CKFetchRecordZoneChangesConfiguration alloc] init];
    config.desiredKeys = self.desiredKeys;
    config.previousServerChangeToken = self.previousServerChangeToken;
    config.resultsLimit = self.resultsLimit;
    return config;
}
@end

@implementation CKNotificationInfo
- (id)copyWithZone:(NSZone *)zone {
    (void)zone;
    CKNotificationInfo *info = [[CKNotificationInfo alloc] init];
    info.shouldSendContentAvailable = self.shouldSendContentAvailable;
    info.shouldBadge = self.shouldBadge;
    info.shouldSendMutableContent = self.shouldSendMutableContent;
    info.alertBody = self.alertBody;
    info.title = self.title;
    info.subtitle = self.subtitle;
    info.soundName = self.soundName;
    info.desiredKeys = self.desiredKeys;
    return info;
}
@end

@interface CKSubscription ()
- (instancetype)initWithID:(NSString *)identifier type:(CKSubscriptionType)type;
@end

@implementation CKSubscription
- (instancetype)initWithID:(NSString *)identifier type:(CKSubscriptionType)type {
    if (!identifier) return nil;
    if ((self = [super init])) { _subscriptionID = [identifier copy]; _subscriptionType = type; }
    return self;
}
@end

@implementation CKRecordZoneSubscription
- (instancetype)initWithZoneID:(CKRecordZoneID *)zoneID {
    return [self initWithZoneID:zoneID subscriptionID:[NSUUID UUID].UUIDString];
}
- (instancetype)initWithZoneID:(CKRecordZoneID *)zoneID subscriptionID:(NSString *)subscriptionID {
    if (!zoneID) return nil;
    if ((self = [super initWithID:subscriptionID type:CKSubscriptionTypeRecordZone])) _zoneID = [zoneID copy];
    return self;
}
@end

@interface CKDatabase ()
- (instancetype)initWithScope:(CKDatabaseScope)scope;
@end
@implementation CKDatabase
- (instancetype)initWithScope:(CKDatabaseScope)scope {
    if ((self = [super init])) _databaseScope = scope;
    return self;
}
- (void)fetchRecordWithID:(CKRecordID *)recordID completionHandler:(void (^)(CKRecord *, NSError *))completion {
    (void)recordID;
    if (completion) dispatch_async(dispatch_get_global_queue(0, 0), ^{ completion(nil, NoService()); });
}
- (void)saveRecord:(CKRecord *)record completionHandler:(void (^)(CKRecord *, NSError *))completion {
    (void)record;
    if (completion) dispatch_async(dispatch_get_global_queue(0, 0), ^{ completion(nil, NoService()); });
}
- (void)deleteRecordWithID:(CKRecordID *)recordID completionHandler:(void (^)(CKRecordID *, NSError *))completion {
    (void)recordID;
    if (completion) dispatch_async(dispatch_get_global_queue(0, 0), ^{ completion(nil, NoService()); });
}
- (void)saveRecordZone:(CKRecordZone *)zone completionHandler:(void (^)(CKRecordZone *, NSError *))completion {
    (void)zone;
    if (completion) dispatch_async(dispatch_get_global_queue(0, 0), ^{ completion(nil, NoService()); });
}
- (void)saveSubscription:(CKSubscription *)subscription completionHandler:(void (^)(CKSubscription *, NSError *))completion {
    (void)subscription;
    if (completion) dispatch_async(dispatch_get_global_queue(0, 0), ^{ completion(nil, NoService()); });
}
@end

@implementation CKContainer
+ (CKContainer *)defaultContainer {
    static PDOnce once;
    static CKContainer *container;
    dispatch_once(&once, ^{ container = [[CKContainer alloc] init]; });
    return container;
}
+ (CKContainer *)containerWithIdentifier:(NSString *)identifier {
    if (!identifier) return nil;
    CKContainer *container = [[CKContainer alloc] init];
    container->_containerIdentifier = [identifier copy];
    return container;
}
- (instancetype)init {
    if ((self = [super init])) {
        _privateCloudDatabase = [[CKDatabase alloc] initWithScope:CKDatabaseScopePrivate];
        _publicCloudDatabase = [[CKDatabase alloc] initWithScope:CKDatabaseScopePublic];
        _sharedCloudDatabase = [[CKDatabase alloc] initWithScope:CKDatabaseScopeShared];
    }
    return self;
}
- (CKDatabase *)databaseWithDatabaseScope:(CKDatabaseScope)scope {
    switch (scope) {
        case CKDatabaseScopePrivate: return self.privateCloudDatabase;
        case CKDatabaseScopePublic: return self.publicCloudDatabase;
        case CKDatabaseScopeShared: return self.sharedCloudDatabase;
        default: return nil;
    }
}
- (void)accountStatusWithCompletionHandler:(void (^)(CKAccountStatus, NSError *))completion {
    if (completion) dispatch_async(dispatch_get_global_queue(0, 0), ^{ completion(CKAccountStatusNoAccount, nil); });
}
- (void)fetchUserRecordIDWithCompletionHandler:(void (^)(CKRecordID *, NSError *))completion {
    if (completion) dispatch_async(dispatch_get_global_queue(0, 0), ^{ completion(nil, NoService()); });
}
@end
