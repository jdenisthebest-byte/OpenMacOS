#import "AppKitDecl.h"
#include "Bridge.h"
#include <stdlib.h>
#include <objc/runtime.h>

@interface PDSUIEvents : NSObject {
@public
    PDUI *ui;
}
- (void)clicked:(id)sender;
- (void)commitField:(id)sender;
- (void)controlTextDidChange:(NSNotification *)note;
- (void)controlTextDidBeginEditing:(NSNotification *)note;
- (void)controlTextDidEndEditing:(NSNotification *)note;
- (void)windowWillClose:(NSNotification *)note;
@end

struct PDUI {
    NSWindow *window;
    NSView *content;
    NSMutableArray *views;
    PDSUIEvents *delegate;
    void *context;
    PDUIEvent event;
    int32_t count;
    double height;
};

@interface NSButton (PDNativeButtonDecl)
- (void)highlight:(BOOL)value;
- (void)setBezelStyle:(NSUInteger)style;
- (NSUInteger)bezelStyle;
- (id)cell;
@end
@interface NSObject (PDNativeBorderDecl)
- (void)setBordered:(BOOL)value;
- (BOOL)isBordered;
@end

@class NSEvent;
@interface NSView (PDKeyNative)
- (BOOL)performKeyEquivalent:(NSEvent *)event;
@end
@interface NSObject (PDKeyEventFields)
- (NSUInteger)modifierFlags;
- (NSString *)charactersIgnoringModifiers;
- (BOOL)isEnabled;
@end
@interface PDStyledButton : NSButton {
@public
    PDUI *host;
    BOOL down;
    NSString *shortcutKey;
    NSUInteger shortcutModifiers;
}
@end
@implementation PDStyledButton
- (void)dealloc {[shortcutKey release];[super dealloc];}
- (BOOL)performKeyEquivalent:(NSEvent *)event {
    if (!shortcutKey) return [super performKeyEquivalent:event];
    if ( ![self isEnabled] || ([event modifierFlags] & 0x3f0000)!=shortcutModifiers) return NO;
    NSString *eventKey=[(id)event charactersIgnoringModifiers];
    if (![shortcutKey isEqualToString:eventKey] && ![[shortcutKey lowercaseString] isEqualToString:[eventKey lowercaseString]]) return NO;
    [self performClick:self];
    return YES;
}
- (void)highlight:(BOOL)flag {
    [super highlight:flag];
    if (down==flag) return;
    down=flag;
    if (!host || !host->event) return;
    NSUInteger index=[host->views indexOfObjectIdenticalTo:self];
    if(index!=NSNotFound) host->event(host->context,(int32_t)index,flag ? "pd-button-press" : "pd-button-release");
}
@end

@interface NSTextField (PDSubmitAction)
- (void)setTarget:(id)target;
- (id)target;
- (void)setAction:(SEL)action;
- (SEL)action;
- (BOOL)sendAction:(SEL)action to:(id)target;
- (void)setSendsActionOnEndEditing:(BOOL)flag;
@end

@implementation PDSUIEvents
- (void)commitField:(id)sender {
    const NSUInteger i=[ui->views indexOfObjectIdenticalTo:sender];
    if (i!=NSNotFound && ui->event) ui->event(ui->context,(int32_t)i,NULL);
}
- (void)clicked:(id)sender {
    NSUInteger idx = [ui->views indexOfObjectIdenticalTo:sender];
    if (idx != NSNotFound) ui->event(ui->context, (int32_t)idx, NULL);
}
- (void)controlTextDidBeginEditing:(NSNotification *)note {
    NSUInteger i=[ui->views indexOfObjectIdenticalTo:[note object]];
    if(i!=NSNotFound) ui->event(ui->context,-(int32_t)i-1,"gain");
}
- (void)controlTextDidEndEditing:(NSNotification *)note {
    NSUInteger i=[ui->views indexOfObjectIdenticalTo:[note object]];
    if(i!=NSNotFound) ui->event(ui->context,-(int32_t)i-1,"loss");
}
- (void)controlTextDidChange:(NSNotification *)note {
    NSTextField *field = [note object];
    NSUInteger idx = [ui->views indexOfObjectIdenticalTo:field];
    if (idx != NSNotFound) ui->event(ui->context, (int32_t)idx, [[field stringValue] UTF8String]);
}
- (void)windowWillClose:(NSNotification *)note {
    (void)note;
    [[NSApplication sharedApplication] stop:self];
}
@end

