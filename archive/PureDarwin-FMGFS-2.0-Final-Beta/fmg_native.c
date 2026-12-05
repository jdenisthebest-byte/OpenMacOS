/* FMG 2.0 beta: bounded native extract, verify and indexed range read.
 * Validated file descriptors and descriptors are supplied by the parser.
 * All range output is private until all intersecting blocks pass CRC. */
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

typedef struct { uint64_t src, dst; uint32_t raw, stored, crc; int fd; } job;
typedef struct { uint64_t src, dst; uint32_t raw, stored, crc, skip, take; } range_job;
typedef struct {
    int input, mode;
    const job *jobs;
    const range_job *ranges;
    unsigned char *result;
    size_t count, input_cap, output_cap;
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
    unsigned char *in=malloc(q->input_cap), *out=malloc(q->output_cap ? q->output_cap : 1);
    ZSTD_DCtx *ctx=ZSTD_createDCtx();
    if(!in || !out || !ctx) { atomic_store(&q->error,1); goto done; }
    while(!atomic_load(&q->error)) {
        size_t i=atomic_fetch_add(&q->next,1);
        if(i>=q->count) break;
        job j; uint32_t skip=0,take=0;
        if(q->mode==2) {
            const range_job *r=&q->ranges[i];
            j=(job){r->src,r->dst,r->raw,r->stored,r->crc,-1};skip=r->skip;take=r->take;
        } else j=q->jobs[i];
        /* Complete range blocks decode directly into the final private result.
         * Partial blocks need a scratch buffer to verify bytes outside the slice. */
        int direct=q->mode==2 && skip==0 && take==j.raw;
        unsigned char *raw=direct?q->result+j.dst:out;
        unsigned char *compressed=j.stored==j.raw?(direct?raw:in):in;
        if(exact_io(q->input,compressed,j.stored,j.src,0)) {atomic_store(&q->error,2);break;}
        if(j.stored==j.raw) raw=compressed;
        else {
            size_t n=ZSTD_decompressDCtx(ctx,raw,j.raw,compressed,j.stored);
            if(ZSTD_isError(n)||n!=j.raw) {atomic_store(&q->error,3);break;}
        }
        if(libdeflate_crc32(0,raw,j.raw)!=j.crc) {atomic_store(&q->error,4);break;}
        if(q->mode==2 && !direct) memcpy(q->result+j.dst,raw+skip,take);
    }
done:
    ZSTD_freeDCtx(ctx);free(in);free(out);return NULL;
}
static int run(queue *q,unsigned workers) {
    if(!workers||workers>4||q->count>65536) return 6;
    if(!q->count) return 0;
    if(workers>q->count) workers=(unsigned)q->count;
    pthread_t threads[3];unsigned n=0;
    for(;n+1<workers;n++) if(pthread_create(&threads[n],NULL,worker,q)) {atomic_store(&q->error,1);break;}
    worker(q);
    for(unsigned i=0;i<n;i++) pthread_join(threads[i],NULL);
    return atomic_load(&q->error);
}
static int valid(uint64_t src,uint32_t raw,uint32_t stored,size_t cap) {
    return stored && stored<=raw && raw<=cap && src<=((uint64_t)INT64_MAX)-stored;
}
static int decode(int input,const job *jobs,size_t count,unsigned workers,size_t capacity,int mode) {
    if(input<0||!capacity||capacity>32u*1024u*1024u||count>65536||(!jobs&&count)) return 6;
    queue q={.input=input,.mode=mode,.jobs=jobs,.count=count,.input_cap=1,.output_cap=0,.next=0,.error=0};
    for(size_t i=0;i<count;i++) {
        const job *j=&jobs[i];
        if(!valid(j->src,j->raw,j->stored,capacity)|| (mode==0 && (j->fd<0||j->dst>((uint64_t)INT64_MAX)-j->raw))) return 6;
        if(j->stored>q.input_cap) q.input_cap=j->stored;
        if(j->stored!=j->raw && j->raw>q.output_cap) q.output_cap=j->raw;
    }
    return run(&q,workers);
}
int fmg_verify(int input,const job *jobs,size_t count,unsigned workers,size_t capacity) {
    return decode(input,jobs,count,workers,capacity,1);
}
int fmg_range(int input,const range_job *jobs,size_t count,unsigned workers,unsigned char *result,size_t length) {
    if(input<0||!result||!length||length>64u*1024u*1024u||!jobs||!count||count>65536) return 6;
    queue q={.input=input,.mode=2,.ranges=jobs,.result=result,.count=count,.input_cap=1,.output_cap=0,.next=0,.error=0};
    size_t next=0;
    for(size_t i=0;i<count;i++) {
        const range_job *j=&jobs[i];
        if(!valid(j->src,j->raw,j->stored,32u*1024u*1024u)||!j->take||j->skip>j->raw||j->take>j->raw-j->skip||j->dst!=next||j->take>length-next) return 6;
        next+=j->take;
        int direct=j->skip==0 && j->take==j->raw;
        if(!(direct && j->stored==j->raw) && j->stored>q.input_cap) q.input_cap=j->stored;
        if(!direct && j->stored!=j->raw && j->raw>q.output_cap) q.output_cap=j->raw;
    }
    if(next!=length) return 6;
    return run(&q,workers);
}

/* Keep v0.9 direct-write extraction path after prototype regression. */
typedef struct {
    int input;
    const job *jobs;
    size_t count, capacity;
    atomic_size_t next;
    atomic_int error;
} extract_queue;
static void *extract_worker(void *arg) {
    extract_queue *q=arg;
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
    extract_queue q={.input=input,.jobs=jobs,.count=count,.capacity=capacity,.next=0,.error=0};
    pthread_t threads[3];unsigned n=0;
    for(;n+1<workers;n++) if(pthread_create(&threads[n],NULL,extract_worker,&q)) {atomic_store(&q.error,1);break;}
    extract_worker(&q);
    for(unsigned i=0;i<n;i++) pthread_join(threads[i],NULL);
    return atomic_load(&q.error);
}
