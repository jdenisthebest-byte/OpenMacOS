// Stock InstaDock stores its AutoHide setting in this guest's Dock domain.
// This is persistence compatibility, not an RPC into the live dock process.
#include <CoreFoundation/CFPreferences.h>
#include <CoreFoundation/CFNumber.h>
#include <CoreFoundation/CFString.h>
#include <stdint.h>
#include <unistd.h>

static CFStringRef domain(void) { return CFSTR("org.puredarwin.Dock"); }
static CFStringRef autoHide(void) { return CFSTR("AutoHide"); }
_Bool CoreDockGetAutoHideEnabled(void) {
    Boolean present = false;
    return CFPreferencesGetAppBooleanValue(autoHide(), domain(), &present) && present;
}
void CoreDockSetAutoHideEnabled(_Bool enabled) {
    if (CFPreferencesAppValueIsForced(autoHide(), domain())) return;
    CFPreferencesSetAppValue(autoHide(), enabled ? kCFBooleanTrue : kCFBooleanFalse, domain());
    (void)CFPreferencesAppSynchronize(domain());
}
void CoreDockGetOrientationAndPinning(int32_t *orientation, int32_t *pinning) {
    // The lab's InstaDock variant has a centered bottom layout. If it is
    // absent, no location or pinning is asserted.
    _Bool installed = access("/Applications/InstaDock.app/Contents/MacOS/Dock", X_OK) == 0;
    if (orientation) *orientation = installed ? 2 : 0;
    if (pinning) *pinning = installed ? 2 : 0;
}
