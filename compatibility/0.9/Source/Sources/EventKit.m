#import "EventKit.h"
#import <CoreFoundation/CoreFoundation.h>

NSString * const EKEventStoreChangedNotification = @"EKEventStoreChangedNotification";

@implementation EKSource
- (NSString *)title { return @"PureDarwin Calendars"; }
- (NSString *)sourceIdentifier { return @"PureDarwin.LocalCalendars"; }
- (NSInteger)sourceType { return 0; }
@end

@implementation EKCalendar {
    CGColorRef _color;
}
- (CGColorRef)CGColor {
    if (!_color) _color = CGColorCreateGenericRGB(0.25, 0.53, 0.83, 1.0);
    return _color;
}
- (BOOL)allowsContentModifications { return NO; }
- (BOOL)isImmutable { return YES; }
- (NSInteger)type { return 0; }
- (void)dealloc {
    if (_color) CGColorRelease(_color);
    [_title release];
    [_calendarIdentifier release];
    [_source release];
    [super dealloc];
}
@end

@implementation EKAlarm
+ (instancetype)alarmWithRelativeOffset:(NSTimeInterval)offset {
    EKAlarm *alarm = [[[self alloc] init] autorelease];
    alarm.relativeOffset = offset;
    return alarm;
}
@end

@implementation EKRecurrenceEnd
+ (instancetype)recurrenceEndWithEndDate:(NSDate *)date {
    EKRecurrenceEnd *end = [[[self alloc] init] autorelease];
    end.endDate = date;
    return end;
}
+ (instancetype)recurrenceEndWithOccurrenceCount:(NSUInteger)count {
    EKRecurrenceEnd *end = [[[self alloc] init] autorelease];
    end.occurrenceCount = count;
    return end;
}
- (void)dealloc {
    [_endDate release];
    [super dealloc];
}
@end

@implementation EKRecurrenceRule
- (instancetype)initRecurrenceWithFrequency:(NSInteger)frequency
                                   interval:(NSInteger)interval
                                        end:(EKRecurrenceEnd *)end {
    if (!(self = [super init])) return nil;
    _frequency = frequency;
    _interval = interval;
    self.recurrenceEnd = end;
    return self;
}
- (void)dealloc {
    [_recurrenceEnd release];
    [super dealloc];
}
@end

@implementation EKEvent
+ (instancetype)eventWithEventStore:(EKEventStore *)store { return [[[self alloc] init] autorelease]; }
- (NSString *)calendarItemIdentifier { return self.eventIdentifier; }
- (BOOL)hasAlarms { return [self.alarms count] != 0; }
- (BOOL)hasRecurrenceRules { return [self.recurrenceRules count] != 0; }
- (void)addAlarm:(EKAlarm *)alarm {
    self.alarms = self.alarms ? [self.alarms arrayByAddingObject:alarm] : @[alarm];
}
- (void)addRecurrenceRule:(EKRecurrenceRule *)rule {
    self.recurrenceRules = self.recurrenceRules ? [self.recurrenceRules arrayByAddingObject:rule] : @[rule];
}
- (void)dealloc {
    [_title release]; [_notes release]; [_location release];
    [_eventIdentifier release]; [_calendar release]; [_startDate release];
    [_endDate release]; [_URL release]; [_alarms release]; [_recurrenceRules release];
    [super dealloc];
}
@end

@interface PDCalendarQuery : NSPredicate
@property (retain) NSDate *start;
@property (retain) NSDate *end;
@property (copy) NSArray *calendars;
@end

@implementation PDCalendarQuery
- (void)dealloc {
    [_start release];
    [_end release];
    [_calendars release];
    [super dealloc];
}
@end

static const NSUInteger PDMaximumCalendarSize = 8 * 1024 * 1024;

