#import "CalendarAdditions.h"
#import <CoreFoundation/CoreFoundation.h>
#import <objc/runtime.h>
#include <limits.h>

static char CalendarKey;
static char AutomaticKey;

static CFCalendarRef CopyCalendar(NSCalendar *self) {
    if (objc_getAssociatedObject(self, &AutomaticKey)) return CFCalendarCopyCurrent();
    CFCalendarRef calendar = (CFCalendarRef)objc_getAssociatedObject(self, &CalendarKey);
    return calendar ? (CFCalendarRef)CFRetain(calendar) : CFCalendarCopyCurrent();
}

static const char *UnitDescriptor(NSUInteger unit) {
    switch (unit) {
    case NSCalendarUnitEra: return "G";
    case NSCalendarUnitYear: return "y";
    case NSCalendarUnitMonth: return "M";
    case NSCalendarUnitDay: return "d";
    case NSCalendarUnitHour: return "H";
    case NSCalendarUnitMinute: return "m";
    case NSCalendarUnitSecond: return "s";
    case NSCalendarUnitWeekday: return "E";
    case 1UL << 13: return "w";
    case 1UL << 14: return "W";
    case 1UL << 15: return "Y";
    default: return NULL;
    }
}

static NSDate *DateFromFields(CFCalendarRef cal, NSInteger era, NSInteger year, NSInteger month,
                              NSInteger day, NSInteger hour, NSInteger minute, NSInteger second,
                              NSInteger nanosecond) {
    if (!cal) return nil;
    CFAbsoluteTime value = 0;
    BOOL ok = era == NSUndefinedDateComponent ?
        CFCalendarComposeAbsoluteTime(cal, &value, "yMdHms", (int)year, (int)month, (int)day,
                                      (int)hour, (int)minute, (int)second) :
        CFCalendarComposeAbsoluteTime(cal, &value, "GyMdHms", (int)era, (int)year, (int)month,
                                      (int)day, (int)hour, (int)minute, (int)second);
    return ok ? [NSDate dateWithTimeIntervalSinceReferenceDate:value + nanosecond / 1e9] : nil;
}

