#import <Foundation/NSDictionary.h>
#import <Foundation/NSAutoreleasePool.h>
#import <Foundation/NSString.h>
#import <Foundation/NSUserDefaults.h>
#include <stdio.h>

@interface NSMenuItem : NSObject
- (instancetype)initWithTitle:(NSString *)title action:(SEL)action keyEquivalent:(NSString *)key;
- (NSString *)userKeyEquivalent;
- (NSString *)identifier;
- (void)setIdentifier:(NSString *)identifier;
@end

int main(void)
{
    NSAutoreleasePool *pool = [NSAutoreleasePool new];
    NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:@"OpenMac Menu Fixture" action:NULL keyEquivalent:@"m"];
    int result = 1;
    if ([[item userKeyEquivalent] length] == 0) {
        [[NSUserDefaults standardUserDefaults] registerDefaults:
            @{@"NSUserKeyEquivalents": @{@"OpenMac Menu Fixture": @"@$f"}}];
        if ([[item userKeyEquivalent] isEqualToString:@"@$f"]) {
            NSMutableString *identifier = [NSMutableString stringWithString:@"fixture"];
            [item setIdentifier:identifier];
            [identifier appendString:@"-edited"];
            if ([[item identifier] isEqualToString:@"fixture"]) {
                [item setIdentifier:nil];
                if ([item identifier] == nil) {
                    puts("OPENMAC_MENU_PREFERENCES_PASS");
                    result = 0;
                }
            }
        }
    }
    [item release];
    [pool release];
    return result;
}
