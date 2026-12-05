#import <mach/mach_time.h>
#import <dispatch/dispatch.h>
static inline dispatch_source_t pd_dispatch_timer(dispatch_queue_t queue) {
    return dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, queue);
}
#include <stdlib.h>
static inline void pd_fixture_failure(void) { exit(1); }
