#include <pthread.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <sys/mman.h>
#import <Foundation/NSData.h>
#import <Foundation/NSURL.h>
#import "PDMeasurement.h"
NSData * _Nullable pd_read_data(NSURL * _Nonnull url, NSUInteger opts);
int pd_write_data(NSData * _Nonnull bytes, NSURL * _Nonnull url, NSUInteger opts);
NSURL * _Nullable pd_url_parse(const char * _Nonnull value);
NSURL * _Nonnull pd_url_file(const char * _Nonnull path,int directory);
NSURL * _Nonnull pd_url_standardize(NSURL * _Nonnull url);
NSURL * _Nonnull pd_url_resolve(NSURL * _Nonnull url);
NSURL * _Nonnull pd_url_delete_path(NSURL * _Nonnull url);
NSURL * _Nonnull pd_url_delete_extension(NSURL * _Nonnull url);
NSURL * _Nonnull pd_url_append(NSURL * _Nonnull url,const char * _Nonnull path);
const char * _Nullable pd_url_property(NSURL * _Nonnull url,int kind);
int pd_url_file_p(NSURL * _Nonnull url);
int pd_url_directory_p(NSURL * _Nonnull url);
const char * _Nullable pd_b64(NSData * _Nonnull bytes);
void pd_copy_bytes(void * _Nonnull output,const void * _Nonnull input,size_t count);
#import <Foundation/NSUndoManager.h>
const char * _Nonnull pd_localized(const char * _Nonnull key, const char * _Nonnull fallback);
void pd_set_undo_name(NSUndoManager * _Nonnull undo, const char * _Nonnull name);
int pd_unmap(void * _Nonnull p,size_t length);
#import <Foundation/NSCharacterSet.h>
NSCharacterSet * _Nonnull pd_char_set(int kind);
int pd_char_has(NSCharacterSet * _Nonnull set,uint32_t scalar);
typedef NSString *NSNotificationName __attribute__((swift_wrapper(struct)));
@class NSDictionary, NSArray;
@interface NSNotification : NSObject
+ (instancetype _Nonnull)notificationWithName:(NSNotificationName _Nonnull)name
                                      object:(id _Nullable)object
                                    userInfo:(NSDictionary * _Nullable)userInfo;
@end
NSNotificationName _Nonnull pd_notification_name(NSNotification * _Nonnull n);
id _Nullable pd_notification_object(NSNotification * _Nonnull n);
NSDictionary * _Nullable pd_notification_info(NSNotification * _Nonnull n);
NSArray * _Nullable pd_info_keys(NSDictionary * _Nonnull d);
NSUInteger pd_info_key_count(NSArray * _Nonnull a);
id _Nullable pd_info_key_at(NSArray * _Nonnull a,NSUInteger i);
id _Nullable pd_info_value(NSDictionary * _Nonnull d,id _Nonnull key);
const char * _Nullable pd_nsstring_utf8(id _Nonnull value);
NSURL * _Nullable pd_url_parse_relative(const char * _Nonnull value, NSURL * _Nullable base);
#import <Foundation/NSString.h>
#include <sys/time.h>
NSRange pd_string_search(const char * _Nonnull text,const char * _Nonnull needle,NSUInteger options);
void pd_realtime(struct timespec * _Nonnull ts);
typedef NSString *NSURLResourceKey __attribute__((swift_wrapper(struct)));
const char * _Nullable pd_encoded_path(NSURL * _Nonnull url);
int pd_file_kind(const char * _Nonnull path, unsigned * _Nonnull flags);
#include <time.h>
size_t pd_strftime(char * _Nonnull buf, size_t length,const char * _Nonnull fmt, const struct tm * _Nonnull info);
NSString * _Nonnull pd_resource_key(int which);
#import <Foundation/NSError.h>
NSError * _Nonnull pd_error_make(const char * _Nonnull domain,NSInteger code,const char * _Nonnull text);
const char * _Nullable pd_error_description(NSError * _Nonnull error);
const char * _Nullable pd_error_domain(NSError * _Nonnull error);
NSInteger pd_error_code(NSError * _Nonnull error);
#include "../AttributedPort/PDString.h"
#ifdef PD_OBJECT_SWIFT_IMPORTS
#include "../AttributedPort/PDObjects.h"
#endif

#ifdef PD_UNDO_SWIFT_IMPORTS
#include "../AttributedPort/PDUndo.h"
#endif
#ifdef PD_ARCHIVE_SWIFT_IMPORTS
#include "../AttributedPort/PDCoding.h"
#include "../AttributedPort/BPlistTrailer.h"
#endif
#ifdef PD_PUBLISHERS_SWIFT_IMPORT
#include "../Port/PublisherImports.h"
#endif