static NSString *CalendarDirectory(void) {
    return [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Calendars/PureDarwin"];
}

static NSString *Unescape(NSString *text) {
    NSMutableString *result = [NSMutableString string];
    for (NSUInteger i = 0; i < [text length]; i++) {
        unichar character = [text characterAtIndex:i];
        if (character == '\\' && i + 1 < [text length]) {
            unichar next = [text characterAtIndex:i + 1];
            if (next == 'n' || next == 'N') {
                character = '\n';
                i++;
            } else if (next == ',' || next == ';' || next == '\\') {
                character = next;
                i++;
            }
        }
        [result appendFormat:@"%C", character];
    }
    return result;
}

static NSDate *ParseDate(NSString *value, NSString *property) {
    BOOL utc = [value hasSuffix:@"Z"];
    NSUInteger length = [value length] - (utc ? 1 : 0);
    if ((length != 8 && length != 15) || (utc && length == 8)) return nil;
    NSString *zoneName = nil;
    for (NSString *parameter in [property componentsSeparatedByString:@";"]) {
        if ([[parameter uppercaseString] hasPrefix:@"TZID="]) {
            zoneName = [[parameter substringFromIndex:5] stringByTrimmingCharactersInSet:
                        [NSCharacterSet characterSetWithCharactersInString:@"\""]];
        }
    }
    CFTimeZoneRef zone = utc ? CFTimeZoneCreateWithTimeIntervalFromGMT(NULL, 0)
        : zoneName ? CFTimeZoneCreateWithName(NULL, (CFStringRef)zoneName, true) : CFTimeZoneCopyDefault();
    if (!zone) return nil;
    CFLocaleRef locale = CFLocaleCreate(NULL, CFSTR("en_US_POSIX"));
    CFDateFormatterRef format = CFDateFormatterCreate(NULL, locale, kCFDateFormatterNoStyle, kCFDateFormatterNoStyle);
    CFDateFormatterSetProperty(format, kCFDateFormatterTimeZone, zone);
    CFDateFormatterSetProperty(format, kCFDateFormatterIsLenient, kCFBooleanFalse);
    CFDateFormatterSetFormat(format, length == 8 ? CFSTR("yyyyMMdd") : CFSTR("yyyyMMdd'T'HHmmss"));
    CFRange range = CFRangeMake(0, length);
    CFDateRef date = CFDateFormatterCreateDateFromString(NULL, format, (CFStringRef)value, &range);
    CFRelease(zone);
    CFRelease(format);
    CFRelease(locale);
    if (range.length != (CFIndex)length && date) {
        CFRelease(date);
        date = NULL;
    }
    return [(NSDate *)date autorelease];
}

static NSString *ReadCalendar(NSString *path) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSDictionary *info = [fm attributesOfItemAtPath:path error:NULL];
    if (![[info objectForKey:NSFileType] isEqual:NSFileTypeRegular] ||
        [[info objectForKey:NSFileSize] unsignedLongLongValue] > PDMaximumCalendarSize)
        return nil;
    NSString *input = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:NULL];
    input = [input stringByReplacingOccurrencesOfString:@"\r\n" withString:@"\n"];
    input = [input stringByReplacingOccurrencesOfString:@"\n " withString:@""];
    return [input stringByReplacingOccurrencesOfString:@"\n\t" withString:@""];
}

static NSArray *ReadEvents(NSString *input, EKCalendar *calendar, PDCalendarQuery *query) {
    NSMutableArray *events = [NSMutableArray array];
    EKEvent *event = nil;
    NSInteger depth = 0;
    NSUInteger ordinal = 0;
    for (NSString *line in [input componentsSeparatedByString:@"\n"]) {
        NSRange split = [line rangeOfString:@":"];
        if (split.location == NSNotFound) continue;
        NSString *property = [line substringToIndex:split.location];
        NSString *name = [[[property componentsSeparatedByString:@";"] objectAtIndex:0] uppercaseString];
        NSString *value = [line substringFromIndex:split.location + 1];
        if ([name isEqualToString:@"BEGIN"]) {
            if (!event && [[value uppercaseString] isEqualToString:@"VEVENT"]) {
                event = [EKEvent eventWithEventStore:nil];
                event.calendar = calendar;
                ordinal++;
                depth = 1;
            } else if (event) {
                depth++;
            }
            continue;
        }
        if (!event) continue;
        if ([name isEqualToString:@"END"]) {
            if (--depth == 0) {
                if (event.startDate) {
                    if (!event.endDate && event.isAllDay) {
                        CFCalendarRef cal = CFCalendarCopyCurrent();
                        CFAbsoluteTime end = [event.startDate timeIntervalSinceReferenceDate];
                        if (CFCalendarAddComponents(cal, &end, 0, "d", 1))
                            event.endDate = [NSDate dateWithTimeIntervalSinceReferenceDate:end];
                        CFRelease(cal);
                    }
                    if (!event.endDate) event.endDate = event.startDate;
                    BOOL hasDuration = [event.endDate compare:event.startDate] == NSOrderedDescending;
                    if ([event.startDate compare:query.end] == NSOrderedAscending &&
                        (hasDuration ? [event.endDate compare:query.start] == NSOrderedDescending :
                                       [event.startDate compare:query.start] != NSOrderedAscending)) {
                        NSString *identifier = event.eventIdentifier;
                        if (![identifier length]) identifier = [NSString stringWithFormat:@"event-%lu", (unsigned long)ordinal];
                        event.eventIdentifier = [NSString stringWithFormat:@"%@:%@", calendar.calendarIdentifier, identifier];
                        if (![event.title length]) event.title = @"Untitled event";
                        [events addObject:event];
                    }
                }
                event = nil;
            }
            continue;
        }
        if (depth != 1) continue;
        if ([name isEqualToString:@"DTSTART"]) {
            event.startDate = ParseDate(value, property);
            event.allDay = [value length] == 8;
        } else if ([name isEqualToString:@"DTEND"]) {
            event.endDate = ParseDate(value, property);
        } else if ([name isEqualToString:@"SUMMARY"]) {
            event.title = Unescape(value);
        } else if ([name isEqualToString:@"LOCATION"]) {
            event.location = Unescape(value);
        } else if ([name isEqualToString:@"DESCRIPTION"]) {
            event.notes = Unescape(value);
        } else if ([name isEqualToString:@"UID"]) {
            event.eventIdentifier = value;
        } else if ([name isEqualToString:@"URL"]) {
            event.URL = [NSURL URLWithString:value];
        }
    }
    return events;
}

