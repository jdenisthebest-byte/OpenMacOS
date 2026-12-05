#import "NativeEffectsDecl.h"
#import <Foundation/NSData.h>
#include <stdint.h>
@class NSError;
@class NSProgress;
typedef void (^PDLoadCompletion)(NSData *,NSError *);
@interface NSItemProvider : NSObject
- (void)registerDataRepresentationForTypeIdentifier:(NSString *)identifier
    visibility:(NSInteger)visibility loadHandler:(NSProgress *(^)(PDLoadCompletion))handler;
@end
@interface NSPasteboard : NSObject
- (NSString *)stringForType:(NSString *)type;
@end
extern NSString * const NSStringPboardType;
@protocol PDDraggingInfo
- (NSPasteboard *)draggingPasteboard;
- (unsigned)draggingSourceOperationMask;
- (NSPoint)draggingLocation;
@end
@interface NSView (PDDrop)
- (void)registerForDraggedTypes:(NSArray *)types;
- (void)unregisterDraggedTypes;
@end
typedef uint32_t (*PDSUIDropCallback)(void *,int32_t,double,double,NSItemProvider *);
static NSItemProvider *pasteboardText(NSPasteboard *board) {
    NSString *text=[board stringForType:@"public.utf8-plain-text"];
    if (!text && NSStringPboardType) text=[board stringForType:NSStringPboardType];
    if (!text || [text length]>262144) return nil;
    NSData *data=[text dataUsingEncoding:NSUTF8StringEncoding];
    if (!data || [data length]>1048576) return nil;
    NSItemProvider *item=[[[NSItemProvider alloc] init] autorelease];
    if (![item respondsToSelector:@selector(registerDataRepresentationForTypeIdentifier:visibility:loadHandler:)]) return nil;
    [item registerDataRepresentationForTypeIdentifier:@"public.utf8-plain-text" visibility:0
        loadHandler:^NSProgress *(PDLoadCompletion completion) {completion(data,nil); return nil;}];
    return item;
}
@interface PDSUIDropView : NSView {
@public
    NSView *content;
    void *context;
    PDSUIDropCallback callback;
    NSItemProvider *item;
    unsigned operation;
}
- (void)resetDrop;
@end
@implementation PDSUIDropView
- (void)resetDrop { [item release];item=nil;operation=0; }
- (void)dealloc {[self resetDrop];[super dealloc];}
- (unsigned)phase:(int32_t)phase info:(id<PDDraggingInfo>)info {
    if (!callback || !context) return 0;
    NSPoint p=[self convertPoint:[info draggingLocation] fromView:nil];
    p.y=[self bounds].size.height-p.y;
    return callback(context,phase,p.x,p.y,item);
}
- (unsigned)draggingEntered:(id<PDDraggingInfo>)info {
    [self resetDrop];
    item=[pasteboardText([info draggingPasteboard]) retain];
    if (!item) return 0;
    operation=[self phase:0 info:info]&[info draggingSourceOperationMask];
    return operation;
}
- (unsigned)draggingUpdated:(id<PDDraggingInfo>)info {
    if (!item) return 0;
    operation=[self phase:1 info:info]&[info draggingSourceOperationMask];
    return operation;
}
- (void)draggingExited:(id<PDDraggingInfo>)info {
    if (item) [self phase:2 info:info];
    [self resetDrop];
}
- (BOOL)prepareForDragOperation:(id<PDDraggingInfo>)info {(void)info;return operation!=0;}
- (BOOL)performDragOperation:(id<PDDraggingInfo>)info {
    BOOL done=item && operation && ([self phase:3 info:info]!=0);
    [self resetDrop]; return done;
}
@end
NSView *pd_sui_drop_create(void) {
    return [[[PDSUIDropView alloc] initWithFrame:NSZeroRect] autorelease];
}
void pd_sui_drop_configure(NSView *view,NSView *content,void *context,PDSUIDropCallback callback) {
    PDSUIDropView *drop=(PDSUIDropView *)view;
    if (drop->content!=content) {
        [drop->content removeFromSuperview];drop->content=content;
        if (content) {
            [view addSubview:content];[content setFrame:[view bounds]];
            [content setAutoresizingMask:NSViewWidthSizable|NSViewHeightSizable];
        }
    }
    BOOL previous=drop->callback!=NULL;
    drop->context=context;drop->callback=callback;
    if (callback && !previous)
        [view registerForDraggedTypes:[NSArray arrayWithObjects:@"public.utf8-plain-text",NSStringPboardType,nil]];
    if (!callback && previous) {
        [view unregisterDraggedTypes]; [drop resetDrop];
    }
}
