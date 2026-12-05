#include "NetworkBridge.h"
#include <arpa/inet.h>
#include <ifaddrs.h>
#include <net/if.h>
#include <net/if_media.h>
#include <netinet/in.h>
#include <sys/ioctl.h>
#include <string.h>
#include <unistd.h>

static int InterfaceType(int socket, const char *name, unsigned flags) {
    if (flags & IFF_LOOPBACK) return 3;
    if (!strncmp(name, "pdp_ip", 6) || !strncmp(name, "wwan", 4)) return 2;
    struct ifmediareq media = {0};
    strlcpy(media.ifm_name, name, sizeof(media.ifm_name));
    if (socket >= 0 && ioctl(socket, SIOCGIFMEDIA, &media) == 0) {
        switch (IFM_TYPE(media.ifm_active)) {
        case IFM_IEEE80211: return 0;
        case IFM_ETHER: return 1;
        }
    }
    return 4;
}

size_t pd_read_interfaces(PDInterfaceInfo *output, size_t capacity) {
    struct ifaddrs *head = NULL;
    if (getifaddrs(&head) != 0) return 0;
    int fd = socket(AF_INET, SOCK_DGRAM, 0);
    size_t count = 0;
    for (struct ifaddrs *entry = head; entry; entry = entry->ifa_next) {
        if (!(entry->ifa_flags & IFF_UP) || !entry->ifa_addr || !entry->ifa_name) continue;
        int family = entry->ifa_addr->sa_family;
        if (family != AF_INET && family != AF_INET6) continue;
        uint32_t index = if_nametoindex(entry->ifa_name);
        if (!index) continue;
        uint32_t external = 0;
        if (family == AF_INET) {
            uint32_t address = ntohl(((struct sockaddr_in *)entry->ifa_addr)->sin_addr.s_addr);
            external = (address >> 24) != 127 && address != 0 && (address >> 16) != 0xa9fe;
        } else {
            struct in6_addr *address = &((struct sockaddr_in6 *)entry->ifa_addr)->sin6_addr;
            external = !IN6_IS_ADDR_LINKLOCAL(address) && !IN6_IS_ADDR_LOOPBACK(address) && !IN6_IS_ADDR_UNSPECIFIED(address);
        }
        size_t slot = 0;
        while (slot < count && output[slot].index != index) slot++;
        if (slot == count && count == capacity) continue;
        if (slot == count) {
            output[slot] = (PDInterfaceInfo){.index = index, .type = InterfaceType(fd, entry->ifa_name, entry->ifa_flags)};
            strlcpy(output[slot].name, entry->ifa_name, sizeof(output[slot].name));
            count++;
        }
        if (external && (entry->ifa_flags & IFF_RUNNING)) output[slot].address = 1;
    }
    if (fd >= 0) close(fd);
    freeifaddrs(head);
    return count;
}

void *pd_start_path_monitor(dispatch_queue_t queue, void *context,
                            PDMonitorCallback tick, PDMonitorCallback dispose) {
    dispatch_source_t source = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, queue);
    if (!source) return NULL;
    dispatch_source_set_event_handler(source, ^{ tick(context); });
    dispatch_source_set_cancel_handler(source, ^{ dispose(context); });
    dispatch_source_set_timer(source, DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC, NSEC_PER_SEC / 4);
    dispatch_resume(source);
    return source;
}
void pd_cancel_path_monitor(void *opaque) {
    if (!opaque) return;
    dispatch_source_t source = (dispatch_source_t)opaque;
    dispatch_source_cancel(source);
    dispatch_release(source);
}
