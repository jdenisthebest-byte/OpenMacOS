#import <Foundation/Foundation.h>
#include <string.h>

// Keep the reference engine's C names separate from the public Objective-C names.
#define JSContext PDQJSContext
#define JSValue PDQJSValue
#include "quickjs.h"
#undef JSContext
#undef JSValue

@class JSContext;
@interface JSValue : NSObject
@property (readonly) JSContext *context;
@property (readonly) BOOL isUndefined;
@property (readonly) BOOL isNull;
@property (readonly) BOOL isString;
@property (readonly) BOOL isNumber;
@property (readonly) BOOL isBoolean;
@property (readonly) BOOL isObject;
@property (readonly) BOOL isArray;
- (instancetype)initWithNativeValue:(PDQJSValue)value context:(JSContext *)context;
+ (instancetype)valueWithObject:(id)object inContext:(JSContext *)context;
- (JSValue *)objectForKeyedSubscript:(id)key;
- (void)setObject:(id)object forKeyedSubscript:(id)key;
- (JSValue *)callWithArguments:(NSArray *)arguments;
- (NSString *)toString;
- (NSNumber *)toNumber;
- (BOOL)toBool;
- (double)toDouble;
- (int32_t)toInt32;
- (id)toObject;
- (NSArray *)toArray;
- (NSDictionary *)toDictionary;
@end

@interface JSContext : NSObject
@property (copy) NSString *name;
@property (retain) JSValue *exception;
@property (copy) void (^exceptionHandler)(JSContext *, JSValue *);
- (PDQJSContext *)JSGlobalContextRef;
- (JSValue *)evaluateScript:(NSString *)source;
- (JSValue *)evaluateScript:(NSString *)source withSourceURL:(NSURL *)URL;
- (JSValue *)globalObject;
- (JSValue *)objectForKeyedSubscript:(id)key;
- (void)setObject:(id)object forKeyedSubscript:(id)key;
- (JSValue *)wrap:(PDQJSValue)value;
@end

static PDQJSValue EncodeObject(JSContext *context, id object, unsigned depth);

@implementation JSContext {
    JSRuntime *_runtime;
    PDQJSContext *_context;
}
- (instancetype)init {
    if (!(self = [super init])) return nil;
    _runtime = JS_NewRuntime();
    _context = _runtime ? JS_NewContext(_runtime) : NULL;
    if (!_context) {
        [self release];
        return nil;
    }
    JS_SetContextOpaque(_context, self);
    return self;
}
- (PDQJSContext *)JSGlobalContextRef { return _context; }
- (JSValue *)wrap:(PDQJSValue)value {
    if (JS_IsException(value)) {
        PDQJSValue exception = JS_GetException(_context);
        JSValue *error = [[[JSValue alloc] initWithNativeValue:exception context:self] autorelease];
        if (self.exceptionHandler) self.exceptionHandler(self, error);
        else NSLog(@"JavaScript: %@", [error toString]);
        value = JS_UNDEFINED;
    }
    return [[[JSValue alloc] initWithNativeValue:value context:self] autorelease];
}
- (JSValue *)evaluateScript:(NSString *)source { return [self evaluateScript:source withSourceURL:nil]; }
- (JSValue *)evaluateScript:(NSString *)source withSourceURL:(NSURL *)URL {
    if (!source) return nil;
    NSData *utf8 = [source dataUsingEncoding:NSUTF8StringEncoding];
    PDQJSValue value = JS_Eval(_context, [utf8 bytes], [utf8 length], [[URL path] UTF8String] ?: "<script>", JS_EVAL_TYPE_GLOBAL);
    PDQJSContext *jobContext = NULL;
    while (!JS_IsException(value) && JS_IsJobPending(_runtime)) {
        if (JS_ExecutePendingJob(_runtime, &jobContext) <= 0) break;
    }
    return [self wrap:value];
}
- (JSValue *)globalObject { return [self wrap:JS_GetGlobalObject(_context)]; }
- (JSValue *)objectForKeyedSubscript:(id)key { return [[self globalObject] objectForKeyedSubscript:key]; }
- (void)setObject:(id)object forKeyedSubscript:(id)key { [[self globalObject] setObject:object forKeyedSubscript:key]; }
- (void)dealloc {
    [_name release];
    [_exception release];
    [_exceptionHandler release];
    if (_context) JS_FreeContext(_context);
    if (_runtime) JS_FreeRuntime(_runtime);
    [super dealloc];
}
@end