PDUI *pdui_create(const char *title, int32_t width, int32_t height, void *ctx, PDUIEvent event) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        PDUI *ui = calloc(1, sizeof(*ui));
        if (!ui) return NULL;
        NSRect f = NSMakeRect(0, 0, width, height);
        ui->window = [[NSWindow alloc] initWithContentRect:f styleMask:NSTitledWindowMask|NSClosableWindowMask backing:NSBackingStoreBuffered defer:NO];
        if (!ui->window) { free(ui); return NULL; }
        ui->content = [[NSView alloc] initWithFrame:f];
        ui->views = [[NSMutableArray alloc] init];
        ui->delegate = [[PDSUIEvents alloc] init];
        ui->delegate->ui = ui;
        ui->height = height;
        ui->context = ctx;
        ui->event = event;
        [ui->window setTitle:[NSString stringWithUTF8String:title]];
        [ui->window setDelegate:ui->delegate];
        [ui->window setReleasedWhenClosed:NO];
        [ui->window setContentView:ui->content];
        [ui->window center];
        return ui;
    }
}

static void pdui_disown(NSView *view) {
    if ([view isKindOfClass:[PDStyledButton class]]) ((PDStyledButton *)view)->host=NULL;
    [view removeFromSuperview];
}

PDUI *pdui_create_embedded(void *raw,int32_t width,int32_t height,void *ctx,PDUIEvent event) {
    if (!raw || width<0 || height<0 || !event) return NULL;
    NSView *parent=(NSView *)raw;
    PDUI *ui=calloc(1,sizeof(PDUI));
    if (!ui) return NULL;
    ui->content=[[NSView alloc] initWithFrame:NSMakeRect(0,0,width,height)];
    ui->views=[[NSMutableArray alloc] init];
    ui->delegate=[[PDSUIEvents alloc] init];
    ui->delegate->ui=ui;
    ui->context=ctx;
    ui->event=event;
    ui->height=height;
    // Only the child stays retained by the renderer, never its owning NSHostingView.
    [parent addSubview:ui->content];
    return ui;
}
void pdui_resize(PDUI *ui,int32_t width,int32_t height) {
    if (!ui || ui->window || width<0 || height<0) return;
    ui->height=height;
    [ui->content setFrame:NSMakeRect(0,0,width,height)];
}
static char externalView;
static int kind_of(id v) {
    if (objc_getAssociatedObject(v,&externalView)) return 4;
    if ([v isKindOfClass:[NSButton class]]) return 2;
    return [(NSTextField *)v isEditable] ? 3 : 1;
}

