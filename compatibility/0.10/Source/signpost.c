#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

struct os_log_s;

extern bool os_signpost_enabled(struct os_log_s *log);
extern void _os_log_impl(void *image, struct os_log_s *log, uint8_t type,
                         const char *format, uint8_t *arguments, uint32_t size);
extern void _os_log_internal(void *image, struct os_log_s *log, uint8_t type, const char *format, ...);

void _os_signpost_emit_with_name_impl(void *image, struct os_log_s *log, uint8_t type,
                                     uint64_t id, const char *name, const char *format,
                                     uint8_t *arguments, uint32_t size)
{
    if (!os_signpost_enabled(log)) {
        return;
    }
    _os_log_internal(image, log, 0, "Signpost %s (%llu) type %u",
                     name ? name : "", (unsigned long long)id, (unsigned int)type);
    if (format != NULL) {
        _os_log_impl(image, log, 0, format, arguments, size);
    }
}
