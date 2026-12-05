#ifndef PD_CLOUDKIT_BASE_H
#define PD_CLOUDKIT_BASE_H

/* The subset of the public Objective-C interfaces used by CloudKit.m.
 * Kept here so the framework can cross-build against the exact guest dylibs.
 */
typedef unsigned long NSUInteger;
typedef long NSInteger;
typedef signed char BOOL;
#define YES ((BOOL)1)
#define NO ((BOOL)0)
#define nil ((id)0)
typedef struct _NSZone NSZone;
@class NSString;

@protocol NSCopying
- (id)copyWithZone:(NSZone *)zone;
@end

__attribute__((objc_root_class))
@interface NSObject
+ (instancetype)alloc;
+ (Class)class;
- (instancetype)init;
- (Class)class;
- (id)copy;
- (BOOL)isKindOfClass:(Class)type;
- (BOOL)isEqual:(id)value;
- (NSUInteger)hash;
@end

@interface NSString : NSObject <NSCopying>
- (BOOL)isEqualToString:(NSString *)value;
@end

@interface NSArray : NSObject <NSCopying>
+ (instancetype)arrayWithObjects:(const id [])objects count:(NSUInteger)count;
@end

@interface NSDictionary : NSObject <NSCopying>
+ (instancetype)dictionaryWithObjects:(const id [])objects forKeys:(const id [])keys count:(NSUInteger)count;
- (NSArray *)allKeys;
- (id)objectForKey:(id)key;
@end

@interface NSMutableDictionary : NSDictionary
- (void)setObject:(id)object forKey:(id<NSCopying>)key;
- (void)removeObjectForKey:(id)key;
@end

@interface NSError : NSObject
+ (instancetype)errorWithDomain:(NSString *)domain code:(NSInteger)code userInfo:(NSDictionary *)info;
@property (readonly) NSInteger code;
@property (readonly) NSString *domain;
@end

@interface NSUUID : NSObject
+ (instancetype)UUID;
@property (readonly) NSString *UUIDString;
@end

extern NSString *const NSLocalizedDescriptionKey;
typedef void *PDQueue;
typedef long PDOnce;
extern PDQueue dispatch_get_global_queue(long identifier, unsigned long flags);
extern void dispatch_async(PDQueue queue, void (^block)(void));
extern void dispatch_once(PDOnce *once, void (^block)(void));
#endif
