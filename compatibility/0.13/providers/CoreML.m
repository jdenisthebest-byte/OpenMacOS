#import <Foundation/NSArray.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSError.h>
#import <Foundation/NSValue.h>
#import <Foundation/NSObject.h>
#import <Foundation/NSString.h>
#include <stdint.h>
#include <stdlib.h>

static void modelError(NSError **error, NSInteger code, NSString *message)
{
    if (error) {
        *error = [NSError errorWithDomain:@"com.apple.CoreML" code:code
                                  userInfo:@{NSLocalizedDescriptionKey: message}];
    }
}

static size_t width(NSInteger dataType)
{
    switch (dataType) {
        case 0x10010: return 2;
        case 0x10020:
        case 0x20020: return 4;
        case 0x10040: return 8;
        default: return 0;
    }
}

typedef void (^ArrayDeallocator)(void *);
@interface MLMultiArray : NSObject
- (instancetype)initWithDataPointer:(void *)data shape:(NSArray *)shape dataType:(NSInteger)dataType
                           strides:(NSArray *)strides deallocator:(ArrayDeallocator)deallocator
                             error:(NSError **)error;
@end
@implementation MLMultiArray {
    void *_bytes;
    NSInteger _dataType;
    NSInteger _count;
    NSArray *_shape;
    NSArray *_strides;
    ArrayDeallocator _deallocator;
}
- (instancetype)initWithShape:(NSArray *)shape dataType:(NSInteger)dataType error:(NSError **)error
{
    NSMutableArray *strides = [NSMutableArray arrayWithCapacity:[shape count]];
    size_t count = 1;
    size_t elementWidth = width(dataType);
    for (NSUInteger i = [shape count]; i > 0 && elementWidth; --i) {
        NSInteger length = [[shape objectAtIndex:i - 1] integerValue];
        if (length <= 0 || (size_t)length > (size_t)PTRDIFF_MAX / count) {
            elementWidth = 0;
            break;
        }
        [strides insertObject:[NSNumber numberWithUnsignedLongLong:count] atIndex:0];
        count *= (size_t)length;
    }
    void *bytes = elementWidth && count <= SIZE_MAX / elementWidth ? calloc(count, elementWidth) : NULL;
    if (!bytes) {
        modelError(error, 5, @"Unable to allocate a CoreML array with this shape and type.");
        [self release];
        return nil;
    }
    self = [self initWithDataPointer:bytes shape:shape dataType:dataType strides:strides
                        deallocator:^(void *ptr) { free(ptr); } error:error];
    if (!self) free(bytes);
    return self;
}
- (instancetype)initWithDataPointer:(void *)data shape:(NSArray *)shape dataType:(NSInteger)dataType
                           strides:(NSArray *)strides deallocator:(ArrayDeallocator)deallocator
                             error:(NSError **)error
{
    size_t count = 1;
    BOOL valid = data && width(dataType) && [shape count] == [strides count];
    for (NSUInteger i = 0; valid && i < [shape count]; ++i) {
        NSInteger length = [[shape objectAtIndex:i] integerValue];
        valid = length > 0 && (size_t)length <= (size_t)PTRDIFF_MAX / count &&
            [[strides objectAtIndex:i] integerValue] >= 0;
        if (valid) count *= (size_t)length;
    }
    if (!valid) {
        modelError(error, 5, @"Invalid CoreML array storage.");
        [self release];
        return nil;
    }
    self = [super init];
    if (self) {
        _bytes = data;
        _dataType = dataType;
        _count = (NSInteger)count;
        _shape = [shape copy];
        _strides = [strides copy];
        _deallocator = [deallocator copy];
    }
    return self;
}
- (void *)dataPointer { return _bytes; }
- (NSInteger)dataType { return _dataType; }
- (NSInteger)count { return _count; }
- (NSArray *)shape { return _shape; }
- (NSArray *)strides { return _strides; }
- (void)dealloc
{
    if (_deallocator) _deallocator(_bytes);
    [_deallocator release];
    [_strides release];
    [_shape release];
    [super dealloc];
}
@end
@interface MLFeatureValue : NSObject
@end
@implementation MLFeatureValue {
    MLMultiArray *_array;
}
+ (instancetype)featureValueWithMultiArray:(MLMultiArray *)array
{
    if (!array) return nil;
    MLFeatureValue *feature = [[[self alloc] init] autorelease];
    feature->_array = [array retain];
    return feature;
}
- (MLMultiArray *)multiArrayValue { return _array; }
- (NSInteger)type { return 5; }
- (BOOL)isUndefined { return _array == nil; }
- (void)dealloc
{
    [_array release];
    [super dealloc];
}
@end
@interface MLModelConfiguration : NSObject
@property NSInteger computeUnits;
@property BOOL allowLowPrecisionAccumulationOnGPU;
@end
@implementation MLModelConfiguration
@end
@interface MLPredictionOptions : NSObject
@property BOOL usesCPUOnly;
@end
@implementation MLPredictionOptions
@end
@interface MLModel : NSObject
@end
@implementation MLModel
+ (id)compileModelAtURL:(id)url error:(NSError **)error
{
    (void)url;
    modelError(error, 4, @"No CoreML model compiler is available.");
    return nil;
}
+ (instancetype)modelWithContentsOfURL:(id)url configuration:(MLModelConfiguration *)configuration
                                 error:(NSError **)error
{
    (void)url;
    (void)configuration;
    modelError(error, 4, @"No CoreML prediction backend is available.");
    return nil;
}
+ (instancetype)modelWithContentsOfURL:(id)url error:(NSError **)error
{
    return [self modelWithContentsOfURL:url configuration:nil error:error];
}
@end
