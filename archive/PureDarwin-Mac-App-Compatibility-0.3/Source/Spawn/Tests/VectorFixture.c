#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/uio.h>
#include <unistd.h>
extern int pd_native_close(int) __asm("_close");
extern ssize_t pd_native_preadv(int,const struct iovec *,int,off_t) __asm("_preadv");
extern ssize_t pd_native_pwritev(int,const struct iovec *,int,off_t) __asm("_pwritev");
int main(void) {
    char path[]="/tmp/pd-vector-test.XXXXXX";
    int fd=mkstemp(path);
    if (fd<0) return 1;
    char a[]="ab",b[]="xyz",x[2]={0},y[3]={0};
    struct iovec in[]={{a,2},{b,3}},out[]={{x,2},{y,3}};
    ssize_t w=pd_native_pwritev(fd,in,2,4);
    if (w!=5) {fprintf(stderr,"writev=%zd errno=%d\n",w,errno);return 2;}
    if (lseek(fd,0,SEEK_CUR)!=0 || pd_native_preadv(fd,out,2,4)!=5 ||
        memcmp(x,"ab",2) || memcmp(y,"xyz",3) || lseek(fd,0,SEEK_CUR)!=0) return 3;
    if (pd_native_preadv(fd,out,2,8)!=1) return 4;
    if (pd_native_preadv(-1,out,2,0)!=-1 || errno!=EBADF) return 5;
    pd_native_close(fd);unlink(path);
    puts("PD_POSIX_VECTOR_PASS read/write, preserved file offset, short EOF, EBADF");
    return 0;
}
