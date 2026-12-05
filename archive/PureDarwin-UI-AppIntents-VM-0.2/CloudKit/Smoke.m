#include "CloudKit.h"

extern int puts(const char *);
extern long write(int, const void *, unsigned long);
#ifdef PD_CK_TRACE
#define TRACE(s) ((void)write(2, "CK TRACE: " s "\n", sizeof("CK TRACE: " s "\n") - 1))
#else
#define TRACE(s) ((void)0)
#endif
extern void *dispatch_semaphore_create(long count);
extern long dispatch_semaphore_signal(void *sema);
extern long dispatch_semaphore_wait(void *sema, unsigned long long deadline);
extern unsigned long long dispatch_time(unsigned long long base, long long nanos);

static int run(void) {
    TRACE("begin / make zone");
    CKRecordZoneID *zone = [[CKRecordZoneID alloc] initWithZoneName:@"feeds" ownerName:@"local"];
    TRACE("first zone allocated");
    CKRecordZoneID *sameZone = [[CKRecordZoneID alloc] initWithZoneName:@"feeds" ownerName:@"local"];
    TRACE("second zone allocated");
    CKRecordID *ident = [[CKRecordID alloc] initWithRecordName:@"item-42" zoneID:zone];
    TRACE("first record id allocated");
    CKRecordID *sameIdent = [[CKRecordID alloc] initWithRecordName:@"item-42" zoneID:sameZone];
    TRACE("second record id allocated; test equality/hash/copy");
    if (![ident isEqual:sameIdent] || ident.hash != sameIdent.hash || [ident copy] != ident) return 2;
    TRACE("id equality/hash/copy passed");
    CKRecord *record = [[CKRecord alloc] initWithRecordType:@"RSSItem" recordID:ident];
    TRACE("record allocated");
    record[@"title"] = @"PureDarwin";
    if (![record[@"title"] isEqualToString:@"PureDarwin"] || ![record.recordID isEqual:ident]) return 3;
    TRACE("field get/set passed");
    record[@"title"] = nil;
    if (record[@"title"] != nil) return 4;
    TRACE("field removed");
    CKReference *reference = [[CKReference alloc] initWithRecord:record action:1];
    if (![reference.recordID isEqual:ident] || reference.referenceAction != 1) return 5;
    TRACE("reference passed");
    CKContainer *container = [CKContainer containerWithIdentifier:@"iCloud.example.puredarwin-smoke"];
    TRACE("container allocated");
    if (![container.containerIdentifier isEqualToString:@"iCloud.example.puredarwin-smoke"] ||
        container.privateCloudDatabase.databaseScope != CKDatabaseScopePrivate ||
        [CKContainer defaultContainer] != [CKContainer defaultContainer]) return 6;
    TRACE("container and dispatch_once passed");
    CKRecordZoneSubscription *subscription = [[CKRecordZoneSubscription alloc] initWithZoneID:zone subscriptionID:@"local-feed"];
    TRACE("subscription allocated");
    CKNotificationInfo *info = [[CKNotificationInfo alloc] init];
    info.shouldSendContentAvailable = YES;
    info.desiredKeys = @[@"title"];
    subscription.notificationInfo = info;
    info.shouldSendContentAvailable = NO;
    TRACE("notification allocated/copied");
    CKFetchRecordZoneChangesConfiguration *config = [[CKFetchRecordZoneChangesConfiguration alloc] init];
    config.resultsLimit = 42;
    CKFetchRecordZoneChangesConfiguration *configCopy = [config copy];
    config.resultsLimit = 21;
    if (!subscription.notificationInfo.shouldSendContentAvailable ||
        ![subscription.zoneID isEqual:zone] ||
        subscription.subscriptionType != CKSubscriptionTypeRecordZone ||
        configCopy.resultsLimit != 42 || config.resultsLimit != 21) return 8;
    TRACE("configuration copy passed; create semaphores");
    void *subscriptionSave = dispatch_semaphore_create(0);
    void *account = dispatch_semaphore_create(0);
    void *save = dispatch_semaphore_create(0);
    __block BOOL offline = NO, rejected = NO, subscriptionRejected = NO;
    TRACE("semaphores created; enqueue account callback");
    [container accountStatusWithCompletionHandler:^(CKAccountStatus status, NSError *error) {
        offline = status == CKAccountStatusNoAccount && !error;
        dispatch_semaphore_signal(account);
    }];
    TRACE("account enqueued; enqueue record write");
    [container.privateCloudDatabase saveRecord:record completionHandler:^(CKRecord *value, NSError *error) {
        rejected = !value && error.code == CKErrorNotAuthenticated && [error.domain isEqualToString:CKErrorDomain];
        dispatch_semaphore_signal(save);
    }];
    TRACE("record write enqueued; enqueue subscription write");
    [container.privateCloudDatabase saveSubscription:subscription completionHandler:^(CKSubscription *value, NSError *error) {
        subscriptionRejected = !value && error.code == CKErrorNotAuthenticated && [error.domain isEqualToString:CKErrorDomain];
        dispatch_semaphore_signal(subscriptionSave);
    }];
    TRACE("subscription write enqueued; wait for callbacks");
    if (dispatch_semaphore_wait(account, dispatch_time(0, 4000000000LL)) ||
        dispatch_semaphore_wait(save, dispatch_time(0, 4000000000LL)) ||
        dispatch_semaphore_wait(subscriptionSave, dispatch_time(0, 4000000000LL)) ||
        !offline || !rejected || !subscriptionRejected) return 7;
    TRACE("callbacks passed");
    puts("CloudKit: PASS (record/ID/reference values, notification/configuration copies, async no-account and write rejection)");
    return 0;
}

int main(void) { TRACE("main before autorelease pool"); @autoreleasepool { TRACE("pool pushed"); return run(); } }
