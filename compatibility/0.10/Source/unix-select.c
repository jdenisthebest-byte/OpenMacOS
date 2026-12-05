#include <sys/select.h>

extern int darwin_select(int, fd_set *, fd_set *, fd_set *, struct timeval *)
    __asm("_select$1050");
int openmac_select(int, fd_set *, fd_set *, fd_set *, struct timeval *)
    __asm("_select");

int openmac_select(int count, fd_set *readers, fd_set *writers,
                   fd_set *errors, struct timeval *timeout)
{
    return darwin_select(count, readers, writers, errors, timeout);
}
