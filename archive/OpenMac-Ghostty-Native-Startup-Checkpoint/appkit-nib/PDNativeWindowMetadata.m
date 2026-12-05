#import <Foundation/NSObject.h>
#import <Foundation/NSString.h>
#import <Foundation/NSAttributedString.h>
#import <objc/runtime.h>
extern id objc_initWeak(id *,id);
extern void objc_destroyWeak(id *);
extern id objc_loadWeakRetained(id *);

@interface NSObject (PDWindowHistoric)
- (NSString *)title;
@end
@interface PDNativeWindowTab:NSObject
- (instancetype)initWithWindow:(id)window;
@property(copy) NSString *title;
@property(copy) NSAttributedString *attributedTitle;
@property(copy) NSString *toolTip;
@property(retain) id accessoryView;
@end
@implementation PDNativeWindowTab {
    id _weakWindow;
    NSString *_title;
}
@synthesize attributedTitle=_attributedTitle,toolTip=_toolTip,accessoryView=_accessoryView;
- (instancetype)initWithWindow:(id)window {
    if ((self=[super init])) objc_initWeak(&_weakWindow,window);
    return self;
}
- (void)dealloc {
    objc_destroyWeak(&_weakWindow);
    [_title release];[_attributedTitle release];[_toolTip release];[_accessoryView release];[super dealloc];
}
- (NSString *)title {
    if (_title) return _title;
    id window=objc_loadWeakRetained(&_weakWindow);
    NSString *title=[[window title] copy];
    [window release];
    return title?[title autorelease]:@"";
}
- (void)setTitle:(NSString *)title {
    if (title==_title) return;
    NSString *copy=[title copy];
    [_title release];_title=copy;
}
@end
static char pd_tab_key, pd_identifier_key;
static id pdWindowTab(id object, SEL selector) {
    (void)selector;
    id tab=objc_getAssociatedObject(object,&pd_tab_key);
    if (!tab) {
        tab=[[[PDNativeWindowTab alloc] initWithWindow:object] autorelease];
        objc_setAssociatedObject(object,&pd_tab_key,tab,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    return tab;
}
static id pdControllerIdentifier(id object,SEL sel) {
    (void)sel;return objc_getAssociatedObject(object,&pd_identifier_key);
}
static void pdSetControllerIdentifier(id object,SEL sel,id identifier) {
    (void)sel;objc_setAssociatedObject(object,&pd_identifier_key,identifier,OBJC_ASSOCIATION_COPY_NONATOMIC);
}
@interface PDNativeWindowMetadata:NSObject
@end
@implementation PDNativeWindowMetadata
+ (void)load {
    Class window=objc_getClass("NSWindow");
    if (window) class_addMethod(window,sel_registerName("tab"),(IMP)pdWindowTab,"@@:");
    Class controller=objc_getClass("NSViewController");
    SEL identifier=sel_registerName("identifier"), setIdentifier=sel_registerName("setIdentifier:");
    if (controller && !class_getInstanceMethod(controller,identifier) &&
        !class_getInstanceMethod(controller,setIdentifier)) {
        class_addMethod(controller,identifier,(IMP)pdControllerIdentifier,"@@:");
        class_addMethod(controller,setIdentifier,(IMP)pdSetControllerIdentifier,"v@:@");
    }
}
@end