void pdui_begin(PDUI *ui) { ui->count = 0; }
void pdui_leaf(PDUI *ui, int32_t i, int32_t kind, const char *s, double x, double y, double w, double h, int32_t alignment) {
    @autoreleasepool {
        if (i != ui->count || w < 0 || h < 0) return;
        ui->count++;
        NSRect f = NSMakeRect(x, ui->height - y - h, w, h);
        NSString *value = [NSString stringWithUTF8String:s] ?: @"";
        BOOL exists = (NSUInteger)i < [ui->views count];
        NSView *v = exists ? [ui->views objectAtIndex:(NSUInteger)i] : nil;
        if (v && kind_of(v) != kind) { pdui_disown(v); v = nil; }
        if (!v) {
            if (kind == 2) {
                PDStyledButton *b = [[[PDStyledButton alloc] initWithFrame:f] autorelease];
                b->host=ui;
                [b setTarget:ui->delegate];
                [b setAction:@selector(clicked:)];
                v = b;
            } else {
                NSTextField *t = [[[NSTextField alloc] initWithFrame:f] autorelease];
                [t setEditable:kind == 3];
                [t setSelectable:kind == 3];
                [t setBezeled:kind == 3];
                [t setDrawsBackground:kind == 3];
                if (kind == 3) {
                    [t setDelegate:ui->delegate];
                    [t setTarget:ui->delegate];
                    [t setAction:@selector(commitField:)];
                    if([t respondsToSelector:@selector(setSendsActionOnEndEditing:)]) [t setSendsActionOnEndEditing:NO];
                }
                v = t;
            }
            if (exists) [ui->views replaceObjectAtIndex:i withObject:v];
            else [ui->views addObject:v];
            [ui->content addSubview:v];
        }
        [v setFrame:f];
        if (kind == 2) [(NSButton *)v setTitle:value];
        else {
            NSTextField *t = (NSTextField *)v;
            if (![[t stringValue] isEqualToString:value]) [t setStringValue:value];
            [t setAlignment:alignment];
        }
    }
}
void pdui_attach_native_view(PDUI *ui,int32_t i,void *raw,double x,double y,double w,double h) {
    if (!ui || !raw || i!=ui->count || w<0 || h<0) return;
    ui->count++;
    NSView *native=(NSView *)raw;
    objc_setAssociatedObject(native,&externalView,native,OBJC_ASSOCIATION_ASSIGN);
    BOOL exists=(NSUInteger)i<[ui->views count];
    NSView *previous=exists ? [ui->views objectAtIndex:(NSUInteger)i] : nil;
    if (previous!=native) {
        pdui_disown(previous);
        if (exists) [ui->views replaceObjectAtIndex:i withObject:native];
        else [ui->views addObject:native];
        [ui->content addSubview:native];
    }
    [native setFrame:NSMakeRect(x,ui->height-y-h,w,h)];
}
void pdui_end(PDUI *ui) {
    while ([ui->views count] > (NSUInteger)ui->count) {
        pdui_disown([ui->views lastObject]);
        [ui->views removeLastObject];
    }
    if (![ui->window isVisible]) [ui->window makeKeyAndOrderFront:nil];
}
void pdui_run(PDUI *ui) { (void)ui; @autoreleasepool { [[NSApplication sharedApplication] run]; } }
void pdui_destroy(PDUI *ui) {
    @autoreleasepool {
        for(id view in ui->views) if([view isKindOfClass:[PDStyledButton class]]) ((PDStyledButton *)view)->host=NULL;
        [ui->window setDelegate:nil];
        [ui->window orderOut:nil];
        if(!ui->window) [ui->content removeFromSuperview];
        [ui->views release];
        [ui->content release];
        [ui->window release];
        [ui->delegate release];
        free(ui);
    }
}

static id at(PDUI *ui, int32_t i, int32_t kind) {
    if (i < 0 || (NSUInteger)i >= [ui->views count]) return nil;
    id view = [ui->views objectAtIndex:i];
    return kind_of(view) == kind ? view : nil;
}
void pdui_button_style(PDUI *ui,int32_t i,int32_t style) {
    NSButton *button=at(ui,i,2);
    if (!button) return;
    id cell=[button cell];
    if ([cell respondsToSelector:@selector(setBordered:)]) [cell setBordered:style!=1];
    if ([button respondsToSelector:@selector(setBezelStyle:)]) [button setBezelStyle:style==2 ? 1 : 0];
}
int32_t pdui_native_button_style(PDUI *ui,int32_t i) {
    NSButton *button=at(ui,i,2);
    if (!button) return -1;
    id cell=[button cell];
    if ([cell respondsToSelector:@selector(isBordered)] && ![cell isBordered]) return 1;
    return [button respondsToSelector:@selector(bezelStyle)] && [button bezelStyle]==1 ? 2 : 0;
}
int32_t pdui_button_highlight(PDUI *ui,int32_t i,int32_t value) {
    NSButton *button=at(ui,i,2);
    if(!button) return 0;
    [button highlight:value!=0];
    return 1;
}
@interface NSWindow (PDFocusWindow)
- (NSResponder *)firstResponder;
@end
@interface NSTextField (PDFocusField)
- (id)currentEditor;
@end
int32_t pdui_focused_index(PDUI *ui) {
    if (!ui) return -1;
    NSWindow *win=ui->window ?: [ui->content window];
    id first=[win firstResponder];
    if (!first) return -1;
    for (NSUInteger i=0;i<[ui->views count];++i) {
        NSTextField *field=at(ui,(int32_t)i,3);
        if (field && (first==field || ([field respondsToSelector:@selector(currentEditor)] && first==[field currentEditor]))) return (int32_t)i;
    }
    return -1;
}
int32_t pdui_focus_field(PDUI *ui,int32_t i) {
    if (!ui) return 0;
    NSWindow *win=ui->window ?: [ui->content window];
    if (i<0) return [win makeFirstResponder:nil] && pdui_focused_index(ui)<0;
    NSTextField *field=at(ui,i,3);
    if (!field) return 0;
    return [win makeFirstResponder:(NSResponder *)field] && pdui_focused_index(ui)==i;
}
int32_t pdui_click(PDUI *ui, int32_t i) {
    @autoreleasepool {
        NSButton *button = [at(ui,i,2) retain];
        if (!button) return 0;
        [button performClick:nil];
        [button release];
        return 1;
    }
}
int32_t pdui_type(PDUI *ui, int32_t i, const char *text) {
    @autoreleasepool {
        NSTextField *field = [at(ui,i,3) retain];
        if (!field) return 0;
        [field setStringValue:[NSString stringWithUTF8String:text]];
        [ui->delegate controlTextDidChange:[NSNotification notificationWithName:@"NSControlTextDidChangeNotification" object:field]];
        [field release];
        return 1;
    }
}
int32_t pdui_text_equals(PDUI *ui, int32_t i, const char *s) {
    @autoreleasepool {
        if (i < 0 || (NSUInteger)i >= [ui->views count]) return 0;
        id v = [ui->views objectAtIndex:i];
        NSString *value = kind_of(v) == 2 ? [v title] : [v stringValue];
        return [value isEqualToString:[NSString stringWithUTF8String:s]];
    }
}
int32_t pdui_is_visible(PDUI *ui) { return [ui->window isVisible]; }

