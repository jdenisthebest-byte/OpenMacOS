#import "AppKitShim.h"
extern int NSApplicationMain(int, const char **);
extern void NSBeep(void);
int pd_AppKitApplicationMain(int argc, char **argv) {
    return NSApplicationMain(argc, (const char **)argv);
}
void pd_AppKitBeep(void) { NSBeep(); }
