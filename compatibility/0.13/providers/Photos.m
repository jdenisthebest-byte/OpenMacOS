#import <Foundation/NSArray.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSError.h>
#import <Foundation/NSObject.h>
#import <Foundation/NSString.h>
#import <dispatch/dispatch.h>

NSString * const PHPhotosErrorDomain = @"PHPhotosErrorDomain";
enum { PHAuthorizationStatusRestricted = 1, PHPhotosErrorAccessRestricted = 3311 };

static NSError *restrictedError(void)
{
    return [NSError errorWithDomain:PHPhotosErrorDomain code:PHPhotosErrorAccessRestricted
                           userInfo:@{NSLocalizedDescriptionKey: @"The photo library is unavailable."}];
}

@interface PHPhotoLibrary : NSObject
@end
@implementation PHPhotoLibrary
+ (instancetype)sharedPhotoLibrary
{
    static PHPhotoLibrary *library;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ library = [[self alloc] init]; });
    return library;
}
+ (NSInteger)authorizationStatus { return PHAuthorizationStatusRestricted; }
+ (NSInteger)authorizationStatusForAccessLevel:(NSInteger)level
{
    (void)level;
    return [self authorizationStatus];
}
+ (void)requestAuthorization:(void (^)(NSInteger))handler
{
    if (handler) dispatch_async(dispatch_get_global_queue(0, 0), ^{
        handler(PHAuthorizationStatusRestricted);
    });
}
+ (void)requestAuthorizationForAccessLevel:(NSInteger)level handler:(void (^)(NSInteger))handler
{
    (void)level;
    [self requestAuthorization:handler];
}
- (BOOL)performChangesAndWait:(void (^)(void))changes error:(NSError **)error
{
    (void)changes;
    if (error) *error = restrictedError();
    return NO;
}
- (void)performChanges:(void (^)(void))changes completionHandler:(void (^)(BOOL, NSError *))completion
{
    (void)changes;
    if (completion) dispatch_async(dispatch_get_global_queue(0, 0), ^{
        completion(NO, restrictedError());
    });
}
@end

@interface PHAssetChangeRequest : NSObject
@end
@implementation PHAssetChangeRequest
+ (instancetype)creationRequestForAssetFromImage:(id)image
{
    (void)image;
    return nil;
}
+ (instancetype)creationRequestForAssetFromImageAtFileURL:(id)url
{
    (void)url;
    return nil;
}
@end

@interface PHFetchResult : NSObject <NSFastEnumeration>
@end
@implementation PHFetchResult
- (NSUInteger)count { return 0; }
- (id)firstObject { return nil; }
- (id)lastObject { return nil; }
- (id)objectAtIndex:(NSUInteger)index { return [[NSArray array] objectAtIndex:index]; }
- (id)objectAtIndexedSubscript:(NSUInteger)index { return [self objectAtIndex:index]; }
- (NSUInteger)countByEnumeratingWithState:(NSFastEnumerationState *)state
                                 objects:(id *)objects count:(NSUInteger)count
{
    (void)state;
    (void)objects;
    (void)count;
    return 0;
}
@end

@interface PHAsset : NSObject
@end
@implementation PHAsset
+ (PHFetchResult *)fetchAssetsWithOptions:(id)options
{
    (void)options;
    return [[[PHFetchResult alloc] init] autorelease];
}
+ (PHFetchResult *)fetchAssetsWithLocalIdentifiers:(NSArray *)ids options:(id)options
{
    (void)ids;
    return [self fetchAssetsWithOptions:options];
}
+ (PHFetchResult *)fetchAssetsInAssetCollection:(id)collection options:(id)options
{
    (void)collection;
    return [self fetchAssetsWithOptions:options];
}
@end
@interface PHAssetCollection : NSObject
@end
@implementation PHAssetCollection
+ (PHFetchResult *)fetchAssetCollectionsWithType:(NSInteger)type subtype:(NSInteger)subtype options:(id)options
{
    (void)type;
    (void)subtype;
    (void)options;
    return [[[PHFetchResult alloc] init] autorelease];
}
@end
@interface PHAssetResource : NSObject
@end
@implementation PHAssetResource
+ (NSArray *)assetResourcesForAsset:(PHAsset *)asset
{
    (void)asset;
    return [NSArray array];
}
@end
@interface PHFetchOptions : NSObject
@end
@implementation PHFetchOptions
@end
@interface PHContentEditingInputRequestOptions : NSObject
@end
@implementation PHContentEditingInputRequestOptions
@end
@interface PHImageRequestOptions : NSObject
@end
@implementation PHImageRequestOptions
@end
@interface PHImageManager : NSObject
@end
@implementation PHImageManager
+ (instancetype)defaultManager
{
    static PHImageManager *manager;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ manager = [[self alloc] init]; });
    return manager;
}
@end