#import <Foundation/NSAttributedString.h>
@interface NSFont : NSObject
+ (NSFont *)systemFontOfSize:(double)points;
+ (NSFont *)boldSystemFontOfSize:(double)points;
+ (NSFont *)systemFontOfSize:(double)points weight:(double)weight;
+ (NSFont *)monospacedSystemFontOfSize:(double)points weight:(double)weight;
+ (NSFont *)monospacedDigitSystemFontOfSize:(double)points weight:(double)weight;
+ (NSFont *)fontWithName:(NSString *)name size:(double)points;
- (double)pointSize;
@end
@interface NSColor : NSObject
+ (NSColor *)colorWithCalibratedRed:(double)r green:(double)g blue:(double)b alpha:(double)a;
@end
@interface NSTextField (PDSUITypedText)
- (NSAttributedString *)attributedStringValue;
- (void)setAttributedStringValue:(NSAttributedString *)value;
@end
extern NSString *const NSFontAttributeName;
extern NSString *const NSForegroundColorAttributeName;

void pdui_apply_label_styles(PDUI *ui,int32_t i,const PDLabelSpan *styles,intptr_t count) {
    NSTextField *label=at(ui,i,1);
    if (!label || count<0 || count>4096 || (!styles && count)) return;
    NSString *str=[label stringValue];
    if (!str) return;
    NSMutableAttributedString *styled=[[[NSMutableAttributedString alloc] initWithString:str] autorelease];
    for (intptr_t k=0;k<count;k++) {
        PDLabelSpan s=styles[k];
        if(s.location<0 || s.length<=0 || (NSUInteger)s.location>[str length] ||
           (NSUInteger)s.length>[str length]-(NSUInteger)s.location) continue;
        NSRange range=NSMakeRange((NSUInteger)s.location,(NSUInteger)s.length);
        if (s.flags&1) {
            NSColor *color=[NSColor colorWithCalibratedRed:s.red green:s.green blue:s.blue alpha:s.alpha];
            if (color) [styled addAttribute:NSForegroundColorAttributeName value:color range:range];
        }
        if (s.flags&2) {
            const double weight=((double)((s.flags>>8)&255))/100.0-1;
            NSFont *font=nil;
            if ((s.flags&8) && [NSFont respondsToSelector:@selector(monospacedSystemFontOfSize:weight:)])
                font=[NSFont monospacedSystemFontOfSize:s.fontSize weight:weight];
            if (!font && (s.flags&8)) font=[NSFont fontWithName:@"DejaVu Sans Mono" size:s.fontSize];
            if (!font && (s.flags&16) && [NSFont respondsToSelector:@selector(monospacedDigitSystemFontOfSize:weight:)])
                font=[NSFont monospacedDigitSystemFontOfSize:s.fontSize weight:weight];
            if (!font && (s.flags&32)) font=[NSFont fontWithName:@"Arial Rounded MT Bold" size:s.fontSize];
            if (!font && (s.flags&64)) font=[NSFont fontWithName:@"DejaVu Serif" size:s.fontSize];
            if (!font && [NSFont respondsToSelector:@selector(systemFontOfSize:weight:)])
                font=[NSFont systemFontOfSize:s.fontSize weight:weight];
            if (!font) font=(s.flags&4) ? [NSFont boldSystemFontOfSize:s.fontSize] : [NSFont systemFontOfSize:s.fontSize];
            if (font) [styled addAttribute:NSFontAttributeName value:font range:range];
        }
    }
    [label setAttributedStringValue:styled];
}
uint32_t pdui_label_style_bits(PDUI *ui,int32_t i,intptr_t pos) {
    NSTextField *label=at(ui,i,1);
    NSAttributedString *styled=[label attributedStringValue];
    if (!styled || pos<0 || (NSUInteger)pos>=[styled length]) return 0;
    NSColor *color=[styled attribute:NSForegroundColorAttributeName atIndex:(NSUInteger)pos effectiveRange:NULL];
    NSFont *font=[styled attribute:NSFontAttributeName atIndex:(NSUInteger)pos effectiveRange:NULL];
    uint32_t value=(color ? 1 : 0) | (font ? 2 : 0);
    if (font) value|=((uint32_t)[font pointSize] & 1023)<<8;
    return value;
}
NSView *pd_test_native_view(void) {
    return [[[NSView alloc] initWithFrame:NSMakeRect(0,0,25,25)] autorelease];
}

