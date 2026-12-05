// The lab image has no authorized accessibility trust service. Treat every
// caller as untrusted, including root. No setting or prompt can elevate this.
#include <CoreFoundation/CFDictionary.h>
#include <CoreFoundation/CFString.h>

const CFStringRef kAXTrustedCheckOptionPrompt = CFSTR("AXTrustedCheckOptionPrompt");
_Bool AXIsProcessTrusted(void) { return 0; }
_Bool AXIsProcessTrustedWithOptions(CFDictionaryRef options) {
    (void)options;
    return AXIsProcessTrusted();
}
