// Narrow PureDarwin Argon bridge. Window IDs and current desktop readiness
// come from WindowServer; virtual Spaces and global window enumeration do not.
#include "WorkspaceBridge.h"
#include <CoreFoundation/CFNumber.h>
#include <CoreGraphics/CGError.h>
#include <CoreGraphics/CGGeometry.h>
extern uint32_t CGMainDisplayID(void);
extern CGRect CGDisplayBounds(uint32_t);
#include <limits.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>

// Subset of PureDarwin's public WindowServer/message.h. These layouts are
// checked because the matching guest backend is a pinned Intel build.
enum { WSBlur = 10, WSInfo = 102, WSUsable = 105 };
enum { WSNormal=0, WSMinimized=1, WSMaximized=2, WSHidden=3, WSClosed=4, WSFullscreen=5 };
typedef struct { uint32_t code, len; } WSBase;
typedef struct { WSBase base; int val1, val2, val3, val4; } WSSimple;
typedef struct {
    WSBase base;
    int windowID;
    double x, y, w, h;
    unsigned style;
    int state;
    char title[256];
    int level, damageValid, damageX, damageY, damageW, damageH;
} WSWindow;
_Static_assert(sizeof(WSSimple)==24,"unexpected RPC size");
_Static_assert(sizeof(WSWindow)==336 && offsetof(WSWindow,state)==52,"unexpected window RPC size");
extern int _windowServerRPC(void *data,size_t len,void *reply,int *replyLength);
extern void *_windowServerWaylandDisplay(void);
extern int _CGSDefaultConnection(void);

enum { SpaceCurrent=1, SpaceOthers=2, SpaceUser=4, SpaceVisible=1<<16 };

static size_t findArgonDesktop(void) {
    if(!pthread_main_np()) return 0;
    const char *kind=getenv("XDG_CURRENT_DESKTOP");
    const char *runtime=getenv("XDG_RUNTIME_DIR");
    const char *display=getenv("WAYLAND_DISPLAY");
    // Do not use the single-desktop translation for Sway, X11 or an
    // unknown compositor. Do not trigger a lengthy connection retry in a
    // headless process with no Wayland listener.
    if (!kind || strcmp(kind,"Argon")!=0 || !runtime || runtime[0]!='/' ||
        !display || !*display || strchr(display,'/')) return 0;
    char socket[1024];
    struct stat st;
    int n=snprintf(socket,sizeof(socket),"%s/%s",runtime,display);
    if(n<=0 || (size_t)n>=sizeof(socket) || stat(socket,&st)!=0 ||
       !S_ISSOCK(st.st_mode) || !_windowServerWaylandDisplay()) return 0;
    // This backend gets main-display geometry from its connected wl_output.
    // The stock usable-area request can be unknown even when a display is live.
    uint32_t displayID=CGMainDisplayID();
    CGRect bounds=CGDisplayBounds(displayID);
    if (bounds.size.width<=0 || bounds.size.height<=0) return 0;
    // Stable identity of this existing session, not a fabricated count of
    // Spaces. 0 is reserved to report that no desktop could be queried.
    return st.st_ino ? (size_t)st.st_ino : 0;
}

static bool getOwnWindow(int id,WSWindow *out) {
    if (!pthread_main_np() || !id) return false;
    WSWindow query={.base={WSInfo,sizeof(WSWindow)-sizeof(WSBase)},.windowID=id};
    *out=(WSWindow){0};
    int len=sizeof(*out);
    return _windowServerRPC(&query,sizeof(query),out,&len)==0 && len==sizeof(*out)
           && out->base.code==WSInfo && out->windowID==id && out->state!=WSClosed;
}

// AppKit's private native identity is a signed 32-bit copy of a window
// token. Preserve all of its bits while restoring the public positive
// NSInteger representation expected by macOS applications.
intptr_t PDNormalizeWindowNumber(intptr_t raw) {
    WSWindow info;
    if (raw < -1 && raw >= INT32_MIN && getOwnWindow((int32_t)raw,&info))
        return (intptr_t)(uint32_t)raw;
    return raw;
}

int32_t CGSMainConnectionID(void) { return _CGSDefaultConnection(); }
uintptr_t CGSDefaultConnectionForThread(void) { return (uintptr_t)(uint32_t)CGSMainConnectionID(); }
size_t CGSGetActiveSpace(int32_t connection) {
    return connection>0 && connection==CGSMainConnectionID() ? findArgonDesktop() : 0;
}
uint32_t CGSSpaceGetType(int32_t connection,size_t space) {
    // On this desktop a fullscreen toplevel is still on the same user
    // workspace; do not invent a macOS fullscreen Space for it.
    return space!=0 && CGSGetActiveSpace(connection)==space ? 0u : UINT32_MAX;
}
CFArrayRef CGSCopySpacesForWindows(int32_t connection,uint32_t mask,CFArrayRef ids) {
    size_t work=CGSGetActiveSpace(connection);
    if (!work || !ids || CFGetTypeID(ids)!=CFArrayGetTypeID()) return NULL;
    CFIndex count=CFArrayGetCount(ids);
    if (count>1024 || mask & ~(SpaceCurrent|SpaceOthers|SpaceUser|SpaceVisible)) return NULL;
    if (!(mask & SpaceCurrent) || !(mask & SpaceUser)) return CFArrayCreate(NULL,NULL,0,&kCFTypeArrayCallBacks);
    bool found=false;
    for(CFIndex i=0;i<count;++i) {
        CFNumberRef v=CFArrayGetValueAtIndex(ids,i);
        int64_t number=0;
        WSWindow info;
        if (!v || CFGetTypeID(v)!=CFNumberGetTypeID() || CFNumberIsFloatType(v)
            || !CFNumberGetValue(v,kCFNumberSInt64Type,&number) || number<=0 || number>UINT32_MAX) continue;
        if (!getOwnWindow((int32_t)(uint32_t)number,&info)) continue;
        if ((mask&SpaceVisible) && info.state!=WSNormal && info.state!=WSMaximized && info.state!=WSFullscreen) continue;
        found=true;
        break;
    }
    if (!found) return CFArrayCreate(NULL,NULL,0,&kCFTypeArrayCallBacks);
    int64_t signedSpace=(int64_t)work;
    CFNumberRef value=CFNumberCreate(NULL,kCFNumberSInt64Type,&signedSpace);
    if (!value) return NULL;
    const void *element=value;
    CFArrayRef out=CFArrayCreate(NULL,&element,1,&kCFTypeArrayCallBacks);
    CFRelease(value);
    return out;
}

int32_t CGSSetWindowBackgroundBlurRadius(uintptr_t connection,size_t window,int32_t blur) {
    if (connection!=CGSDefaultConnectionForThread() || window==0 || window>UINT32_MAX || blur<0) return kCGErrorIllegalArgument;
    if (!findArgonDesktop()) return kCGErrorCannotComplete;
    WSWindow info;
    if (!getOwnWindow((int32_t)(uint32_t)window,&info)) return kCGErrorIllegalArgument;
    // The native Wayland RPC controls the blur region, not its intensity.
    // A positive macOS radius requests blur; zero clears it. Its fourth
    // field means the mask's corner radius and must not be used as strength.
    WSSimple req={.base={WSBlur,sizeof(WSSimple)-sizeof(WSBase)},
                  .val1=(int32_t)(uint32_t)window,.val2=blur>0,.val3=0,.val4=0};
    return _windowServerRPC(&req,sizeof(req),NULL,NULL)==0 ? kCGErrorSuccess : kCGErrorCannotComplete;
}
