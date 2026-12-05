#import <Foundation/NSArray.h>
#import <Foundation/NSAutoreleasePool.h>
#import <Foundation/NSObject.h>
#import <Foundation/NSString.h>
#import <dispatch/dispatch.h>
#include <stdio.h>
#include "../providers/CoreMediaIO.h"

@interface TKTokenWatcher : NSObject
- (instancetype)initWithInsertionHandler:(void (^)(NSString *))handler;
- (NSArray *)tokenIDs;
- (void)addRemovalHandler:(void (^)(NSString *))handler forTokenID:(NSString *)tokenID;
- (id)tokenInfoForTokenID:(NSString *)tokenID;
@end

@interface CXCall : NSObject
@end

@interface CXCallObserver : NSObject
- (NSArray *)calls;
- (void)setDelegate:(id)delegate queue:(dispatch_queue_t)queue;
@end

static BOOL verify_media_devices(void)
{
    const CMIOObjectPropertyAddress devices = {
        kCMIOHardwarePropertyDevices, kCMIOObjectPropertyScopeGlobal, kCMIOObjectPropertyElementMain
    };
    const CMIOObjectPropertyAddress other = {
        CMIO_FOURCC('t', 'e', 's', 't'), kCMIOObjectPropertyScopeGlobal, kCMIOObjectPropertyElementMain
    };
    uint32_t used = 99;
    uint32_t size = 99;
    uint32_t sentinel = 123;
    return CMIOObjectHasProperty(kCMIOObjectSystemObject, &devices) &&
        CMIOObjectGetPropertyDataSize(kCMIOObjectSystemObject, &devices, 0, NULL, &size) == 0 && size == 0 &&
        CMIOObjectGetPropertyData(kCMIOObjectSystemObject, &devices, 0, NULL,
                                  sizeof(sentinel), &used, &sentinel) == 0 && used == 0 && sentinel == 123 &&
        CMIOObjectGetPropertyDataSize(kCMIOObjectSystemObject, &other, 0, NULL, &size) ==
            kCMIOHardwareUnknownPropertyError &&
        CMIOObjectGetPropertyDataSize(42, &devices, 0, NULL, &size) == kCMIOHardwareBadObjectError &&
        CMIOObjectGetPropertyDataSize(kCMIOObjectSystemObject, &devices, 1, NULL, &size) ==
            kCMIOHardwareIllegalOperationError;
}

int main(void)
{
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    __block unsigned int insertions = 0;
    __block unsigned int removals = 0;
    TKTokenWatcher *watcher = [[TKTokenWatcher alloc] initWithInsertionHandler:^(NSString *tokenID) {
        (void)tokenID;
        ++insertions;
    }];
    [watcher addRemovalHandler:^(NSString *tokenID) {
        if ([tokenID isEqualToString:@"openmac.fixture.missing"]) {
            ++removals;
        }
    } forTokenID:@"openmac.fixture.missing"];
    NSArray *tokens = [watcher tokenIDs];
    BOOL tokenPass = watcher != nil && tokens != nil && [tokens count] == 0 &&
        [watcher tokenInfoForTokenID:@"openmac.fixture.missing"] == nil && insertions == 0 && removals == 1;

    CXCallObserver *observer = [[CXCallObserver alloc] init];
    [observer setDelegate:nil queue:NULL];
    NSArray *calls = [observer calls];
    CXCall *call = [[CXCall alloc] init];
    BOOL callPass = observer != nil && calls != nil && [calls count] == 0 && call == nil;
    BOOL mediaPass = verify_media_devices();

    printf("OPENMAC_PROVIDER_TEST CryptoTokenKit %s\n", tokenPass ? "PASS" : "FAIL");
    printf("OPENMAC_PROVIDER_TEST CallKit %s\n", callPass ? "PASS" : "FAIL");
    printf("OPENMAC_PROVIDER_TEST CoreMediaIO %s\n", mediaPass ? "PASS" : "FAIL");
    [call release];
    [observer release];
    [watcher release];
    [pool drain];
    return tokenPass && callPass && mediaPass ? 0 : 1;
}
