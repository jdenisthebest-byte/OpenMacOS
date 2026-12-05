#import "PDUTypeBridge.h"
#import <Foundation/NSString.h>

@interface PDLocalUTType : UTType {
    NSString *_pdIdentifier;
    UTType *_pdParent;
}
- (instancetype)initWithIdentifier:(NSString *)identifier parent:(UTType *)parent;
@end
@implementation PDLocalUTType
- (instancetype)initWithIdentifier:(NSString *)identifier parent:(UTType *)parent {
    if ((self = [super init])) {
        _pdIdentifier = [identifier copy];
        _pdParent = [parent retain];
    }
    return self;
}
- (NSString *)identifier { return _pdIdentifier; }
- (NSString *)preferredMIMEType { return nil; }
- (BOOL)conformsToType:(UTType *)type {
    return [[self identifier] isEqualToString:[type identifier]] || [_pdParent conformsToType:type];
}
- (void)dealloc {
    [_pdIdentifier release];
    [_pdParent release];
    [super dealloc];
}
@end

static NSString *str(const char *s) { return [NSString stringWithUTF8String:s]; }
UTType *pd_type(const char *s) { return [UTType typeWithIdentifier:str(s)]; }
UTType *pd_by_ext(const char *s, UTType *p) { return [UTType typeWithFilenameExtension:str(s) conformingToType:p]; }
UTType *pd_by_mime(const char *s, UTType *p) { return [UTType typeWithMIMEType:str(s) conformingToType:p]; }
UTType *pd_exported(const char *s, UTType *p) {
    return [[[PDLocalUTType alloc] initWithIdentifier:str(s) parent:p] autorelease];
}
const char *pd_identifier(UTType *u) { return [[u identifier] UTF8String] ?: ""; }
const char *pd_mime(UTType *u) { return [[u preferredMIMEType] UTF8String]; }
int pd_conforms(UTType *u, UTType *p) {
    return [[u identifier] isEqualToString:[p identifier]] || [u conformsToType:p];
}
