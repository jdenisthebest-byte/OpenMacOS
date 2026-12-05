#ifndef PD_APPKIT_DECL_H
#define PD_APPKIT_DECL_H
/*
 * Small set of declarations that match the Acer image's public AppKit headers.
 * The extracted PureDarwin SDK lacks mach/vm_page_size.h, pulled in by AppKit.h
 * even though none of these selectors need it. No AppKit class is implemented here.
 */
#import <Foundation/NSString.h>
#import <Foundation/NSArray.h>
#import <Foundation/NSNotification.h>
#import <Foundation/NSGeometry.h>
@class NSResponder;
@interface NSApplication : NSObject
+ (NSApplication *)sharedApplication;
- (void)run;
- (void)stop:(id)sender;
@end
@interface NSView : NSObject
- (id)initWithFrame:(NSRect)frame;
- (void)addSubview:(NSView *)view;
- (void)removeFromSuperview;
- (void)setFrame:(NSRect)frame;
- (void)setAutoresizingMask:(NSUInteger)mask;
- (id)window;
@end
@interface NSWindow : NSObject
- (id)initWithContentRect:(NSRect)rect styleMask:(unsigned)style backing:(unsigned)backing defer:(BOOL)defer;
- (void)setTitle:(NSString *)title;
- (void)center;
- (void)setContentView:(NSView *)view;
- (BOOL)isVisible;
- (void)setReleasedWhenClosed:(BOOL)released;
- (void)makeKeyAndOrderFront:(id)sender;
- (BOOL)makeFirstResponder:(NSResponder *)responder;
- (void)orderOut:(id)sender;
- (void)close;
- (void)setDelegate:(id)delegate;
@end
@interface NSTextField : NSView
- (void)setAlignment:(NSInteger)alignment;
- (void)setStringValue:(NSString *)string;
- (NSString *)stringValue;
- (void)setEditable:(BOOL)editable;
- (BOOL)isEditable;
- (void)setSelectable:(BOOL)selectable;
- (void)setBezeled:(BOOL)bezeled;
- (void)setDrawsBackground:(BOOL)draws;
- (void)setDelegate:(id)delegate;
@end
@interface NSButton : NSView
- (NSString *)title;
- (void)setTitle:(NSString *)title;
- (void)setAction:(SEL)action;
- (void)setTarget:(id)target;
- (void)performClick:(id)sender;
@end
enum {
    NSTitledWindowMask = 0x01,
    NSClosableWindowMask = 0x02,
    NSBackingStoreBuffered = 2
};
#endif