@implementation NSCalendar (PDModernCalendar)
+ (void)load {
    const SEL existing[] = {@selector(initWithCalendarIdentifier:), @selector(components:fromDate:), @selector(dateFromComponents:)};
    const SEL replacements[] = {@selector(pd_initWithCalendarIdentifier:), @selector(pd_components:fromDate:), @selector(pd_dateFromComponents:)};
    for (NSUInteger i = 0; i < sizeof(existing) / sizeof(existing[0]); i++) {
        Method original = class_getInstanceMethod(self, existing[i]);
        Method updated = class_getInstanceMethod(self, replacements[i]);
        if (original && updated) method_exchangeImplementations(original, updated);
    }
}
- (instancetype)pd_initWithCalendarIdentifier:(NSString *)identifier {
    if (!(self = [self pd_initWithCalendarIdentifier:identifier])) return nil;
    CFCalendarRef calendar = CFCalendarCreateWithIdentifier(NULL, (CFStringRef)identifier);
    if (!calendar) { [self release]; return nil; }
    objc_setAssociatedObject(self, &CalendarKey, (id)calendar, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    CFRelease(calendar);
    return self;
}
+ (NSCalendar *)calendarWithIdentifier:(NSString *)identifier {
    return [[[self alloc] initWithCalendarIdentifier:identifier] autorelease];
}
+ (NSCalendar *)autoupdatingCurrentCalendar {
    static NSCalendar *autoupdating;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        autoupdating = [[self alloc] initWithCalendarIdentifier:@"gregorian"];
        objc_setAssociatedObject(autoupdating, &AutomaticKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    });
    return autoupdating;
}
- (NSString *)calendarIdentifier {
    CFCalendarRef calendar = CopyCalendar(self);
    NSString *value = calendar ? [[(NSString *)CFCalendarGetIdentifier(calendar) retain] autorelease] : nil;
    if (calendar) CFRelease(calendar);
    return value;
}
- (NSInteger)firstWeekday {
    CFCalendarRef calendar = CopyCalendar(self);
    NSInteger day = calendar ? CFCalendarGetFirstWeekday(calendar) : 1;
    if (calendar) CFRelease(calendar);
    return day;
}
- (NSDateComponents *)pd_components:(NSCalendarUnit)units fromDate:(NSDate *)date {
    NSDateComponents *components = [[[NSDateComponents alloc] init] autorelease];
    if (!date) return components;
    CFCalendarRef calendar = CopyCalendar(self);
    if (!calendar) return components;
    int era, year, month, day, hour, minute, second, weekday;
    BOOL ok = CFCalendarDecomposeAbsoluteTime(calendar, [date timeIntervalSinceReferenceDate], "GyMdHmsE",
        &era, &year, &month, &day, &hour, &minute, &second, &weekday);
    CFRelease(calendar);
    if (!ok) return components;
    if (units & NSCalendarUnitEra) [components setEra:era];
    if (units & NSCalendarUnitYear) [components setYear:year];
    if (units & NSCalendarUnitMonth) [components setMonth:month];
    if (units & NSCalendarUnitDay) [components setDay:day];
    if (units & NSCalendarUnitHour) [components setHour:hour];
    if (units & NSCalendarUnitMinute) [components setMinute:minute];
    if (units & NSCalendarUnitSecond) [components setSecond:second];
    if (units & NSCalendarUnitWeekday) [components setWeekday:weekday];
    return components;
}
- (NSDate *)pd_dateFromComponents:(NSDateComponents *)parts {
    if (!parts) return nil;
    CFCalendarRef cal = CopyCalendar(self);
    if (!cal) return nil;
    NSInteger year = [parts year], month = [parts month], day = [parts day];
    NSInteger hour = [parts hour], minute = [parts minute], second = [parts second];
    NSDate *result = DateFromFields(cal, [parts era], year != NSUndefinedDateComponent ? year : 1,
        month != NSUndefinedDateComponent ? month : 1, day != NSUndefinedDateComponent ? day : 1,
        hour != NSUndefinedDateComponent ? hour : 0, minute != NSUndefinedDateComponent ? minute : 0,
        second != NSUndefinedDateComponent ? second : 0, 0);
    CFRelease(cal);
    return result;
}
- (NSInteger)component:(NSCalendarUnit)unit fromDate:(NSDate *)date {
    const char *desc = UnitDescriptor(unit);
    if (!desc || !date) return NSUndefinedDateComponent;
    CFCalendarRef cal = CopyCalendar(self);
    int value = 0;
    BOOL ok = cal && CFCalendarDecomposeAbsoluteTime(cal, [date timeIntervalSinceReferenceDate], desc, &value);
    if (cal) CFRelease(cal);
    return ok ? value : NSUndefinedDateComponent;
}
- (NSDate *)dateWithEra:(NSInteger)era year:(NSInteger)year month:(NSInteger)month day:(NSInteger)day
                  hour:(NSInteger)hour minute:(NSInteger)minute second:(NSInteger)second nanosecond:(NSInteger)nanosecond {
    CFCalendarRef cal = CopyCalendar(self);
    NSDate *date = DateFromFields(cal, era, year, month, day, hour, minute, second, nanosecond);
    if (cal) CFRelease(cal);
    return date;
}
- (NSDate *)dateByAddingUnit:(NSCalendarUnit)unit value:(NSInteger)value toDate:(NSDate *)date options:(NSUInteger)options {
    const char *desc = UnitDescriptor(unit);
    if (!date || !desc || value < INT_MIN || value > INT_MAX) return nil;
    CFCalendarRef cal = CopyCalendar(self);
    CFAbsoluteTime time = [date timeIntervalSinceReferenceDate];
    BOOL ok = cal && CFCalendarAddComponents(cal, &time, options & kCFCalendarComponentsWrap, desc, (int)value);
    if (cal) CFRelease(cal);
    return ok ? [NSDate dateWithTimeIntervalSinceReferenceDate:time] : nil;
}
- (NSDate *)startOfDayForDate:(NSDate *)date {
    if (!date) return nil;
    CFCalendarRef cal = CopyCalendar(self);
    CFAbsoluteTime time = 0;
    BOOL ok = cal && CFCalendarGetTimeRangeOfUnit(cal, kCFCalendarUnitDay, [date timeIntervalSinceReferenceDate], &time, NULL);
    if (cal) CFRelease(cal);
    return ok ? [NSDate dateWithTimeIntervalSinceReferenceDate:time] : nil;
}
- (BOOL)isDate:(NSDate *)first inSameDayAsDate:(NSDate *)second {
    return [[self startOfDayForDate:first] isEqual:[self startOfDayForDate:second]];
}
- (BOOL)isDateInToday:(NSDate *)date {
    return [self isDate:date inSameDayAsDate:[NSDate date]];
}
- (BOOL)isDateInTomorrow:(NSDate *)date {
    return [self isDate:date inSameDayAsDate:[self dateByAddingUnit:NSCalendarUnitDay value:1 toDate:[NSDate date] options:0]];
}
- (BOOL)isDateInYesterday:(NSDate *)date {
    return [self isDate:date inSameDayAsDate:[self dateByAddingUnit:NSCalendarUnitDay value:-1 toDate:[NSDate date] options:0]];
}
- (NSRange)rangeOfUnit:(NSCalendarUnit)unit inUnit:(NSCalendarUnit)larger forDate:(NSDate *)date {
    CFCalendarRef cal = CopyCalendar(self);
    if (!cal || !date) return NSMakeRange(NSNotFound, 0);
    CFRange range = CFCalendarGetRangeOfUnit(cal, (CFCalendarUnit)unit, (CFCalendarUnit)larger, [date timeIntervalSinceReferenceDate]);
    CFRelease(cal);
    return range.location == kCFNotFound ? NSMakeRange(NSNotFound, 0) : NSMakeRange(range.location, range.length);
}
- (NSArray *)veryShortWeekdaySymbols {
    CFLocaleRef locale = CFLocaleCopyCurrent();
    CFDateFormatterRef formatter = CFDateFormatterCreate(NULL, locale, kCFDateFormatterShortStyle, kCFDateFormatterNoStyle);
    CFRelease(locale);
    if (!formatter) return @[];
    NSArray *names = [(NSArray *)CFDateFormatterCopyProperty(formatter, kCFDateFormatterVeryShortWeekdaySymbols) autorelease];
    CFRelease(formatter);
    return names;
}
@end

