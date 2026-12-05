#import "EventKit.h"
#import "CoreSpotlight.h"
#import "FoundationAdditions.h"
#import <CoreFoundation/CoreFoundation.h>
#include <bzlib.h>
#include <stdio.h>
#include <string.h>

@interface SBApplication : NSObject
+ (instancetype)applicationWithBundleIdentifier:(NSString *)identifier;
@end
@interface FIFinderSyncController : NSObject
+ (BOOL)isExtensionEnabled;
@end

static void Require(BOOL ok, const char *check) {
    if (!ok) {
        fprintf(stderr, "PD_FIXTURE_FAIL %s\n", check);
        exit(1);
    }
}

static void TestBzip2(void) {
    char contents[] = "PureDarwin actual bzip2 roundtrip";
    char compressed[256], decoded[256];
    unsigned compressedLength = sizeof(compressed), decodedLength = sizeof(decoded);
    Require(BZ2_bzBuffToBuffCompress(compressed, &compressedLength, contents, sizeof(contents), 9, 0, 30) == BZ_OK,
            "bzip2 compression");
    Require(BZ2_bzBuffToBuffDecompress(decoded, &decodedLength, compressed, compressedLength, 0, 0) == BZ_OK &&
            decodedLength == sizeof(contents) && memcmp(decoded, contents, sizeof(contents)) == 0, "bzip2 roundtrip");
    puts("PD_BZIP2_PASS compressed and decompressed data");
}

static void TestCalendar(void) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *dir = [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Calendars/PureDarwin"];
    NSString *file = [dir stringByAppendingPathComponent:@"fixture.ics"];
    Require([fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:NULL], "create calendar directory");
    NSString *source = @"BEGIN:VCALENDAR\r\nVERSION:2.0\r\nBEGIN:VEVENT\r\nUID:long-event\r\n"
        "SUMMARY:Darwin\\, chang\r\n elog\r\nDTSTART:20261204T110000Z\r\nDTEND:20261204T130000Z\r\n"
        "BEGIN:VALARM\r\nDESCRIPTION:Do not overwrite notes\r\nEND:VALARM\r\nEND:VEVENT\r\n"
        "BEGIN:VEVENT\r\nUID:short-event\r\nDTSTART:20261204T080000Z\r\nSUMMARY:Outside range\r\nEND:VEVENT\r\n"
        "END:VCALENDAR\r\n";
    Require([source writeToFile:file atomically:YES encoding:NSUTF8StringEncoding error:NULL], "write .ics");
    EKEventStore *store = [[[EKEventStore alloc] init] autorelease];
    EKCalendar *calendar = [store calendarWithIdentifier:@"fixture.ics"];
    Require(calendar && !calendar.allowsContentModifications, "local read-only calendar");
    NSDate *start = [NSDate dateWithTimeIntervalSince1970:1796385600.0];
    NSDate *end = [start dateByAddingTimeInterval:3600];
    NSPredicate *query = [store predicateForEventsWithStartDate:start endDate:end calendars:@[calendar]];
    NSArray *events = [store eventsMatchingPredicate:query];
    Require([events count] == 1, "range includes overlapping event only");
    EKEvent *event = [events objectAtIndex:0];
    Require([event.title isEqualToString:@"Darwin, changelog"] && [event.eventIdentifier hasSuffix:@":long-event"] &&
            !event.notes, "unfolded summary, escaped comma, stable UID");
    NSError *error = nil;
    Require(![store saveEvent:event span:0 commit:YES error:&error] && error, "read-only mutation failure");
    [fm removeItemAtPath:file error:NULL];
    puts("PD_EVENTKIT_PASS local .ics event, date overlap, escaped text, write rejected");
}
typedef void (^IndexOperation)(CSSearchableIndexCompletion);
static void WaitForIndex(IndexOperation operation) {
    dispatch_semaphore_t semaphore = dispatch_semaphore_create(0);
    operation(^(NSError *error) {
        if (error) fprintf(stderr, "%s\n", [[error description] UTF8String]);
        Require(!error, "local indexing request");
        dispatch_semaphore_signal(semaphore);
    });
    Require(dispatch_semaphore_wait(semaphore, dispatch_time(DISPATCH_TIME_NOW, 8 * NSEC_PER_SEC)) == 0,
            "local indexing completion");
    dispatch_release(semaphore);
}

