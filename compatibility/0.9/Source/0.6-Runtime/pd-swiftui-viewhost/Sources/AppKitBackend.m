#import "AppKitDecl.h"
#include "Bridge.h"
#include <stdlib.h>
#include <objc/runtime.h>

@interface PDSUIEvents : NSObject {
@public
    PDUI *ui;
}
- (void)clicked:(id)sender;
- (void)controlTextDidChange:(NSNotification *)note;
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

@implementation PDSUIEvents
- (void)clicked:(id)sender {
    NSUInteger idx = [ui->views indexOfObjectIdenticalTo:sender];
    if (idx != NSNotFound) ui->event(ui->context, (int32_t)idx, NULL);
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
        if (v && kind_of(v) != kind) { [v removeFromSuperview]; v = nil; }
        if (!v) {
            if (kind == 2) {
                NSButton *b = [[[NSButton alloc] initWithFrame:f] autorelease];
                [b setTarget:ui->delegate];
                [b setAction:@selector(clicked:)];
                v = b;
            } else {
                NSTextField *t = [[[NSTextField alloc] initWithFrame:f] autorelease];
                [t setEditable:kind == 3];
                [t setSelectable:kind == 3];
                [t setBezeled:kind == 3];
                [t setDrawsBackground:kind == 3];
                if (kind == 3) [t setDelegate:ui->delegate];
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
        [previous removeFromSuperview];
        if (exists) [ui->views replaceObjectAtIndex:i withObject:native];
        else [ui->views addObject:native];
        [ui->content addSubview:native];
    }
    [native setFrame:NSMakeRect(x,ui->height-y-h,w,h)];
}
void pdui_end(PDUI *ui) {
    while ([ui->views count] > (NSUInteger)ui->count) {
        [[ui->views lastObject] removeFromSuperview];
        [ui->views removeLastObject];
    }
    if (![ui->window isVisible]) [ui->window makeKeyAndOrderFront:nil];
}
void pdui_run(PDUI *ui) { (void)ui; @autoreleasepool { [[NSApplication sharedApplication] run]; } }
void pdui_destroy(PDUI *ui) {
    @autoreleasepool {
        [ui->window setDelegate:nil];
        [ui->window orderOut:nil];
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
            NSFont *font=(s.flags&4) ? [NSFont boldSystemFontOfSize:s.fontSize] : [NSFont systemFontOfSize:s.fontSize];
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
