#import "menu-interfaces.h"
#import <Foundation/NSString.h>
#import <objc/runtime.h>

static char identifierKey;

static NSString *viewIdentifier(NSViewController *controller, SEL selector)
{
    (void)selector;
    return objc_getAssociatedObject(controller, &identifierKey);
}

static void setViewIdentifier(NSViewController *controller, SEL selector, NSString *identifier)
{
    (void)selector;
    objc_setAssociatedObject(controller, &identifierKey, identifier, OBJC_ASSOCIATION_COPY_NONATOMIC);
}

@interface OpenMacViewControllerIdentifier : NSObject
@end

@implementation OpenMacViewControllerIdentifier
+ (void)load
{
    Class viewController = [NSViewController class];
    SEL read = @selector(identifier);
    SEL write = @selector(setIdentifier:);
    if (class_getInstanceMethod(viewController, read) == NULL &&
        class_getInstanceMethod(viewController, write) == NULL) {
        class_addMethod(viewController, read, (IMP)viewIdentifier, "@@:");
        class_addMethod(viewController, write, (IMP)setViewIdentifier, "v@:@");
    }
}
@end