@interface JSValue (PDNativeValue)
- (PDQJSValue)nativeValue;
@end

static PDQJSValue EncodeObject(JSContext *context, id object, unsigned depth) {
    PDQJSContext *native = context.JSGlobalContextRef;
    if (!object || depth == 0) return JS_UNDEFINED;
    if (object == (id)kCFNull) return JS_NULL;
    if ([object isKindOfClass:[JSValue class]]) {
        JSValue *value = object;
        return [value context] == context ? JS_DupValue(native, [value nativeValue]) : JS_UNDEFINED;
    }
    if ([object isKindOfClass:[NSString class]]) {
        NSData *bytes = [object dataUsingEncoding:NSUTF8StringEncoding];
        return JS_NewStringLen(native, [bytes bytes], [bytes length]);
    }
    if ([object isKindOfClass:[NSNumber class]]) {
        if (object == (id)kCFBooleanTrue || object == (id)kCFBooleanFalse)
            return JS_NewBool(native, [object boolValue]);
        return JS_NewFloat64(native, [object doubleValue]);
    }
    if ([object isKindOfClass:[NSArray class]]) {
        PDQJSValue array = JS_NewArray(native);
        uint32_t index = 0;
        for (id element in object) JS_SetPropertyUint32(native, array, index++, EncodeObject(context, element, depth - 1));
        return array;
    }
    if ([object isKindOfClass:[NSDictionary class]]) {
        PDQJSValue value = JS_NewObject(native);
        for (id key in object) {
            if ([key isKindOfClass:[NSString class]])
                JS_SetPropertyStr(native, value, [key UTF8String], EncodeObject(context, [object objectForKey:key], depth - 1));
        }
        return value;
    }
    return JS_UNDEFINED;
}

@implementation JSValue {
    PDQJSValue _value;
}
- (instancetype)initWithNativeValue:(PDQJSValue)value context:(JSContext *)context {
    if (!(self = [super init])) return nil;
    _context = [context retain];
    _value = value;
    return self;
}
+ (instancetype)valueWithObject:(id)object inContext:(JSContext *)context {
    return [context wrap:EncodeObject(context, object, 64)];
}
- (PDQJSValue)nativeValue { return _value; }
- (BOOL)isUndefined { return JS_IsUndefined(_value); }
- (BOOL)isNull { return JS_IsNull(_value); }
- (BOOL)isString { return JS_IsString(_value); }
- (BOOL)isNumber { return JS_IsNumber(_value); }
- (BOOL)isBoolean { return JS_IsBool(_value); }
- (BOOL)isObject { return JS_IsObject(_value); }
- (BOOL)isArray { return JS_IsArray(_context.JSGlobalContextRef, _value) > 0; }
- (JSValue *)objectForKeyedSubscript:(id)key {
    return [_context wrap:JS_GetPropertyStr(_context.JSGlobalContextRef, _value, [[key description] UTF8String])];
}
- (void)setObject:(id)object forKeyedSubscript:(id)key {
    JS_SetPropertyStr(_context.JSGlobalContextRef, _value, [[key description] UTF8String], EncodeObject(_context, object, 64));
}
- (JSValue *)callWithArguments:(NSArray *)arguments {
    NSUInteger count = [arguments count];
    if (count > INT_MAX) return nil;
    PDQJSContext *native = _context.JSGlobalContextRef;
    PDQJSValue *values = count ? calloc(count, sizeof(*values)) : NULL;
    if (count && !values) return nil;
    for (NSUInteger i = 0; i < count; i++) values[i] = EncodeObject(_context, [arguments objectAtIndex:i], 64);
    PDQJSValue result = JS_Call(native, _value, JS_UNDEFINED, (int)count, values);
    for (NSUInteger i = 0; i < count; i++) JS_FreeValue(native, values[i]);
    free(values);
    return [_context wrap:result];
}
- (NSString *)toString {
    PDQJSContext *native = _context.JSGlobalContextRef;
    size_t length = 0;
    const char *text = JS_ToCStringLen(native, &length, _value);
    if (!text) return nil;
    NSString *value = [[[NSString alloc] initWithBytes:text length:length encoding:NSUTF8StringEncoding] autorelease];
    JS_FreeCString(native, text);
    return value;
}
- (BOOL)toBool { return JS_ToBool(_context.JSGlobalContextRef, _value) > 0; }
- (double)toDouble {
    double value = 0;
    return JS_ToFloat64(_context.JSGlobalContextRef, &value, _value) == 0 ? value : NAN;
}
- (int32_t)toInt32 {
    int32_t value = 0;
    JS_ToInt32(_context.JSGlobalContextRef, &value, _value);
    return value;
}
- (NSNumber *)toNumber { return @([self toDouble]); }
- (id)toObject {
    if (self.isUndefined) return nil;
    if (self.isNull) return (id)kCFNull;
    if (self.isBoolean) return @([self toBool]);
    if (self.isNumber) return [self toNumber];
    if (self.isString) return [self toString];
    PDQJSContext *native = _context.JSGlobalContextRef;
    PDQJSValue json = JS_JSONStringify(native, _value, JS_UNDEFINED, JS_UNDEFINED);
    if (JS_IsException(json) || JS_IsUndefined(json)) {
        if (JS_IsException(json)) JS_FreeValue(native, JS_GetException(native));
        return nil;
    }
    JSValue *value = [_context wrap:json];
    NSData *data = [[value toString] dataUsingEncoding:NSUTF8StringEncoding];
    return data ? [NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingFragmentsAllowed error:NULL] : nil;
}
- (NSArray *)toArray {
    id value = [self toObject];
    return [value isKindOfClass:[NSArray class]] ? value : nil;
}
- (NSDictionary *)toDictionary {
    id value = [self toObject];
    return [value isKindOfClass:[NSDictionary class]] ? value : nil;
}
- (void)dealloc {
    JS_FreeValue(_context.JSGlobalContextRef, _value);
    [_context release];
    [super dealloc];
}
@end

