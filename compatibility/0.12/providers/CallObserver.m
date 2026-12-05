#import <Foundation/NSArray.h>
#import <Foundation/NSObject.h>
#import <dispatch/dispatch.h>

@interface CXCall : NSObject
@end

@implementation CXCall

// Calls are created by a telephony provider. This desktop has no such provider.
- (instancetype)init
{
    [self release];
    return nil;
}

@end

@interface CXCallObserver : NSObject
- (NSArray *)calls;
- (void)setDelegate:(id)delegate queue:(dispatch_queue_t)queue;
@end

@implementation CXCallObserver

- (NSArray *)calls { return [NSArray array]; }

- (void)setDelegate:(id)delegate queue:(dispatch_queue_t)queue
{
    // With no active telephony provider, there are no changes to dispatch.
    (void)delegate;
    (void)queue;
}

@end
