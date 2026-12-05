#import "../SwiftUI/Sources/AppKitDecl.h"
#import <Foundation/NSAttributedString.h>
#include <stdio.h>
@interface NSObject (PDTestMetadata)
- (NSString *)title;
- (void)setTitle:(NSString *)title;
- (void)setToolTip:(NSString *)tip;
- (NSString *)toolTip;
- (void)setAttributedTitle:(NSAttributedString *)title;
- (NSAttributedString *)attributedTitle;
- (id)tab;
- (void)setIdentifier:(NSString *)identifier;
- (NSString *)identifier;
@end
int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(10,10,160,80)
                                                  styleMask:1 backing:2 defer:NO];
        [w setReleasedWhenClosed:NO];
        [w setTitle:@"independent window"];
        id tab=[w tab];
        if (!tab || [w tab]!=tab || ![[tab title] isEqualToString:@"independent window"]) return 1;
        [tab setTitle:@"tab title"];
        [tab setToolTip:@"tab tooltip"];
        NSAttributedString *attr=[[[NSAttributedString alloc] initWithString:@"classified"] autorelease];
        [tab setAttributedTitle:attr];
        if (![[tab toolTip] isEqualToString:@"tab tooltip"] ||
            ![[[tab attributedTitle] string] isEqualToString:@"classified"] ||
            ![[w title] isEqualToString:@"independent window"]) return 2;
        Class controllerClass=NSClassFromString(@"NSViewController");
        id controller=[[[controllerClass alloc] init] autorelease];
        [controller setIdentifier:@"native controller"];
        if (![[controller identifier] isEqualToString:@"native controller"]) return 3;
        [controller setIdentifier:nil];
        if ([controller identifier]) return 4;
        [w close];[w release];
    }
    puts("PD_APPKIT_WINDOW_METADATA_PASS");
    return 0;
}