void *pd_test_display_host(NSView *view) {
    [NSApplication sharedApplication];
    NSWindow *window=[[NSWindow alloc] initWithContentRect:NSMakeRect(25,25,380,230)
        styleMask:NSTitledWindowMask|NSClosableWindowMask backing:NSBackingStoreBuffered defer:NO];
    [window setReleasedWhenClosed:NO];
    NSView *outer=[[NSView alloc] initWithFrame:NSMakeRect(0,0,380,230)];
    [window setContentView:outer];
    [view setFrame:NSMakeRect(20,20,320,180)];
    [outer addSubview:view];
    [outer release];
    [window setTitle:@"Hosted SwiftUI application fixture"];
    [window makeKeyAndOrderFront:nil];
    return window;
}
void pd_test_show_host(void *opaque,int32_t visible) {
    NSWindow *window=(NSWindow *)opaque;
    if (visible) [window makeKeyAndOrderFront:nil];else [window orderOut:nil];
}
void pd_test_close_host(void *opaque) {
    NSWindow *window=(NSWindow *)opaque;
    [window close];
    [window release];
}


@interface NSClipView : NSView
- (NSRect)bounds;
- (NSPoint)constrainScrollPoint:(NSPoint)point;
- (void)scrollToPoint:(NSPoint)point;
@end
@interface NSScrollView : NSView
- (void)setDocumentView:(NSView *)view;
- (void)setHasVerticalScroller:(BOOL)value;
- (void)setHasHorizontalScroller:(BOOL)value;
- (NSClipView *)contentView;
- (void)reflectScrolledClipView:(NSClipView *)clip;
@end
NSScrollView *pd_sui_make_scroll(NSView *document) {
    NSScrollView *scroll=[[[NSScrollView alloc] initWithFrame:NSMakeRect(0,0,80,80)] autorelease];
    [scroll setDocumentView:document];
    return scroll;
}
void pd_sui_configure_scroll(NSScrollView *scroll,NSView *document,int32_t axes,int32_t indicators,double width,double height) {
    [scroll setHasHorizontalScroller:indicators && (axes&1)];
    [scroll setHasVerticalScroller:indicators && (axes&2)];
    [document setFrame:NSMakeRect(0,0,width,height)];
    NSClipView *clip=[scroll contentView];
    NSPoint old=[clip bounds].origin;
    NSPoint clamped=[clip constrainScrollPoint:old];
    if (!NSEqualPoints(old,clamped)) [clip scrollToPoint:clamped];
    [scroll reflectScrolledClipView:clip];
}
double pd_sui_test_scroll(NSScrollView *scroll,double y) {
    NSClipView *clip=[scroll contentView];
    NSPoint before=[clip bounds].origin;
    [clip scrollToPoint:[clip constrainScrollPoint:NSMakePoint(before.x,y)]];
    [scroll reflectScrolledClipView:clip];
    return [clip bounds].origin.y;
}

