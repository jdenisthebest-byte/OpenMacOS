#import <Foundation/NSDictionary.h>
#import <Foundation/NSString.h>
#import <Foundation/NSUserDefaults.h>
#import <objc/runtime.h>

@interface NSObject (OpenMacControlMethods)
- (id)cell;
- (NSString *)title;
- (NSString *)userKeyEquivalent;
- (NSInteger)baseWritingDirection;
- (void)setBaseWritingDirection:(NSInteger)direction;
- (void)setNeedsDisplay:(BOOL)flag;
@end

static char identifierKey;

static NSString *identifier(id item, SEL command)
{
    (void)command;
    return objc_getAssociatedObject(item, &identifierKey);
}

static void setIdentifier(id item, SEL command, NSString *value)
{
    (void)command;
    objc_setAssociatedObject(item, &identifierKey, value, OBJC_ASSOCIATION_COPY_NONATOMIC);
}

static NSString *userKeyEquivalent(id item, SEL command)
{
    (void)command;
    NSString *title = [item title];
    NSDictionary *preferences = [[NSUserDefaults standardUserDefaults] dictionaryForKey:@"NSUserKeyEquivalents"];
    id shortcut = title != nil ? [preferences objectForKey:title] : nil;
    return [shortcut isKindOfClass:[NSString class]] ? shortcut : @"";
}

static NSInteger baseWritingDirection(id field, SEL command)
{
    (void)command;
    id cell = [field cell];
    return cell != nil ? [cell baseWritingDirection] : -1;
}

static void setBaseWritingDirection(id field, SEL command, NSInteger direction)
{
    (void)command;
    [[field cell] setBaseWritingDirection:direction];
    [field setNeedsDisplay:YES];
}

__attribute__((constructor)) static void installAppKitMethods(void)
{
    Class item = objc_getClass("NSMenuItem");
    Class control = objc_getClass("NSControl");
    if (item != Nil) {
        class_addMethod(item, @selector(userKeyEquivalent), (IMP)userKeyEquivalent, "@@:");
        class_addMethod(item, sel_registerName("identifier"), (IMP)identifier, "@@:");
        class_addMethod(item, sel_registerName("setIdentifier:"), (IMP)setIdentifier, "v@:@");
    }
    if (control != Nil) {
        class_addMethod(control, @selector(baseWritingDirection), (IMP)baseWritingDirection, "q@:");
        class_addMethod(control, @selector(setBaseWritingDirection:), (IMP)setBaseWritingDirection, "v@:q");
    }
}
