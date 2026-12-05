// App-local action descriptors for PureDarwin. This does not replace the
// stock notification authorization, delivery, or remote push behavior.
#import "NotificationActions.h"
#import <dispatch/dispatch.h>
#import <objc/runtime.h>

static BOOL text(id item) { return [item isKindOfClass:[NSString class]] && [item length]>0; }

@implementation UNNotificationAction
+ (instancetype)actionWithIdentifier:(NSString *)identifier title:(NSString *)title options:(NSUInteger)options {
    if (!text(identifier) || !text(title)) return nil;
    UNNotificationAction *a=[[self alloc] init];
    a->_identifier=[identifier copy];
    a->_title=[title copy];
    a->_options=options;
    return a;
}
- (id)copyWithZone:(NSZone *)zone { (void)zone; return self; }
@end

@implementation UNNotificationCategory
+ (instancetype)categoryWithIdentifier:(NSString *)identifier actions:(NSArray<UNNotificationAction *> *)actions
                    intentIdentifiers:(NSArray<NSString *> *)intents options:(NSUInteger)options {
    if (!text(identifier) || ![actions isKindOfClass:[NSArray class]] || ![intents isKindOfClass:[NSArray class]]) return nil;
    NSMutableSet *seen=[NSMutableSet new];
    for (UNNotificationAction *action in actions) {
        if (![action isKindOfClass:[UNNotificationAction class]] || !text(action.identifier) ||
            [seen containsObject:action.identifier]) return nil;
        [seen addObject:action.identifier];
    }
    NSMutableArray *captured=[NSMutableArray new];
    for (NSString *intent in intents) {
        if (!text(intent)) return nil;
        [captured addObject:[intent copy]];
    }
    UNNotificationCategory *c=[[self alloc] init];
    c->_identifier=[identifier copy];
    c->_actions=[actions copy];
    c->_intentIdentifiers=[captured copy];
    c->_options=options;
    return c;
}
- (id)copyWithZone:(NSZone *)zone { (void)zone; return self; }
@end

static char configuredCategories;
static void setLocalCategories(UNUserNotificationCenter *center,SEL selector,NSSet *categories) {
    (void)selector;
    if (![categories isKindOfClass:[NSSet class]]) return;
    NSMutableSet *names=[NSMutableSet new];
    for (UNNotificationCategory *category in categories) {
        if (![category isKindOfClass:[UNNotificationCategory class]] || !text(category.identifier) ||
            [names containsObject:category.identifier]) return;
        [names addObject:category.identifier];
    }
    objc_setAssociatedObject(center,&configuredCategories,[categories copy],OBJC_ASSOCIATION_RETAIN);
}
@implementation UNUserNotificationCenter (PDLocalCategories)
+ (void)load {
    SEL selector=@selector(setNotificationCategories:);
    Method method=class_getInstanceMethod(self,selector);
    if (!method) {
        class_addMethod(self,selector,(IMP)setLocalCategories,"v@:@");
        return;
    }
    if (method_getNumberOfArguments(method)==3) method_setImplementation(method,(IMP)setLocalCategories);
}
- (void)getNotificationCategoriesWithCompletionHandler:(void (^)(NSSet *))completion {
    if (!completion) return;
    NSSet *snapshot=objc_getAssociatedObject(self,&configuredCategories) ?: [NSSet set];
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT,0),^{ completion(snapshot); });
}
@end
