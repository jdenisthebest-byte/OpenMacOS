#pragma once
#import <Foundation/NSObject.h>
#import <Foundation/NSArray.h>
#import <Foundation/NSSet.h>
#import <Foundation/NSString.h>
#import <Foundation/NSError.h>

@interface UNNotificationAction : NSObject <NSCopying>
@property(readonly,copy) NSString *identifier;
@property(readonly,copy) NSString *title;
@property(readonly) NSUInteger options;
+ (instancetype)actionWithIdentifier:(NSString *)identifier title:(NSString *)title options:(NSUInteger)options;
@end

@interface UNNotificationCategory : NSObject <NSCopying>
@property(readonly,copy) NSString *identifier;
@property(readonly,copy) NSArray<UNNotificationAction *> *actions;
@property(readonly,copy) NSArray<NSString *> *intentIdentifiers;
@property(readonly) NSUInteger options;
+ (instancetype)categoryWithIdentifier:(NSString *)identifier actions:(NSArray<UNNotificationAction *> *)actions
                    intentIdentifiers:(NSArray<NSString *> *)intents options:(NSUInteger)options;
@end

@interface UNUserNotificationCenter : NSObject
+ (instancetype)currentNotificationCenter;
- (void)setNotificationCategories:(NSSet *)categories;
- (void)requestAuthorizationWithOptions:(NSUInteger)options completionHandler:(void (^)(BOOL granted,NSError *error))completion;
@end
@interface UNUserNotificationCenter (PDLocalCategories)
- (void)getNotificationCategoriesWithCompletionHandler:(void (^)(NSSet *))completion;
@end
