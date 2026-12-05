#import "PDCoding.h"
#import <Foundation/NSString.h>
#import <Foundation/NSData.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSArray.h>
void pd_archive_bytes(NSKeyedArchiver *archive,const char *key,const uint8_t *bytes,NSUInteger length) {
    [archive encodeBytes:bytes length:length forKey:[NSString stringWithUTF8String:key]];
}
const uint8_t *pd_unarchive_bytes(NSKeyedUnarchiver *archive,const char *key,NSUInteger *length) {
    NSString *name=[NSString stringWithUTF8String:key];
    *length=0;
    // The guest unarchiver keeps an empty active-container stack when opened
    // for direct keyed reads. Read the plist root dictionary in that case.
    // Never use decodeObjectForKey: to retrieve this raw, typed byte payload.
    id container=[archive->_containers lastObject] ?: archive->_root;
    if (![container isKindOfClass:[NSDictionary class]]) return NULL;
    id data=[container objectForKey:name];
    if (![data isKindOfClass:[NSData class]]) return NULL;
    *length=[data length];
    return [data bytes];
}
NSKeyedArchiver *pd_archive_create(void) { return [[[NSKeyedArchiver alloc] initRequiringSecureCoding:YES] autorelease]; }
NSData *pd_archive_finish(NSKeyedArchiver *archive) { [archive finishEncoding]; return [archive encodedData]; }
NSKeyedUnarchiver *pd_archive_read(NSData *data) { return [[[NSKeyedUnarchiver alloc] initForReadingFromData:data error:NULL] autorelease]; }
