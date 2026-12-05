#import "FoundationAdditions.h"
#import <CoreFoundation/CoreFoundation.h>
#import <objc/runtime.h>
#include <errno.h>
#include <fcntl.h>
#include <unistd.h>

NSString * const NSFileBusy = @"NSFileBusy";
NSString * const NSFileHandleReadCompletionNotification = @"NSFileHandleReadCompletionNotification";
NSString * const NSFileHandleNotificationDataItem = @"NSFileHandleNotificationDataItem";

@interface __NSCFBoolean : NSObject
- (BOOL)boolValue;
@end

@implementation __NSCFBoolean (PDNumberConversions)
- (short)shortValue { return [self boolValue]; }
- (long)longValue { return [self boolValue]; }
- (long long)longLongValue { return [self boolValue]; }
- (unsigned char)unsignedCharValue { return [self boolValue]; }
- (unsigned short)unsignedShortValue { return [self boolValue]; }
- (unsigned long)unsignedLongValue { return [self boolValue]; }
- (unsigned long long)unsignedLongLongValue { return [self boolValue]; }
- (NSUInteger)unsignedIntegerValue { return [self boolValue]; }
@end

@implementation NSTask (PDQualityOfService)
static char taskQualityOfService;
- (NSInteger)qualityOfService {
    NSNumber *value = objc_getAssociatedObject(self, &taskQualityOfService);
    return value ? [value integerValue] : -1;
}
- (void)setQualityOfService:(NSInteger)quality {
    objc_setAssociatedObject(self, &taskQualityOfService, [NSNumber numberWithInteger:quality], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
@end

@implementation NSURLConnection
+ (BOOL)canHandleRequest:(NSURLRequest *)request {
    NSString *scheme = [[[request URL] scheme] lowercaseString];
    return [scheme isEqualToString:@"file"] || [scheme isEqualToString:@"http"] ||
           [scheme isEqualToString:@"https"];
}
@end

@implementation NSFileHandle (PDBackgroundRead)
- (void)readInBackgroundAndNotify {
    [self readInBackgroundAndNotifyForModes:@[NSDefaultRunLoopMode]];
}
- (void)readInBackgroundAndNotifyForModes:(NSArray *)modes {
    CFRunLoopRef loop = CFRunLoopGetCurrent();
    CFRetain(loop);
    NSArray *requestedModes = [modes count] ? [[modes copy] autorelease] : @[NSDefaultRunLoopMode];
    int fd = fcntl([self fileDescriptor], F_DUPFD_CLOEXEC, 0);
    int duplicateError = fd < 0 ? errno : 0;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        @autoreleasepool {
            unsigned char buffer[32768];
            ssize_t count = -1;
            int error = duplicateError;
            if (fd >= 0) {
                do { count = read(fd, buffer, sizeof(buffer)); } while (count < 0 && errno == EINTR);
                if (count < 0) error = errno;
                close(fd);
            }
            NSData *data = count >= 0 ? [NSData dataWithBytes:buffer length:(NSUInteger)count] : [NSData data];
            NSDictionary *info = error ? @{NSFileHandleNotificationDataItem: data, @"NSFileHandleError": @(error)}
                                       : @{NSFileHandleNotificationDataItem: data};
            CFRunLoopPerformBlock(loop, (CFArrayRef)requestedModes, ^{
                [[NSNotificationCenter defaultCenter] postNotificationName:NSFileHandleReadCompletionNotification
                                                                     object:self userInfo:info];
            });
            CFRunLoopWakeUp(loop);
            CFRelease(loop);
        }
    });
}
@end

NSString * const NSCalendarIdentifierGregorian = @"gregorian";
NSString * const NSCalendarIdentifierISO8601 = @"iso8601";
NSString * const NSCalendarDayChangedNotification = @"NSCalendarDayChangedNotification";
NSString * const NSSystemClockDidChangeNotification = @"NSSystemClockDidChangeNotification";
NSString * const NSURLIsPackageKey = @"NSURLIsPackageKey";
NSString * const NSURLLocalizedNameKey = @"NSURLLocalizedNameKey";
NSString * const NSURLQuarantinePropertiesKey = @"NSURLQuarantinePropertiesKey";
NSString * const NSURLTotalFileSizeKey = @"NSURLTotalFileSizeKey";

#import <CoreFoundation/CFDateIntervalFormatter.h>

