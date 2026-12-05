#import <Foundation/NSArray.h>
#import <Foundation/NSObject.h>
#import <Foundation/NSString.h>

typedef void (^TokenHandler)(NSString *tokenID);

@interface TKTokenWatcher : NSObject
- (instancetype)initWithInsertionHandler:(TokenHandler)handler;
- (NSArray *)tokenIDs;
- (void)setInsertionHandler:(TokenHandler)handler;
- (void)addRemovalHandler:(TokenHandler)handler forTokenID:(NSString *)tokenID;
- (id)tokenInfoForTokenID:(NSString *)tokenID;
@end

@implementation TKTokenWatcher

// The desktop runtime currently has no smart-card or token provider.
- (NSArray *)tokenIDs { return [NSArray array]; }

- (instancetype)initWithInsertionHandler:(TokenHandler)handler
{
    self = [super init];
    [self setInsertionHandler:handler];
    return self;
}

- (void)setInsertionHandler:(TokenHandler)handler
{
    (void)handler;
}

- (void)addRemovalHandler:(TokenHandler)handler forTokenID:(NSString *)tokenID
{
    // The API reports immediate removal if the requested ID is already absent.
    if (handler && tokenID) {
        handler(tokenID);
    }
}

- (id)tokenInfoForTokenID:(NSString *)tokenID
{
    (void)tokenID;
    return nil;
}

@end
