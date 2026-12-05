#import <Foundation/NSObject.h>
#import <Foundation/NSMapTable.h>
#include <stdio.h>
@interface NSMapTable (PDMethods)
+ (id)weakToWeakObjectsMapTable;
- (id)objectForKey:(id)key;
- (void)setObject:(id)object forKey:(id)key;
- (NSUInteger)count;
@end
int main(void) {
    @autoreleasepool {
        NSMapTable *table=[NSMapTable weakToWeakObjectsMapTable];
        NSObject *key=[NSObject new], *value=[NSObject new];
        [table setObject:value forKey:key];
        if ([table count]!=1 || [table objectForKey:key]!=value) return 1;
        // The lookup has an autoreleased temporary ownership.
        @autoreleasepool {
            NSObject *otherKey=[NSObject new], *otherValue=[NSObject new];
            [table setObject:otherValue forKey:otherKey];
            [otherValue release];
            if ([table objectForKey:otherKey] || [table count]!=1) return 2;
            [otherKey release];
        }
        [key release];
        if ([table count]!=0) return 3;
        [value release];
    }
    puts("PD_WEAK_MAP_ZEROING_PASS");
    return 0;
}
