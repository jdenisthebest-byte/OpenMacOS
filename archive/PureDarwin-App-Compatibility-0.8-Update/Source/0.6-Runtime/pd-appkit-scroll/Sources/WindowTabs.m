#import <Foundation/NSKeyValueObserving.h>
#import "WindowTabs.h"
#import <Foundation/NSNotification.h>
#import <Foundation/NSThread.h>
#import <objc/runtime.h>

static char groupKey;
extern NSString *const NSWindowWillCloseNotification;
static NSWindowTabGroup *existingGroup(NSWindow *window) {
    return objc_getAssociatedObject(window, &groupKey);
}
static void setGroup(NSWindow *window, NSWindowTabGroup *group) {
    objc_setAssociatedObject(window, &groupKey, group, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
@interface PDWeakTab : NSObject
@property(nonatomic, weak) NSWindow *window;
@end
@implementation PDWeakTab
@end

@implementation NSWindowTabGroup {
    NSMutableArray<PDWeakTab *> *_tabs;
    __weak NSWindow *_selection;
}
- (instancetype)init {
    if ((self = [super init])) _tabs = [NSMutableArray new];
    return self;
}
- (NSArray<NSWindow *> *)windows {
    NSMutableArray *result = [NSMutableArray new];
    for (PDWeakTab *entry in _tabs) {
        NSWindow *window = entry.window;
        if (window) [result addObject:window];
    }
    return [result copy];
}
- (NSWindow *)selectedWindow { return _selection ?: self.windows.firstObject; }
- (void)setSelectedWindow:(NSWindow *)window {
    if (![NSThread isMainThread] || !window || existingGroup(window) != self) return;
    NSWindow *old = self.selectedWindow;
    _selection = window;
    if (old != window) [old orderOut:nil];
    [window makeKeyAndOrderFront:nil];
}
// Native windows are selectable, but no AppKit-style tab strip or overview
// is installed. Report both UI features as unavailable.
- (BOOL)isTabBarVisible { return NO; }
- (BOOL)isOverviewVisible { return NO; }
- (void)windowClosing:(NSNotification *)note { [self removeWindow:note.object]; }
- (void)addWindow:(NSWindow *)window { [self insertWindow:window atIndex:(NSInteger)self.windows.count]; }
- (void)insertWindow:(NSWindow *)window atIndex:(NSInteger)index {
    if (![NSThread isMainThread] || !window || index < 0 ||
        index > (NSInteger)self.windows.count || [window tabbingMode] == 2) return;
    NSWindowTabGroup *old = existingGroup(window);
    if (old == self) {
        // Reordering existing membership does not dismiss or reselect a window.
        [self willChangeValueForKey:@"windows"];
        PDWeakTab *match = nil;
        for (PDWeakTab *entry in _tabs) if (entry.window == window) { match = entry; break; }
        if (match) [_tabs removeObjectIdenticalTo:match];
        for (NSInteger i = (NSInteger)_tabs.count - 1; i >= 0; --i)
            if (!_tabs[(NSUInteger)i].window) [_tabs removeObjectAtIndex:(NSUInteger)i];
        if (match) [_tabs insertObject:match atIndex:MIN((NSUInteger)index, _tabs.count)];
        [self didChangeValueForKey:@"windows"];
        return;
    }
    [old removeWindow:window];
    [self willChangeValueForKey:@"windows"];
    for (NSInteger i = (NSInteger)_tabs.count - 1; i >= 0; --i)
        if (!_tabs[(NSUInteger)i].window) [_tabs removeObjectAtIndex:(NSUInteger)i];
    PDWeakTab *entry = [PDWeakTab new];
    entry.window = window;
    [_tabs insertObject:entry atIndex:MIN((NSUInteger)index, _tabs.count)];
    setGroup(window, self);
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(windowClosing:)
                                                  name:NSWindowWillCloseNotification object:window];
    if (!_selection) _selection = window;
    [self didChangeValueForKey:@"windows"];
}
- (void)removeWindow:(NSWindow *)window {
    if (![NSThread isMainThread] || !window || existingGroup(window) != self) return;
    // The window association may be the final external reference to this group.
    __attribute__((objc_precise_lifetime)) NSWindowTabGroup *keep = self;
    (void)keep;
    [self willChangeValueForKey:@"windows"];
    BOOL wasSelected = self.selectedWindow == window;
    for (NSInteger i = (NSInteger)_tabs.count - 1; i >= 0; --i) {
        NSWindow *member = _tabs[(NSUInteger)i].window;
        if (!member || member == window) [_tabs removeObjectAtIndex:(NSUInteger)i];
    }
    [[NSNotificationCenter defaultCenter] removeObserver:self name:NSWindowWillCloseNotification object:window];
    setGroup(window, nil);
    if (wasSelected) {
        NSWindow *replacement = self.windows.firstObject;
        [self willChangeValueForKey:@"selectedWindow"];
        _selection = replacement;
        [self didChangeValueForKey:@"selectedWindow"];
        if (window.isVisible) [replacement makeKeyAndOrderFront:nil];
    }
    [self didChangeValueForKey:@"windows"];
}
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
@end

@implementation NSWindow (PDWindowTabs)
- (NSWindowTabGroup *)tabGroup {
    if (![NSThread isMainThread] || self.tabbingMode == 2) return nil;
    NSWindowTabGroup *group = existingGroup(self);
    if (!group) {
        group = [NSWindowTabGroup new];
        [group addWindow:self];
    }
    return group;
}
- (NSArray<NSWindow *> *)tabbedWindows { return existingGroup(self).windows; }
- (void)addTabbedWindow:(NSWindow *)window ordered:(NSInteger)order {
    if (self == window) return;
    NSWindowTabGroup *group = self.tabGroup;
    NSUInteger at = [group.windows indexOfObjectIdenticalTo:self];
    if (at == NSNotFound || !group) return;
    [group insertWindow:window atIndex:(NSInteger)(at + (order > 0 ? 1 : 0))];
    if (existingGroup(window) == group && group.selectedWindow != window) [window orderOut:nil];
}
- (void)pd_selectTabBy:(NSInteger)delta {
    NSWindowTabGroup *group = existingGroup(self);
    NSArray<NSWindow *> *windows = group.windows;
    if (windows.count < 2) return;
    NSUInteger at = [windows indexOfObjectIdenticalTo:group.selectedWindow];
    if (at != NSNotFound) {
        NSUInteger next = (at + windows.count + delta) % windows.count;
        group.selectedWindow = windows[next];
    }
}
- (void)selectNextTab:(id)sender { (void)sender; [self pd_selectTabBy:1]; }
- (void)selectPreviousTab:(id)sender { (void)sender; [self pd_selectTabBy:-1]; }
@end
