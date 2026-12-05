// The resource keys are Foundation/CF string objects, not pointers to C text.
// Exporting a key does not claim that a resource property can be determined.
#include <CoreFoundation/CFString.h>
const CFStringRef NSURLContentTypeKey = CFSTR("NSURLContentTypeKey");
const CFStringRef NSURLIsExecutableKey = CFSTR("NSURLIsExecutableKey");
const CFStringRef NSURLIsRegularFileKey = CFSTR("NSURLIsRegularFileKey");
