#pragma once
#import <Foundation/NSObject.h>
#import <Foundation/NSArray.h>
#import <Foundation/NSData.h>
#import <Foundation/NSError.h>
#import <Foundation/NSProgress.h>
#import <Foundation/NSString.h>

NS_ASSUME_NONNULL_BEGIN
typedef NS_ENUM(NSInteger, NSItemProviderRepresentationVisibility) {
    NSItemProviderRepresentationVisibilityAll = 0,
    NSItemProviderRepresentationVisibilityTeam = 1,
    NSItemProviderRepresentationVisibilityGroup = 2,
    NSItemProviderRepresentationVisibilityOwnProcess = 3,
};
typedef void (^PDItemDataCompletion)(NSData * _Nullable data, NSError * _Nullable error);
typedef NSProgress * _Nullable (^PDItemDataLoader)(PDItemDataCompletion completion);
NSProgress *pd_create_item_progress(void);
NSString *pd_item_identifier(const char *identifier);
NSError *pd_item_export_error(const char *message);
@interface NSItemProvider : NSObject
@property (readonly, copy) NSArray<NSString *> *registeredTypeIdentifiers;
- (BOOL)hasItemConformingToTypeIdentifier:(NSString *)identifier;
- (void)registerDataRepresentationForTypeIdentifier:(NSString *)identifier
                                         visibility:(NSItemProviderRepresentationVisibility)visibility
                                        loadHandler:(PDItemDataLoader)handler;
- (NSProgress *)loadDataRepresentationForTypeIdentifier:(NSString *)identifier
                                     completionHandler:(PDItemDataCompletion)completion;
@end
NS_ASSUME_NONNULL_END