#import <Foundation/NSData.h>
typedef void (*PDEditorChange)(void *,const uint8_t *,intptr_t);
@interface NSTextView : NSView
- (void)setDelegate:(id)delegate;
- (void)setRichText:(BOOL)flag;
- (void)setEditable:(BOOL)flag;
- (void)setString:(NSString *)string;
- (NSString *)string;
- (void)setVerticallyResizable:(BOOL)flag;
- (void)setSelectedRange:(NSRange)range;
- (void)insertText:(id)text;
@end
@interface NSScrollView (PDEditorDocument)
- (NSView *)documentView;
@end

@interface PDNativeEditor : NSTextView {
@public
    void *pdContext;
    PDEditorChange pdChange;
    BOOL pdSettingText;
}
@end
@implementation PDNativeEditor
- (void)textDidChange:(NSNotification *)notification {
    if (!pdChange || pdSettingText || [notification object]!=self) return;
    NSData *text=[[self string] dataUsingEncoding:NSUTF8StringEncoding];
    static const uint8_t empty=0;
    if (text) pdChange(pdContext,[text length] ? [text bytes] : &empty,[text length]);
}
@end

NSScrollView *pd_editor_new(void *context,PDEditorChange change) {
    PDNativeEditor *view=[[[PDNativeEditor alloc] initWithFrame:NSMakeRect(0,0,80,120)] autorelease];
    view->pdContext=context;
    view->pdChange=change;
    [view setRichText:NO];
    [view setEditable:YES];
    [view setVerticallyResizable:YES];
    [view setAutoresizingMask:2];
    [view setDelegate:view];
    NSScrollView *scroll=pd_sui_make_scroll(view);
    [scroll setHasVerticalScroller:YES];
    return scroll;
}
static NSString *pd_editor_bytes(const uint8_t *bytes,intptr_t count) {
    if (count<0) return nil;
    return [[[NSString alloc] initWithBytes:bytes length:(NSUInteger)count encoding:NSUTF8StringEncoding] autorelease];
}
void pd_editor_set(NSScrollView *host,const uint8_t *bytes,intptr_t count) {
    PDNativeEditor *view=(PDNativeEditor *)[host documentView];
    if (![view isKindOfClass:[PDNativeEditor class]]) return;
    NSString *s=pd_editor_bytes(bytes,count);
    if (view && s && ![s isEqualToString:[view string]]) {
        view->pdSettingText=YES;
        [view setString:s];
        view->pdSettingText=NO;
    }
}
void pd_editor_detach(NSScrollView *host) {
    PDNativeEditor *view=(PDNativeEditor *)[host documentView];
    if (![view isKindOfClass:[PDNativeEditor class]]) return;
    [view setDelegate:nil];
    view->pdChange=NULL;
    view->pdContext=NULL;
}
int32_t pd_editor_test_type(NSScrollView *host,const uint8_t *bytes,intptr_t count) {
    PDNativeEditor *view=(PDNativeEditor *)[host documentView];
    if (![view isKindOfClass:[PDNativeEditor class]]) return 0;
    NSString *s=pd_editor_bytes(bytes,count);
    if (!view || !s || ![[view window] makeFirstResponder:(NSResponder *)view]) return 0;
    [view setSelectedRange:NSMakeRange([[view string] length],0)];
    [view insertText:s];
    return 1;
}
int32_t pd_editor_test_matches(NSScrollView *host,const uint8_t *bytes,intptr_t count) {
    PDNativeEditor *view=(PDNativeEditor *)[host documentView];
    if (![view isKindOfClass:[PDNativeEditor class]]) return 0;
    NSString *s=pd_editor_bytes(bytes,count);
    return s && [s isEqualToString:[view string]];
}


#import <Foundation/NSURL.h>
@interface NSWorkspace : NSObject
+ (NSWorkspace *)sharedWorkspace;
- (BOOL)openURL:(NSURL *)url;
@end
void pdui_dismiss(PDUI *ui) {
    if (!ui) return;
    NSWindow *window=ui->window ?: [ui->content window];
    [window close];
}
int32_t pdui_open_url(const char *value) {
    if (!value) return 0;
    NSURL *url=[NSURL URLWithString:[NSString stringWithUTF8String:value]];
    NSString *scheme=[[url scheme] lowercaseString];
    if (![scheme isEqualToString:@"https"] && ![scheme isEqualToString:@"http"] &&
        ![scheme isEqualToString:@"file"] && ![scheme isEqualToString:@"mailto"]) return 0;
    return [[NSWorkspace sharedWorkspace] openURL:url] ? 1 : 0;
}

