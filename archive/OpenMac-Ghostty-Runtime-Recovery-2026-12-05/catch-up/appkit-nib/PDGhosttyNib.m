#import <Foundation/NSObject.h>
#import <Foundation/NSBundle.h>
#import <Foundation/NSString.h>
#import <objc/runtime.h>
#include <stdio.h>

static BOOL (*instantiateExternal)(id,SEL,id);
static BOOL (*instantiateOwner)(id,SEL,id,id *);
static id ghosttyDelegateFromNib(id object, SEL command, id coder) {
    (void)command;
    if (!coder || object_getClass(coder) != objc_getClass("NSNibArchiveUnarchiver")) {
        [object release];
        return nil;
    }
    return [object init];
}
static void prepareNibDelegate(void) {
    NSBundle *bundle = [NSBundle mainBundle];
    if (![[bundle bundleIdentifier] isEqualToString:@"com.mitchellh.ghostty"]) return;
    if (![[bundle executablePath] hasSuffix:@"/Ghostty.app/Contents/MacOS/ghostty"]) return;
    Class native = objc_getClass("Ghostty.AppDelegate");
    SEL coding = sel_registerName("initWithCoder:");
    if (!native || class_getInstanceMethod(native, coding)) return;
    if (class_addMethod(native, coding, (IMP)ghosttyDelegateFromNib, "@@:@")) {
        puts("PD_NIB_GHOSTTY_DELEGATE_READY");
    }
}
static BOOL loadExternal(id nib, SEL cmd, id names) {
    prepareNibDelegate();
    return instantiateExternal(nib,cmd,names);
}
static BOOL loadOwner(id nib, SEL cmd, id owner, id *top) {
    prepareNibDelegate();
    return instantiateOwner(nib,cmd,owner,top);
}
@interface PDGhosttyNibCompatibility : NSObject
@end
@implementation PDGhosttyNibCompatibility
+ (void)load {
    Class nib = objc_getClass("NSNib");
    if (!nib) return;
    Method ext = class_getInstanceMethod(nib, sel_registerName("instantiateNibWithExternalNameTable:"));
    Method own = class_getInstanceMethod(nib, sel_registerName("instantiateNibWithOwner:topLevelObjects:"));
    if (ext) instantiateExternal = (void *)method_setImplementation(ext,(IMP)loadExternal);
    if (own) instantiateOwner = (void *)method_setImplementation(own,(IMP)loadOwner);
}
@end
