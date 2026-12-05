#import "PDObjects.h"
#include <CoreFoundation/CFNumber.h>
#include <limits.h>
#include <math.h>
NSNumber *pd_obj_integer(NSInteger n) { return [NSNumber numberWithInteger:n]; }
NSNumber *pd_obj_boolean(int n) { return [NSNumber numberWithBool:n!=0]; }
int pd_obj_int_extract(NSNumber *v,NSInteger *r) {
    if (v==(id)kCFBooleanTrue || v==(id)kCFBooleanFalse) { *r=(v==(id)kCFBooleanTrue); return 1; }
    if (![v isKindOfClass:[NSNumber class]] || ![v respondsToSelector:@selector(objCType)]) return 0;
    const char *t=[v objCType];
    if (!t) return 0;
    switch (*t) {
        case 'C': case 'I': case 'S': case 'L': case 'Q': {
            unsigned long long n=[v unsignedLongLongValue];
            if (n>LONG_MAX) return 0;
            *r=(NSInteger)n;return 1;
        }
        case 'f': case 'd': {
            double n=[v doubleValue];
            if (!isfinite(n) || n < -0x1p63 || n >= 0x1p63 || trunc(n)!=n) return 0;
            *r=(NSInteger)n;return 1;
        }
        case 'B': case 'c': case 'i': case 's': case 'l': case 'q':
            *r=[v integerValue];return 1;
    }
    return 0;
}
NSDictionary *pd_obj_dict(void) { return [NSMutableDictionary dictionary]; }
int pd_obj_set_entry(NSDictionary *d,id key,id value) {
    if (![key isKindOfClass:[NSString class]] && ![key isKindOfClass:[NSNumber class]] &&
        ![key respondsToSelector:@selector(copyWithZone:)]) return 0;
    [(NSMutableDictionary *)d setObject:value forKey:key]; return 1;
}
NSSet *pd_obj_set(void) { return [NSMutableSet set]; }
void pd_obj_set_add(NSSet *s,id item) { [(NSMutableSet *)s addObject:item]; }
NSArray *pd_obj_set_items(NSSet *s) { return [s allObjects]; }