@class NSGraphicsContext;
@interface NSEvent : NSObject
+ (NSEvent *)keyEventWithType:(NSUInteger)type location:(NSPoint)location modifierFlags:(unsigned)flags
                   timestamp:(double)timestamp windowNumber:(int)windowNumber context:(NSGraphicsContext *)context
                  characters:(NSString *)characters charactersIgnoringModifiers:(NSString *)unmodified
                   isARepeat:(BOOL)repeat keyCode:(unsigned short)code;
@end
@interface NSButton (PDUISupportsShortcut)
- (void)setKeyEquivalent:(NSString *)key;
- (void)setKeyEquivalentModifierMask:(NSUInteger)flags;
- (BOOL)performKeyEquivalent:(NSEvent *)event;
@end
void pdui_set_shortcut(PDUI *ui,int32_t index,const char *key,uintptr_t modifiers) {
    NSButton *button=at(ui,index,2);
    if(!button)return;
    PDStyledButton *styled=(PDStyledButton *)button;
    NSString *value=key?[NSString stringWithUTF8String:key]:nil;
    if(styled->shortcutKey!=value) {
        [styled->shortcutKey release];styled->shortcutKey=[value copy];
    }
    styled->shortcutModifiers=modifiers & 0x3f0000;
    [button setKeyEquivalent:value ?: @""];
    [button setKeyEquivalentModifierMask:styled->shortcutModifiers];
}
int32_t pdui_test_shortcut(PDUI *ui,int32_t index,const char *key,uintptr_t modifiers) {
    NSButton *button=at(ui,index,2);
    if(!button||!key)return 0;
    NSString *value=[NSString stringWithUTF8String:key];
    if(!value)return 0;
    NSEvent *event=[NSEvent keyEventWithType:10 location:NSMakePoint(0,0) modifierFlags:(unsigned)modifiers
                                  timestamp:0 windowNumber:0 context:nil characters:value charactersIgnoringModifiers:value
                                   isARepeat:NO keyCode:0];
    return event && [button performKeyEquivalent:event];
}

#import <Foundation/NSBundle.h>
@interface NSCell : NSObject
- (void)setLineBreakMode:(NSUInteger)mode;
- (NSUInteger)lineBreakMode;
@end
@interface NSTextField (PDUILineLayout)
- (NSCell *)cell;
- (NSInteger)alignment;
@end
void pdui_label_text_metrics(PDUI *ui,int32_t index,int32_t breakMode) {
    NSTextField *field=at(ui,index,1);
    [[field cell] setLineBreakMode:breakMode>=3 && breakMode<=5 ? (NSUInteger)breakMode : 0];
}
int32_t pdui_test_label_metrics(PDUI *ui,int32_t index,int32_t *alignment,int32_t *breakMode) {
    NSTextField *field=at(ui,index,1);
    if(!field)return 0;
    *alignment=(int32_t)[field alignment];*breakMode=(int32_t)[[field cell] lineBreakMode];return 1;
}
const char *pd_sui_localized(const char *key,const char *table,NSBundle *bundle) {
    if (!key)return NULL;
    NSString *raw=[NSString stringWithUTF8String:key];
    if(!raw)return NULL;
    NSString *name=table?[NSString stringWithUTF8String:table]:nil;
    NSString *localized=[(bundle ?: [NSBundle mainBundle]) localizedStringForKey:raw value:raw table:name];
    return [localized UTF8String];
}

int32_t pdui_test_submit(PDUI *ui,int32_t index) {
    NSTextField *field=at(ui,index,3);
    return field && [field sendAction:[field action] to:[field target]];
}
@interface NSView (PDFlippedDocument)
- (NSRect)bounds;
- (BOOL)isFlipped;
@end
static double reveal(double start,double length,double current,double visible) {
    if(start<current)return start;
    if(start+length>current+visible)return start+length-visible;
    return current;
}
void pd_sui_scroll_rect(NSScrollView *scroll,double x,double y,double width,double height,double ax,double ay,int32_t axes) {
    NSClipView *clip=[scroll contentView];
    NSView *document=[scroll documentView];
    NSRect viewport=[clip bounds];
    NSRect bounds=[document bounds];
    const BOOL flipped=[document isFlipped];
    const double baseY=flipped ? y : bounds.size.height-y-height;
    NSPoint dst=viewport.origin;
    if(axes&1) dst.x=ax>=0 && ax<=1 ? x+(width-viewport.size.width)*ax : reveal(x,width,dst.x,viewport.size.width);
    if(axes&2) dst.y=ay>=0 && ay<=1 ? baseY+(height-viewport.size.height)*(flipped?ay:1-ay) : reveal(baseY,height,dst.y,viewport.size.height);
    [clip scrollToPoint:[clip constrainScrollPoint:dst]];
    [scroll reflectScrolledClipView:clip];
}
double pd_sui_observe_scroll_y(NSScrollView *scroll) {return [[scroll contentView] bounds].origin.y;}

