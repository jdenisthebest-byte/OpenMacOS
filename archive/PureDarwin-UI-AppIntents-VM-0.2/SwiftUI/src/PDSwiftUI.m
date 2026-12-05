#ifdef PD_USE_FULL_APPKIT_HEADERS
#import <AppKit/AppKit.h>
#else
#import "PDAppKitDecl.h"
#endif
#import "PDSwiftUI.h"
#include <stdio.h>
#include <string.h>

@interface PDHost : NSObject {
    PDViewModel _state;
    NSWindow *_window;
    NSTextField *_field;
    NSTextField *_output;
    NSButton *_button;
    PDViewSubmitAction _submitAction;
    void *_submitContext;
}
- (BOOL)openWindow:(NSString *)title body:(const PDViewSpec *)spec;
- (BOOL)selfTest;
- (void)setSubmitAction:(PDViewSubmitAction)action context:(void *)context;
@end

@implementation PDHost
- (NSView *)viewFor:(const PDViewSpec *)spec frame:(NSRect)frame {
    NSString *title = spec->title ? [NSString stringWithUTF8String:spec->title] : @"";
    switch (spec->kind) {
        case PD_VSTACK:
        case PD_HSTACK: {
            NSView *view = [[[NSView alloc] initWithFrame:frame] autorelease];
            BOOL vertical = spec->kind == PD_VSTACK;
            CGFloat length = vertical ? NSHeight(frame) : NSWidth(frame);
            CGFloat gap = 12;
            CGFloat cell = spec->childCount ? (length - gap * (spec->childCount - 1)) / spec->childCount : 0;
            if (cell < 0) return nil;
            for (size_t i = 0; i < spec->childCount; ++i) {
                CGFloat pos = vertical ? length - cell - i * (cell + gap) : i * (cell + gap);
                NSRect f = vertical ? NSMakeRect(0, pos, NSWidth(frame), cell)
                                    : NSMakeRect(pos, 0, cell, NSHeight(frame));
                NSView *child = [self viewFor:&spec->children[i] frame:f];
                if (!child) return nil;
                [view addSubview:child];
            }
            return view;
        }
        case PD_BUTTON: {
            if (_button) return nil;
            frame.size.height = 28;
            NSButton *button = [[[NSButton alloc] initWithFrame:frame] autorelease];
            [button setTitle:title];
            [button setTarget:self];
            [button setAction:@selector(submit:)];
            _button = button;
            return button;
        }
        case PD_TEXT_FIELD:
        case PD_LABEL:
        case PD_OUTPUT: {
            const BOOL editable = spec->kind == PD_TEXT_FIELD;
            if ((editable && _field) || (spec->kind == PD_OUTPUT && _output)) return nil;
            frame.size.height = 28;
            NSTextField *field = [[[NSTextField alloc] initWithFrame:frame] autorelease];
            [field setStringValue:title];
            [field setEditable:editable];
            [field setSelectable:editable];
            [field setBezeled:editable];
            [field setDrawsBackground:editable];
            if (editable) {
                _field = field;
                [field setDelegate:self];
            }
            if (spec->kind == PD_OUTPUT) _output = field;
            return field;
        }
    }
    return nil;
}

- (void)refresh {
    char contents[PD_VIEW_TEXT_CAP + 48];
    pd_model_describe(&_state, contents, sizeof contents);
    [_output setStringValue:[NSString stringWithUTF8String:contents]];
}
- (void)controlTextDidChange:(NSNotification *)notification {
    if ([notification object] == _field &&
        !pd_model_set_input(&_state, [[_field stringValue] UTF8String])) {
        [_field setStringValue:[NSString stringWithUTF8String:_state.input]];
    }
}
- (void)setSubmitAction:(PDViewSubmitAction)action context:(void *)context {
    _submitAction = action;
    _submitContext = context;
}
- (void)submit:(id)sender {
    (void)sender;
    if (pd_model_set_input(&_state, [[_field stringValue] UTF8String]) &&
        (_submitAction ? _submitAction(&_state, _submitContext) : pd_model_submit(&_state)))
        [self refresh];
}
- (BOOL)openWindow:(NSString *)title body:(const PDViewSpec *)spec {
    pd_model_init(&_state);
    NSRect frame = NSMakeRect(0, 0, 450, 220);
    _window = [[NSWindow alloc] initWithContentRect:frame styleMask:NSTitledWindowMask|NSClosableWindowMask
                backing:NSBackingStoreBuffered defer:NO];
    if (!_window) return NO;
    [_window setReleasedWhenClosed:NO];
    [_window setTitle:title];
    [_window setDelegate:self];
    [_window center];
    NSView *content = [[[NSView alloc] initWithFrame:frame] autorelease];
    NSView *body = [self viewFor:spec frame:NSInsetRect(frame, 22, 18)];
    if (!body || !_field || !_button || !_output) return NO;
    [content addSubview:body];
    [_window setContentView:content];
    [self refresh];
    [_window makeKeyAndOrderFront:nil];
    [_window makeFirstResponder:(NSResponder *)_field];
    return YES;
}
- (BOOL)selfTest {
    if (![[_output stringValue] isEqualToString:@"Waiting for input"]) return NO;
    [_field setStringValue:@"  café  "];
    [self controlTextDidChange:[NSNotification notificationWithName:@"NSControlTextDidChangeNotification" object:_field]];
    if (strcmp(_state.input, "  café  ")) return NO;
    [_button performClick:nil];
    if (_state.clicks != 1 || ![[_output stringValue] isEqualToString:@"Submitted 1: café"])
        return NO;
    [_field setStringValue:@"   "];
    [_button performClick:nil];
    if (_state.clicks != 1 || ![[_output stringValue] isEqualToString:@"Submitted 1: café"])
        return NO;
    [_field setStringValue:@"new value"];
    [_button performClick:nil];
    return _state.clicks == 2 && [[_output stringValue] isEqualToString:@"Submitted 2: new value"];
}
- (void)windowWillClose:(NSNotification *)notification {
    (void)notification;
    [[NSApplication sharedApplication] stop:self];
}
- (void)dealloc {
    [_window orderOut:nil];
    [_window release];
    [super dealloc];
}
@end

int pd_appkit_run_with_submit(const char *title, const PDViewSpec *root, bool selfTest,
                             PDViewSubmitAction action, void *context) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        PDHost *host = [[PDHost alloc] init];
        [host setSubmitAction:action context:context];
        if (![host openWindow:[NSString stringWithUTF8String:title] body:root]) {
            [host release];
            fprintf(stderr, "PD_SWIFTUI_APPKIT_WINDOW_FAIL\n");
            return 1;
        }
        if (selfTest) {
            BOOL pass = [host selfTest];
            [host release];
            puts(pass ? "PD_SWIFTUI_APPKIT_OK" : "PD_SWIFTUI_APPKIT_ACTION_FAIL");
            return pass ? 0 : 2;
        }
        [[NSApplication sharedApplication] run];
        [host release];
        return 0;
    }
}

int pd_appkit_run(const char *title, const PDViewSpec *root, bool selfTest) {
    return pd_appkit_run_with_submit(title, root, selfTest, NULL, NULL);
}
