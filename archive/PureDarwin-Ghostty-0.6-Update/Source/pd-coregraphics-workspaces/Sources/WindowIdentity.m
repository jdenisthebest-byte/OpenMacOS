#import "../../pd-appkit-scroll/Sources/WindowTabs.h"
#include <objc/runtime.h>
#include <stdlib.h>
#include <string.h>

extern intptr_t PDNormalizeWindowNumber(intptr_t raw);
static NSInteger (*prior)(NSWindow *,SEL);
static NSInteger publicWindowNumber(NSWindow *window,SEL selector) {
    return (NSInteger)PDNormalizeWindowNumber(prior(window,selector));
}

@implementation NSWindow (PDSignedWindowToken)
+ (void)load {
    SEL name=sel_registerName("windowNumber");
    Method met=class_getInstanceMethod(self,name);
    if(!met || method_getNumberOfArguments(met)!=2) return;
    char *type=method_copyReturnType(met);
    BOOL compatible=type && strcmp(type,@encode(NSInteger))==0;
    free(type);
    if (compatible) prior=(NSInteger (*)(NSWindow *,SEL))method_setImplementation(met,(IMP)publicWindowNumber);
}
@end
