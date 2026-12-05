#import "NativeEffectsDecl.h"
#include <stdint.h>
#include <stdbool.h>
@interface NSViewController:NSObject
- (id)initWithNibName:(NSString *)name bundle:(id)bundle;
- (void)setView:(NSView *)view;
@end
@interface NSPopover:NSObject
- (void)setContentViewController:(NSViewController *)controller;
- (void)setContentSize:(NSSize)size;
- (void)setBehavior:(NSInteger)mode;
- (void)setAnimates:(BOOL)animates;
- (void)setDelegate:(id)delegate;
- (BOOL)isShown;
- (void)showRelativeToRect:(NSRect)rect ofView:(NSView *)view preferredEdge:(NSUInteger)edge;
- (void)close;
@end
typedef void (*PDSUIPopoverClose)(void *);
@interface PDPopoverAnchor:NSView {
@public
    NSView *base;
    NSPopover *popover;
    void *context;
    PDSUIPopoverClose onClose;
    BOOL detachable;
}
- (void)clearPopup;
@end
@implementation PDPopoverAnchor
- (void)popoverDidClose:(NSNotification *)notification {
    if([notification object]!=popover)return;
    if(onClose&&context)onClose(context);
}
- (BOOL)popoverShouldDetach:(NSPopover *)sender {return sender==popover && detachable;}
- (void)clearPopup {
    context=NULL;onClose=NULL;
    [popover setDelegate:nil];
    [popover close];
    [popover release];popover=nil;
}
- (void)dealloc {[self clearPopup];[super dealloc];}
@end
NSView *pd_sui_popover_anchor(void) {return [[[PDPopoverAnchor alloc] initWithFrame:NSZeroRect] autorelease];}
void pd_sui_popover_attach(NSView *view,NSView *child) {
    PDPopoverAnchor *host=(PDPopoverAnchor *)view;
    if(host->base==child)return;
    [host->base removeFromSuperview];host->base=child;
    if(child){[host addSubview:child];[child setFrame:[host bounds]];
        [child setAutoresizingMask:NSViewWidthSizable|NSViewHeightSizable];}
}
void pd_sui_popover_set_detachable(NSView *view,bool allowed) {((PDPopoverAnchor *)view)->detachable=allowed;}
int32_t pd_sui_show_popover(NSView *view,NSView *panel,double width,double height,int32_t edge,
                           double x,double y,double w,double h,void *context,PDSUIPopoverClose callback) {
    PDPopoverAnchor *host=(PDPopoverAnchor *)view;
    if(![[host window] isVisible])return 0;
    if(!host->popover) {
        host->popover=[[NSPopover alloc] init];
        if(!host->popover)return 0;
        NSViewController *controller=[[NSViewController alloc] initWithNibName:nil bundle:nil];
        if(!controller){[host clearPopup];return 0;}
        [controller setView:panel];
        [host->popover setContentViewController:controller];
        [controller release];
        [host->popover setBehavior:1]; [host->popover setAnimates:NO];
        [host->popover setDelegate:host];
    }
    host->context=context;host->onClose=callback;
    [host->popover setContentSize:NSMakeSize(width,height)];
    if(![host->popover isShown]) {
        NSRect rect=w<=0||h<=0?[host bounds]:NSMakeRect(x,y,w,h);
        [host->popover showRelativeToRect:rect ofView:host preferredEdge:(NSUInteger)edge];
    }
    return [host->popover isShown];
}
void pd_sui_close_popover(NSView *view) {[(PDPopoverAnchor *)view clearPopup];}
