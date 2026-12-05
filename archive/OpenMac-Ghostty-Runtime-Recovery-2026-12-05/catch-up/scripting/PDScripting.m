#import "PDScripting.h"

@implementation NSScriptClassDescription
@synthesize className = _className;
- (instancetype)initWithClassName:(NSString *)name {
    if ((self = [super init])) _className = [name copy];
    return self;
}
+ (instancetype)classDescriptionForClass:(Class)objectClass {
    if (!objectClass) return nil;
    return [[[self alloc] initWithClassName:NSStringFromClass(objectClass)] autorelease];
}
- (void)dealloc { [_className release]; [super dealloc]; }
@end

@implementation NSScriptObjectSpecifier
@synthesize key = _key, containerSpecifier = _containerSpecifier, containerClassDescription = _containerClassDescription;
- (instancetype)initWithContainerClassDescription:(NSScriptClassDescription *)description
                               containerSpecifier:(NSScriptObjectSpecifier *)container
                                              key:(NSString *)key {
    if ((self = [super init])) {
        _key = [key copy]; _containerSpecifier = [container retain]; _containerClassDescription = [description retain];
    }
    return self;
}
- (id)objectsByEvaluatingWithContainers:(id)root {
    return _containerSpecifier ? [_containerSpecifier objectsByEvaluatingWithContainers:root] : root;
}
- (void)dealloc {
    [_key release]; [_containerSpecifier release]; [_containerClassDescription release]; [super dealloc];
}
@end

static id pd_script_read_property(id object, NSString *key) {
    if (!object || !key.length) return nil;
    @try { return [object valueForKey:key]; }
    @catch (NSException *exception) { (void)exception; return nil; }
}

@implementation NSUniqueIDSpecifier
@synthesize uniqueID = _uniqueID;
- (instancetype)initWithContainerClassDescription:(NSScriptClassDescription *)description
                               containerSpecifier:(NSScriptObjectSpecifier *)container
                                              key:(NSString *)key uniqueID:(id)identifier {
    if ((self = [super initWithContainerClassDescription:description containerSpecifier:container key:key])) {
        if (![identifier isKindOfClass:[NSString class]] && ![identifier isKindOfClass:[NSNumber class]]) {
            [self release]; return nil;
        }
        _uniqueID = [identifier copy];
    }
    return self;
}
- (id)objectsByEvaluatingWithContainers:(id)root {
    id container = [super objectsByEvaluatingWithContainers:root];
    id objects = pd_script_read_property(container, self.key);
    if (![objects isKindOfClass:[NSArray class]] && ![objects isKindOfClass:[NSSet class]]) return nil;
    for (id object in objects) {
        id objectID = pd_script_read_property(object, @"uniqueID");
        if (!objectID) objectID = pd_script_read_property(object, @"id");
        if ([_uniqueID isEqual:objectID]) return object;
    }
    return nil;
}
- (void)dealloc { [_uniqueID release]; [super dealloc]; }
@end

@implementation NSScriptCommand
@synthesize commandDescription = _commandDescription, arguments = _arguments, directParameter = _directParameter;
@synthesize receiversSpecifier = _receiversSpecifier, scriptErrorNumber = _scriptErrorNumber, scriptErrorString = _scriptErrorString;
- (instancetype)initWithCommandDescription:(NSScriptCommandDescription *)description {
    if ((self = [super init])) _commandDescription = [(id)description retain];
    return self;
}
- (NSDictionary *)evaluatedArguments {
    // Local commands accept already resolved values. External Apple events
    // and implicit script-object evaluation have no transport in this port.
    return _arguments;
}
- (BOOL)isWellFormed { return _scriptErrorNumber == 0 && _receiversSpecifier == nil; }
- (id)executeCommand {
    if (![self isWellFormed]) return nil;
    return [self performDefaultImplementation];
}
- (id)performDefaultImplementation { return nil; }
- (void)dealloc {
    [(id)_commandDescription release]; [_arguments release]; [_directParameter release];
    [_receiversSpecifier release]; [_scriptErrorString release]; [super dealloc];
}
@end
