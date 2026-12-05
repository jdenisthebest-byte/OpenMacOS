#import <Foundation/Foundation.h>
#import <dispatch/dispatch.h>

@interface SFSafariApplication : NSObject
+ (void)showPreferencesForExtensionWithIdentifier:(NSString *)identifier
                                 completionHandler:(void (^)(NSError *))handler;
@end

@implementation SFSafariApplication
+ (void)showPreferencesForExtensionWithIdentifier:(NSString *)identifier
                                 completionHandler:(void (^)(NSError *))handler {
    if (!handler) return;
    NSString *message = [identifier length] ? @"Safari's extension host is unavailable on PureDarwin."
                                           : @"An extension identifier is required.";
    NSError *error = [NSError errorWithDomain:@"SFSafariServicesErrorDomain"
                                         code:1
                                     userInfo:@{NSLocalizedDescriptionKey: message}];
    dispatch_async(dispatch_get_main_queue(), ^{ handler(error); });
}
@end
