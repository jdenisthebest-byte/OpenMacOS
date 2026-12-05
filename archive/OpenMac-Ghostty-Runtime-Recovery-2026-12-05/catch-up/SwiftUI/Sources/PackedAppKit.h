#pragma once
#import <objc/NSObject.h>
#include <stdint.h>
#import <CoreGraphics/CGGeometry.h>
#import <CoreGraphics/CGContext.h>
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
void pd_test_show_host(void * _Nonnull window, int32_t visible);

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

typedef struct {
    int32_t kind;
    double x, y, cx1, cy1, cx2, cy2;
} PDSUIPathElement;

NSView * _Nonnull pd_sui_make_shape(void);
void pd_sui_shape_size(NSView * _Nonnull view, double * _Nonnull width, double * _Nonnull height);
void pd_sui_update_shape(NSView * _Nonnull view, const PDSUIPathElement * _Nullable pieces, intptr_t count,
                         double red, double green, double blue, double alpha,
                         double lineWidth, uint32_t lineCap, uint32_t lineJoin, double miterLimit,
                         const double * _Nullable dash, intptr_t dashCount, double dashPhase, uint32_t evenOdd);
double pd_sui_cos(double value);
double pd_sui_sin(double value);
int32_t pd_sui_dark_appearance(void);

typedef void (*PDDragUpdate)(void * _Nonnull, int32_t phase, double startX, double startY, double x, double y);
NSView * _Nonnull pd_sui_drag_new(void);
void pd_sui_drag_attach(NSView * _Nonnull container, NSView * _Nonnull content);
void pd_sui_drag_configure(NSView * _Nonnull container, double threshold, int32_t global,
                           void * _Nullable context, PDDragUpdate _Nullable update);

NSView * _Nonnull pd_sui_effect_create(void);
void pd_sui_effect_content(NSView * _Nonnull host, NSView * _Nonnull child,
                          NSView * _Nullable mask);
void pd_sui_effect_style(NSView * _Nonnull host, double radius, int32_t extend,
                        const PDSUIPathElement * _Nullable path, intptr_t count,
                        int32_t useClip, int32_t evenOdd, int32_t antialias);

NSView * _Nonnull pd_sui_progress_create(void);
void pd_sui_progress_set(NSView * _Nonnull view, double value, int32_t determinate);
void pd_sui_progress_stop(NSView * _Nonnull view);

@interface NSItemProvider : NSObject
@end
typedef uint32_t (*PDSUIDropCallback)(void * _Nonnull context, int32_t phase,
                       double x, double y, NSItemProvider * _Nullable provider);
NSView * _Nonnull pd_sui_drop_create(void);
void pd_sui_drop_configure(NSView * _Nonnull view, NSView * _Nullable content,
                        void * _Nullable context, PDSUIDropCallback _Nullable callback);

typedef void (*PDSUITick)(void * _Nonnull context);
/* Takes one owned reference to context, even when timer creation fails. */
void * _Nullable pd_sui_start_timer(double after, void * _Nonnull context,
                                  PDSUITick _Nonnull callback, PDSUITick _Nonnull releaseContext);
int32_t pd_sui_view_has_visible_window(NSView * _Nonnull view);
void pd_sui_stop_timer(void * _Nullable timer);
void pd_sui_test_pump(double seconds);
uint32_t pd_sui_test_live_timers(void);

NSView * _Nonnull pd_sui_transition_create(void);
void pd_sui_transition_content(NSView * _Nonnull host, NSView * _Nullable content);
void pd_sui_transition_apply(NSView * _Nonnull host,double dx,double dy,double scale,
                             double anchorX,double anchorY,double alpha);
double pd_sui_native_clock(void);
int32_t pd_sui_transition_probe(NSView * _Nonnull host,double * _Nonnull x,
                              double * _Nonnull alpha);
typedef struct {
    double offsetX,offsetY,clockwise,anchorX,anchorY,opacity;
    double shadowRadius,shadowX,shadowY,shadowR,shadowG,shadowB,shadowAlpha;
    int32_t blend;
} PDSUIComposite;
void pd_sui_effect_composite(NSView * _Nonnull host,PDSUIComposite settings);
void * _Nullable pd_sui_watch_window_close(NSView * _Nonnull view,void * _Nonnull context,
                         PDSUITick _Nonnull callback,PDSUITick _Nonnull releaseContext);
void pd_sui_unwatch_window_close(void * _Nullable watch);

@interface NSImage : NSObject
@end
CGImageRef _Nullable pd_sui_host_cgimage(NSView * _Nonnull view,double width,double height,double scale)
    __attribute__((cf_returns_retained));
NSImage * _Nullable pd_sui_host_nsimage(NSView * _Nonnull view,double width,double height,double scale);
uint32_t pd_sui_test_image_pixel(CGImageRef _Nonnull image,int32_t x,int32_t y);

