#include <mach/mach_types.h>
#include <mach/task_info.h>
#include <mach/i386/thread_status.h>
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>

extern mach_port_t mach_task_self_;
extern kern_return_t task_for_pid(mach_port_t, int, mach_port_t *);
extern kern_return_t task_info(mach_port_t, task_flavor_t, task_info_t, mach_msg_type_number_t *);
extern kern_return_t task_threads(mach_port_t, thread_act_array_t *, mach_msg_type_number_t *);
extern kern_return_t thread_get_state(mach_port_t, int, thread_state_t, mach_msg_type_number_t *);
extern kern_return_t mach_vm_read_overwrite(mach_port_t, uint64_t, uint64_t, uint64_t, uint64_t *);
extern kern_return_t mach_port_deallocate(mach_port_t, mach_port_t);
extern kern_return_t mach_vm_deallocate(mach_port_t, uint64_t, uint64_t);

static int read_task(mach_port_t target, uint64_t address, void *out, size_t len) {
    uint64_t n=0;
    return address && mach_vm_read_overwrite(target,address,len,(uintptr_t)out,&n)==0 && n==len;
}
static void dump_images(mach_port_t target) {
    struct task_dyld_info info = {0};
    mach_msg_type_number_t count=TASK_DYLD_INFO_COUNT;
    if (task_info(target,TASK_DYLD_INFO,(task_info_t)&info,&count)) return;
    struct { uint32_t version, count; uint64_t array; } images;
    if (!read_task(target,info.all_image_info_addr,&images,sizeof(images))) return;
    for(uint32_t i=0;i<images.count && i<256;i++) {
        struct { uint64_t base, path, when; } item;
        if (!read_task(target,images.array+sizeof(item)*i,&item,sizeof(item))) continue;
        char path[320] = {0};
        // Reading one byte at a time avoids crossing an unmapped page.
        for(size_t j=0;j+1<sizeof(path);j++) {
            if(!read_task(target,item.path+j,&path[j],1) || !path[j]) break;
        }
        printf("PD_IMAGE base=%" PRIx64 " path=%s\n",item.base,path);
    }
}
int main(int argc, char **argv) {
    if(argc!=2) return 2;
    int pid=atoi(argv[1]);
    if(pid<=1) return 2;
    mach_port_t target=MACH_PORT_NULL;
    const kern_return_t kr=task_for_pid(mach_task_self_,pid,&target);
    if(kr || !target) {printf("PD_SAMPLE_NO_TASK pid=%d kr=%d\n",pid,kr);return 1;}
    dump_images(target);
    thread_act_array_t list=NULL; mach_msg_type_number_t count=0;
    if(task_threads(target,&list,&count)) return 1;
    for(unsigned i=0;i<count && i<16;i++) {
        x86_thread_state64_t state={0}; mach_msg_type_number_t n=x86_THREAD_STATE64_COUNT;
        if(thread_get_state(list[i],x86_THREAD_STATE64,(thread_state_t)&state,&n)) continue;
        printf("PD_THREAD index=%u rip=%llx rbp=%llx rsp=%llx rdi=%llx rsi=%llx rdx=%llx r13=%llx\n",i,
            state.__rip,state.__rbp,state.__rsp,state.__rdi,state.__rsi,state.__rdx,state.__r13);
        uint64_t rbp=state.__rbp;
        for(unsigned j=0;j<64;j++) {
            uint64_t frame[2];
            if(rbp<(uint64_t)state.__rsp || rbp-(uint64_t)state.__rsp>4*1024*1024 || rbp%8 ||
               !read_task(target,rbp,frame,sizeof(frame))) break;
            printf("PD_FRAME index=%u frame=%u pc=%" PRIx64 "\n",i,j,frame[1]);
            if(frame[0]<=rbp || frame[0]-rbp>1*1024*1024) break;
            rbp=frame[0];
        }
    }
    for(unsigned i=0;i<count;i++) mach_port_deallocate(mach_task_self_,list[i]);
    mach_vm_deallocate(mach_task_self_,(uintptr_t)list,sizeof(mach_port_t)*count);
    mach_port_deallocate(mach_task_self_,target);
    return 0;
}