@interface NSDateIntervalFormatter : NSFormatter
@property (retain) NSLocale *locale;
@property (retain) NSTimeZone *timeZone;
@property (copy) NSString *dateTemplate;
@property NSUInteger dateStyle;
@property NSUInteger timeStyle;
- (NSString *)stringFromDate:(NSDate *)start toDate:(NSDate *)end;
@end

@implementation NSDateIntervalFormatter
- (NSString *)stringFromDate:(NSDate *)start toDate:(NSDate *)end {
    if (!start || !end) return nil;
    CFDateIntervalFormatterRef formatter = CFDateIntervalFormatterCreate(NULL, (CFLocaleRef)self.locale,
        (CFDateIntervalFormatterStyle)self.dateStyle, (CFDateIntervalFormatterStyle)self.timeStyle);
    if (!formatter) return nil;
    if (self.timeZone) CFDateIntervalFormatterSetTimeZone(formatter, (CFTimeZoneRef)self.timeZone);
    if ([self.dateTemplate length]) CFDateIntervalFormatterSetDateTemplate(formatter, (CFStringRef)self.dateTemplate);
    CFStringRef text = CFDateIntervalFormatterCreateStringFromDateToDate(formatter, (CFDateRef)start, (CFDateRef)end);
    CFRelease(formatter);
    return [(NSString *)text autorelease];
}
- (void)dealloc {
    [_locale release]; [_timeZone release]; [_dateTemplate release];
    [super dealloc];
}
@end

@interface PDLinkTextCheckingResult : NSTextCheckingResult
@property (retain) NSURL *URL;
- (instancetype)initWithRange:(NSRange)range URL:(NSURL *)URL;
@end

@implementation PDLinkTextCheckingResult
- (instancetype)initWithRange:(NSRange)range URL:(NSURL *)URL {
    if (!(self = [super init])) return nil;
    _resultType = NSTextCheckingTypeLink;
    _range = range;
    self.URL = URL;
    return self;
}
- (void)dealloc {
    [_URL release];
    [super dealloc];
}
@end

typedef void (^PDMatchBlock)(NSTextCheckingResult *, NSUInteger, BOOL *);

@interface NSRegularExpression (PDEnumerateMatches)
- (void)enumerateMatchesInString:(NSString *)text options:(NSMatchingOptions)options
                          range:(NSRange)range usingBlock:(PDMatchBlock)block;
@end
@implementation NSRegularExpression (PDEnumerateMatches)
- (void)enumerateMatchesInString:(NSString *)text options:(NSMatchingOptions)options
                          range:(NSRange)range usingBlock:(PDMatchBlock)block {
    if (!block) return;
    BOOL stop = NO;
    for (NSTextCheckingResult *match in [self matchesInString:text options:options range:range]) {
        block(match, 0, &stop);
        if (stop) return;
    }
    if (options & NSMatchingReportCompletion) block(nil, 1UL << 1, &stop);
}
@end

@interface NSDataDetector : NSRegularExpression
+ (instancetype)dataDetectorWithTypes:(NSTextCheckingTypes)types error:(NSError **)error;
@end

@implementation NSDataDetector
+ (instancetype)dataDetectorWithTypes:(NSTextCheckingTypes)types error:(NSError **)error {
    if (types != NSTextCheckingTypeLink) {
        if (error) *error = [NSError errorWithDomain:NSPOSIXErrorDomain code:ENOTSUP
                                             userInfo:@{NSLocalizedDescriptionKey: @"Only link detection is available."}];
        return nil;
    }
    return [[[self alloc] initWithPattern:@"(?:https?://|mailto:|www\\.)[^\\s<>\"]+"
                                  options:NSRegularExpressionCaseInsensitive error:error] autorelease];
}
- (NSArray *)matchesInString:(NSString *)text options:(NSMatchingOptions)options range:(NSRange)range {
    NSArray *matches = [super matchesInString:text options:options range:range];
    NSMutableArray *links = [NSMutableArray arrayWithCapacity:[matches count]];
    NSCharacterSet *punctuation = [NSCharacterSet characterSetWithCharactersInString:@".,;!?"];
    for (NSTextCheckingResult *match in matches) {
        NSRange matchRange = [match range];
        while (matchRange.length && [punctuation characterIsMember:[text characterAtIndex:NSMaxRange(matchRange) - 1]])
            matchRange.length--;
        if (!matchRange.length) continue;
        NSString *value = [text substringWithRange:matchRange];
        if ([[value lowercaseString] hasPrefix:@"www."]) value = [@"https://" stringByAppendingString:value];
        NSURL *URL = [NSURL URLWithString:value];
        if (URL) [links addObject:[[[PDLinkTextCheckingResult alloc] initWithRange:matchRange URL:URL] autorelease]];
    }
    return links;
}
@end

