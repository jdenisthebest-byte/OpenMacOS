#import "../Sources/WindowTabs.h"
#import "../Sources/ScrollDecl.h"
#import <stdio.h>

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        NSWindow *a = [[NSWindow alloc] initWithContentRect:NSMakeRect(30,30,300,250) styleMask:3 backing:2 defer:NO];
        NSWindow *b = [[NSWindow alloc] initWithContentRect:NSMakeRect(40,40,300,250) styleMask:3 backing:2 defer:NO];
        NSWindow *c = [[NSWindow alloc] initWithContentRect:NSMakeRect(50,50,300,250) styleMask:3 backing:2 defer:NO];
        if (!a || !b || !c) return 2;
        [a makeKeyAndOrderFront:nil];
        NSWindowTabGroup *g = a.tabGroup;
        [a addTabbedWindow:b ordered:1];
        [g insertWindow:c atIndex:1];
        if (g.windows.count != 3 || g.windows[0] != a || g.windows[1] != c || g.windows[2] != b ||
            b.tabGroup != g || g.selectedWindow != a || g.isTabBarVisible) return 3;
        [a selectNextTab:nil];
        if (g.selectedWindow != c || a.isVisible || !c.isVisible) return 4;
        [a selectPreviousTab:nil];
        if (g.selectedWindow != a || !a.isVisible || c.isVisible) return 5;
        [g removeWindow:c];
        if (g.windows.count != 2 || c.tabGroup == g) return 6;
        [b close];
        if (g.windows.count != 1 || g.selectedWindow != a) return 7;
        [a close];
        [c close];
        puts("PD_APPKIT_WINDOW_TAB_GROUP_PASS native selection and visibility, ordered membership, detach and close");
    }
}
