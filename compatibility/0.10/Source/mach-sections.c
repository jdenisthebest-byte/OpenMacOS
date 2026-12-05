#include <stddef.h>

struct mach_header_64;
extern const struct mach_header_64 *_NSGetMachExecuteHeader(void);
extern char *getsectdatafromheader_64(const struct mach_header_64 *, const char *, const char *, unsigned long *);

char *getsectdata(const char *segment, const char *section, unsigned long *size)
{
    if (size == NULL) {
        return NULL;
    }
    *size = 0;
    const struct mach_header_64 *header = _NSGetMachExecuteHeader();
    if (header == NULL || segment == NULL || section == NULL) {
        return NULL;
    }
    return getsectdatafromheader_64(header, segment, section, size);
}

void sys_icache_invalidate(void *address, size_t length)
{
    /* Intel's instruction and data caches are coherent. Keep compiler writes ordered. */
    (void)address;
    (void)length;
    __asm__ volatile("" ::: "memory");
}