@interface JSManagedValue : NSObject
@property (readonly, retain) JSValue *value;
+ (instancetype)managedValueWithValue:(JSValue *)value;
+ (instancetype)managedValueWithValue:(JSValue *)value andOwner:(id)owner;
@end

@implementation JSManagedValue
+ (instancetype)managedValueWithValue:(JSValue *)value {
    JSManagedValue *wrapper = [[[self alloc] init] autorelease];
    wrapper->_value = [value retain];
    return wrapper;
}
+ (instancetype)managedValueWithValue:(JSValue *)value andOwner:(id)owner {
    return [self managedValueWithValue:value];
}
- (void)dealloc {
    [_value release];
    [super dealloc];
}
@end

typedef void (*JSDataDeallocator)(void *, void *);
typedef struct { JSDataDeallocator callback; void *context; } PDDataOwner;
static void FreeArrayBuffer(JSRuntime *runtime, void *opaque, void *bytes) {
    PDDataOwner *data = opaque;
    if (data) {
        if (data->callback) data->callback(bytes, data->context);
        free(data);
    }
}

void *JSObjectMakeTypedArrayWithBytesNoCopy(PDQJSContext *native, unsigned type, void *bytes, size_t length,
    JSDataDeallocator freeData, void *freeContext, void **exception) {
    const JSTypedArrayEnum types[] = {JS_TYPED_ARRAY_INT8, JS_TYPED_ARRAY_INT16, JS_TYPED_ARRAY_INT32,
        JS_TYPED_ARRAY_UINT8, JS_TYPED_ARRAY_UINT8C, JS_TYPED_ARRAY_UINT16, JS_TYPED_ARRAY_UINT32,
        JS_TYPED_ARRAY_FLOAT32, JS_TYPED_ARRAY_FLOAT64};
    if (exception) *exception = NULL;
    if (!native || type >= sizeof(types)/sizeof(types[0]) || (length && !bytes)) return NULL;
    PDDataOwner *owner = malloc(sizeof(*owner));
    if (!owner) return NULL;
    *owner = (PDDataOwner){freeData, freeContext};
    PDQJSValue buffer = JS_NewArrayBuffer(native, bytes, length, FreeArrayBuffer, owner, false);
    if (JS_IsException(buffer)) {
        JS_FreeValue(native, JS_GetException(native));
        free(owner);
        return NULL;
    }
    PDQJSValue result = JS_NewTypedArray(native, 1, &buffer, types[type]);
    JS_FreeValue(native, buffer);
    JSContext *context = JS_GetContextOpaque(native);
    return JS_IsException(result) ? (void *)nil : (void *)[context wrap:result];
}