#import <CoreFoundation/CFDateComponents.h>

extern void _CFCalendarEnumerateDates(CFCalendarRef, CFDateRef, CFDateComponentsRef,
    CFOptionFlags, void (^)(CFDateRef, Boolean, Boolean *));

static NSDate *NextMatching(NSCalendar *calendar, NSDate *start, CFDateComponentsRef components, NSUInteger options) {
    if (!start || !components) return nil;
    CFCalendarRef native = CopyCalendar(calendar);
    if (!native) return nil;
    __block NSDate *result = nil;
    _CFCalendarEnumerateDates(native, (CFDateRef)start, components, options, ^(CFDateRef date, Boolean exact, Boolean *stop) {
        (void)exact;
        if (date) result = [(NSDate *)date retain];
        *stop = YES;
    });
    CFRelease(native);
    return [result autorelease];
}

@interface NSCalendar (PDCalendarMatching)
- (NSDate *)nextDateAfterDate:(NSDate *)date matchingComponents:(NSDateComponents *)parts options:(NSUInteger)options;
- (NSDate *)nextDateAfterDate:(NSDate *)date matchingUnit:(NSCalendarUnit)unit value:(NSInteger)value options:(NSUInteger)options;
@end
@implementation NSCalendar (PDCalendarMatching)
- (NSDate *)nextDateAfterDate:(NSDate *)date matchingComponents:(NSDateComponents *)parts options:(NSUInteger)options {
    if (!parts) return nil;
    CFDateComponentsRef components = CFDateComponentsCreate(NULL);
    const CFCalendarUnit units[] = {kCFCalendarUnitEra, kCFCalendarUnitYear, kCFCalendarUnitMonth,
        kCFCalendarUnitDay, kCFCalendarUnitHour, kCFCalendarUnitMinute, kCFCalendarUnitSecond, kCFCalendarUnitWeekday};
    const NSInteger values[] = {[parts era], [parts year], [parts month], [parts day],
        [parts hour], [parts minute], [parts second], [parts weekday]};
    for (NSUInteger i = 0; i < sizeof(units) / sizeof(units[0]); i++) {
        if (values[i] != NSUndefinedDateComponent) CFDateComponentsSetValue(components, units[i], values[i]);
    }
    NSDate *result = NextMatching(self, date, components, options);
    CFRelease(components);
    return result;
}
- (NSDate *)nextDateAfterDate:(NSDate *)date matchingUnit:(NSCalendarUnit)unit value:(NSInteger)value options:(NSUInteger)options {
    if (!UnitDescriptor(unit)) return nil;
    CFDateComponentsRef components = CFDateComponentsCreate(NULL);
    CFDateComponentsSetValue(components, (CFCalendarUnit)unit, value);
    NSDate *result = NextMatching(self, date, components, options);
    CFRelease(components);
    return result;
}
@end

