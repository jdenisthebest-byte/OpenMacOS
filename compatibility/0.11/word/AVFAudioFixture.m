#import <Foundation/NSAutoreleasePool.h>
#import <Foundation/NSString.h>
#include <stdio.h>

extern const float AVSpeechUtteranceMinimumSpeechRate;
extern const float AVSpeechUtteranceDefaultSpeechRate;
extern const float AVSpeechUtteranceMaximumSpeechRate;

@interface AVSpeechUtterance : NSObject
+ (instancetype)speechUtteranceWithString:(NSString *)string;
- (NSString *)speechString;
- (float)rate;
- (void)setRate:(float)rate;
@end

int main(void)
{
    NSAutoreleasePool *pool = [NSAutoreleasePool new];
    AVSpeechUtterance *utterance = [AVSpeechUtterance speechUtteranceWithString:@"OpenMac"];
    if (![[utterance speechString] isEqualToString:@"OpenMac"] ||
        [utterance rate] != AVSpeechUtteranceDefaultSpeechRate ||
        AVSpeechUtteranceMinimumSpeechRate >= AVSpeechUtteranceDefaultSpeechRate ||
        AVSpeechUtteranceMaximumSpeechRate <= AVSpeechUtteranceDefaultSpeechRate) {
        [pool release];
        return 1;
    }
    [utterance setRate:AVSpeechUtteranceMaximumSpeechRate];
    if ([utterance rate] != AVSpeechUtteranceMaximumSpeechRate) {
        [pool release];
        return 2;
    }
    puts("OPENMAC_AVFAUDIO_UTTERANCE_PASS");
    [pool release];
    return 0;
}
