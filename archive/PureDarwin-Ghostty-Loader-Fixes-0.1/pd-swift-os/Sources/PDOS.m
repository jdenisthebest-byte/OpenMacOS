#import "PDOS.h"
// This is an exported native PureDarwin libSystem SPI, not a reimplementation
// of the variadic encoder. The supplied image address is for attribution.
extern void os_log_with_args(os_log_t, os_log_type_t, const char *, va_list, void *);
void pd_swift_os_vlog(os_log_t object, os_log_type_t type,
                     const char *format, va_list args, const void *image) {
    os_log_with_args(object, type, format, args, (void *)image);
}
extern bool os_log_type_enabled(os_log_t, os_log_type_t);
bool pd_swift_os_enabled(os_log_t object, os_log_type_t type) {
    return os_log_type_enabled(object, type);
}
