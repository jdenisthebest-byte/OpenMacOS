#include <CoreServices/LaunchServices.h>

CFStringRef LSCopyDefaultRoleHandlerForContentType(CFStringRef identifier, LSRolesMask roles) {
    if (!identifier) return NULL;
    CFURLRef app = LSCopyDefaultApplicationURLForContentType(identifier, roles, NULL);
    if (!app) {
        CFStringRef extension = UTTypeCopyPreferredTagWithClass(identifier, kUTTagClassFilenameExtension);
        if (extension) {
            CFStringRef file = CFStringCreateWithFormat(NULL, NULL, CFSTR("/tmp/document.%@"), extension);
            CFURLRef fileURL = CFURLCreateWithFileSystemPath(NULL, file, kCFURLPOSIXPathStyle, false);
            app = LSCopyDefaultApplicationURLForURL(fileURL, roles, NULL);
            CFRelease(fileURL);
            CFRelease(file);
            CFRelease(extension);
        }
    }
    if (!app) return NULL;
    CFBundleRef bundle = CFBundleCreate(NULL, app);
    CFRelease(app);
    if (!bundle) return NULL;
    CFStringRef bundleID = CFBundleGetIdentifier(bundle);
    CFStringRef copy = bundleID ? CFStringCreateCopy(NULL, bundleID) : NULL;
    CFRelease(bundle);
    return copy;
}
