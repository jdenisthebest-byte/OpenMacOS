#import <Foundation/NSObject.h>
#include <stdint.h>
#include <stdbool.h>
#include <stdarg.h>
__attribute__((objc_runtime_name("OS_object")))
@interface OS_os_log : NSObject
@end
typedef OS_os_log *os_log_t;
typedef enum : uint8_t { PD_LOG_DEFAULT = 0x00 } os_log_type_t;
os_log_t _Nonnull os_log_create(const char * _Nonnull subsystem, const char * _Nonnull category);
void pd_swift_os_vlog(os_log_t _Nonnull object, os_log_type_t type,
                     const char * _Nonnull format, va_list args, const void * _Nonnull image);
bool pd_swift_os_enabled(os_log_t _Nonnull object, os_log_type_t type);
