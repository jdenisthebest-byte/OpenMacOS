#import <Foundation/Foundation.h>

NSString *const NSStackTraceKey = @"NSStackTraceKey";

@class NSExceptionHandler;
@protocol NSExceptionHandlerDelegate <NSObject>
@optional
- (BOOL)exceptionHandler:(NSExceptionHandler *)handler shouldLogException:(NSException *)exception mask:(NSUInteger)mask;
@end

@interface NSExceptionHandler : NSObject
@property (assign) id<NSExceptionHandlerDelegate> delegate;
@property (assign) NSUInteger exceptionHandlingMask;
@property (assign) NSUInteger exceptionHangingMask;
+ (instancetype)defaultExceptionHandler;
@end

static const NSUInteger LogUncaughtException = 1;
static NSExceptionHandler *DefaultExceptionHandler;
static NSUncaughtExceptionHandler *PreviousHandler;

static void LogException(NSException *exception) {
    NSExceptionHandler *handler = [NSExceptionHandler defaultExceptionHandler];
    id<NSExceptionHandlerDelegate> delegate = handler.delegate;
    if (![delegate respondsToSelector:@selector(exceptionHandler:shouldLogException:mask:)] ||
        [delegate exceptionHandler:handler shouldLogException:exception mask:LogUncaughtException]) {
        NSLog(@"Uncaught exception %@: %@", [exception name], [exception reason]);
    }
    NSUncaughtExceptionHandler *previous;
    @synchronized([NSExceptionHandler class]) { previous = PreviousHandler; }
    if (previous) previous(exception);
}

@implementation NSExceptionHandler
@synthesize exceptionHandlingMask = _exceptionHandlingMask;

+ (instancetype)defaultExceptionHandler {
    @synchronized([NSExceptionHandler class]) {
        if (!DefaultExceptionHandler) DefaultExceptionHandler = [[NSExceptionHandler alloc] init];
        return DefaultExceptionHandler;
    }
}
- (NSUInteger)exceptionHandlingMask {
    @synchronized([NSExceptionHandler class]) { return _exceptionHandlingMask; }
}
- (void)setExceptionHandlingMask:(NSUInteger)mask {
    @synchronized([NSExceptionHandler class]) {
        _exceptionHandlingMask = mask;
        if (self == DefaultExceptionHandler) {
            NSUncaughtExceptionHandler *current = NSGetUncaughtExceptionHandler();
            if ((mask & LogUncaughtException) && current != LogException) {
                PreviousHandler = current;
                NSSetUncaughtExceptionHandler(LogException);
            } else if (!(mask & LogUncaughtException) && current == LogException) {
                NSSetUncaughtExceptionHandler(PreviousHandler);
            }
        }
    }
}
@end
