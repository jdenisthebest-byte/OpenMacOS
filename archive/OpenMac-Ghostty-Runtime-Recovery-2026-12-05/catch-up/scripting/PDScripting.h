#import <Foundation/NSObject.h>
#import <Foundation/NSArray.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSString.h>
#import <Foundation/NSSet.h>
#import <Foundation/NSValue.h>
#import <Foundation/NSException.h>
#import <Foundation/NSKeyValueCoding.h>

@interface NSScriptClassDescription : NSObject
- (instancetype)initWithClassName:(NSString *)className;
@property(readonly, copy) NSString *className;
+ (instancetype)classDescriptionForClass:(Class)objectClass;
@end

@interface NSScriptObjectSpecifier : NSObject
- (instancetype)initWithContainerClassDescription:(NSScriptClassDescription *)classDescription
                               containerSpecifier:(NSScriptObjectSpecifier *)container
                                              key:(NSString *)key;
@property(readonly, copy) NSString *key;
@property(readonly, retain) NSScriptObjectSpecifier *containerSpecifier;
@property(readonly, retain) NSScriptClassDescription *containerClassDescription;
- (id)objectsByEvaluatingWithContainers:(id)container;
@end

@interface NSUniqueIDSpecifier : NSScriptObjectSpecifier
- (instancetype)initWithContainerClassDescription:(NSScriptClassDescription *)classDescription
                               containerSpecifier:(NSScriptObjectSpecifier *)container
                                              key:(NSString *)key uniqueID:(id)uniqueID;
@property(copy) id uniqueID;
@end

@class NSScriptCommandDescription;
@interface NSScriptCommand : NSObject
- (instancetype)initWithCommandDescription:(NSScriptCommandDescription *)description;
@property(readonly, retain) NSScriptCommandDescription *commandDescription;
@property(copy) NSDictionary *arguments;
@property(readonly, copy) NSDictionary *evaluatedArguments;
@property(retain) id directParameter;
@property(retain) NSScriptObjectSpecifier *receiversSpecifier;
@property NSInteger scriptErrorNumber;
@property(copy) NSString *scriptErrorString;
@property(readonly, getter=isWellFormed) BOOL wellFormed;
- (id)executeCommand;
- (id)performDefaultImplementation;
@end
