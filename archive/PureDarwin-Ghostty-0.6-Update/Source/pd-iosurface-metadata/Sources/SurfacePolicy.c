// Stock PureDarwin maps the surface's header and pixels in the same named
// Mach entry. Purging that entry would also destroy its shared metadata and
// lifetime state, so do not report or perform a destructive transition.
#include <CoreFoundation/CFString.h>
#include <stdint.h>

extern CFTypeID IOSurfaceGetTypeID(void);
const CFStringRef kIOSurfaceColorSpace=CFSTR("IOSurfaceColorSpace");
enum { NonVolatile=0, Volatile=1, Empty=2, KeepCurrent=3 };
#define IOSURFACE_BAD_ARGUMENT ((int32_t)0xe00002c2)
#define IOSURFACE_UNSUPPORTED ((int32_t)0xe00002c7)
int IOSurfaceSetPurgeable(CFTypeRef surface,uint32_t requested,uint32_t *previous) {
    if (!surface || CFGetTypeID(surface)!=IOSurfaceGetTypeID() || requested>KeepCurrent)
        return IOSURFACE_BAD_ARGUMENT;
    if (previous) *previous=NonVolatile;
    return requested==NonVolatile || requested==KeepCurrent ? 0 : IOSURFACE_UNSUPPORTED;
}
