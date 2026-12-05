#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

extern NSString * const EKEventStoreChangedNotification;
typedef void (^EKAccessCompletion)(BOOL, NSError *);

@interface EKSource : NSObject
@property (readonly) NSString *title;
@property (readonly) NSString *sourceIdentifier;
@property (readonly) NSInteger sourceType;
@end

@interface EKCalendar : NSObject
@property (copy) NSString *title;
@property (copy) NSString *calendarIdentifier;
@property (retain) EKSource *source;
@property (readonly) CGColorRef CGColor;
@property (readonly) BOOL allowsContentModifications;
@property (readonly) BOOL isImmutable;
@property (readonly) NSInteger type;
@end

@interface EKAlarm : NSObject
@property NSTimeInterval relativeOffset;
+ (instancetype)alarmWithRelativeOffset:(NSTimeInterval)offset;
@end

@interface EKRecurrenceEnd : NSObject
@property (retain) NSDate *endDate;
@property NSUInteger occurrenceCount;
+ (instancetype)recurrenceEndWithEndDate:(NSDate *)date;
+ (instancetype)recurrenceEndWithOccurrenceCount:(NSUInteger)count;
@end

@interface EKRecurrenceRule : NSObject
@property (readonly) NSInteger frequency;
@property (readonly) NSInteger interval;
@property (retain) EKRecurrenceEnd *recurrenceEnd;
- (instancetype)initRecurrenceWithFrequency:(NSInteger)frequency
                                   interval:(NSInteger)interval
                                        end:(EKRecurrenceEnd *)end;
@end

@class EKEventStore;
@interface EKEvent : NSObject
@property (copy) NSString *title;
@property (copy) NSString *notes;
@property (copy) NSString *location;
@property (copy) NSString *eventIdentifier;
@property (readonly) NSString *calendarItemIdentifier;
@property (retain) EKCalendar *calendar;
@property (retain) NSDate *startDate;
@property (retain) NSDate *endDate;
@property (retain) NSURL *URL;
@property (getter=isAllDay) BOOL allDay;
@property (copy) NSArray *alarms;
@property (copy) NSArray *recurrenceRules;
@property (readonly) BOOL hasAlarms;
@property (readonly) BOOL hasRecurrenceRules;
+ (instancetype)eventWithEventStore:(EKEventStore *)store;
- (void)addAlarm:(EKAlarm *)alarm;
- (void)addRecurrenceRule:(EKRecurrenceRule *)rule;
@end

@interface EKEventStore : NSObject
+ (NSInteger)authorizationStatusForEntityType:(NSUInteger)type;
- (NSArray *)calendarsForEntityType:(NSUInteger)type;
- (NSArray *)sources;
- (EKCalendar *)calendarWithIdentifier:(NSString *)identifier;
- (EKCalendar *)defaultCalendarForNewEvents;
- (NSPredicate *)predicateForEventsWithStartDate:(NSDate *)start
                                         endDate:(NSDate *)end
                                       calendars:(NSArray *)calendars;
- (NSArray *)eventsMatchingPredicate:(NSPredicate *)predicate;
- (void)requestFullAccessToEventsWithCompletion:(EKAccessCompletion)completion;
- (void)requestAccessToEntityType:(NSUInteger)type completion:(EKAccessCompletion)completion;
- (void)requestWriteOnlyAccessToEventsWithCompletion:(EKAccessCompletion)completion;
- (BOOL)saveEvent:(EKEvent *)event span:(NSInteger)span commit:(BOOL)commit error:(NSError **)error;
- (BOOL)removeEvent:(EKEvent *)event span:(NSInteger)span commit:(BOOL)commit error:(NSError **)error;
- (void)refreshSourcesIfNecessary;
@end
