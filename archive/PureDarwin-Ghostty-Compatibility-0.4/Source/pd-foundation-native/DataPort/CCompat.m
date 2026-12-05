#import "CCompat.h"
#import <Foundation/NSString.h>
#import <Foundation/NSError.h>
#import <Foundation/NSPathUtilities.h>
NSData *pd_read_data(NSURL *url,NSUInteger opts) {
    return [NSData dataWithContentsOfURL:url options:opts error:NULL];
}
int pd_write_data(NSData *bytes,NSURL *url,NSUInteger opts) {
    return [bytes writeToURL:url options:opts error:NULL];
}
NSURL *pd_url_parse(const char *s) { return [NSURL URLWithString:[NSString stringWithUTF8String:s]]; }
NSURL *pd_url_file(const char *s,int directory) { return [NSURL fileURLWithPath:[NSString stringWithUTF8String:s] isDirectory:directory>0]; }
NSURL *pd_url_standardize(NSURL *u) { return [u isFileURL] ? [NSURL fileURLWithPath:[[u path] stringByStandardizingPath]] : u; }
NSURL *pd_url_resolve(NSURL *u) { return [u isFileURL] ? [NSURL fileURLWithPath:[[u path] stringByResolvingSymlinksInPath]] : u; }
NSURL *pd_url_delete_path(NSURL *u) { return [u URLByDeletingLastPathComponent] ?: u; }
NSURL *pd_url_delete_extension(NSURL *u) { return [u URLByDeletingPathExtension] ?: u; }
NSURL *pd_url_append(NSURL *u,const char *p) { return [u URLByAppendingPathComponent:[NSString stringWithUTF8String:p]] ?: u; }
const char *pd_url_property(NSURL *u,int k) {
    NSString *s=nil;
    switch(k) {
      case 0: s=[u absoluteString]; break;
      case 1: s=[u path]; break;
      case 2: s=[u scheme]; break;
      case 3: s=[u host]; break;
      case 4: s=[u lastPathComponent]; break;
      case 5: s=[u pathExtension]; break;
      case 6: s=[u query]; break;
      case 7: s=[u fragment]; break;
    }
    return [s UTF8String];
}
int pd_url_file_p(NSURL *u) { return [u isFileURL]; }
int pd_url_directory_p(NSURL *u) { return [[u absoluteString] hasSuffix:@"/"]; }
const char *pd_b64(NSData *bytes) { return [[bytes base64EncodedStringWithOptions:0] UTF8String]; }
void pd_copy_bytes(void *output,const void *input,size_t count) { memmove(output,input,count); }
@implementation NSUnit
- (instancetype)initWithSymbol:(NSString *)symbol { if ((self=[super init])) _symbol=[symbol copy]; return self; }
- (NSString *)symbol { return _symbol; }
- (void)dealloc { [_symbol release]; [super dealloc]; }
@end
@implementation NSUnitDuration
+ (instancetype)pd_unit:(NSString *)symbol seconds:(double)factor {
    NSUnitDuration *unit=[[[self alloc] initWithSymbol:symbol] autorelease];
    unit->_secondsPerUnit=factor;
    return unit;
}
+ (instancetype)seconds { return [self pd_unit:@"s" seconds:1]; }
+ (instancetype)minutes { return [self pd_unit:@"min" seconds:60]; }
+ (instancetype)hours { return [self pd_unit:@"h" seconds:3600]; }
+ (instancetype)milliseconds { return [self pd_unit:@"ms" seconds:0.001]; }
- (double)pd_secondsPerUnit { return _secondsPerUnit; }
@end
@implementation NSMeasurementFormatter
@end
NSUnitDuration *pd_seconds(void) { return [NSUnitDuration seconds]; }
NSUnitDuration *pd_minutes(void) { return [NSUnitDuration minutes]; }
const char *pd_unit_symbol(NSUnit *unit) { return [[unit symbol] UTF8String] ?: ""; }
#import <Foundation/NSBundle.h>
const char *pd_localized(const char *key,const char *fallback) {
    NSString *k=[NSString stringWithUTF8String:key], *f=[NSString stringWithUTF8String:fallback];
    return [[[NSBundle mainBundle] localizedStringForKey:k value:f table:nil] UTF8String] ?: fallback;
}
void pd_set_undo_name(NSUndoManager *undo,const char *name) { [undo setActionName:[NSString stringWithUTF8String:name]]; }
extern int pd_native_munmap(void *, size_t) __asm("_munmap");
int pd_unmap(void *p,size_t length) { return pd_native_munmap(p,length); }
NSCharacterSet *pd_char_set(int kind) {
    if (kind==0) return [NSCharacterSet whitespaceCharacterSet];
    if (kind==1) return [NSCharacterSet whitespaceAndNewlineCharacterSet];
    return [NSCharacterSet newlineCharacterSet];
}
int pd_char_has(NSCharacterSet *set,uint32_t scalar) {
    return [set longCharacterIsMember:scalar];
}
#import <Foundation/NSDictionary.h>
@interface NSNotification (PDNativeAccess)
- (NSNotificationName)name;
- (id)object;
- (NSDictionary *)userInfo;
@end
NSNotificationName pd_notification_name(NSNotification *n) {return [n name];}
id pd_notification_object(NSNotification *n) {return [n object];}
NSDictionary *pd_notification_info(NSNotification *n) {return [n userInfo];}
NSArray *pd_info_keys(NSDictionary *d) {return [d allKeys];}
NSUInteger pd_info_key_count(NSArray *a) {return [a count];}
id pd_info_key_at(NSArray *a,NSUInteger i) {return [a objectAtIndex:i];}
id pd_info_value(NSDictionary *d,id key) {return [d objectForKey:key];}
const char *pd_nsstring_utf8(id value) {return [value isKindOfClass:[NSString class]] ? [value UTF8String] : NULL;}
#include <CoreFoundation/CFURL.h>
NSURL *pd_url_parse_relative(const char *s, NSURL *base) {
    if (!base) return pd_url_parse(s);
    const char *rawBase=[[base absoluteString] UTF8String];
    if (!rawBase) return nil;
    CFURLRef baseCF=CFURLCreateWithBytes(NULL,(const UInt8 *)rawBase,(CFIndex)strlen(rawBase),kCFStringEncodingUTF8,NULL);
    if (!baseCF) return nil;
    CFURLRef relative=CFURLCreateWithBytes(NULL,(const UInt8 *)s,(CFIndex)strlen(s),kCFStringEncodingUTF8,baseCF);
    CFURLRef absolute=relative ? CFURLCopyAbsoluteURL(relative) : NULL;
    NSURL *result=nil;
    if (absolute) {
        CFStringRef text=CFURLGetString(absolute);
        CFIndex n=CFStringGetMaximumSizeForEncoding(CFStringGetLength(text),kCFStringEncodingUTF8);
        if (n>=0 && n<1048576) {
            char *bytes=malloc((size_t)n+1);
            if (bytes && CFStringGetCString(text,bytes,n+1,kCFStringEncodingUTF8)) result=pd_url_parse(bytes);
            free(bytes);
        }
        CFRelease(absolute);
    }
    if (relative) CFRelease(relative);
    CFRelease(baseCF);
    return result;
}
NSRange pd_string_search(const char *text,const char *needle,NSUInteger options) {
    return [[NSString stringWithUTF8String:text] rangeOfString:[NSString stringWithUTF8String:needle] options:options];
}
void pd_realtime(struct timespec *ts) {
  struct timeval tv = { 0,0 };
  gettimeofday(&tv,NULL);
  ts->tv_sec = tv.tv_sec;
  ts->tv_nsec = tv.tv_usec * 1000;
}
#import <Foundation/NSURLComponents.h>
#include <sys/stat.h>
#include <errno.h>
const char *pd_encoded_path(NSURL *u) {
    return [[[NSURLComponents componentsWithURL:u resolvingAgainstBaseURL:YES] percentEncodedPath] UTF8String];
}
int pd_file_kind(const char *path, unsigned *flags) {
    struct stat st;
    if (stat(path,&st) == -1) return errno;
    *flags = (S_ISDIR(st.st_mode) ? 1u : 0u) | (S_ISREG(st.st_mode) ? 2u : 0u) |
             (access(path,X_OK)==0 ? 4u : 0u);
    return 0;
}
extern size_t pd_native_strftime(char *,size_t,const char *,const struct tm *) __asm("_strftime");
size_t pd_strftime(char *buf,size_t length,const char *fmt,const struct tm *info) {
    return pd_native_strftime(buf,length,fmt,info);
}
NSString *pd_resource_key(int n) {
    switch (n) {
        case 0: return @"NSURLIsDirectoryKey";
        case 1: return @"NSURLIsRegularFileKey";
        case 3: return @"NSURLContentTypeKey";
        default: return @"NSURLIsExecutableKey";
    }
}
#import <Foundation/NSDictionary.h>
NSError *pd_error_make(const char *domain,NSInteger code,const char *text) {
    NSString *message=[NSString stringWithUTF8String:text];
    return [NSError errorWithDomain:[NSString stringWithUTF8String:domain] code:code
                           userInfo:message ? [NSDictionary dictionaryWithObject:message forKey:NSLocalizedDescriptionKey] : nil];
}
const char *pd_error_description(NSError *error) { return [[error localizedDescription] UTF8String]; }
const char *pd_error_domain(NSError *error) { return [[error domain] UTF8String]; }
NSInteger pd_error_code(NSError *error) { return [error code]; }
#include "../AttributedPort/PDString.m"
#include "../AttributedPort/PDObjects.m"
