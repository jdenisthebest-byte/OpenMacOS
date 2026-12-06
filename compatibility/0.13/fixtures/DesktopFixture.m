#import <Foundation/NSArray.h>
#import <Foundation/NSAutoreleasePool.h>
#import <Foundation/NSObject.h>
#import <Foundation/NSString.h>
#import <Foundation/NSValue.h>
#import <CoreGraphics/CGColor.h>
#include <stdio.h>

@interface CBCentralManager : NSObject
- (NSInteger)state;
- (BOOL)isScanning;
@end
@interface CBUUID : NSObject
+ (instancetype)UUIDWithString:(NSString *)string;
- (NSString *)UUIDString;
@end
@interface PHPhotoLibrary : NSObject
+ (instancetype)sharedPhotoLibrary;
+ (NSInteger)authorizationStatus;
- (BOOL)performChangesAndWait:(void (^)(void))changes error:(NSError **)error;
@end
@interface SFSpeechRecognizer : NSObject
- (BOOL)isAvailable;
@end
@interface MLMultiArray : NSObject
- (instancetype)initWithShape:(NSArray *)shape dataType:(NSInteger)type error:(NSError **)error;
- (NSInteger)count;
- (NSArray *)strides;
- (void *)dataPointer;
@end
extern CGColorRef MACaptionAppearanceCopyForegroundColor(CFIndex domain, CFIndex *behavior);
extern CGFloat MACaptionAppearanceGetRelativeCharacterSize(CFIndex domain, CFIndex *behavior);

static BOOL check(const char *provider, BOOL passed)
{
    printf("OPENMAC_PROVIDER_TEST %s %s\n", provider, passed ? "PASS" : "FAIL");
    return passed;
}

int main(void)
{
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    CBCentralManager *central = [[CBCentralManager alloc] init];
    CBUUID *uuid = [CBUUID UUIDWithString:@"00112233-4455-6677-8899-aabbccddeeff"];
    BOOL bluetooth = check("CoreBluetooth", [central state] == 2 && ![central isScanning] &&
        [[uuid UUIDString] isEqualToString:@"00112233-4455-6677-8899-AABBCCDDEEFF"] &&
        [CBUUID UUIDWithString:@"zz00"] == nil);
    NSError *error = nil;
    __block BOOL changed = NO;
    BOOL photos = check("Photos", [PHPhotoLibrary authorizationStatus] == 1 &&
        ![[PHPhotoLibrary sharedPhotoLibrary] performChangesAndWait:^{ changed = YES; } error:&error] &&
        !changed && error != nil);
    SFSpeechRecognizer *speech = [[SFSpeechRecognizer alloc] init];
    BOOL noSpeech = check("Speech", speech && ![speech isAvailable]);
    MLMultiArray *array = [[MLMultiArray alloc] initWithShape:@[@2, @3] dataType:0x10020 error:NULL];
    BOOL storage = check("CoreML", [array count] == 6 && [[array strides] isEqual:@[@3, @1]] &&
        [array dataPointer] && ((float *)[array dataPointer])[5] == 0);
    CGColorRef color = MACaptionAppearanceCopyForegroundColor(0, NULL);
    BOOL captions = check("MediaAccessibility", color && MACaptionAppearanceGetRelativeCharacterSize(0, NULL) == 1);
    if (color) CGColorRelease(color);
    [array release];
    [speech release];
    [central release];
    [pool drain];
    return bluetooth && photos && noSpeech && storage && captions ? 0 : 1;
}
