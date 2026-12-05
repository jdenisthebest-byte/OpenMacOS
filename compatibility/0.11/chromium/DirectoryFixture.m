#import "LocalOpenDirectory.h"
#import <Foundation/NSAutoreleasePool.h>
#include <pwd.h>
#include <stdio.h>
#include <unistd.h>

int main(void)
{
    NSAutoreleasePool *pool = [NSAutoreleasePool new];
    struct passwd *account = getpwuid(getuid());
    if (account == NULL) return 1;
    NSString *name = [NSString stringWithUTF8String:account->pw_name];
    NSError *error = nil;
    ODNode *local = [ODNode nodeWithSession:[ODSession defaultSession] type:kODNodeTypeLocalNodes error:&error];
    ODQuery *query = [ODQuery queryWithNode:local forRecordTypes:kODRecordTypeUsers
                                 attribute:kODAttributeTypeRecordName matchType:kODMatchEqualTo queryValues:name
                          returnAttributes:kODAttributeTypeAllAttributes maximumResults:1 error:&error];
    NSArray *records = [query resultsAllowingPartial:NO error:&error];
    ODRecord *record = [records lastObject];
    if ([records count] != 1 || ![[record recordName] isEqualToString:name] ||
        ![[record valuesForAttribute:kODAttributeTypeRecordName error:&error] isEqual:@[name]] || error != nil) return 2;
    if ([record valuesForAttribute:kODAttributeTypeAltSecurityIdentities error:&error] != nil || error == nil) return 3;
    puts("OPENMAC_DIRECTORY_LOOKUP_PASS");
    [pool release];
    return 0;
}