static NSDictionary *ReadIndex(void) {
    NSString *path = [NSHomeDirectory() stringByAppendingPathComponent:
        @"Library/Application Support/PureDarwin/CoreSpotlight/6e61746976652d6669787475726573/66697874757265.plist"];
    NSData *data = [NSData dataWithContentsOfFile:path];
    Require(data != nil, "persisted index file");
    return [NSPropertyListSerialization propertyListWithData:data options:NSPropertyListImmutable format:NULL error:NULL];
}

static void TestSpotlight(void) {
    CSSearchableIndex *index = [[[CSSearchableIndex alloc] initWithName:@"fixture"] autorelease];
    CSSearchableItemAttributeSet *attrs = [[[CSSearchableItemAttributeSet alloc] initWithItemContentType:@"public.text"] autorelease];
    attrs.title = @"Offline article";
    attrs.keywords = @[@"rss", @"Darwin"];
    attrs.thumbnailData = [NSData dataWithBytes:"PNG" length:3];
    CSSearchableItem *item = [[[CSSearchableItem alloc] initWithUniqueIdentifier:@"article-1"
        domainIdentifier:@"feed" attributeSet:attrs] autorelease];
    WaitForIndex(^(CSSearchableIndexCompletion done) { [index indexSearchableItems:@[item] completionHandler:done]; });
    NSDictionary *record = [ReadIndex() objectForKey:@"article-1"];
    Require([[[record objectForKey:@"attributes"] objectForKey:@"title"] isEqual:@"Offline article"],
            "local search attributes persisted");
    CSSearchableIndex *reopened = [[[CSSearchableIndex alloc] initWithName:@"fixture"] autorelease];
    WaitForIndex(^(CSSearchableIndexCompletion done) {
        [reopened deleteSearchableItemsWithDomainIdentifiers:@[@"feed"] completionHandler:done];
    });
    Require([ReadIndex() count] == 0, "reopened local search index domain delete");
    puts("PD_CORESPOTLIGHT_PASS indexing, persistent attributes, and domain deletion");
}

static void TestFoundation(void) {
    NSNumber *yes = (NSNumber *)kCFBooleanTrue;
    NSNumber *no = (NSNumber *)kCFBooleanFalse;
    Require([yes longLongValue] == 1 && [no longLongValue] == 0 &&
            [yes unsignedIntegerValue] == 1 && [no unsignedLongLongValue] == 0, "CFBoolean integer bridging");
    Require([NSFileBusy isEqualToString:@"NSFileBusy"], "file attribute key");
    Require([NSURLConnection canHandleRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:@"https://example.invalid"]]] &&
            ![NSURLConnection canHandleRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:@"unknown://host"]]],
            "legacy URL capability");
    NSPipe *pipe = [NSPipe pipe];
    NSFileHandle *reader = [pipe fileHandleForReading];
    NSData *expected = [NSData dataWithBytes:"archive result" length:14];
    __block BOOL completed = NO;
    id observer = [[NSNotificationCenter defaultCenter] addObserverForName:NSFileHandleReadCompletionNotification
        object:reader queue:nil usingBlock:^(NSNotification *notice) {
            NSData *data = [[notice userInfo] objectForKey:NSFileHandleNotificationDataItem];
            Require([data isEqual:expected], "background file handle payload");
            completed = YES;
            CFRunLoopStop(CFRunLoopGetCurrent());
        }];
    [reader readInBackgroundAndNotify];
    [[pipe fileHandleForWriting] writeData:expected];
    CFRunLoopRunInMode(kCFRunLoopDefaultMode, 4, false);
    [[NSNotificationCenter defaultCenter] removeObserver:observer];
    Require(completed, "background read run-loop notification");
    puts("PD_FOUNDATION_PASS bridged boolean values, legacy URL capability and background pipe read");
}

int main(void) {
    @autoreleasepool {
        setvbuf(stdout, NULL, _IONBF, 0);
        TestBzip2();
        TestCalendar();
        TestSpotlight();
        TestFoundation();
        Require(![FIFinderSyncController isExtensionEnabled] &&
                [SBApplication applicationWithBundleIdentifier:@"com.apple.iCal"] == nil, "optional integration state");
        puts("PD_INTEGRATIONS_PASS Finder extension disabled and Apple Events proxy unavailable");
    }
    return 0;
}
