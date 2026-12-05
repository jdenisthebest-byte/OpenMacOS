#import "AppKitDecl.h"
#include "Bridge.h"
#include <stdlib.h>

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

static int kind_of(id v) {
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
