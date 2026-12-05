#include <CoreFoundation/CoreFoundation.h>
#include <stdio.h>
extern _Bool AXIsProcessTrusted(void);
extern _Bool AXIsProcessTrustedWithOptions(CFDictionaryRef);
extern const CFStringRef kAXTrustedCheckOptionPrompt;
int main(void) {
    const void *key = kAXTrustedCheckOptionPrompt, *flag = kCFBooleanTrue;
    CFDictionaryRef requested = CFDictionaryCreate(NULL, &key, &flag, 1,
                                &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    if (!requested || !CFEqual(key, CFSTR("AXTrustedCheckOptionPrompt"))) return 2;
    _Bool trusted = AXIsProcessTrusted() || AXIsProcessTrustedWithOptions(NULL)
                   || AXIsProcessTrustedWithOptions(requested);
    CFRelease(requested);
    if (trusted) return 3;
    puts("PD_APPLICATIONSERVICES_AX_FAIL_CLOSED_PASS no authorization with or without prompt option");
}
