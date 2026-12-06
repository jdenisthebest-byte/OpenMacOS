#import <Foundation/NSDictionary.h>
#import <Foundation/NSError.h>
#import <Foundation/NSLocale.h>
#import <Foundation/NSObject.h>
#import <Foundation/NSString.h>
#import <dispatch/dispatch.h>

enum { SFSpeechRecognizerAuthorizationStatusRestricted = 2 };

@interface SFSpeechRecognizer : NSObject
- (instancetype)initWithLocale:(NSLocale *)locale;
@end
@implementation SFSpeechRecognizer {
    NSLocale *_locale;
}
+ (NSInteger)authorizationStatus { return SFSpeechRecognizerAuthorizationStatusRestricted; }
+ (void)requestAuthorization:(void (^)(NSInteger))handler
{
    if (handler) dispatch_async(dispatch_get_global_queue(0, 0), ^{
        handler(SFSpeechRecognizerAuthorizationStatusRestricted);
    });
}
- (instancetype)init { return [self initWithLocale:[NSLocale currentLocale]]; }
- (instancetype)initWithLocale:(NSLocale *)locale
{
    self = [super init];
    if (self) _locale = [locale copy];
    return self;
}
- (NSLocale *)locale { return _locale; }
- (BOOL)isAvailable { return NO; }
- (BOOL)supportsOnDeviceRecognition { return NO; }
- (id)recognitionTaskWithRequest:(id)request resultHandler:(void (^)(id, NSError *))handler
{
    (void)request;
    if (handler) dispatch_async(dispatch_get_global_queue(0, 0), ^{
        handler(nil, [NSError errorWithDomain:NSCocoaErrorDomain code:4352
                                     userInfo:@{NSLocalizedDescriptionKey: @"Speech recognition is unavailable."}]);
    });
    return nil;
}
- (void)dealloc
{
    [_locale release];
    [super dealloc];
}
@end
@interface SFSpeechAudioBufferRecognitionRequest : NSObject
@end
@implementation SFSpeechAudioBufferRecognitionRequest
- (void)appendAudioPCMBuffer:(id)buffer { (void)buffer; }
- (void)appendAudioSampleBuffer:(void *)buffer { (void)buffer; }
- (void)endAudio {}
@end
@interface SFTranscriptionSegment : NSObject
@end
@implementation SFTranscriptionSegment
@end
