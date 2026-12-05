#include <CoreFoundation/CoreFoundation.h>
#include <stdio.h>
extern const CFStringRef NSURLContentTypeKey;
extern const CFStringRef NSURLIsExecutableKey;
extern const CFStringRef NSURLIsRegularFileKey;
int main(void) {
    if (!CFEqual(NSURLContentTypeKey, CFSTR("NSURLContentTypeKey")) ||
        !CFEqual(NSURLIsExecutableKey, CFSTR("NSURLIsExecutableKey")) ||
        !CFEqual(NSURLIsRegularFileKey, CFSTR("NSURLIsRegularFileKey"))) return 4;
    puts("PD_CF_URL_RESOURCE_KEYS_PASS compatible CFString resource key objects");
}
