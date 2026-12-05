#import <Foundation/Foundation.h>

#if defined(PD_FINDER_SYNC)
@interface FIFinderSyncController : NSObject
+ (BOOL)isExtensionEnabled;
@end

@implementation FIFinderSyncController
+ (BOOL)isExtensionEnabled { return NO; }
@end
#elif defined(PD_SCRIPTING_BRIDGE)
@interface SBApplication : NSObject
+ (instancetype)applicationWithBundleIdentifier:(NSString *)identifier;
+ (instancetype)applicationWithURL:(NSURL *)url;
+ (instancetype)applicationWithProcessIdentifier:(pid_t)pid;
@end

@implementation SBApplication
+ (instancetype)applicationWithBundleIdentifier:(NSString *)identifier { return nil; }
+ (instancetype)applicationWithURL:(NSURL *)url { return nil; }
+ (instancetype)applicationWithProcessIdentifier:(pid_t)pid { return nil; }
@end
#endif
