#import "../../pd-appkit-scroll/Sources/WindowTabs.h"
#import "../../pd-appkit-scroll/Sources/ScrollDecl.h"
#include "../Sources/WorkspaceBridge.h"
#include <CoreFoundation/CFNumber.h>
#include <CoreGraphics/CGError.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
extern int pd_setenv(const char *,const char *,int) __asm("_setenv");

@interface NSWindow (PDWorkspaceProof)
- (NSInteger)windowNumber;
- (void)setReleasedWhenClosed:(BOOL)value;
@end

static CFArrayRef ids(int64_t value) {
    CFNumberRef num=CFNumberCreate(NULL,kCFNumberSInt64Type,&value);
    const void *item=num;
    CFArrayRef out=CFArrayCreate(NULL,&item,1,&kCFTypeArrayCallBacks);
    CFRelease(num);
    return out;
}
static bool same(int cid,uint32_t mask,int64_t window,size_t expected) {
    CFArrayRef args=ids(window);
    CFArrayRef out=CGSCopySpacesForWindows(cid,mask,args);
    CFRelease(args);
    if (!out) return false;
    CFIndex n=CFArrayGetCount(out);
    int64_t found=0;
    if(n==1) CFNumberGetValue(CFArrayGetValueAtIndex(out,0),kCFNumberSInt64Type,&found);
    CFRelease(out);
    return expected ? n==1 && (size_t)found==expected : n==0;
}

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        NSWindow *a=[[NSWindow alloc] initWithContentRect:NSMakeRect(50,50,260,180) styleMask:3 backing:2 defer:NO];
        NSWindow *b=[[NSWindow alloc] initWithContentRect:NSMakeRect(60,60,280,190) styleMask:3 backing:2 defer:NO];
        [a setReleasedWhenClosed:NO];
        [b setReleasedWhenClosed:NO];
        [a makeKeyAndOrderFront:nil]; [b makeKeyAndOrderFront:nil];
        int connection=CGSMainConnectionID();
        size_t desktop=CGSGetActiveSpace(connection);
        int64_t first=a.windowNumber, second=b.windowNumber;
        fprintf(stderr,"Workspace test: cid=%d desktop=%zu first=%lld second=%lld\n",connection,desktop,first,second);
        if(!desktop || first<=0 || second<=0 || first==second) return 2;
        if (CGSSpaceGetType(connection,desktop)!=0 || CGSGetActiveSpace(connection^1)!=0 ||
            CGSSpaceGetType(connection,0)!=UINT32_MAX) return 3;
        if (!same(connection,7,first,desktop) || !same(connection,7|(1u<<16),second,desktop) ||
            !same(connection,2,first,0) || !same(connection,7,INT32_MAX,0)) return 4;
        [b orderOut:nil];
        if (!same(connection,7|(1u<<16),second,0)) return 5;
        uintptr_t token=CGSDefaultConnectionForThread();
        if(CGSSetWindowBackgroundBlurRadius(token^1u,(size_t)first,8)!=kCGErrorIllegalArgument ||
           CGSSetWindowBackgroundBlurRadius(token,INT32_MAX,8)!=kCGErrorIllegalArgument ||
           CGSSetWindowBackgroundBlurRadius(token,(size_t)first,-1)!=kCGErrorIllegalArgument ||
           CGSSetWindowBackgroundBlurRadius(token,(size_t)first,10)!=kCGErrorSuccess ||
           CGSSetWindowBackgroundBlurRadius(token,(size_t)first,0)!=kCGErrorSuccess) return 6;
        [b close];
        if (!same(connection,7,second,0)) return 7;
        [a close];
        if (pd_setenv("XDG_CURRENT_DESKTOP","not-Argon",1)!=0 || CGSGetActiveSpace(connection)!=0) return 8;
        puts("PD_WORKSPACE_WINDOWSERVER_PASS real windows, visible-only filtering, unknown/closed rejection, single live desktop");
        puts("PD_WORKSPACE_BLUR_RPC_PASS accepted native enable/disable requests, invalid request rejected");
    }
}
