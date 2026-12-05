#import <Foundation/NSAttributedString.h>
#import <Foundation/NSObject.h>
#import <Foundation/NSString.h>
#import <Foundation/NSGeometry.h>
#include <stdio.h>

@interface NSApplication : NSObject
+ (id)sharedApplication;
@end

@interface NSWindow : NSObject
- (id)initWithContentRect:(NSRect)frame styleMask:(NSUInteger)style
                 backing:(NSUInteger)backing defer:(BOOL)defer;
- (void)setReleasedWhenClosed:(BOOL)value;
- (NSString *)title;
- (void)setTitle:(NSString *)title;
- (void)close;
- (id)tab;
@end

@interface NSObject (TabFixture)
- (NSString *)title;
- (void)setTitle:(NSString *)title;
- (NSString *)toolTip;
- (void)setToolTip:(NSString *)tip;
- (NSAttributedString *)attributedTitle;
- (void)setAttributedTitle:(NSAttributedString *)title;
@end

int main(void)
{
    @autoreleasepool {
        [NSApplication sharedApplication];
        NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 160, 80)
            styleMask:1 backing:2 defer:NO];
        [window setReleasedWhenClosed:NO];
        [window setTitle:@"Window name"];
        id tab = [[window tab] retain];
        if (tab == nil || [window tab] != tab ||
            ![[tab title] isEqualToString:@"Window name"] ||
            ![[tab toolTip] isEqualToString:@"Window name"]) {
            return 1;
        }
        NSMutableString *title = [NSMutableString stringWithString:@"Tab label"];
        [tab setTitle:title];
        [title appendString:@" changed"];
        [tab setToolTip:@"Explicit tooltip"];
        [tab setAttributedTitle:[[[NSAttributedString alloc] initWithString:@"Styled title"] autorelease]];
        if (![[tab title] isEqualToString:@"Tab label"] ||
            ![[tab toolTip] isEqualToString:@"Explicit tooltip"] ||
            ![[[tab attributedTitle] string] isEqualToString:@"Styled title"] ||
            ![[window title] isEqualToString:@"Window name"]) {
            return 2;
        }
        [tab setTitle:nil];
        [tab setToolTip:nil];
        [window setTitle:@"Renamed window"];
        if (![[tab toolTip] isEqualToString:@"Renamed window"]) {
            return 3;
        }
        [window close];
        [window release];
        [tab release];
    }
    puts("OPENMAC_WINDOW_TAB_PASS");
    return 0;
}
