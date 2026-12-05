#import <Foundation/NSObject.h>
#import <Foundation/NSBundle.h>
#import <Foundation/NSString.h>
#import <Foundation/NSNotification.h>
#import <Foundation/NSArray.h>
#import <objc/runtime.h>
#include <stdio.h>
#import <objc/message.h>

static BOOL (*instantiateExternal)(id,SEL,id);
static BOOL (*instantiateOwner)(id,SEL,id,id *);
static void (*runApplication)(id,SEL);
static void (*finishLaunching)(id,SEL);
static id nibDelegate;
@interface NSObject (PDNativeLaunch)
- (id)delegate;
- (void)setDelegate:(id)delegate;
- (BOOL)isActive;
- (NSArray *)windows;
- (void)activateIgnoringOtherApps:(BOOL)flag;
@end
static BOOL isGhostty(void) {
    NSBundle *bundle = [NSBundle mainBundle];
    return [[bundle bundleIdentifier] isEqualToString:@"com.mitchellh.ghostty"] &&
           [[bundle executablePath] hasSuffix:@"/Ghostty.app/Contents/MacOS/ghostty"];
}
static BOOL pdSetWorkspaceIcon(id workspace, SEL method, id icon, NSString *path, NSUInteger options) {
    (void)workspace; (void)method; (void)options;
    // Offer only a transient icon update for this running app, never an on-disk
    // file attribute change or an icon change for another application.
    if (!isGhostty() || !path || ![path isEqualToString:[[NSBundle mainBundle] bundlePath]]) return NO;
    Class imageClass = objc_getClass("NSImage");
    if (icon && (!imageClass || ![icon isKindOfClass:imageClass])) return NO;
    Class appClass = objc_getClass("NSApplication");
    SEL shared = sel_registerName("sharedApplication");
    SEL setter = sel_registerName("setApplicationIconImage:");
    if (!appClass || !class_respondsToSelector(object_getClass((id)appClass),shared)
        || !class_respondsToSelector(appClass,setter)) return NO;
    id app = ((id (*)(id,SEL))objc_msgSend)((id)appClass,shared);
    if (!app) return NO;
    ((void (*)(id,SEL,id))objc_msgSend)(app,setter,icon);
    return YES;
}
static void pdRun(id app, SEL command) {
    if (isGhostty()) {
        id delegate = [app delegate];
        printf("PD_GHOSTTY_APPKIT_BEFORE_RUN delegate=%s\n",delegate?object_getClassName(delegate):"nil");
        if (!delegate && nibDelegate) {
            [app setDelegate:nibDelegate];
            puts("PD_GHOSTTY_NIB_CONNECTED_DELEGATE");
        }
        fflush(NULL);
    }
    runApplication(app,command);
}
static void pdFinish(id app, SEL command) {
    const BOOL trace = isGhostty();
    if (trace) { puts("PD_GHOSTTY_APPKIT_FINISH_ENTER"); fflush(NULL); }
    finishLaunching(app,command);
    if (trace) {
        id delegate = [app delegate];
        printf("PD_GHOSTTY_APPKIT_FINISH_DONE delegate=%s active=%d windows=%lu\n",
               delegate?object_getClassName(delegate):"nil",[app isActive],(unsigned long)[[app windows] count]);
        fflush(NULL);
    }
}
static id ghosttyDelegateFromNib(id object, SEL command, id coder) {
    (void)command;
    Class archive = objc_getClass("NSNibArchiveUnarchiver");
    Class pureDarwinArchive = objc_getClass("PDNibArchiveUnarchiver");
    const char *actual = coder?object_getClassName(coder):"nil";
    printf("PD_GHOSTTY_NIB_CODER type=%s archive=%s\n",actual,archive?class_getName(archive):"nil"); fflush(NULL);
    // PureDarwin's native AppKit uses a parallel archive reader for NIBArchive.
    // Neither arbitrary NSCoder implementations nor databased keyed archives are accepted.
    if (!coder || (object_getClass(coder) != pureDarwinArchive && object_getClass(coder) != archive)) {
        [object release];
        return nil;
    }
    id initialized = [object init];
    if (initialized) {puts("PD_GHOSTTY_NIB_REAL_DELEGATE_INITIALIZED");fflush(NULL);}
    if (!nibDelegate && initialized) nibDelegate = [initialized retain];
    return initialized;
}
static void prepareNibDelegate(void) {
    if (!isGhostty()) return;
    Class native = objc_getClass("_TtC7Ghostty11AppDelegate");
    if (!native) native = objc_getClass("Ghostty.AppDelegate");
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
    BOOL ok = instantiateOwner(nib,cmd,owner,top);
    if (isGhostty()) {printf("PD_GHOSTTY_NIB_INSTANTIATE ok=%d owner=%s\n",ok,owner?object_getClassName(owner):"nil");fflush(NULL);}
    return ok;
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
    Class app = objc_getClass("NSApplication");
    Method run = class_getInstanceMethod(app, sel_registerName("run"));
    if (run) runApplication = (void *)method_setImplementation(run,(IMP)pdRun);
    Method finish = class_getInstanceMethod(app, sel_registerName("finishLaunching"));
    if (finish) finishLaunching = (void *)method_setImplementation(finish,(IMP)pdFinish);
    Class workspace = objc_getClass("NSWorkspace");
    if (workspace) class_addMethod(workspace,sel_registerName("setIcon:forFile:options:"),(IMP)pdSetWorkspaceIcon,"c@:@@Q");
}
@end
