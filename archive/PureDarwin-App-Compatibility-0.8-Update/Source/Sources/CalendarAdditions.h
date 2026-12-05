#import <Foundation/Foundation.h>

@interface NSCalendar (PDModernCalendar)
+ (NSCalendar *)autoupdatingCurrentCalendar;
+ (NSCalendar *)calendarWithIdentifier:(NSString *)identifier;
- (NSDate *)dateByAddingUnit:(NSCalendarUnit)unit value:(NSInteger)value toDate:(NSDate *)date options:(NSUInteger)options;
- (NSDate *)startOfDayForDate:(NSDate *)date;
- (NSInteger)component:(NSCalendarUnit)unit fromDate:(NSDate *)date;
- (NSString *)calendarIdentifier;
- (BOOL)isDate:(NSDate *)first inSameDayAsDate:(NSDate *)second;
- (BOOL)isDateInToday:(NSDate *)date;
- (BOOL)isDateInTomorrow:(NSDate *)date;
- (BOOL)isDateInYesterday:(NSDate *)date;
- (NSRange)rangeOfUnit:(NSCalendarUnit)unit inUnit:(NSCalendarUnit)larger forDate:(NSDate *)date;
@end
