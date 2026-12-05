#import "NativeEffectsDecl.h"
#import <AppKit/NSAccessibility.h>
#include <stdint.h>
typedef void (*PDSUIAdjustAction)(void *,int32_t);

@interface PDAccessibilityView:NSView {
@public
    NSView *content;
    NSString *label,*hint,*value;
    uint64_t traits;
    BOOL hidden;
    int32_t behavior;
    void *context;
    PDSUIAdjustAction adjust;
}
- (BOOL)accessibilityPerformIncrement;
- (BOOL)accessibilityPerformDecrement;
@end
@implementation PDAccessibilityView
- (void)dealloc {[label release];[hint release];[value release];[super dealloc];}
- (BOOL)isAccessibilityElement {return !hidden && (behavior!=2 || label || value || traits);}
- (BOOL)accessibilityIsIgnored {return ![self isAccessibilityElement];}
- (NSString *)accessibilityLabel {return hidden?nil:label;}
- (NSString *)accessibilityHelp {return hidden?nil:hint;}
- (NSString *)accessibilityValue {return hidden?nil:value;}
- (NSString *)accessibilityRole {
    if(traits&1)return NSAccessibilityButtonRole;
    if(traits&2)return NSAccessibilityStaticTextRole;
    return NSAccessibilityGroupRole;
}
- (NSArray *)accessibilityChildren {return (!hidden && behavior==2 && content)?[NSArray arrayWithObject:content]:[NSArray array];}
- (NSArray *)accessibilityAttributeNames {
    if(hidden)return [NSArray array];
    return [NSArray arrayWithObjects:NSAccessibilityTitleAttribute,NSAccessibilityHelpAttribute,
        NSAccessibilityValueAttribute,NSAccessibilityRoleAttribute,NSAccessibilityChildrenAttribute,nil];
}
- (id)accessibilityAttributeValue:(NSString *)name {
    if(hidden)return nil;
    if([name isEqualToString:NSAccessibilityTitleAttribute])return label;
    if([name isEqualToString:NSAccessibilityHelpAttribute])return hint;
    if([name isEqualToString:NSAccessibilityValueAttribute])return value;
    if([name isEqualToString:NSAccessibilityRoleAttribute])return [self accessibilityRole];
    if([name isEqualToString:NSAccessibilityChildrenAttribute])return [self accessibilityChildren];
    return nil;
}
- (NSArray *)accessibilityActionNames {
    if(hidden||!adjust||!context)return [NSArray array];
    return [NSArray arrayWithObjects:NSAccessibilityIncrementAction,NSAccessibilityDecrementAction,nil];
}
- (void)accessibilityPerformAction:(NSString *)action {
    if([action isEqualToString:NSAccessibilityIncrementAction]) [self accessibilityPerformIncrement];
    if([action isEqualToString:NSAccessibilityDecrementAction]) [self accessibilityPerformDecrement];
}
- (BOOL)accessibilityPerformIncrement {
    if(hidden||!adjust||!context)return NO;
    adjust(context,1);return YES;
}
- (BOOL)accessibilityPerformDecrement {
    if(hidden||!adjust||!context)return NO;
    adjust(context,-1);return YES;
}
@end
NSView *pd_sui_accessibility_create(void) {return [[[PDAccessibilityView alloc] initWithFrame:NSZeroRect] autorelease];}
void pd_sui_accessibility_content(NSView *view,NSView *child) {
    PDAccessibilityView *v=(PDAccessibilityView *)view;
    if(v->content==child)return;
    [v->content removeFromSuperview];v->content=child;
    if(child){[view addSubview:child];[child setFrame:[view bounds]];
        [child setAutoresizingMask:NSViewWidthSizable|NSViewHeightSizable];}
}
void pd_sui_accessibility_style(NSView *view,const char *label,const char *help,const char *value,
                                 uint64_t traits,int32_t hidden,int32_t behavior,void *context,PDSUIAdjustAction callback) {
    PDAccessibilityView *v=(PDAccessibilityView *)view;
    [v->label release];v->label=label?[[NSString alloc] initWithUTF8String:label]:nil;
    [v->hint release];v->hint=help?[[NSString alloc] initWithUTF8String:help]:nil;
    [v->value release];v->value=value?[[NSString alloc] initWithUTF8String:value]:nil;
    v->traits=traits;v->hidden=hidden!=0;v->behavior=behavior;v->context=context;v->adjust=callback;
}
const char *pd_sui_accessibility_test(NSView *view,int32_t property) {
    if(![view isKindOfClass:[PDAccessibilityView class]])return NULL;
    PDAccessibilityView *v=(PDAccessibilityView *)view;
    if(![v isAccessibilityElement])return NULL;
    switch(property) {
        case 0:return [[v accessibilityLabel] UTF8String];
        case 1:return [[v accessibilityHelp] UTF8String];
        case 2:return [[v accessibilityValue] UTF8String];
        case 3:return [[v accessibilityRole] UTF8String];
        default:return NULL;
    }
}
int32_t pd_sui_accessibility_test_adjust(NSView *view,int32_t direction) {
    if(![view isKindOfClass:[PDAccessibilityView class]])return 0;
    return direction>0?[(PDAccessibilityView *)view accessibilityPerformIncrement]:
                       [(PDAccessibilityView *)view accessibilityPerformDecrement];
}