static NSError *ReadOnlyError(void) {
    return [NSError errorWithDomain:@"EKErrorDomain" code:12
                           userInfo:@{NSLocalizedDescriptionKey: @"PureDarwin calendars are read-only."}];
}

@implementation EKEventStore
+ (NSInteger)authorizationStatusForEntityType:(NSUInteger)type { return type == 0 ? 3 : 2; }
- (NSArray *)calendarsForEntityType:(NSUInteger)type {
    if (type != 0) return @[];
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *dir = CalendarDirectory();
    NSArray *names = [[fm contentsOfDirectoryAtPath:dir error:NULL] sortedArrayUsingSelector:@selector(compare:)];
    NSMutableArray *result = [NSMutableArray array];
    EKSource *source = [[[EKSource alloc] init] autorelease];
    for (NSString *name in names) {
        if (![[[name pathExtension] lowercaseString] isEqualToString:@"ics"]) continue;
        NSDictionary *info = [fm attributesOfItemAtPath:[dir stringByAppendingPathComponent:name] error:NULL];
        if (![[info objectForKey:NSFileType] isEqual:NSFileTypeRegular] ||
            [[info objectForKey:NSFileSize] unsignedLongLongValue] > PDMaximumCalendarSize) continue;
        EKCalendar *calendar = [[[EKCalendar alloc] init] autorelease];
        calendar.title = [name stringByDeletingPathExtension];
        calendar.calendarIdentifier = name;
        calendar.source = source;
        [result addObject:calendar];
    }
    return result;
}
- (NSArray *)sources {
    return @[[[[EKSource alloc] init] autorelease]];
}
- (EKCalendar *)calendarWithIdentifier:(NSString *)identifier {
    for (EKCalendar *calendar in [self calendarsForEntityType:0]) {
        if ([calendar.calendarIdentifier isEqualToString:identifier]) return calendar;
    }
    return nil;
}
- (EKCalendar *)defaultCalendarForNewEvents { return nil; }
- (NSPredicate *)predicateForEventsWithStartDate:(NSDate *)start
                                         endDate:(NSDate *)end
                                       calendars:(NSArray *)calendars {
    if (!start || !end || [start compare:end] != NSOrderedAscending) return nil;
    PDCalendarQuery *query = [[[PDCalendarQuery alloc] init] autorelease];
    query.start = start;
    query.end = end;
    query.calendars = calendars;
    return query;
}
- (NSArray *)eventsMatchingPredicate:(NSPredicate *)predicate {
    if (![predicate isKindOfClass:[PDCalendarQuery class]]) return @[];
    PDCalendarQuery *query = (PDCalendarQuery *)predicate;
    NSArray *calendars = [self calendarsForEntityType:0];
    NSArray *selected = [query.calendars valueForKey:@"calendarIdentifier"];
    NSMutableArray *events = [NSMutableArray array];
    for (EKCalendar *calendar in calendars) {
        if (selected && ![selected containsObject:calendar.calendarIdentifier]) continue;
        NSString *path = [CalendarDirectory() stringByAppendingPathComponent:calendar.calendarIdentifier];
        [events addObjectsFromArray:ReadEvents(ReadCalendar(path), calendar, query)];
    }
    return [events sortedArrayUsingComparator:^NSComparisonResult(EKEvent *a, EKEvent *b) {
        return [a.startDate compare:b.startDate];
    }];
}
- (void)requestFullAccessToEventsWithCompletion:(EKAccessCompletion)completion {
    [self requestAccessToEntityType:0 completion:completion];
}
- (void)requestAccessToEntityType:(NSUInteger)type completion:(EKAccessCompletion)completion {
    if (completion) dispatch_async(dispatch_get_main_queue(), ^{
        completion(type == 0, type == 0 ? nil : ReadOnlyError());
    });
}
- (void)requestWriteOnlyAccessToEventsWithCompletion:(EKAccessCompletion)completion {
    if (completion) dispatch_async(dispatch_get_main_queue(), ^{ completion(NO, ReadOnlyError()); });
}
- (BOOL)saveEvent:(EKEvent *)event span:(NSInteger)span commit:(BOOL)commit error:(NSError **)error {
    if (error) *error = ReadOnlyError();
    return NO;
}
- (BOOL)removeEvent:(EKEvent *)event span:(NSInteger)span commit:(BOOL)commit error:(NSError **)error {
    if (error) *error = ReadOnlyError();
    return NO;
}
- (void)refreshSourcesIfNecessary {
    [[NSNotificationCenter defaultCenter] postNotificationName:EKEventStoreChangedNotification object:self];
}
@end
