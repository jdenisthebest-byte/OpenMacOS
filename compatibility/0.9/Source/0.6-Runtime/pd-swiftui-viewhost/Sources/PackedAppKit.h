#pragma once
#import <objc/NSObject.h>

@interface NSView : NSObject
- (NSView * _Nullable)superview;
@end
// Test helper deliberately lives outside the SwiftUI public API.
NSView * _Nonnull pd_test_native_view(void);
