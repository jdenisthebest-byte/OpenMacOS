#import <AppKit/AppKit.h>
#import <objc/runtime.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

@interface NSStatusItem (PDProbeButton)
- (NSButton *)button;
@end

static NSStatusItem *LatestStatusItem;
static NSStatusItem *(*OriginalStatusItem)(NSStatusBar *, SEL, CGFloat);

static NSStatusItem *StatusItem(NSStatusBar *bar, SEL selector, CGFloat length) {
    NSStatusItem *item = OriginalStatusItem(bar, selector, length);
    [LatestStatusItem release];
    LatestStatusItem = [item retain];
    printf("PD_STATUS_ITEM %s\n", [[[NSProcessInfo processInfo] processName] UTF8String]);
    fflush(stdout);
    return item;
}

static void ReportWindows(void) {
    unsigned visible = 0;
    for (NSWindow *window in [NSApp windows]) {
        if ([window isVisible]) {
            visible++;
            NSRect frame = [window frame];
            printf("PD_VISIBLE_WINDOW %s %.0fx%.0f %s\n", [[[NSProcessInfo processInfo] processName] UTF8String],
                   frame.size.width, frame.size.height, [[window title] UTF8String] ?: "");
        }
    }
    printf("PD_VISIBLE_WINDOW_COUNT %u\n", visible);
    fflush(stdout);
}

__attribute__((constructor))
static void TraceWindows(void) {
    @autoreleasepool {
        Method statusItem = class_getInstanceMethod([NSStatusBar class], @selector(statusItemWithLength:));
        if (statusItem)
            OriginalStatusItem = (NSStatusItem *(*)(NSStatusBar *, SEL, CGFloat))method_setImplementation(statusItem, (IMP)StatusItem);
        [[NSNotificationCenter defaultCenter] addObserverForName:NSApplicationDidFinishLaunchingNotification
            object:nil queue:nil usingBlock:^(NSNotification *notice) {
                id delegate = [NSApp delegate];
                printf("PD_APP_DID_FINISH %s delegate=%s\n", [[[NSProcessInfo processInfo] processName] UTF8String],
                       delegate ? object_getClassName(delegate) : "(none)");
                fflush(stdout);
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
                    ReportWindows();
                    const char *openDocument = getenv("PD_OPEN_DOCUMENT");
                    if (openDocument && [delegate respondsToSelector:@selector(application:openFiles:)]) {
                        NSString *path = [NSString stringWithUTF8String:openDocument];
                        if (path) [delegate application:NSApp openFiles:@[path]];
                    }
                    const char *openStatusItem = getenv("PD_OPEN_STATUS_ITEM");
                    if (openStatusItem && strcmp(openStatusItem, "1") == 0 &&
                        [LatestStatusItem respondsToSelector:@selector(button)]) {
                        NSButton *button = [LatestStatusItem button];
                        if (button) {
                            puts("PD_ACTIVATE_STATUS_ITEM");
                            fflush(stdout);
                            [button performClick:nil];
                            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
                                ReportWindows();
                            });
                        }
                    }
                });
            }];
    }
}
