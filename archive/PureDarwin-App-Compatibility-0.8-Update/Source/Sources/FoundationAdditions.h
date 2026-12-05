#import <Foundation/Foundation.h>

extern NSString * const NSFileBusy;
extern NSString * const NSFileHandleReadCompletionNotification;
extern NSString * const NSFileHandleNotificationDataItem;

@interface NSFileHandle (PDBackgroundRead)
- (void)readInBackgroundAndNotify;
- (void)readInBackgroundAndNotifyForModes:(NSArray *)modes;
@end

@interface NSURLConnection : NSObject
+ (BOOL)canHandleRequest:(NSURLRequest *)request;
@end
