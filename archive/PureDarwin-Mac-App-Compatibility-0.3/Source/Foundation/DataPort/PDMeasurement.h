#import <Foundation/NSObject.h>
@class NSString;
@interface NSUnit : NSObject { @protected NSString *_symbol; }
- (instancetype _Nonnull)initWithSymbol:(NSString * _Nonnull)symbol;
- (NSString * _Nonnull)symbol;
@end
@interface NSUnitDuration : NSUnit { @private double _secondsPerUnit; }
+ (instancetype _Nonnull)seconds;
+ (instancetype _Nonnull)minutes;
+ (instancetype _Nonnull)hours;
+ (instancetype _Nonnull)milliseconds;
- (double)pd_secondsPerUnit;
@end
@interface NSMeasurementFormatter : NSObject
@end
NSUnitDuration * _Nonnull pd_seconds(void);
NSUnitDuration * _Nonnull pd_minutes(void);
const char * _Nonnull pd_unit_symbol(NSUnit * _Nonnull unit);
