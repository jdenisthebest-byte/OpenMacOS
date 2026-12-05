#import <Foundation/Foundation.h>

@interface OSAScript : NSObject
@property (readonly, copy) NSString *source;
- (instancetype)initWithSource:(NSString *)source;
- (instancetype)initWithContentsOfURL:(NSURL *)URL error:(NSDictionary **)error;
- (BOOL)isCompiled;
- (BOOL)compileAndReturnError:(NSDictionary **)error;
- (NSAppleEventDescriptor *)executeAndReturnError:(NSDictionary **)error;
@end

static NSDictionary *ScriptUnavailable(void) {
    return @{ @"OSAScriptErrorNumber": @(-1708),
              @"OSAScriptErrorMessage": @"The AppleScript execution service is unavailable." };
}

@implementation OSAScript
- (instancetype)initWithSource:(NSString *)source {
    if (!(self = [super init])) return nil;
    _source = [source copy];
    return self;
}
- (instancetype)initWithContentsOfURL:(NSURL *)URL error:(NSDictionary **)error {
    if (![URL isFileURL]) {
        if (error) *error = ScriptUnavailable();
        [self release];
        return nil;
    }
    NSError *readError = nil;
    NSString *source = [NSString stringWithContentsOfFile:[URL path] encoding:NSUTF8StringEncoding error:&readError];
    if (!source) {
        if (error) *error = @{ @"OSAScriptErrorNumber": @(-1702),
                               @"OSAScriptErrorMessage": [readError localizedDescription] ?: @"The script could not be read." };
        [self release];
        return nil;
    }
    return [self initWithSource:source];
}
- (BOOL)isCompiled { return NO; }
- (BOOL)compileAndReturnError:(NSDictionary **)error {
    if (error) *error = ScriptUnavailable();
    return NO;
}
- (NSAppleEventDescriptor *)executeAndReturnError:(NSDictionary **)error {
    if (error) *error = ScriptUnavailable();
    return nil;
}
- (void)dealloc {
    [_source release];
    [super dealloc];
}
@end
