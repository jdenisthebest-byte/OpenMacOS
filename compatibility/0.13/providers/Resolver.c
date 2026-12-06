#include <resolv.h>
#include <string.h>

/* The address vector is the first member of the Darwin libresolv extension.
 * The existing resolver still owns initialization, search domains and sockets. */
struct __res_state_ext {
    union res_sockaddr_union addresses[MAXNS];
};

int res_getservers(res_state state, union res_sockaddr_union *addresses, int capacity)
{
    if (!state || state->nscount <= 0) return 0;
    const int count = state->nscount < MAXNS ? state->nscount : MAXNS;
    const struct __res_state_ext *extension = state->_u._ext.ext;
    for (int i = 0; addresses && i < count && i < capacity; ++i) {
        const struct sockaddr_in *v4 = extension ? &extension->addresses[i].sin : &state->nsaddr_list[i];
        memset(&addresses[i], 0, sizeof(addresses[i]));
        if (v4->sin_family == AF_INET) {
            addresses[i].sin = *v4;
        } else if (extension && v4->sin_family == AF_INET6) {
            addresses[i].sin6 = extension->addresses[i].sin6;
        }
    }
    return count;
}
