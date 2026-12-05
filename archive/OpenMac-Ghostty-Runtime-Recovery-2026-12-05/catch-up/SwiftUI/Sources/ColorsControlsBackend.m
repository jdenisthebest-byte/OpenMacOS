#import "NativeEffectsDecl.h"
#include <stdint.h>
#include <math.h>
@interface NSColor (PDColorConversions)
+ (NSColor *)controlAccentColor;
+ (NSColor *)labelColor;
+ (NSColor *)secondaryLabelColor;
+ (NSColor *)colorWithCalibratedRed:(CGFloat)r green:(CGFloat)g blue:(CGFloat)b alpha:(CGFloat)a;
- (NSColor *)colorUsingColorSpaceName:(NSString *)name;
- (void)getRed:(CGFloat *)red green:(CGFloat *)green blue:(CGFloat *)blue alpha:(CGFloat *)alpha;
@end
extern NSString *const NSCalibratedRGBColorSpace;
int32_t pd_sui_native_color(NSColor *color,double *rgba) {
    NSColor *rgb=[color colorUsingColorSpaceName:NSCalibratedRGBColorSpace];
    if(!rgb || !rgba)return 0;
    CGFloat r=0,g=0,b=0,a=1;
    [rgb getRed:&r green:&g blue:&b alpha:&a];
    rgba[0]=r;rgba[1]=g;rgba[2]=b;rgba[3]=a;return 1;
}
NSColor *pd_sui_system_color(int32_t role) {
    NSColor *value=role==0?[NSColor controlAccentColor]:role==2?[NSColor secondaryLabelColor]:[NSColor labelColor];
    return value ?: [NSColor colorWithCalibratedRed:0 green:0 blue:0 alpha:1];
}
typedef void (*PDSUIToggleAction)(void *,int32_t);
@interface NSButton (PDSUISwitch)
- (void)setTitle:(NSString *)title;
- (void)setButtonType:(NSUInteger)type;
- (void)setState:(NSInteger)state;
- (NSInteger)state;
@end
@interface PDSUIToggle:NSButton {
@public
    void *context;
    PDSUIToggleAction changed;
}
- (void)stateChanged:(id)sender;
@end
@implementation PDSUIToggle
- (void)stateChanged:(id)sender {
    (void)sender;
    if(changed && context)changed(context,[self state]>0);
}
@end
NSView *pd_sui_toggle_create(void) {
    PDSUIToggle *button=[[[PDSUIToggle alloc] initWithFrame:NSMakeRect(0,0,100,24)] autorelease];
    [button setButtonType:3]; [button setTarget:button];[button setAction:@selector(stateChanged:)];
    return button;
}
void pd_sui_toggle_configure(NSView *view,const char *label,int32_t on,void *context,PDSUIToggleAction action) {
    PDSUIToggle *button=(PDSUIToggle *)view;
    button->context=context;button->changed=action;
    [button setTitle:label?[NSString stringWithUTF8String:label]:@""];
    [button setState:on?1:0];
}
double pd_sui_pow(double x,double y) {return pow(x,y);}
