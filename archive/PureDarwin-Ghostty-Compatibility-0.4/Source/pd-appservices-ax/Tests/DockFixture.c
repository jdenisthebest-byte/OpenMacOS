#include <CoreFoundation/CoreFoundation.h>
#include <stdint.h>
#include <stdio.h>
extern _Bool CoreDockGetAutoHideEnabled(void);
extern void CoreDockSetAutoHideEnabled(_Bool);
extern void CoreDockGetOrientationAndPinning(int32_t *, int32_t *);
int main(void) {
    CFStringRef domain = CFSTR("org.puredarwin.Dock"), key = CFSTR("AutoHide");
    CFPropertyListRef original = CFPreferencesCopyValue(key, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CoreDockSetAutoHideEnabled(true);
    _Bool on = CoreDockGetAutoHideEnabled();
    CoreDockSetAutoHideEnabled(false);
    _Bool off = !CoreDockGetAutoHideEnabled();
    CFPreferencesSetValue(key, original, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    Boolean restore = CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPropertyListRef readback = CFPreferencesCopyValue(key, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    Boolean equal = (!original && !readback) || (original && readback && CFEqual(original, readback));
    if (original) CFRelease(original);
    if (readback) CFRelease(readback);
    int32_t orientation = -1, pinning = -1;
    CoreDockGetOrientationAndPinning(&orientation, &pinning);
    CoreDockGetOrientationAndPinning(NULL, NULL);
    if (!(on && off && restore && equal) || orientation != 2 || pinning != 2) return 5;
    puts("PD_APPLICATIONSERVICES_DOCK_PREF_PASS InstaDock saved setting toggled and restored");
}
