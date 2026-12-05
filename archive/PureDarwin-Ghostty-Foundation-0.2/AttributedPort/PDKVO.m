#import "PDKVO.h"
#include <CoreFoundation/CFNumber.h>
#import <Foundation/NSString.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSNumber.h>
#import <Foundation/NSNull.h>

@implementation PDKVOHandle
- (instancetype)initWithObject:(NSObject *)object key:(NSString *)key options:(NSKeyValueObservingOptions)opts callback:(PDKVOCallback)callback {
    if ((self=[super init])) {
        _watched=[object retain];
        _key=[key copy];
        _callback=[callback copy];
        [_watched addObserver:self forKeyPath:_key options:opts context:self];
    }
    return self;
}
- (void)invalidate {
    NSObject *object=nil;
    @synchronized(self) {
        object=_watched;
        _watched=nil;
    }
    if (object) {
        [object removeObserver:self forKeyPath:_key context:self];
        [object release];
    }
}
- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)obj change:(NSDictionary *)change context:(void *)context {
    if (context!=self) {
        [super observeValueForKeyPath:keyPath ofObject:obj change:change context:context];return;
    }
    [self retain];
    PDKVOCallback callback=nil;
    @synchronized(self) {
        if (_watched==obj) callback=[_callback copy];
    }
    if (callback) {
        id old=[change objectForKey:NSKeyValueChangeOldKey], new=[change objectForKey:NSKeyValueChangeNewKey];
        if (old==[NSNull null]) old=nil;
        if (new==[NSNull null]) new=nil;
        callback(obj,old,new,[[change objectForKey:NSKeyValueChangeNotificationIsPriorKey] boolValue] ? 1 : 0);
        [callback release];
    }
    [self release];
}
- (void)dealloc {
    [self invalidate];
    [_callback release];
    [_key release];
    [super dealloc];
}
@end

PDKVOHandle *pd_observe_add(NSObject *object,const char *key,NSKeyValueObservingOptions options,PDKVOCallback cb) {
    return [[[PDKVOHandle alloc] initWithObject:object key:[NSString stringWithUTF8String:key] options:options callback:cb] autorelease];
}
void pd_observe_remove(PDKVOHandle *handle) { [handle invalidate]; }
void pd_kvo_prepare_mutation(NSObject *obj,const char *key) { [obj willChangeValueForKey:[NSString stringWithUTF8String:key]]; }
void pd_kvo_finish_mutation(NSObject *obj,const char *key) { [obj didChangeValueForKey:[NSString stringWithUTF8String:key]]; }
long pd_kvo_integer(id value,int *valid) {
    if (value==(id)kCFBooleanTrue || value==(id)kCFBooleanFalse) { *valid=1; return value==(id)kCFBooleanTrue; }
    *valid=[value isKindOfClass:[NSNumber class]];
    return *valid ? [(NSNumber *)value longValue] : 0;
}
