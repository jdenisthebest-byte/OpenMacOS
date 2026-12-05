#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>
typedef struct _posix_spawn_file_actions *pd_actions;
extern int posix_spawn_file_actions_init(pd_actions *);
extern int posix_spawn_file_actions_destroy(pd_actions *);
extern int posix_spawn_file_actions_adddup2(pd_actions *,int,int);
extern int posix_spawn_file_actions_addclose(pd_actions *,int);
extern int posix_spawn_file_actions_addfchdir_np(pd_actions *,int);
extern int posix_spawn(pid_t *,const char *,const pd_actions *,const void *,char *const [],char *const []);
extern int pd_native_open(const char *,int,...) __asm("_open");
extern int pd_native_close(int) __asm("_close");
extern pid_t pd_native_waitpid(pid_t,int *,int) __asm("_waitpid");

int main(int argc,char **argv) {
    struct stat info;
    if (argc==3 && strcmp(argv[1],"child")==0) {
        return stat(".",&info) || (uintmax_t)info.st_ino!=strtoumax(argv[2],NULL,10);
    }
    if (argc!=1 || argv[0][0]!='/') { fprintf(stderr,"fixture requires absolute path\n");return 1; }
    char source[]="/tmp/pd-spawn-fchdir.XXXXXX", moved[160], inode[48];
    struct stat cwd0,cwd1;
    if (!mkdtemp(source) || stat(".",&cwd0)) return 2;
    snprintf(moved,sizeof(moved),"%s.moved",source);
    int fd=pd_native_open(source,O_RDONLY|O_DIRECTORY);
    if (fd<0 || fstat(fd,&info) || rename(source,moved)) return 3;
    snprintf(inode,sizeof(inode),"%" PRIuMAX,(uintmax_t)info.st_ino);
    pd_actions actions=NULL;
    if (posix_spawn_file_actions_init(&actions) || posix_spawn_file_actions_addfchdir_np(&actions,-1)!=EBADF) return 4;
    for (int i=0;i<6;++i) if (posix_spawn_file_actions_addfchdir_np(&actions,fd)) return 6;
    char *child[]={argv[0],"child",inode,NULL};
    char *const env[]={"PATH=/usr/bin:/bin",NULL};
    pid_t pid;
    int out=posix_spawn(&pid,argv[0],&actions,NULL,child,env);
    if (out) { fprintf(stderr,"positive spawn returned %d\n",out);return 8; }
    int status;
    if (pd_native_waitpid(pid,&status,0)!=pid || !WIFEXITED(status) || WEXITSTATUS(status)!=0) return 9;
    if (stat(".",&cwd1) || cwd0.st_ino!=cwd1.st_ino || cwd0.st_dev!=cwd1.st_dev) return 10;
    posix_spawn_file_actions_destroy(&actions);
    pd_native_close(99);
    if (posix_spawn_file_actions_init(&actions) || posix_spawn_file_actions_addfchdir_np(&actions,99)) return 11;
    out=posix_spawn(&pid,argv[0],&actions,NULL,child,env);
    if (out!=EBADF) { fprintf(stderr,"invalid descriptor spawn returned %d\n",out);return 12; }
    posix_spawn_file_actions_destroy(&actions);
    pd_native_close(fd);
    rmdir(moved);
    printf("PD_POSIX_FCHDIR_PASS growth, renamed directory inode, parent cwd, bad fd\n");
    return 0;
}
