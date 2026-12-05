#import <Foundation/NSKeyedArchiver.h>
#import <Foundation/NSKeyedUnarchiver.h>
void pd_archive_bytes(NSKeyedArchiver * _Nonnull archive,const char * _Nonnull key,
                      const uint8_t * _Nullable bytes,NSUInteger length);
const uint8_t * _Nullable pd_unarchive_bytes(NSKeyedUnarchiver * _Nonnull archive,
                                              const char * _Nonnull key,NSUInteger * _Nonnull length);
NSKeyedArchiver * _Nonnull pd_archive_create(void);
NSData * _Nullable pd_archive_finish(NSKeyedArchiver * _Nonnull archive);
NSKeyedUnarchiver * _Nullable pd_archive_read(NSData * _Nonnull data);

/* Secure reader for the guest's native, property-list-backed archive format. */
#import <Foundation/NSDate.h>
id _Nullable pd_unarchive_secure_root(NSData * _Nonnull data,Class _Nonnull expected);
id _Nullable pd_decode_secure_leaf(NSCoder * _Nonnull coder,Class _Nonnull expected,const char * _Nonnull key);
NSDate * _Nonnull pd_nsdate_from_interval(double value);
double pd_nsdate_interval(NSDate * _Nonnull value);
