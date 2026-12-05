#pragma once
#import <Foundation/NSObject.h>
#import <Foundation/NSGeometry.h>
#import <Foundation/NSArray.h>

@interface NSWindow : NSObject
- (instancetype)initWithContentRect:(NSRect)rect styleMask:(NSUInteger)style
                           backing:(NSUInteger)backing defer:(BOOL)defer;
@property(readonly, getter=isVisible) BOOL visible;
- (void)makeKeyAndOrderFront:(id)sender;
- (void)orderOut:(id)sender;
- (void)close;
- (NSUInteger)tabbingMode;
@end

@interface NSWindowTabGroup : NSObject
@property(readonly, copy) NSArray<NSWindow *> *windows;
@property(nonatomic, weak) NSWindow *selectedWindow;
@property(readonly, getter=isTabBarVisible) BOOL tabBarVisible;
@property(readonly, getter=isOverviewVisible) BOOL overviewVisible;
- (void)addWindow:(NSWindow *)window;
- (void)insertWindow:(NSWindow *)window atIndex:(NSInteger)index;
- (void)removeWindow:(NSWindow *)window;
@end

@interface NSWindow (PDWindowTabs)
@property(readonly) NSWindowTabGroup *tabGroup;
@property(readonly, copy) NSArray<NSWindow *> *tabbedWindows;
- (void)addTabbedWindow:(NSWindow *)window ordered:(NSInteger)order;
- (void)selectNextTab:(id)sender;
- (void)selectPreviousTab:(id)sender;
@end
