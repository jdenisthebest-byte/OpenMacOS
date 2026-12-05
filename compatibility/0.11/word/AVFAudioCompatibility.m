#import <Foundation/NSString.h>

/* AVFoundation supplies the speech objects. AVFAudio supplies the public rate range
 * and dictionary keys that Intel apps use with those objects and CoreAudio. */
const float AVSpeechUtteranceMinimumSpeechRate = 0.0f;
const float AVSpeechUtteranceDefaultSpeechRate = 0.5f;
const float AVSpeechUtteranceMaximumSpeechRate = 1.0f;

NSString * const AVFormatIDKey = @"AVFormatIDKey";
NSString * const AVSampleRateKey = @"AVSampleRateKey";
NSString * const AVNumberOfChannelsKey = @"AVNumberOfChannelsKey";
NSString * const AVEncoderAudioQualityKey = @"AVEncoderAudioQualityKey";

NSString * const AVAudioSessionInterruptionNotification = @"AVAudioSessionInterruptionNotification";
NSString * const AVAudioSessionInterruptionOptionKey = @"AVAudioSessionInterruptionOptionKey";
NSString * const AVAudioSessionInterruptionTypeKey = @"AVAudioSessionInterruptionTypeKey";
