#import "../Sources/AppKitDecl.h"
#include <stdint.h>
extern NSView *pd_sui_popover_anchor(void);
extern int32_t pd_sui_show_popover(NSView *,NSView *,double,double,int32_t,double,double,double,double,
                                    void *,void (*)(void *));
extern void pd_sui_close_popover(NSView *);
#include <stdio.h>
extern void *pd_test_display_host(NSView *);
extern void pd_test_close_host(void *);
int main(void) {
    @autoreleasepool {
        NSView *anchor=pd_sui_popover_anchor();
        NSView *popup=[[[NSView alloc] initWithFrame:NSMakeRect(0,0,180,70)] autorelease];
        void *window=pd_test_display_host(anchor);
        if(!window)return 1;
        const int shown=pd_sui_show_popover(anchor,popup,180,70,3,8,5,24,18,NULL,NULL);
        pd_sui_close_popover(anchor);
        printf("PD_POPOVER shown=%d\n",shown);
        pd_test_close_host(window);
        if(!shown)return 2;
        puts("PD_SWIFTUI_NATIVE_POPOVER_PASS");
        return 0;
    }
}
