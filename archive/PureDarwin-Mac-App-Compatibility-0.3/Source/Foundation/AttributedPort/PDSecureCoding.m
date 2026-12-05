#import "PDCoding.h"
#import <Foundation/NSArray.h>
#import <Foundation/NSData.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSNumber.h>
#include <CoreFoundation/CFPropertyList.h>
#import <Foundation/NSString.h>
#import <objc/runtime.h>
#include <CoreFoundation/CFNumber.h>
#include <math.h>
#include <limits.h>
#include <string.h>

enum { PDArchiveLimit = 1048576, PDFieldLimit = 64 };

@interface PDSecureValueCoder : NSCoder {
@public
    NSDictionary *_fields;
    BOOL _failed;
}
- (id)initWithFields:(NSDictionary *)fields;
@end

@interface NSDate (PDSecureArchive) <NSSecureCoding>
@end
@implementation NSDate (PDSecureArchive)
+ (BOOL)supportsSecureCoding { return YES; }
- (void)encodeWithCoder:(NSCoder *)coder {
    [coder encodeDouble:[self timeIntervalSinceReferenceDate] forKey:@"NS.time"];
}
- (id)initWithCoder:(NSCoder *)coder {
    if (![coder containsValueForKey:@"NS.time"]) { [self release]; return nil; }
    double interval=[coder decodeDoubleForKey:@"NS.time"];
    if (!isfinite(interval)) { [self release]; return nil; }
    return [self initWithTimeIntervalSinceReferenceDate:interval];
}
@end

// The guest's native keyed archiver serializes NSDate as a named record.
// Handle just this known, data-only record without dispatching on archive input.
static NSDate *checkedDateRecord(id raw) {
    if (![raw isKindOfClass:[NSDictionary class]] || [raw count]!=3) return nil;
    id tag=[raw objectForKey:@"$type"], name=[raw objectForKey:@"$class"], fields=[raw objectForKey:@"$values"];
    if (![tag isKindOfClass:[NSString class]] || ![tag isEqualToString:@"object"] ||
        ![name isKindOfClass:[NSString class]] || ![name isEqualToString:@"NSDate"] ||
        ![fields isKindOfClass:[NSDictionary class]] || [fields count]!=1) return nil;
    id encoded=[fields objectForKey:@"NS.time"];
    if (!encoded || CFGetTypeID((CFTypeRef)encoded)!=CFNumberGetTypeID()) return nil;
    double interval=0;
    if (!CFNumberGetValue((CFNumberRef)encoded,kCFNumberFloat64Type,&interval) || !isfinite(interval)) return nil;
    return [NSDate dateWithTimeIntervalSinceReferenceDate:interval];
}

static id checkedLeaf(id item,Class expected) {
    /* The plist reader alone materializes these immutable built-in types.
       There is no class name lookup and no initWithCoder: for a leaf. */
    if (expected != [NSDate class] && expected != [NSData class] &&
        expected != [NSString class] && expected != [NSNumber class]) return nil;
    if (![item isKindOfClass:expected]) return expected==[NSDate class] ? checkedDateRecord(item) : nil;
    if (expected==[NSDate class] && !isfinite([item timeIntervalSinceReferenceDate])) return nil;
    return item;
}

static id valueForKey(NSCoder *coder,NSString *key, PDSecureValueCoder **guard) {
    *guard=nil;
    if ([coder isKindOfClass:[PDSecureValueCoder class]]) {
        *guard=(PDSecureValueCoder *)coder;
        return [(*guard)->_fields objectForKey:key];
    }
    if ([coder isKindOfClass:[NSKeyedUnarchiver class]]) {
        NSKeyedUnarchiver *archive=(NSKeyedUnarchiver *)coder;
        id container=[archive->_containers lastObject] ?: archive->_root;
        if ([container isKindOfClass:[NSDictionary class]]) return [container objectForKey:key];
    }
    return nil;
}

id pd_decode_secure_leaf(NSCoder *coder,Class expected,const char *key) {
    PDSecureValueCoder *guard=nil;
    id raw=valueForKey(coder,[NSString stringWithUTF8String:key],&guard);
    id result=checkedLeaf(raw,expected);
    if (guard && raw && !result) guard->_failed=YES;
    return result;
}

