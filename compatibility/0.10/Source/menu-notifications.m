#import "menu-interfaces.h"
#import <Foundation/NSDictionary.h>
#import <Foundation/NSNotification.h>
#import <Foundation/NSString.h>
#import <Foundation/NSValue.h>
#import <objc/runtime.h>

NSString * const NSMenuDidChangeItemNotification = @"NSMenuDidChangeItemNotification";
NSString * const NSHiddenBinding = @"hidden";

static void (*previousItemChanged)(NSMenu *, SEL, NSMenuItem *);

static void notifyItemChanged(NSMenu *menu, SEL selector, NSMenuItem *item)
{
    previousItemChanged(menu, selector, item);
    NSInteger index = [menu indexOfItem:item];
    if (index >= 0) {
        [[NSNotificationCenter defaultCenter]
            postNotificationName:NSMenuDidChangeItemNotification
                          object:menu
                        userInfo:@{@"NSMenuItemIndex": @(index)}];
    }
}

@interface OpenMacMenuNotifications : NSObject
@end

@implementation OpenMacMenuNotifications
+ (void)load
{
    Method method = class_getInstanceMethod([NSMenu class], @selector(itemChanged:));
    if (method != NULL) {
        previousItemChanged = (void (*)(NSMenu *, SEL, NSMenuItem *))method_getImplementation(method);
        method_setImplementation(method, (IMP)notifyItemChanged);
    }
}
@end
