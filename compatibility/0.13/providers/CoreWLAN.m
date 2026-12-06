#import <Foundation/NSArray.h>
#import <Foundation/NSObject.h>
#import <dispatch/dispatch.h>

@interface CWWiFiClient : NSObject
@end
@implementation CWWiFiClient
+ (instancetype)sharedWiFiClient
{
    static CWWiFiClient *client;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ client = [[self alloc] init]; });
    return client;
}
+ (NSArray *)interfaceNames { return [NSArray array]; }
- (NSArray *)interfaces { return [NSArray array]; }
- (id)interface { return nil; }
- (id)interfaceWithName:(id)name
{
    (void)name;
    return nil;
}
@end
