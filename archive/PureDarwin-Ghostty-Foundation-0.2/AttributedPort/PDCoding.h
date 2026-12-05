#import <Foundation/NSKeyedArchiver.h>
#import <Foundation/NSKeyedUnarchiver.h>
void pd_archive_bytes(NSKeyedArchiver * _Nonnull archive,const char * _Nonnull key,
                      const uint8_t * _Nullable bytes,NSUInteger length);
const uint8_t * _Nullable pd_unarchive_bytes(NSKeyedUnarchiver * _Nonnull archive,
                                              const char * _Nonnull key,NSUInteger * _Nonnull length);
NSKeyedArchiver * _Nonnull pd_archive_create(void);
NSData * _Nullable pd_archive_finish(NSKeyedArchiver * _Nonnull archive);
NSKeyedUnarchiver * _Nullable pd_archive_read(NSData * _Nonnull data);
