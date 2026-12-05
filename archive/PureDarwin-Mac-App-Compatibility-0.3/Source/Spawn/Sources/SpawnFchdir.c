#include <errno.h>
#include <limits.h>
#include <stdint.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>

/* Layout of the pinned PureDarwin x86-64 sys/spawn_internal.h. This
   lab overlay sends the kernel's real fd-relative action, not a path. */
enum { PD_PSFA_FCHDIR = 6, PD_OPEN_PATH_MAX = 1024 };
typedef struct {
    int type, fd;
    union {
        struct { int flags; uint16_t mode; char path[PD_OPEN_PATH_MAX]; } open_args;
        int dup_fd;
        char chdir_path[PD_OPEN_PATH_MAX];
    } args;
} action;
struct _posix_spawn_file_actions {
    int capacity, count;
    action items[];
};
typedef struct _posix_spawn_file_actions *pd_spawn_actions_t;
_Static_assert(offsetof(struct _posix_spawn_file_actions,items)==8,"actions header projection");
_Static_assert(sizeof(action)==1040 && offsetof(action,fd)==4,"actions record projection");

int posix_spawn_file_actions_addfchdir_np(pd_spawn_actions_t *holder,int fd) {
    if (!holder || !*holder) return EINVAL;
    if (fd<0) return EBADF;
    pd_spawn_actions_t actions=*holder;
    const int cap=actions->capacity, count=actions->count;
    if (cap<=0 || count<0 || count>cap) return EINVAL;
    if (count==cap) {
        if (cap>INT_MAX/2) return ENOMEM;
        int next=cap*2;
        if ((size_t)next>(SIZE_MAX-sizeof(*actions))/sizeof(action)) return ENOMEM;
        pd_spawn_actions_t expanded=realloc(actions,sizeof(*actions)+(size_t)next*sizeof(action));
        if (!expanded) return ENOMEM;
        actions=expanded;
        actions->capacity=next;
        *holder=actions;
    }
    action a={0};
    a.type=PD_PSFA_FCHDIR;
    a.fd=fd;
    actions->items[count]=a;
    actions->count=count+1;
    return 0;
}
