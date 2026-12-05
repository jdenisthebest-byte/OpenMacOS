#import <CoreFoundation/CFDateFormatter.h>
#import <Foundation/NSArray.h>
#import <Foundation/NSDateFormatter.h>
#import <Foundation/NSString.h>
#import <objc/runtime.h>

NSString * const NSConnectionReplyMode = @"NSConnectionReplyMode";
NSString * const NSMultipleUnderlyingErrorsKey = @"NSMultipleUnderlyingErrors";
NSString * const NSPresentationIntentAttributeName = @"NSPresentationIntent";

@interface NSDateFormatter (OpenMacFormatterStorage)
- (CFDateFormatterRef)_formatter;
@end

static NSArray *localizedSymbols(NSDateFormatter *dateFormatter, CFDateFormatterKey key)
{
    CFDateFormatterRef formatter = [dateFormatter _formatter];
    if (formatter == NULL) {
        return nil;
    }
    return [(NSArray *)CFDateFormatterCopyProperty(formatter, key) autorelease];
}

static NSArray *shortMonthSymbols(NSDateFormatter *dateFormatter, SEL selector)
{
    (void)selector;
    return localizedSymbols(dateFormatter, kCFDateFormatterShortMonthSymbols);
}

static NSArray *veryShortWeekdaySymbols(NSDateFormatter *dateFormatter, SEL selector)
{
    (void)selector;
    return localizedSymbols(dateFormatter, kCFDateFormatterVeryShortWeekdaySymbols);
}

@interface OpenMacDateSymbols : NSObject
@end

@implementation OpenMacDateSymbols
+ (void)load
{
    if (class_getInstanceMethod([NSDateFormatter class], @selector(_formatter)) != NULL) {
        class_addMethod([NSDateFormatter class], @selector(shortMonthSymbols), (IMP)shortMonthSymbols, "@@:");
        class_addMethod([NSDateFormatter class], @selector(veryShortWeekdaySymbols), (IMP)veryShortWeekdaySymbols, "@@:");
    }
}
@end
