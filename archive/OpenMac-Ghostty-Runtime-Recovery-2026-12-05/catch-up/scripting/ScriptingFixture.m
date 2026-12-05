#import "PDScripting.h"
#include <stdio.h>
@interface PDEcho : NSScriptCommand
@end
@implementation PDEcho
- (id)performDefaultImplementation {
    return [self.evaluatedArguments objectForKey:self.directParameter];
}
@end
int main(void) {
    @autoreleasepool {
        PDEcho *cmd = [[[PDEcho alloc] initWithCommandDescription:nil] autorelease];
        cmd.arguments = @{@"greeting": @"OpenMac"};
        cmd.directParameter = @"greeting";
        if (![[cmd executeCommand] isEqual:@"OpenMac"]) return 1;
        cmd.scriptErrorNumber = 1;
        if ([cmd executeCommand]) return 2;
        NSDictionary *target = @{@"uniqueID": @"second"};
        NSDictionary *parent = @{@"windows": @[@{@"uniqueID": @"first"}, target]};
        NSScriptClassDescription *desc = [NSScriptClassDescription classDescriptionForClass:[NSDictionary class]];
        NSUniqueIDSpecifier *specifier = [[[NSUniqueIDSpecifier alloc] initWithContainerClassDescription:desc
                                                    containerSpecifier:nil key:@"windows" uniqueID:@"second"] autorelease];
        if ([specifier objectsByEvaluatingWithContainers:parent] != target) return 3;
        specifier.uniqueID = @"missing";
        if ([specifier objectsByEvaluatingWithContainers:parent]) return 4;
        cmd.receiversSpecifier = specifier;
        cmd.scriptErrorNumber = 0;
        if ([cmd executeCommand]) return 5;
    }
    puts("PD_SCRIPTING_LOCAL_PASS");
}
