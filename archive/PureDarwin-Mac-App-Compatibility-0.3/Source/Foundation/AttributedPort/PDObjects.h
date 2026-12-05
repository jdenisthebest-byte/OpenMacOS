#import <Foundation/NSNumber.h>
#if defined(PD_OBJECT_SWIFT_IMPORTS)
/* Keep the public Swift spellings of Objective-C Foundation's non-generic
   class wrappers. The implementations below use the stock native classes. */
@interface NSDictionary : NSObject
@end
@interface NSSet : NSObject
@end
#else
#import <Foundation/NSDictionary.h>
#import <Foundation/NSSet.h>
#endif
@class NSArray;
NSNumber * _Nonnull pd_obj_integer(NSInteger n);
NSNumber * _Nonnull pd_obj_boolean(int n);
int pd_obj_int_extract(NSNumber * _Nonnull v,NSInteger * _Nonnull result);
NSDictionary * _Nonnull pd_obj_dict(void);
int pd_obj_set_entry(NSDictionary * _Nonnull d,id _Nonnull key,id _Nonnull value);
NSSet * _Nonnull pd_obj_set(void);
void pd_obj_set_add(NSSet * _Nonnull set,id _Nonnull item);
NSArray * _Nonnull pd_obj_set_items(NSSet * _Nonnull set);
