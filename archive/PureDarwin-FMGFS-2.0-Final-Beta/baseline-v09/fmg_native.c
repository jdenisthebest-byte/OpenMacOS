/* FMG v0.9 native block pipeline. The caller validates the complete tree and
 * owns all file descriptors. Workers never open paths or publish output. */
#define _POSIX_C_SOURCE 200809L
#define _FILE_OFFSET_BITS 64
#include <errno.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <pthread.h>
#include <stdatomic.h>
#include <zstd.h>
#include <libdeflate.h>

typedef struct {
    uint64_t src, dst;
    uint32_t raw, stored, crc;
    int fd;
} job;
typedef struct {
    int input;
    const job *jobs;
    size_t count, capacity;
    atomic_size_t next;
    atomic_int error;
} queue;
static int exact_io(int fd, void *buf, size_t len, uint64_t pos, int writing) {
    unsigned char *p=buf;
    while(len) {
        ssize_t n=writing ? pwrite(fd,p,len,(off_t)pos) : pread(fd,p,len,(off_t)pos);
        if(n<0 && errno==EINTR) continue;
        if(n<=0) return -1;
        p+=n; len-=(size_t)n; pos+=(uint64_t)n;
    }
    return 0;
}
static void *worker(void *arg) {
    queue *q=arg;
    unsigned char *in=malloc(q->capacity), *out=malloc(q->capacity);
    ZSTD_DCtx *ctx=ZSTD_createDCtx();
    if(!in || !out || !ctx) { atomic_store(&q->error,1); goto done; }
    while(!atomic_load(&q->error)) {
        size_t i=atomic_fetch_add(&q->next,1);
        if(i>=q->count) break;
        const job *j=&q->jobs[i];
        if(exact_io(q->input,in,j->stored,j->src,0)) {atomic_store(&q->error,2);break;}
        unsigned char *raw=in;
        if(j->stored!=j->raw) {
            size_t n=ZSTD_decompressDCtx(ctx,out,j->raw,in,j->stored);
            if(ZSTD_isError(n)||n!=j->raw) {atomic_store(&q->error,3);break;}
            raw=out;
        }
        if(libdeflate_crc32(0,raw,j->raw)!=j->crc) {atomic_store(&q->error,4);break;}
        if(exact_io(j->fd,raw,j->raw,j->dst,1)) {atomic_store(&q->error,5);break;}
    }
done:
    ZSTD_freeDCtx(ctx);free(in);free(out);return NULL;
}
int fmg_decode(int input,const job *jobs,size_t count,unsigned workers,size_t capacity) {
    if(!workers||workers>4||!capacity||capacity>32u*1024u*1024u||count>65536) return 6;
    for(size_t i=0;i<count;i++) if(!jobs[i].stored||jobs[i].stored>jobs[i].raw||jobs[i].raw>capacity||jobs[i].fd<0||jobs[i].src>((uint64_t)INT64_MAX)-jobs[i].stored||jobs[i].dst>((uint64_t)INT64_MAX)-jobs[i].raw) return 6;
    if(!count) return 0;
    if(workers>count) workers=(unsigned)count;
    queue q={.input=input,.jobs=jobs,.count=count,.capacity=capacity,.next=0,.error=0};
    pthread_t threads[3];unsigned n=0;
    for(;n+1<workers;n++) if(pthread_create(&threads[n],NULL,worker,&q)) {atomic_store(&q.error,1);break;}
    worker(&q);
    for(unsigned i=0;i<n;i++) pthread_join(threads[i],NULL);
    return atomic_load(&q.error);
}
