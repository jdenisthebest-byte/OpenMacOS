#import "NativeEffectsDecl.h"
#import <CoreGraphics/CGPath.h>
#include <stdint.h>
typedef struct {int32_t kind;double x,y,cx1,cy1,cx2,cy2;} PDSUIPathElement;
typedef void (*PDSUIHoverAction)(void *,int32_t);
@interface NSTrackingArea:NSObject
- (id)initWithRect:(NSRect)rect options:(NSUInteger)options owner:(id)owner userInfo:(id)userInfo;
@end
@interface NSView (PDTracking)
- (void)addTrackingArea:(NSTrackingArea *)area;
- (void)removeTrackingArea:(NSTrackingArea *)area;
- (void)updateTrackingAreas;
- (NSView *)hitTest:(NSPoint)point;
@end
typedef int32_t (*PDSUICommand)(void *,int32_t,int32_t);
@interface NSMenu:NSObject
- (id)initWithTitle:(NSString *)title;
- (void)addItem:(id)item;
- (void)setAutoenablesItems:(BOOL)enabled;
@end
@interface NSMenuItem:NSObject
- (id)initWithTitle:(NSString *)title action:(SEL)action keyEquivalent:(NSString *)key;
- (void)setTarget:(id)target;
- (void)setTag:(NSInteger)tag;
- (NSInteger)tag;
- (void)setEnabled:(BOOL)enabled;
@end
@interface NSView (PDInteractionMenu)
- (void)setMenu:(NSMenu *)menu;
- (void)setToolTip:(NSString *)tip;
@end
@interface NSEvent (PDInteractionEvent)
- (NSString *)charactersIgnoringModifiers;
- (NSInteger)clickCount;
@end
@interface PDInteractionView:NSView {
@public
    NSView *content;
    NSTrackingArea *area;
    CGPathRef hitPath;
    BOOL evenOdd,inside,blocked,focusable;
    void *context;
    PDSUIHoverAction hover;
    NSMenu *commandMenu;
    id commandMonitor;
    PDSUICommand command;
    void *commandContext;
    int32_t flags,taps;
}
- (void)clearArea;
- (void)configureMonitor;
- (void)clearMonitor;
- (BOOL)pointInside:(NSPoint)point;
- (void)mouseEntered:(NSEvent *)event;
- (void)mouseExited:(NSEvent *)event;
@end
@implementation PDInteractionView
- (void)clearArea {if(area){[self removeTrackingArea:area];[area release];area=nil;}}
- (void)dealloc {
    [self clearArea];[self clearMonitor];
    [commandMenu release];if(hitPath)CGPathRelease(hitPath);[super dealloc];
}
- (void)clearMonitor {
    if(commandMonitor)[NSEvent removeMonitor:commandMonitor];
    [commandMonitor release];commandMonitor=nil;
}
- (void)configureMonitor {
    if(!command || !flags || ![self window]) {[self clearMonitor];return;}
    if(commandMonitor)return;
    __block PDInteractionView *weakView=self;
    commandMonitor=[[NSEvent addLocalMonitorForEventsMatchingMask:(1ULL<<1)|(1ULL<<10) handler:^NSEvent *(NSEvent *event) {
        PDInteractionView *v=weakView;
        if(!v->command || !v->commandContext || [event window]!=[v window])return event;
        if ([event type]==1 && (v->flags&1) && [event clickCount]==v->taps) {
            NSPoint local=[v convertPoint:[event locationInWindow] fromView:nil];
            if([v pointInside:local])v->command(v->commandContext,0,(int32_t)[event clickCount]);
        }
        if ([event type]==10 && (v->flags&6)) {
            NSString *key=[event charactersIgnoringModifiers];
            if([key length]==1) {
                const unichar ch=[key characterAtIndex:0];
                if(ch==27 && (v->flags&2) && v->command(v->commandContext,1,0))return nil;
                if(ch>=0xF700 && ch<=0xF703 && (v->flags&4) && v->command(v->commandContext,2,ch-0xF700))return nil;
            }
        }
        return event;
    }] retain];
}
- (void)chooseMenuItem:(NSMenuItem *)item {
    if(command && commandContext)command(commandContext,3,(int32_t)[item tag]);
}
- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    [self clearArea];
    if(hover && [self window]) {
        area=[[NSTrackingArea alloc] initWithRect:NSMakeRect(0,0,0,0) options:(1u|32u|512u) owner:self userInfo:nil];
        if(area)[self addTrackingArea:area];
    }
}
- (void)viewDidMoveToWindow {
    [super viewDidMoveToWindow];
    if(![self window] && inside)[self mouseExited:nil];
    [self updateTrackingAreas];
    [self configureMonitor];
}
- (void)mouseEntered:(NSEvent *)event {(void)event;if(!inside){inside=YES;if(hover&&context)hover(context,1);}}
- (void)mouseExited:(NSEvent *)event {(void)event;if(inside){inside=NO;if(hover&&context)hover(context,0);}}
- (BOOL)acceptsFirstResponder {return focusable && !blocked;}
- (BOOL)canBecomeKeyView {return focusable && !blocked;}
- (BOOL)pointInside:(NSPoint)point {
    if(blocked || !NSPointInRect(point,[self bounds]))return NO;
    return !hitPath || CGPathContainsPoint(hitPath,NULL,CGPointMake(point.x,point.y),evenOdd);
}
- (NSView *)hitTest:(NSPoint)point {
    NSPoint local=[self convertPoint:point fromView:[self superview]];
    return [self pointInside:local] ? [super hitTest:point] : nil;
}
@end
NSView *pd_sui_interaction_create(void) {return [[[PDInteractionView alloc] initWithFrame:NSMakeRect(0,0,0,0)] autorelease];}
void pd_sui_interaction_attach(NSView *host,NSView *content) {
    PDInteractionView *v=(PDInteractionView *)host;
    if(v->content==content)return;
    [v->content removeFromSuperview];v->content=content;
    if(content){[host addSubview:content];[content setFrame:[host bounds]];
        [content setAutoresizingMask:NSViewWidthSizable|NSViewHeightSizable];}
}
void pd_sui_interaction_hover(NSView *host,void *context,PDSUIHoverAction callback) {
    PDInteractionView *v=(PDInteractionView *)host;
    const BOOL changed=(callback!=v->hover || context!=v->context);
    v->context=context;v->hover=callback;
    if(changed){v->inside=NO;[v updateTrackingAreas];}
}
void pd_sui_interaction_shape(NSView *host,const PDSUIPathElement *items,intptr_t n,int32_t rule) {
    PDInteractionView *v=(PDInteractionView *)host;
    if(v->hitPath){CGPathRelease(v->hitPath);v->hitPath=NULL;}
    v->evenOdd=rule!=0;
    if(!items || n<0 || n>65536)return;
    CGMutablePathRef p=CGPathCreateMutable();
    if(!p)return;
    const double h=[host bounds].size.height;
    for(intptr_t i=0;i<n;i++) {
        const PDSUIPathElement e=items[i];
        switch(e.kind) {
            case 0:CGPathMoveToPoint(p,NULL,e.x,h-e.y);break;
            case 1:CGPathAddLineToPoint(p,NULL,e.x,h-e.y);break;
            case 2:CGPathAddCurveToPoint(p,NULL,e.cx1,h-e.cy1,e.cx2,h-e.cy2,e.x,h-e.y);break;
            case 3:CGPathCloseSubpath(p);break;
        }
    }
    v->hitPath=p;
}
int32_t pd_sui_interaction_probe(NSView *view,double x,double y) {
    if(![view isKindOfClass:[PDInteractionView class]])return -1;
    return [(PDInteractionView *)view pointInside:NSMakePoint(x,y)];
}
void pd_sui_interaction_test_hover(NSView *view,int32_t enter) {
    if(![view isKindOfClass:[PDInteractionView class]])return;
    if(enter)[(PDInteractionView *)view mouseEntered:nil];else [(PDInteractionView *)view mouseExited:nil];
}