@implementation PDSecureValueCoder
- (id)initWithFields:(NSDictionary *)fields {
    if ((self=[super init])) _fields=[fields retain];
    return self;
}
- (void)dealloc { [_fields release]; [super dealloc]; }
- (BOOL)allowsKeyedCoding { return YES; }
- (BOOL)requiresSecureCoding { return YES; }
- (BOOL)containsValueForKey:(NSString *)key { return [_fields objectForKey:key]!=nil; }
- (BOOL)decodeBoolForKey:(NSString *)key {
    id v=[_fields objectForKey:key];
    if (v != (id)kCFBooleanFalse && v != (id)kCFBooleanTrue) { _failed=YES; return NO; }
    return v==(id)kCFBooleanTrue;
}
- (int64_t)decodeInt64ForKey:(NSString *)key {
    id raw=[_fields objectForKey:key];
    int64_t value=0;
    if (!raw || CFGetTypeID((CFTypeRef)raw)!=CFNumberGetTypeID() ||
        CFNumberIsFloatType((CFNumberRef)raw) ||
        !CFNumberGetValue((CFNumberRef)raw,kCFNumberSInt64Type,&value)) {
        _failed=YES;
        return 0;
    }
    return value;
}
- (NSInteger)decodeIntegerForKey:(NSString *)key { return (NSInteger)[self decodeInt64ForKey:key]; }
- (int32_t)decodeInt32ForKey:(NSString *)key {
    int64_t value=[self decodeInt64ForKey:key];
    if (value<INT32_MIN || value>INT32_MAX) { _failed=YES; return 0; }
    return (int32_t)value;
}
- (int)decodeIntForKey:(NSString *)key { return (int)[self decodeInt32ForKey:key]; }
- (double)decodeDoubleForKey:(NSString *)key {
    id raw=[_fields objectForKey:key];
    double value=0;
    if (!raw || CFGetTypeID((CFTypeRef)raw)!=CFNumberGetTypeID() ||
        !CFNumberGetValue((CFNumberRef)raw,kCFNumberFloat64Type,&value) || !isfinite(value)) {
        _failed=YES;
        return 0;
    }
    return value;
}
- (float)decodeFloatForKey:(NSString *)key {
    double value=[self decodeDoubleForKey:key];
    float narrowed=(float)value;
    if (!isfinite(narrowed)) { _failed=YES;return 0; }
    return narrowed;
}
- (id)decodeObjectOfClass:(Class)cls forKey:(NSString *)key {
    id raw=[_fields objectForKey:key];
    id result=checkedLeaf(raw,cls);
    if (raw && !result) _failed=YES;
    return result;
}
/* Never fall through to the old object-graph decoder. */
- (id)decodeObjectForKey:(NSString *)key { (void)key; _failed=YES; return nil; }
- (id)decodeObject { _failed=YES; return nil; }
- (const uint8_t *)decodeBytesForKey:(NSString *)key returnedLength:(NSUInteger *)length {
    NSData *data=[self decodeObjectOfClass:[NSData class] forKey:key];
    if (length) *length=[data length];
    return [data bytes];
}
@end

id pd_unarchive_secure_root(NSData *data,Class expected) {
    NSUInteger length=[data length];
    if (length<8 || length>PDArchiveLimit || !expected) return nil;
    const void *source=[data bytes];
    if (!source || memcmp(source,"bplist00",8)!=0) return nil;
    // The CoreFoundation plist parser builds data-only values, not keyed-archive objects.
    CFDataRef bytes=CFDataCreate(NULL,source,(CFIndex)length);
    if (!bytes) return nil;
    CFPropertyListRef plist=CFPropertyListCreateWithData(NULL,bytes,kCFPropertyListImmutable,NULL,NULL);
    CFRelease(bytes);
    id raw=[(id)plist autorelease];
    id direct=checkedLeaf(raw,expected);
    if (direct) return direct;
    if (![raw isKindOfClass:[NSDictionary class]] || [raw count]!=3) return nil;
    id tag=[raw objectForKey:@"$type"], name=[raw objectForKey:@"$class"], fields=[raw objectForKey:@"$values"];
    if (![tag isKindOfClass:[NSString class]] || ![tag isEqualToString:@"object"] ||
        ![name isKindOfClass:[NSString class]] ||
        ![fields isKindOfClass:[NSDictionary class]] || [fields count]>PDFieldLimit) return nil;
    /* Never resolve the archived name to a class. Compare it to the single
       requested class before constructing that class. */
    const char *actual=class_getName(expected);
    if (!actual || ![name isEqualToString:[NSString stringWithUTF8String:actual]] ||
        ![expected conformsToProtocol:@protocol(NSSecureCoding)] ||
        ![expected respondsToSelector:@selector(supportsSecureCoding)] ||
        ![(id<NSSecureCoding>)expected supportsSecureCoding] ||
        !class_getInstanceMethod(expected,@selector(initWithCoder:))) return nil;
    /* This lane supports flat data records only. No nested object graph can
       be reached, including via untyped decodeObjectForKey:. */
    NSMutableDictionary *normalized=[NSMutableDictionary dictionaryWithCapacity:[fields count]];
    for (id key in fields) {
        id item=[fields objectForKey:key];
        if (![key isKindOfClass:[NSString class]]) return nil;
        if ([item isKindOfClass:[NSDictionary class]]) item=checkedDateRecord(item);
        if (item!=(id)kCFBooleanTrue && item!=(id)kCFBooleanFalse &&
            ![item isKindOfClass:[NSString class]] && ![item isKindOfClass:[NSNumber class]] &&
            ![item isKindOfClass:[NSData class]] && ![item isKindOfClass:[NSDate class]]) return nil;
        [normalized setObject:item forKey:key];
    }
    PDSecureValueCoder *reader=[[PDSecureValueCoder alloc] initWithFields:normalized];
    id result=[[(id)expected alloc] initWithCoder:reader];
    if (reader->_failed || (result && object_getClass(result)!=expected)) {
        [result release];
        result=nil;
    }
    [reader release];
    return [result autorelease];
}

NSDate *pd_nsdate_from_interval(double value) { return [NSDate dateWithTimeIntervalSinceReferenceDate:value]; }
double pd_nsdate_interval(NSDate *value) { return [value timeIntervalSinceReferenceDate]; }
