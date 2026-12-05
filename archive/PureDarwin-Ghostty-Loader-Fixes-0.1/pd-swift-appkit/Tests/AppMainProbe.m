#import <Foundation/NSObject.h>
#import <Foundation/NSNotification.h>
#include <stdio.h>
#include <unistd.h>

@interface NSApplication : NSObject
+ (NSApplication *)sharedApplication;
- (void)setDelegate:(id)value;
@end

@interface PDAppKitProbe : NSObject
@end
@implementation PDAppKitProbe
- (void)applicationDidFinishLaunching:(NSNotification *)notice {
    (void)notice;
    puts("PD_SWIFT_APPKIT_APPLICATION_MAIN_PASS");
    fflush(stdout);
    _exit(0);
}
@end

void pd_attach_probe_delegate(void) {
    static PDAppKitProbe *probe;
    probe = [[PDAppKitProbe alloc] init];
    [[NSApplication sharedApplication] setDelegate:probe];
}