#import <Foundation/NSBundle.h>
NSImage * _Nullable pd_sui_load_image(const char * _Nonnull name, NSBundle * _Nullable bundle);
NSImage * _Nullable pd_sui_load_symbol(const char * _Nonnull name);
NSView * _Nonnull pd_sui_image_view(void);
void pd_sui_image_configure(NSView * _Nonnull view, NSImage * _Nullable image,
                             int32_t resizing, double top,double left,double bottom,double right);
const char * _Nullable pd_sui_localized(const char * _Nonnull key,const char * _Nullable table,
                                     NSBundle * _Nullable bundle);
typedef struct {double location,r,g,b,a;} PDSUIGradientStop;
typedef struct {int32_t kind; double x0,y0,x1,y1,r0,r1,angle;} PDSUIGradientStyle;
NSView * _Nonnull pd_sui_gradient_view(void);
void pd_sui_gradient_configure(NSView * _Nonnull view,PDSUIGradientStyle style,
                        const PDSUIGradientStop * _Nullable stops,intptr_t count);
typedef void (*PDSUIAdjustAction)(void * _Nonnull context,int32_t direction);
NSView * _Nonnull pd_sui_accessibility_create(void);
void pd_sui_accessibility_content(NSView * _Nonnull view,NSView * _Nullable child);
void pd_sui_accessibility_style(NSView * _Nonnull view,const char * _Nullable label,
    const char * _Nullable help,const char * _Nullable value,uint64_t traits,int32_t hidden,
    int32_t behavior,void * _Nullable context,PDSUIAdjustAction _Nullable callback);
const char * _Nullable pd_sui_accessibility_test(NSView * _Nonnull view,int32_t property);
int32_t pd_sui_accessibility_test_adjust(NSView * _Nonnull view,int32_t direction);
void pd_sui_scroll_rect(NSScrollView * _Nonnull scroll,double x,double y,double width,double height,
                        double anchorX,double anchorY,int32_t axes);
double pd_sui_observe_scroll_y(NSScrollView * _Nonnull scroll);
typedef void (*PDSUIHoverAction)(void * _Nonnull context,int32_t entered);
NSView * _Nonnull pd_sui_interaction_create(void);
void pd_sui_interaction_attach(NSView * _Nonnull host,NSView * _Nullable content);
void pd_sui_interaction_hover(NSView * _Nonnull host,void * _Nullable context,PDSUIHoverAction _Nullable callback);
void pd_sui_interaction_shape(NSView * _Nonnull host,const PDSUIPathElement * _Nullable path,intptr_t count,int32_t evenOdd);
int32_t pd_sui_interaction_probe(NSView * _Nonnull view,double x,double y);
void pd_sui_interaction_test_hover(NSView * _Nonnull view,int32_t enter);
typedef void (*PDSUIPopoverClose)(void * _Nonnull context);
NSView * _Nonnull pd_sui_popover_anchor(void);
void pd_sui_popover_attach(NSView * _Nonnull view,NSView * _Nullable child);
void pd_sui_popover_set_detachable(NSView * _Nonnull view,bool allowed);
int32_t pd_sui_show_popover(NSView * _Nonnull view,NSView * _Nonnull panel,
                           double width,double height,int32_t edge,double x,double y,double w,double h,
                           void * _Nullable context,PDSUIPopoverClose _Nullable close);
void pd_sui_close_popover(NSView * _Nonnull view);
void pd_sui_interaction_allow(NSView * _Nonnull view,int32_t enabled);
#import <os/log.h>
typedef const struct CF_BRIDGED_TYPE(id) __CTFont *CTFontRef;
CGFloat CTFontGetSize(CTFontRef font);
os_log_t _Nonnull pd_sui_runtime_log(void);
typedef int32_t (*PDSUICommand)(void * _Nonnull context,int32_t kind,int32_t value);
void pd_sui_interaction_command(NSView * _Nonnull host,void * _Nullable context,
                                PDSUICommand _Nullable callback,int32_t flags,int32_t taps);
void pd_sui_interaction_menu_begin(NSView * _Nonnull host,int32_t active);
void pd_sui_interaction_menu_add(NSView * _Nonnull host,const char * _Nonnull title,int32_t index,int32_t active);
void pd_sui_interaction_help(NSView * _Nonnull host,const char * _Nullable tip);
@interface NSColor:NSObject
+ (instancetype _Nonnull)colorWithCalibratedRed:(CGFloat)r green:(CGFloat)g blue:(CGFloat)b alpha:(CGFloat)a
    __attribute__((swift_name("init(pureDarwinRed:green:blue:alpha:)")));
@end
int32_t pd_sui_native_color(NSColor * _Nonnull color,double * _Nonnull rgba);
NSColor * _Nonnull pd_sui_system_color(int32_t role);
void pd_sui_interaction_focus(NSView * _Nonnull view,int32_t enabled);
NSView * _Nonnull pd_sui_toggle_create(void);
typedef void (*PDSUIToggleAction)(void * _Nonnull,int32_t);
void pd_sui_toggle_configure(NSView * _Nonnull view,const char * _Nonnull label,int32_t on,
                             void * _Nullable context,PDSUIToggleAction _Nullable action);
double pd_sui_pow(double x,double y);