void pd_sui_interaction_allow(NSView *view,int32_t enabled) {
    PDInteractionView *v=(PDInteractionView *)view;
    v->blocked=enabled==0;
}

void pd_sui_interaction_command(NSView *host,void *context,PDSUICommand callback,int32_t flags,int32_t taps) {
    PDInteractionView *v=(PDInteractionView *)host;
    v->command=callback;v->commandContext=context;v->flags=flags;v->taps=taps;
    [v configureMonitor];
}
void pd_sui_interaction_menu_begin(NSView *host,int32_t active) {
    PDInteractionView *v=(PDInteractionView *)host;
    [v setMenu:nil];[v->commandMenu release];v->commandMenu=nil;
    if(active) {
        v->commandMenu=[[NSMenu alloc] initWithTitle:@""];
        [v->commandMenu setAutoenablesItems:NO];
        [v setMenu:v->commandMenu];
    }
}
void pd_sui_interaction_menu_add(NSView *host,const char *title,int32_t index,int32_t active) {
    PDInteractionView *v=(PDInteractionView *)host;
    NSString *s=title?[NSString stringWithUTF8String:title]:nil;
    if(!s || !v->commandMenu)return;
    NSMenuItem *item=[[NSMenuItem alloc] initWithTitle:s action:@selector(chooseMenuItem:) keyEquivalent:@""];
    [item setTarget:v];[item setTag:index];[item setEnabled:active!=0];
    [v->commandMenu addItem:item];[item release];
}
void pd_sui_interaction_help(NSView *host,const char *help) {
    [host setToolTip:help?[NSString stringWithUTF8String:help]:nil];
}

void pd_sui_interaction_focus(NSView *view,int32_t enabled) {
    ((PDInteractionView *)view)->focusable=enabled!=0;
}
