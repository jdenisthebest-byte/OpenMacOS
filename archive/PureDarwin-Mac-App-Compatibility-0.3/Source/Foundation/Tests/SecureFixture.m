#import "../AttributedPort/PDCoding.h"
#import <Foundation/NSDictionary.h>
#import <Foundation/NSString.h>
#import <Foundation/NSData.h>
#import <Foundation/NSNumber.h>
#import <Foundation/NSDate.h>
#include <CoreFoundation/CFPropertyList.h>
#include <stdio.h>

@interface PDTestDecision : NSObject <NSSecureCoding> {
@public BOOL decision; NSDate *expiry;
}
@end
static unsigned decodeCount;
@implementation PDTestDecision
+ (BOOL)supportsSecureCoding {return YES;}
- (id)initWithCoder:(NSCoder *)coder {
    ++decodeCount;
    if ((self=[super init])) {
        decision=[coder decodeBoolForKey:@"result"];
        expiry=[pd_decode_secure_leaf(coder,[NSDate class],"expiry") retain];
        if (!expiry) { [self release]; return nil; }
    }
    return self;
}
- (void)encodeWithCoder:(NSCoder *)coder {
    [coder encodeBool:decision forKey:@"result"];
    [coder encodeObject:expiry forKey:@"expiry"];
}
- (void)dealloc { [expiry release]; [super dealloc]; }
@end

@interface PDTestOther : PDTestDecision @end
@implementation PDTestOther @end

static NSData *toData(NSDictionary *root) {
    return [(NSData *)CFPropertyListCreateData(NULL,(CFPropertyListRef)root,kCFPropertyListBinaryFormat_v1_0,0,NULL) autorelease];
}
static NSData *record(NSString *cls, id flag, id date) {
    if (!flag || !date) return nil;
    NSDictionary *fields=[NSDictionary dictionaryWithObjectsAndKeys:flag,@"result",date,@"expiry",nil];
    return toData([NSDictionary dictionaryWithObjectsAndKeys:@"object",@"$type",cls,@"$class",fields,@"$values",nil]);
}
int pd_test_secure_native(void) {
    NSDate *date=[NSDate dateWithTimeIntervalSinceReferenceDate:1234.25];
    PDTestDecision *allow=[[[PDTestDecision alloc] init] autorelease]; allow->decision=YES;allow->expiry=[date retain];
    NSData *stock=[NSKeyedArchiver archivedDataWithRootObject:allow requiringSecureCoding:YES error:NULL];
    if (!stock) return 1;
    PDTestDecision *test=pd_unarchive_secure_root(stock,[PDTestDecision class]);
    if (!test || !test->decision || [test->expiry timeIntervalSinceReferenceDate]!=1234.25) return 2;
    PDTestDecision *deny=pd_unarchive_secure_root(record(@"PDTestDecision",[NSNumber numberWithBool:NO],date),[PDTestDecision class]);
    if (!deny || deny->decision) return 3;
    unsigned snapshot=decodeCount;
    if (pd_unarchive_secure_root(record(@"PDTestOther",[NSNumber numberWithBool:YES],date),[PDTestDecision class]) || decodeCount!=snapshot) return 4;
    if (pd_unarchive_secure_root(stock,[PDTestOther class]) || decodeCount!=snapshot) return 5;
    NSDictionary *nested=[NSDictionary dictionaryWithObjectsAndKeys:@"object",@"$type",@"PDTestOther",@"$class",nil];
    if (pd_unarchive_secure_root(record(@"PDTestDecision",[NSNumber numberWithBool:YES],nested),[PDTestDecision class]) || decodeCount!=snapshot) return 6;
    if (pd_unarchive_secure_root(record(@"PDTestDecision",[NSNumber numberWithInt:1],date),[PDTestDecision class])) return 7;
    if (pd_unarchive_secure_root(record(@"PDTestDecision",[NSNumber numberWithBool:YES],@"not a date"),[PDTestDecision class])) return 8;
    if (pd_unarchive_secure_root([NSData dataWithBytes:"bad-input" length:9],[PDTestDecision class])) return 9;
    return 0;
}