extern Boolean _CFCalendarGetComponentDifferenceV(CFCalendarRef, CFAbsoluteTime, CFAbsoluteTime,
    CFOptionFlags, const char *, int32_t **, int32_t);

@interface NSCalendar (PDCalendarDifference)
- (NSDateComponents *)components:(NSCalendarUnit)units fromDate:(NSDate *)start
                            toDate:(NSDate *)end options:(NSUInteger)options;
@end
@implementation NSCalendar (PDCalendarDifference)
- (NSDateComponents *)components:(NSCalendarUnit)units fromDate:(NSDate *)start
                            toDate:(NSDate *)end options:(NSUInteger)options {
    if (!start || !end) return nil;
    CFCalendarRef cal = CopyCalendar(self);
    if (!cal) return nil;
    char format[8] = {0};
    int32_t values[7] = {0};
    int32_t *pointers[7];
    const NSCalendarUnit order[] = {NSCalendarUnitEra, NSCalendarUnitYear, NSCalendarUnitMonth,
        NSCalendarUnitDay, NSCalendarUnitHour, NSCalendarUnitMinute, NSCalendarUnitSecond};
    const SEL setters[] = {@selector(setEra:), @selector(setYear:), @selector(setMonth:),
        @selector(setDay:), @selector(setHour:), @selector(setMinute:), @selector(setSecond:)};
    SEL selected[7];
    int32_t count = 0;
    for (NSUInteger i = 0; i < sizeof(order) / sizeof(order[0]); i++) {
        if (!(units & order[i])) continue;
        format[count] = UnitDescriptor(order[i])[0];
        pointers[count] = &values[count];
        selected[count++] = setters[i];
    }
    BOOL ok = _CFCalendarGetComponentDifferenceV(cal, [start timeIntervalSinceReferenceDate],
        [end timeIntervalSinceReferenceDate], options, format, pointers, count);
    CFRelease(cal);
    if (!ok) return nil;
    NSDateComponents *result = [[[NSDateComponents alloc] init] autorelease];
    for (int32_t i = 0; i < count; i++) {
        void (*setter)(id, SEL, NSInteger) = (void (*)(id, SEL, NSInteger))[result methodForSelector:selected[i]];
        setter(result, selected[i], values[i]);
    }
    return result;
}
@end
