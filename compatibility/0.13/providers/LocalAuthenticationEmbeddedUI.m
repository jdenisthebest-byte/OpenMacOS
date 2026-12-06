#import <Foundation/NSObject.h>

@interface NSView : NSObject
@end
@interface LAAuthenticationView : NSView
@end
@implementation LAAuthenticationView
- (BOOL)canBecomeKeyView { return NO; }
@end
