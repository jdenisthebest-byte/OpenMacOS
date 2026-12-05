#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/ps/IOPowerSources.h>
#include <IOKit/ps/IOPSKeys.h>

CFStringRef IOPSGetProvidingPowerSourceType(CFTypeRef snapshot) {
    if (!snapshot) return NULL;
    CFArrayRef devices = IOPSCopyPowerSourcesList(snapshot);
    if (!devices) return NULL;
    CFStringRef source = CFSTR(kIOPMACPowerKey);
    for (CFIndex index = 0; index < CFArrayGetCount(devices); index++) {
        CFDictionaryRef device = IOPSGetPowerSourceDescription(snapshot, CFArrayGetValueAtIndex(devices, index));
        if (!device || CFDictionaryGetValue(device, CFSTR(kIOPSIsPresentKey)) == kCFBooleanFalse) continue;
        CFTypeRef status = CFDictionaryGetValue(device, CFSTR(kIOPSPowerSourceStateKey));
        if (!status || !CFEqual(status, CFSTR(kIOPSBatteryPowerValue))) continue;
        CFTypeRef type = CFDictionaryGetValue(device, CFSTR(kIOPSTypeKey));
        if (type && CFEqual(type, CFSTR(kIOPSUPSType))) {
            source = CFSTR(kIOPMUPSPowerKey);
        } else {
            source = CFSTR(kIOPMBatteryPowerKey);
            break;
        }
    }
    CFRelease(devices);
    return source;
}
