#pragma once
#import <Foundation/NSObject.h>
#import <Foundation/NSGeometry.h>
#import <Foundation/NSString.h>
typedef NSUInteger NSEventPhase;
enum { NSScrollWheel = 22, NSEventPhaseNone = 0, NSEventPhaseBegan = 1 << 0,
       NSEventPhaseChanged = 1 << 2, NSEventPhaseEnded = 1 << 3, NSEventPhaseCancelled = 1 << 4 };
@interface NSApplication : NSObject
+ (instancetype)sharedApplication;
@end
@class NSWindow;
@interface NSEvent : NSObject
@property(readonly) NSUInteger type;
- (CGFloat)deltaX;
- (CGFloat)deltaY;
- (BOOL)hasPreciseScrollingDeltas;
- (CGFloat)scrollingDeltaX;
- (CGFloat)scrollingDeltaY;
@property(readonly) NSEventPhase phase;
@property(readonly) NSEventPhase momentumPhase;
+ (NSEvent *)mouseEventWithType:(NSUInteger)type location:(NSPoint)location modifierFlags:(unsigned)flags
                        window:(NSWindow *)window deltaY:(float)deltaY;
@end
@interface NSView : NSObject
- (instancetype)initWithFrame:(NSRect)frame;
- (NSRect)bounds;
- (BOOL)isFlipped;
@end
@interface NSClipView : NSView
- (NSPoint)constrainScrollPoint:(NSPoint)point;
- (void)scrollToPoint:(NSPoint)point;
@end
@interface NSScrollView : NSView
@property BOOL hasVerticalScroller;
@property BOOL hasHorizontalScroller;
- (CGFloat)horizontalLineScroll;
- (CGFloat)verticalLineScroll;
- (NSClipView *)contentView;
- (void)reflectScrolledClipView:(NSClipView *)clip;
@property (strong) NSView *documentView;
@property(readonly) NSRect documentVisibleRect;
- (void)scrollWheel:(NSEvent *)event;
@end
