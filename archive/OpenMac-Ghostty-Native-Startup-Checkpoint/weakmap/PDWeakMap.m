#import <Foundation/NSObject.h>
#import <Foundation/NSArray.h>
#import <Foundation/NSMapTable.h>
#import <objc/runtime.h>

extern id objc_initWeak(id *,id);
extern void objc_destroyWeak(id *);
extern id objc_loadWeakRetained(id *);

@interface PDWeakMapEntry:NSObject {
@public id weakKey; id weakValue;
}
- (id)initWithKey:(id)key value:(id)value;
@end
@implementation PDWeakMapEntry
- (id)initWithKey:(id)key value:(id)value {
    if ((self=[super init])) {objc_initWeak(&weakKey,key);objc_initWeak(&weakValue,value);}
    return self;
}
- (void)dealloc {objc_destroyWeak(&weakKey);objc_destroyWeak(&weakValue);[super dealloc];}
@end

@interface PDWeakMap:NSMapTable
@end
@implementation PDWeakMap {
    NSMutableArray *_entries;
}
- (id)init {
    if ((self=[super init])) _entries=[[NSMutableArray alloc] init];
    return self;
}
- (void)dealloc {[_entries release];[super dealloc];}
- (id)lookupKey:(id)key remove:(BOOL)remove {
    id found=nil;
    @synchronized(self) {
        for (NSUInteger i=[_entries count];i>0;) {
            PDWeakMapEntry *row=[_entries objectAtIndex:--i];
            id k=objc_loadWeakRetained(&row->weakKey);
            id v=objc_loadWeakRetained(&row->weakValue);
            const BOOL match=k && v && (k==key || [k isEqual:key]);
            if (match && !found && !remove) found=[v retain];
            if (!k || !v || (match && remove)) [_entries removeObjectAtIndex:i];
            [k release]; [v release];
        }
    }
    return [found autorelease];
}
- (id)objectForKey:(id)key {return key ? [self lookupKey:key remove:NO] : nil;}
- (void)removeObjectForKey:(id)key {if (key) [self lookupKey:key remove:YES];}
- (void)setObject:(id)value forKey:(id)key {
    if (!key) return;
    @synchronized(self) {
        [self lookupKey:key remove:YES];
        if (value) {
            PDWeakMapEntry *row=[[PDWeakMapEntry alloc] initWithKey:key value:value];
            [_entries addObject:row];[row release];
        }
    }
}
- (void)removeAllObjects {@synchronized(self) {[_entries removeAllObjects];}}
- (NSArray *)pdSnapshotOfKeys:(BOOL)keys {
    NSMutableArray *result=[NSMutableArray array];
    @synchronized(self) {
        for (NSUInteger i=[_entries count];i>0;) {
            PDWeakMapEntry *row=[_entries objectAtIndex:--i];
            id k=objc_loadWeakRetained(&row->weakKey);
            id v=objc_loadWeakRetained(&row->weakValue);
            if (k && v) [result addObject:keys?k:v];else [_entries removeObjectAtIndex:i];
            [k release];[v release];
        }
    }
    return result;
}
- (NSUInteger)count {
    NSUInteger total=0;
    @synchronized(self) {
        for (NSUInteger i=[_entries count];i>0;) {
            PDWeakMapEntry *row=[_entries objectAtIndex:--i];
            id key=objc_loadWeakRetained(&row->weakKey);
            id value=objc_loadWeakRetained(&row->weakValue);
            if (key && value) ++total; else [_entries removeObjectAtIndex:i];
            [key release];[value release];
        }
    }
    return total;
}
- (NSEnumerator *)keyEnumerator {return [[self pdSnapshotOfKeys:YES] objectEnumerator];}
- (NSEnumerator *)objectEnumerator {return [[self pdSnapshotOfKeys:NO] objectEnumerator];}
@end

static id pdWeakMapCreate(id receiver,SEL selector) {
    (void)receiver;(void)selector;
    return [[[PDWeakMap alloc] init] autorelease];
}
@interface PDWeakMapCompatibility:NSObject
@end
@implementation PDWeakMapCompatibility
+ (void)load {
    Class base=objc_getClass("NSMapTable");
    if (base) class_addMethod(object_getClass((id)base),sel_registerName("weakToWeakObjectsMapTable"),(IMP)pdWeakMapCreate,"@@:");
}
@end
