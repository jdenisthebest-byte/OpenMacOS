#include <errno.h>
#include <sys/syscall.h>
#include <sys/types.h>
#include <sys/uio.h>

static ssize_t pd_vector_syscall(long call,int fd,const struct iovec *vec,int count,off_t offset) {
    unsigned char failed;
    register off_t arg4 __asm__("r10")=offset;
    long result=0x02000000L|call;
    __asm__ volatile("syscall\n\tsetc %1"
       : "+a"(result), "=qm"(failed)
       : "D"((long)fd),"S"(vec),"d"((long)count),"r"(arg4)
       : "rcx","r11","memory","cc");
    if (failed) { errno=(int)result;return -1; }
    return (ssize_t)result;
}
ssize_t pd_preadv(int,const struct iovec *,int,off_t) __asm__("_preadv");
ssize_t pd_pwritev(int,const struct iovec *,int,off_t) __asm__("_pwritev");
ssize_t pd_preadv(int fd,const struct iovec *v,int n,off_t at) { return pd_vector_syscall(SYS_preadv,fd,v,n,at); }
ssize_t pd_pwritev(int fd,const struct iovec *v,int n,off_t at) { return pd_vector_syscall(SYS_pwritev,fd,v,n,at); }
