#import "../Sources/DropBackend.m"
#import <CoreFoundation/CFRunLoop.h>
#include <stdio.h>
#include <string.h>
#include <stdatomic.h>

@interface NSPasteboard (PDTest)
+ (NSPasteboard *)pasteboardWithName:(NSString *)name;
- (int)declareTypes:(NSArray *)types owner:(id)owner;
- (BOOL)setString:(NSString *)string forType:(NSString *)type;
@end
@interface NSItemProvider (PDTest)
- (NSProgress *)loadDataRepresentationForTypeIdentifier:(NSString *)identifier
                                      completionHandler:(PDLoadCompletion)completion;
@end
@interface PDTestDrag : NSObject<PDDraggingInfo> {
@public
    NSPasteboard *board;
}
@end
@implementation PDTestDrag
- (NSPasteboard *)draggingPasteboard {return board;}
- (unsigned)draggingSourceOperationMask {return 1;}
- (NSPoint)draggingLocation {return NSMakePoint(14,15);}
@end

static _Atomic int completion;
static uint32_t onDrop(void *raw,int32_t phase,double x,double y,NSItemProvider *provider) {
    (void)x;(void)y;
    if (!provider) return 0;
    *(unsigned *)raw |= 1u<<phase;
    if (phase==3) {
        [provider loadDataRepresentationForTypeIdentifier:@"public.utf8-plain-text"
            completionHandler:^(NSData *data,NSError *error) {
                const char payload[]="pd-drop-canary";
                atomic_store(&completion,!error&&[data length]==sizeof(payload)-1&&
                        !memcmp([data bytes],payload,sizeof(payload)-1)?1:-1);
            }];
    }
    return 1;
}
int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        NSPasteboard *board=[NSPasteboard pasteboardWithName:@"PD-test-effect-drop"];
        if(!board)return 1;
        [board declareTypes:[NSArray array] owner:nil];
        PDTestDrag *drag=[[[PDTestDrag alloc] init] autorelease];drag->board=board;
        PDSUIDropView *view=(PDSUIDropView *)pd_sui_drop_create();
        [view setFrame:NSMakeRect(0,0,32,32)];
        unsigned phases=0;
        pd_sui_drop_configure(view,nil,&phases,onDrop);
        if([view draggingEntered:drag] || phases) return 2;
        [board declareTypes:[NSArray arrayWithObject:@"public.utf8-plain-text"] owner:nil];
        if(![board setString:@"pd-drop-canary" forType:@"public.utf8-plain-text"]) return 3;
        if(![view draggingEntered:drag] || ![view draggingUpdated:drag]) return 4;
        [view draggingExited:drag];
        if(phases!=7 || [view prepareForDragOperation:drag]) return 5;
        if(![view draggingEntered:drag] || ![view prepareForDragOperation:drag] ||
           ![view performDragOperation:drag]) return 6;
        for(int i=0;i<30&&!atomic_load(&completion);i++)CFRunLoopRunInMode(kCFRunLoopDefaultMode,0.05,false);
        pd_sui_drop_configure(view,nil,NULL,NULL);
        printf("PD_DROP phases=%u fetched=%d\n",phases,atomic_load(&completion));
        if(phases!=15 || atomic_load(&completion)!=1)return 7;
        puts("PD_NATIVE_PASTEBOARD_DROP_PASS");
        return 0;
    }
}
