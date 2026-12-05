#include <stdint.h>
#include <stddef.h>
#include <dispatch/dispatch.h>
#include <Foundation/NSLock.h>

typedef struct {
    uint32_t index;
    int32_t type;
    int32_t address;
    char name[32];
} PDInterfaceInfo;

size_t pd_read_interfaces(PDInterfaceInfo *output, size_t capacity);
typedef void (*PDMonitorCallback)(void *);
void *pd_start_path_monitor(dispatch_queue_t queue, void *context,
                            PDMonitorCallback tick, PDMonitorCallback dispose);
void pd_cancel_path_monitor(void *source);
