#import <Foundation/NSObject.h>
@class NSString;
@interface UTType : NSObject
+ (instancetype _Nullable)typeWithIdentifier:(NSString * _Nonnull)identifier;
+ (instancetype _Nullable)typeWithFilenameExtension:(NSString * _Nonnull)ext conformingToType:(UTType * _Nullable)supertype;
+ (instancetype _Nullable)typeWithMIMEType:(NSString * _Nonnull)mime conformingToType:(UTType * _Nullable)supertype;
@property (readonly, copy) NSString * _Nonnull identifier;
@property (readonly, copy) NSString * _Nullable preferredMIMEType;
- (BOOL)conformsToType:(UTType * _Nonnull)type;
@end

UTType * _Nullable pd_type(const char * _Nonnull identifier);
UTType * _Nullable pd_by_ext(const char * _Nonnull ext, UTType * _Nonnull parent);
UTType * _Nullable pd_by_mime(const char * _Nonnull mime, UTType * _Nonnull parent);
UTType * _Nonnull pd_exported(const char * _Nonnull identifier, UTType * _Nullable parent);
const char * _Nonnull pd_identifier(UTType * _Nonnull type);
const char * _Nullable pd_mime(UTType * _Nonnull type);
int pd_conforms(UTType * _Nonnull type, UTType * _Nonnull parent);