NSDictionary *_NSDictionaryOfVariableBindings(NSString *keys, id first, ...) {
    NSArray *names = [keys componentsSeparatedByString:@","];
    NSMutableDictionary *bindings = [NSMutableDictionary dictionaryWithCapacity:[names count]];
    va_list values;
    va_start(values, first);
    for (NSUInteger index = 0; index < [names count]; index++) {
        NSString *name = [[names objectAtIndex:index] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        id object = index == 0 ? first : va_arg(values, id);
        if (object && [name length]) [bindings setObject:object forKey:name];
    }
    va_end(values);
    return bindings;
}

NSString * const NSKeyedUnarchiveFromDataTransformerName = @"NSKeyedUnarchiveFromData";

#import <objc/runtime.h>

@interface NSBundle (PDBaseLocalization)
- (NSString *)pd_pathForResource:(NSString *)name ofType:(NSString *)extension;
@end

@implementation NSBundle (PDBaseLocalization)
+ (void)load {
    Method normal = class_getInstanceMethod(self, @selector(pathForResource:ofType:));
    Method localized = class_getInstanceMethod(self, @selector(pd_pathForResource:ofType:));
    if (normal && localized) method_exchangeImplementations(normal, localized);
}
- (NSString *)pd_pathForResource:(NSString *)name ofType:(NSString *)extension {
    NSString *original = [self pd_pathForResource:name ofType:extension];
    if (original || ![name length] || [[name pathComponents] containsObject:@".."] || [name isAbsolutePath])
        return original;
    NSString *filename = [extension length] ? [name stringByAppendingPathExtension:extension] : name;
    NSString *base = [[self resourcePath] stringByAppendingPathComponent:@"Base.lproj"];
    NSString *path = [base stringByAppendingPathComponent:filename];
    return [[NSFileManager defaultManager] fileExistsAtPath:path] ? path : nil;
}
@end

@interface NSBundle (PDAuxiliaryExecutables)
- (NSString *)pathForAuxiliaryExecutable:(NSString *)name;
- (NSURL *)URLForAuxiliaryExecutable:(NSString *)name;
@end

@implementation NSBundle (PDAuxiliaryExecutables)
- (NSString *)pathForAuxiliaryExecutable:(NSString *)name {
    if (![name length] || ![name isEqualToString:[name lastPathComponent]] ||
        [name isEqualToString:@"."] || [name isEqualToString:@".."]) return nil;
    NSString *bundle = [self bundlePath];
    NSString *main = [self executablePath];
    NSArray *locations = @[[main stringByDeletingLastPathComponent] ?: bundle ?: @"",
                           [bundle stringByAppendingPathComponent:@"Contents/Executables"] ?: @""];
    NSFileManager *manager = [NSFileManager defaultManager];
    for (NSString *directory in locations) {
        if (![directory length]) continue;
        NSString *path = [directory stringByAppendingPathComponent:name];
        BOOL isDirectory = NO;
        if ([manager fileExistsAtPath:path isDirectory:&isDirectory] &&
            !isDirectory && [manager isExecutableFileAtPath:path]) return path;
    }
    return nil;
}
- (NSURL *)URLForAuxiliaryExecutable:(NSString *)name {
    NSString *path = [self pathForAuxiliaryExecutable:name];
    return path ? [NSURL fileURLWithPath:path] : nil;
}
@end

@interface NSLocale (PDLocaleCodes)
- (NSString *)countryCode;
- (NSString *)languageCode;
- (NSString *)scriptCode;
- (NSString *)variantCode;
@end
@implementation NSLocale (PDLocaleCodes)
+ (NSLocale *)autoupdatingCurrentLocale { return [self currentLocale]; }
- (NSString *)countryCode { return [self objectForKey:NSLocaleCountryCode]; }
- (NSString *)languageCode { return [self objectForKey:NSLocaleLanguageCode]; }
- (NSString *)scriptCode { return [self objectForKey:(NSString *)kCFLocaleScriptCode]; }
- (NSString *)variantCode { return [self objectForKey:(NSString *)kCFLocaleVariantCode]; }
@end
