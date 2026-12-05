#import "menu-interfaces.h"
#import <CoreFoundation/CFString.h>
#import <Foundation/NSArray.h>
#import <Foundation/NSDateFormatter.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSLocale.h>
#import <Foundation/NSNotification.h>
#import <Foundation/NSString.h>
#import <Foundation/NSValue.h>
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/select.h>
#include <unistd.h>

extern NSString * const NSMenuDidChangeItemNotification;
extern const CFStringRef kCVImageBufferChromaLocation_Bottom;
extern const CFStringRef kCVImageBufferChromaLocation_Top;
extern int openmac_select(int, fd_set *, fd_set *, fd_set *, struct timeval *)
    __asm("_select");
extern ssize_t guest_write(int, const void *, size_t) __asm("_write");
extern int guest_close(int) __asm("_close");
extern char *getsectdata(const char *segment, const char *section, unsigned long *size);
struct OpaqueSecKeychain;
extern int32_t SecKeychainCopyDomainDefault(int, struct OpaqueSecKeychain **);
struct KeychainAttributeList;
extern int32_t SecKeychainItemFreeContent(struct KeychainAttributeList *, void *);

@interface NSDateFormatter (OpenMacDateTest)
- (NSArray *)shortMonthSymbols;
- (NSArray *)veryShortWeekdaySymbols;
@end

@interface TestMenuObserver : NSObject {
    @public NSNumber *observedIndex;
}
- (void)changed:(NSNotification *)notice;
@end

@implementation TestMenuObserver
- (void)changed:(NSNotification *)notice
{
    observedIndex = [[notice userInfo] objectForKey:@"NSMenuItemIndex"];
}
@end

int main(void)
{
    @autoreleasepool {
        NSDateFormatter *dateFormatter = [[[NSDateFormatter alloc] init] autorelease];
        [dateFormatter setLocale:[[[NSLocale alloc] initWithLocaleIdentifier:@"en_US"] autorelease]];
        NSArray *english = [dateFormatter shortMonthSymbols];
        [dateFormatter setLocale:[[[NSLocale alloc] initWithLocaleIdentifier:@"fr_FR"] autorelease]];
        NSArray *french = [dateFormatter shortMonthSymbols];
        if ([english count] != 12 || [french count] != 12 ||
            [[dateFormatter veryShortWeekdaySymbols] count] != 7 ||
            ![[english objectAtIndex:0] isEqualToString:@"Jan"] ||
            [[french objectAtIndex:0] isEqual:[english objectAtIndex:0]]) {
            puts("Localized month symbols failed.");
            return 1;
        }
        puts("Localized month and weekday symbols passed.");

        NSMenu *menu = [[[NSMenu alloc] initWithTitle:@"OpenMac test"] autorelease];
        NSMenuItem *item = [[[NSMenuItem alloc] initWithTitle:@"Initial" action:NULL keyEquivalent:@""] autorelease];
        [menu addItem:item];
        TestMenuObserver *observer = [[[TestMenuObserver alloc] init] autorelease];
        NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
        [center addObserver:observer selector:@selector(changed:) name:NSMenuDidChangeItemNotification object:menu];
        [item setTitle:@"Changed"];
        [center removeObserver:observer];
        if (observer->observedIndex == nil || [observer->observedIndex intValue] != 0) {
            puts("Menu change notification failed.");
            return 2;
        }
        puts("Menu change notification passed.");

        NSViewController *controller = [[[NSViewController alloc] init] autorelease];
        NSMutableString *identifier = [NSMutableString stringWithString:@"agenda"];
        [controller setIdentifier:identifier];
        [identifier appendString:@"-changed"];
        if (![[controller identifier] isEqualToString:@"agenda"]) {
            return 8;
        }
        puts("View controller identifier copy passed.");

        int descriptors[2];
        if (pipe(descriptors) != 0) {
            return 3;
        }
        fd_set readers;
        FD_ZERO(&readers);
        FD_SET(descriptors[0], &readers);
        struct timeval timeout = {0, 0};
        if (openmac_select(descriptors[0] + 1, &readers, NULL, NULL, &timeout) != 0 ||
            guest_write(descriptors[1], "x", 1) != 1) {
            return 4;
        }
        FD_ZERO(&readers);
        FD_SET(descriptors[0], &readers);
        if (openmac_select(descriptors[0] + 1, &readers, NULL, NULL, &timeout) != 1 ||
            !FD_ISSET(descriptors[0], &readers)) {
            return 5;
        }
        guest_close(descriptors[0]);
        guest_close(descriptors[1]);
        puts("select timeout and readable pipe passed.");
        if (!CFEqual(kCVImageBufferChromaLocation_Bottom, CFSTR("Bottom")) ||
            !CFEqual(kCVImageBufferChromaLocation_Top, CFSTR("Top"))) {
            return 6;
        }
        puts("CoreVideo chroma locations passed.");

        struct OpaqueSecKeychain *defaultKeychain = NULL;
        void *content = malloc(32);
        if (content == NULL ||
            SecKeychainCopyDomainDefault(0, &defaultKeychain) != -25307 ||
            defaultKeychain != NULL ||
            SecKeychainCopyDomainDefault(4, &defaultKeychain) != -50 ||
            SecKeychainItemFreeContent(NULL, content) != 0) {
            return 7;
        }
        puts("Absent default keychain and content release passed.");

        unsigned long sectionSize = 0;
        if (getsectdata("__TEXT", "__text", &sectionSize) == NULL || sectionSize == 0 ||
            getsectdata("__TEXT", "__openmac_absent", &sectionSize) != NULL || sectionSize != 0) {
            return 9;
        }
        puts("Executable Mach-O section lookup passed.");

        void *math = dlopen("/usr/lib/libOpenMacCoreMath.dylib", RTLD_LAZY | RTLD_LOCAL | RTLD_FIRST);
        if (math == NULL) {
            return 10;
        }
        double (*maxOf)(double, double) = (double (*)(double, double))dlsym(math, "fmax");
        double (*logOf)(double) = (double (*)(double))dlsym(math, "log2");
        if (maxOf == NULL || logOf == NULL || maxOf(6.0, 7.0) != 7.0 || logOf(16.0) != 4.0) {
            return 11;
        }
        dlclose(math);
        puts("CoreServices math forwarding passed.");
    }
    return 0;
}
