#pragma once
#import <objc/NSObject.h>
#include <stdint.h>
#import <CoreGraphics/CGGeometry.h>
#import <Foundation/NSCoder.h>

__attribute__((swift_attr("@MainActor")))
@interface NSView : NSObject
- (instancetype _Nonnull)init;
- (instancetype _Nullable)initWithCoder:(NSCoder * _Nonnull)coder;
- (NSView * _Nullable)superview;
- (void)setFrameSize:(CGSize)size;
@end
NSView * _Nonnull pd_test_native_view(void);
void * _Nullable pd_test_display_host(NSView * _Nonnull view);
void pd_test_close_host(void * _Nullable window);

__attribute__((swift_attr("@MainActor")))
@interface NSScrollView : NSView
@end
NSScrollView * _Nonnull pd_sui_make_scroll(NSView * _Nonnull document);
void pd_sui_configure_scroll(NSScrollView * _Nonnull scroll,NSView * _Nonnull document,
                             int32_t axes, int32_t indicators, double width, double height);
double pd_sui_test_scroll(NSScrollView * _Nonnull scroll, double y);

typedef void (*PDEditorChange)(void * _Nonnull,const uint8_t * _Nonnull,intptr_t);
NSScrollView * _Nonnull pd_editor_new(void * _Nonnull context,PDEditorChange _Nonnull change);
void pd_editor_set(NSScrollView * _Nonnull host,const uint8_t * _Nonnull bytes,intptr_t count);
void pd_editor_detach(NSScrollView * _Nonnull host);
int32_t pd_editor_test_type(NSScrollView * _Nonnull host,const uint8_t * _Nonnull bytes,intptr_t count);
int32_t pd_editor_test_matches(NSScrollView * _Nonnull host,const uint8_t * _Nonnull bytes,intptr_t count);
