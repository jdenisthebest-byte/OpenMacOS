#import <Foundation/NSKeyValueObserving.h>
typedef void (^PDKVOCallback)(NSObject * _Nonnull obj, id _Nullable old, id _Nullable new, int prior);
@interface PDKVOHandle : NSObject {
    NSObject *_watched;
    NSString *_key;
    PDKVOCallback _callback;
}
- (instancetype _Nonnull)initWithObject:(NSObject * _Nonnull)object key:(NSString * _Nonnull)key options:(NSKeyValueObservingOptions)opts callback:(PDKVOCallback _Nonnull)callback;
- (void)invalidate;
@end
PDKVOHandle * _Nonnull pd_observe_add(NSObject * _Nonnull object,const char * _Nonnull key,
                                     NSKeyValueObservingOptions options,PDKVOCallback _Nonnull cb);
void pd_observe_remove(PDKVOHandle * _Nonnull handle);
void pd_kvo_prepare_mutation(NSObject * _Nonnull obj, const char * _Nonnull key);
void pd_kvo_finish_mutation(NSObject * _Nonnull obj, const char * _Nonnull key);
long pd_kvo_integer(id _Nullable value,int * _Nonnull valid);
