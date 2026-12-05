#import <Foundation/NSAttributedString.h>
#import <Foundation/NSObject.h>
#import <Foundation/NSString.h>
#import <objc/runtime.h>

extern id objc_initWeak(id *, id);
extern void objc_destroyWeak(id *);
extern id objc_loadWeakRetained(id *);

@interface NSObject (WindowTitle)
- (NSString *)title;
@end

@interface NSWindowTab : NSObject
- (instancetype)initWithWindow:(id)window;
@property(copy) NSString *title;
@property(copy) NSString *toolTip;
@property(copy) NSAttributedString *attributedTitle;
@property(retain) id accessoryView;
@end

@implementation NSWindowTab {
    id _window;
    NSString *_title;
    NSString *_toolTip;
}
@synthesize attributedTitle = _attributedTitle;
@synthesize accessoryView = _accessoryView;

- (instancetype)initWithWindow:(id)window
{
    if ((self = [super init])) {
        objc_initWeak(&_window, window);
    }
    return self;
}

- (NSString *)title
{
    if (_title != nil) {
        return _title;
    }
    id window = objc_loadWeakRetained(&_window);
    NSString *title = [[window title] copy];
    [window release];
    return title != nil ? [title autorelease] : @"";
}

- (void)setTitle:(NSString *)title
{
    NSString *copy = [title copy];
    [_title release];
    _title = copy;
}

- (NSString *)toolTip
{
    return _toolTip != nil ? _toolTip : [self title];
}

- (void)setToolTip:(NSString *)toolTip
{
    NSString *copy = [toolTip copy];
    [_toolTip release];
    _toolTip = copy;
}

- (void)dealloc
{
    objc_destroyWeak(&_window);
    [_title release];
    [_toolTip release];
    [_attributedTitle release];
    [_accessoryView release];
    [super dealloc];
}
@end

static char windowTabKey;

static id getWindowTab(id window, SEL selector)
{
    (void)selector;
    id tab = objc_getAssociatedObject(window, &windowTabKey);
    if (tab == nil) {
        tab = [[NSWindowTab alloc] initWithWindow:window];
        objc_setAssociatedObject(window, &windowTabKey, tab, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [tab release];
    }
    return tab;
}

@interface OpenMacWindowTabSupport : NSObject
@end

@implementation OpenMacWindowTabSupport
+ (void)load
{
    Class windowClass = objc_getClass("NSWindow");
    if (windowClass != Nil) {
        class_addMethod(windowClass, sel_registerName("tab"), (IMP)getWindowTab, "@@:");
    }
}
@end