@interface NSCell (PDLineWrapping)
- (void)setWraps:(BOOL)enabled;
- (void)setScrollable:(BOOL)enabled;
@end
@interface NSTextField (PDMaximumLines)
- (void)setMaximumNumberOfLines:(NSInteger)limit;
@end
@interface NSButton (PDColoredTitle)
- (void)setAttributedTitle:(NSAttributedString *)title;
@end
#import <Foundation/NSValue.h>
static char pdLineCount;
void pdui_label_line_limit(PDUI *ui,int32_t index,int32_t lines) {
    NSTextField *label=at(ui,index,1);
    if(!label)return;
    [label.cell setWraps:lines>1];
    [label.cell setScrollable:NO];
    if([label respondsToSelector:@selector(setMaximumNumberOfLines:)]) [label setMaximumNumberOfLines:lines];
    // Keep the normalized renderer value available to the native regression test.
    objc_setAssociatedObject(label,&pdLineCount,[NSNumber numberWithInt:lines],OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
int32_t pdui_test_line_limit(PDUI *ui,int32_t index) {
    NSTextField *label=at(ui,index,1);
    return label ? (int32_t)[objc_getAssociatedObject(label,&pdLineCount) intValue] : -1;
}
void pdui_button_tint(PDUI *ui,int32_t index,double r,double g,double b,double a) {
    NSButton *button=at(ui,index,2);
    if(!button || ![button respondsToSelector:@selector(setAttributedTitle:)])return;
    NSString *title=[button title];
    if(!title)return;
    NSMutableAttributedString *styled=[[[NSMutableAttributedString alloc] initWithString:title] autorelease];
    NSColor *color=[NSColor colorWithCalibratedRed:r green:g blue:b alpha:a];
    if(color)[styled addAttribute:NSForegroundColorAttributeName value:color range:NSMakeRange(0,[title length])];
    [button setAttributedTitle:styled];
}

#include <stdio.h>
int32_t pdui_format_float(double value,int32_t precision,int32_t style,char *out,size_t capacity) {
    if(!out||!capacity||precision<0||precision>18)return -1;
    if(style==1)return snprintf(out,capacity,"%.*f",precision,value);
    if(style==2)return snprintf(out,capacity,"%.*e",precision,value);
    return snprintf(out,capacity,"%.*g",precision,value);
}
void pdui_field_style(PDUI *ui,int32_t index,int32_t plain) {
    NSTextField *field=at(ui,index,3);
    if(!field)return;
    [field setBezeled:!plain];
    [field setDrawsBackground:!plain];
}

@interface NSTextField (PDSelectableLabel)
- (BOOL)isSelectable;
@end
void pdui_label_selectable(PDUI *ui,int32_t index,int32_t value) {
    NSTextField *field=at(ui,index,1);
    [field setSelectable:value!=0];
}
int32_t pdui_test_selectable(PDUI *ui,int32_t index) {
    NSTextField *field=at(ui,index,1);
    return [field isSelectable];
}

#import <os/log.h>
os_log_t pd_sui_runtime_log(void) {
    static os_log_t log;
    if(!log) log=os_log_create("org.openmac.swiftui","runtime");
    return log ? log : OS_LOG_DEFAULT;
}
#include <math.h>
double pdui_damped_step(double t,double response,double damping) {
    if(!isfinite(t)||response<=0||damping<=0)return 1;
    const double w=6.283185307179586/response;
    const double x=w*fmax(0,t);
    if(fabs(damping-1)<0.0001)return 1-exp(-x)*(1+x);
    if(damping<1) {
        const double f=sqrt(1-damping*damping);
        return 1-exp(-damping*x)*(cos(f*x) + damping/f*sin(f*x));
    }
    const double f=sqrt(damping*damping-1);
    const double p=-damping+f,q=-damping-f;
    return 1 - (q*exp(p*x)-p*exp(q*x))/(q-p);
}
