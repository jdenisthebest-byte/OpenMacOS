#import <Foundation/Foundation.h>

typedef void (^CSSearchableIndexCompletion)(NSError *);

@interface CSSearchableItemAttributeSet : NSObject
@property (readonly, copy) NSString *contentType;
@property (copy) NSString *title;
@property (copy) NSString *displayName;
@property (copy) NSString *contentDescription;
@property (copy) NSArray *keywords;
@property (copy) NSData *thumbnailData;
@property (copy) NSURL *contentURL;
@property (copy) NSDate *contentCreationDate;
@property (copy) NSDate *contentModificationDate;
- (instancetype)initWithItemContentType:(NSString *)type;
- (instancetype)initWithContentType:(id)type;
@end

@interface CSSearchableItem : NSObject
@property (copy) NSString *uniqueIdentifier;
@property (copy) NSString *domainIdentifier;
@property (retain) CSSearchableItemAttributeSet *attributeSet;
@property (retain) NSDate *expirationDate;
- (instancetype)initWithUniqueIdentifier:(NSString *)uniqueIdentifier
                        domainIdentifier:(NSString *)domainIdentifier
                            attributeSet:(CSSearchableItemAttributeSet *)attributes;
@end

@interface CSSearchableIndex : NSObject
+ (instancetype)defaultSearchableIndex;
+ (BOOL)isIndexingAvailable;
- (instancetype)initWithName:(NSString *)name;
- (void)indexSearchableItems:(NSArray *)items completionHandler:(CSSearchableIndexCompletion)completion;
- (void)deleteSearchableItemsWithIdentifiers:(NSArray *)items completionHandler:(CSSearchableIndexCompletion)completion;
- (void)deleteSearchableItemsWithDomainIdentifiers:(NSArray *)domains completionHandler:(CSSearchableIndexCompletion)completion;
- (void)deleteAllSearchableItemsWithCompletionHandler:(CSSearchableIndexCompletion)completion;
@end
