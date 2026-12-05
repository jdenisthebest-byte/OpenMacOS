#ifndef PD_CLOUDKIT_H
#define PD_CLOUDKIT_H
#include "PDBase.h"

extern NSString *const CKErrorDomain;
extern NSString *const CKAccountChangedNotification;
extern NSString *const CKCurrentUserDefaultName;
extern NSString *const CKErrorRetryAfterKey;
extern NSString *const CKPartialErrorsByItemIDKey;
extern const NSUInteger CKQueryOperationMaximumResults;

typedef NSInteger CKAccountStatus;
enum { CKAccountStatusCouldNotDetermine = 0, CKAccountStatusAvailable = 1,
       CKAccountStatusRestricted = 2, CKAccountStatusNoAccount = 3 };
enum { CKErrorNotAuthenticated = 9 };
typedef NSInteger CKDatabaseScope;
enum { CKDatabaseScopePublic = 1, CKDatabaseScopePrivate = 2, CKDatabaseScopeShared = 3 };
typedef NSUInteger CKReferenceAction;

@interface CKRecordZoneID : NSObject <NSCopying>
@property (readonly, copy) NSString *zoneName;
@property (readonly, copy) NSString *ownerName;
- (instancetype)initWithZoneName:(NSString *)zoneName ownerName:(NSString *)ownerName;
@end

@interface CKRecordZone : NSObject
@property (readonly, copy) CKRecordZoneID *zoneID;
+ (CKRecordZone *)defaultRecordZone;
- (instancetype)initWithZoneName:(NSString *)zoneName;
- (instancetype)initWithZoneID:(CKRecordZoneID *)zoneID;
@end

@interface CKRecordID : NSObject <NSCopying>
@property (readonly, copy) NSString *recordName;
@property (readonly, copy) CKRecordZoneID *zoneID;
- (instancetype)initWithRecordName:(NSString *)recordName;
- (instancetype)initWithRecordName:(NSString *)recordName zoneID:(CKRecordZoneID *)zoneID;
@end

@interface CKRecord : NSObject
@property (readonly, copy) NSString *recordType;
@property (readonly, copy) CKRecordID *recordID;
- (instancetype)initWithRecordType:(NSString *)recordType;
- (instancetype)initWithRecordType:(NSString *)recordType recordID:(CKRecordID *)recordID;
- (instancetype)initWithRecordType:(NSString *)recordType zoneID:(CKRecordZoneID *)zoneID;
- (NSArray *)allKeys;
- (id)objectForKey:(NSString *)key;
- (void)setObject:(id)object forKey:(NSString *)key;
- (id)objectForKeyedSubscript:(NSString *)key;
- (void)setObject:(id)object forKeyedSubscript:(NSString *)key;
@end

@interface CKReference : NSObject
@property (readonly, copy) CKRecordID *recordID;
@property (readonly) CKReferenceAction referenceAction;
- (instancetype)initWithRecordID:(CKRecordID *)recordID action:(CKReferenceAction)action;
- (instancetype)initWithRecord:(CKRecord *)record action:(CKReferenceAction)action;
@end

@class NSPredicate;
@interface CKQuery : NSObject
@property (readonly, copy) NSString *recordType;
@property (readonly, copy) NSPredicate *predicate;
@property (copy) NSArray *sortDescriptors;
- (instancetype)initWithRecordType:(NSString *)recordType predicate:(NSPredicate *)predicate;
@end

@class CKServerChangeToken;
@interface CKFetchRecordZoneChangesConfiguration : NSObject <NSCopying>
@property (copy) NSArray *desiredKeys;
@property (strong) CKServerChangeToken *previousServerChangeToken;
@property NSUInteger resultsLimit;
@end

@interface CKNotificationInfo : NSObject <NSCopying>
@property BOOL shouldSendContentAvailable;
@property BOOL shouldBadge;
@property BOOL shouldSendMutableContent;
@property (copy) NSString *alertBody;
@property (copy) NSString *title;
@property (copy) NSString *subtitle;
@property (copy) NSString *soundName;
@property (copy) NSArray *desiredKeys;
@end

typedef NSInteger CKSubscriptionType;
enum { CKSubscriptionTypeQuery = 1, CKSubscriptionTypeRecordZone = 2, CKSubscriptionTypeDatabase = 3 };
@interface CKSubscription : NSObject
@property (readonly, copy) NSString *subscriptionID;
@property (readonly) CKSubscriptionType subscriptionType;
@property (copy) CKNotificationInfo *notificationInfo;
@end

@interface CKRecordZoneSubscription : CKSubscription
@property (readonly, copy) CKRecordZoneID *zoneID;
@property (copy) NSString *recordType;
- (instancetype)initWithZoneID:(CKRecordZoneID *)zoneID;
- (instancetype)initWithZoneID:(CKRecordZoneID *)zoneID subscriptionID:(NSString *)subscriptionID;
@end

@interface CKDatabase : NSObject
@property (readonly) CKDatabaseScope databaseScope;
- (void)fetchRecordWithID:(CKRecordID *)recordID completionHandler:(void (^)(CKRecord *, NSError *))completion;
- (void)saveRecord:(CKRecord *)record completionHandler:(void (^)(CKRecord *, NSError *))completion;
- (void)deleteRecordWithID:(CKRecordID *)recordID completionHandler:(void (^)(CKRecordID *, NSError *))completion;
- (void)saveRecordZone:(CKRecordZone *)zone completionHandler:(void (^)(CKRecordZone *, NSError *))completion;
- (void)saveSubscription:(CKSubscription *)subscription completionHandler:(void (^)(CKSubscription *, NSError *))completion;
@end

@interface CKContainer : NSObject
@property (readonly, copy) NSString *containerIdentifier;
@property (readonly) CKDatabase *privateCloudDatabase;
@property (readonly) CKDatabase *publicCloudDatabase;
@property (readonly) CKDatabase *sharedCloudDatabase;
+ (CKContainer *)defaultContainer;
+ (CKContainer *)containerWithIdentifier:(NSString *)identifier;
- (CKDatabase *)databaseWithDatabaseScope:(CKDatabaseScope)scope;
- (void)accountStatusWithCompletionHandler:(void (^)(CKAccountStatus, NSError *))completion;
- (void)fetchUserRecordIDWithCompletionHandler:(void (^)(CKRecordID *, NSError *))completion;
@end
#endif
