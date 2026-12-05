#import <Foundation/NSPathUtilities.h>
#import <Foundation/NSURL.h>
#import <objc/runtime.h>

static NSURL *homeDirectoryURL(id manager, SEL selector)
{
    (void)manager;
    (void)selector;
    NSString *path = NSHomeDirectory();
    return path != nil ? [NSURL fileURLWithPath:path isDirectory:YES] : nil;
}

@interface OpenMacFileManagerURLs : NSObject
@end

@implementation OpenMacFileManagerURLs
+ (void)load
{
    Class manager = objc_getClass("NSFileManager");
    if (manager != Nil) {
        class_addMethod(manager, sel_registerName("homeDirectoryForCurrentUser"), (IMP)homeDirectoryURL, "@@:");
    }
}
@end
