/* FMG v0.7: minimal Linux x86-64 launcher for already-installed Chromium.
 * No security flags, no new network listener, no privileged installation.
 * The Python CLI remains the full package-management implementation. */
#define _POSIX_C_SOURCE 200809L
#define _XOPEN_SOURCE 700
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

static void fail(const char *msg) { fprintf(stderr,"pd-chromium-fast: %s\n",msg); exit(1); }
static int alnum_ascii(unsigned char c) { return (c>='0'&&c<='9')||(c>='A'&&c<='Z')||(c>='a'&&c<='z'); }
static void join(char out[PATH_MAX],const char *a,const char *b) {
    int n=snprintf(out,PATH_MAX,"%s/%s",a,b); if(n<0||n>=PATH_MAX)fail("path too long");
}
static int hexid(const char *s) { if(strlen(s)!=64)return 0; for(;*s;s++)if(!((*s>='0'&&*s<='9')||(*s>='a'&&*s<='f')))return 0;return 1; }
static int profile_ok(const char *s) {
    size_t n=strlen(s); if(!n||n>64||!alnum_ascii((unsigned char)*s))return 0;
    for(;*s;s++)if(!alnum_ascii((unsigned char)*s)&&*s!='_'&&*s!='-'&&*s!='.')return 0;
    return 1;
}
static int url_ok(const char *s) {
    if(!strcmp(s,"about:blank"))return 1;
    if(strlen(s)>8192)return 0;
    const char *p=s;for(;*p;p++)if((unsigned char)*p<=32||(unsigned char)*p>=127||*p=='\\')return 0;
    p=!strncmp(s,"https://",8)?s+8:!strncmp(s,"http://",7)?s+7:NULL;
    if(!p||!alnum_ascii((unsigned char)*p))return 0;
    while(alnum_ascii((unsigned char)*p)||*p=='.'||*p=='-')p++;
    if(*p==':') { unsigned port=0; p++;if(*p<'0'||*p>'9')return 0;while(*p>='0'&&*p<='9'){port=port*10+(unsigned)(*p++-'0');if(port>65535)return 0;}if(!port)return 0; }
    return !*p||*p=='/'||*p=='?'||*p=='#';
}
static void private_dir(const char *p,int create) {
    struct stat st;
    if(create&&mkdir(p,0700)<0&&errno!=EEXIST)fail("cannot create profile directory");
    if(lstat(p,&st)<0||!S_ISDIR(st.st_mode)||st.st_uid!=getuid()||(st.st_mode&077))fail("store/profile must be a private user-owned directory");
}
static void runtime(const char *root,char exe[PATH_MAX]) {
    struct stat st;char base[PATH_MAX],path[PATH_MAX],resolved[PATH_MAX];unsigned char h[64];
    if(lstat(root,&st)<0||!S_ISDIR(st.st_mode)||!realpath(root,base))fail("invalid runtime directory");
    join(exe,root,"chromium");
    int fd=open(exe,O_RDONLY|O_NOFOLLOW|O_NONBLOCK);if(fd<0)fail("missing real executable chromium");
    if(fstat(fd,&st)<0||!S_ISREG(st.st_mode)||!(st.st_mode&0111)||read(fd,h,sizeof h)!=(ssize_t)sizeof h){close(fd);fail("invalid Chromium executable");}close(fd);
    if(memcmp(h,"\177ELF\002\001\001",7)||h[18]!=62||h[19]!=0)fail("expected x86-64 Linux ELF Chromium");
    const char *names[]={"resources.pak","icudtl.dat","chrome_crashpad_handler","locales"};
    size_t n=strlen(base);
    for(size_t i=0;i<sizeof names/sizeof *names;i++){join(path,root,names[i]);if(!realpath(path,resolved)||strncmp(resolved,base,n)||resolved[n]!='/')fail("missing or external runtime resource");}
}
static void json_string(const char *s) {
    putchar('"');for(;*s;s++){unsigned char c=(unsigned char)*s;if(c=='"'||c=='\\')printf("\\%c",c);else if(c<32)printf("\\u%04x",c);else putchar(c);}putchar('"');
}
static void option_arg(char out[PATH_MAX+64],const char *prefix,const char *value) {
    int n=snprintf(out,PATH_MAX+64,"%s%s",prefix,value);if(n<0||n>=PATH_MAX+64)fail("argument too long");
}
int main(int argc,char **argv) {
    char store_default[PATH_MAX],apps[PATH_MAX],entry[PATH_MAX],root[PATH_MAX],exe[PATH_MAX],profiles[PATH_MAX],profile_path[PATH_MAX],profile_arg[PATH_MAX+64],cache_arg[64],profile_default[32];
    const char *store=NULL,*id=NULL,*profile=NULL,*url=NULL;int dry=0,low=0,cache=0,new_window=0,software=0,i=1;
    if(argc>2&&!strcmp(argv[i],"--store")){store=argv[i+1];i+=2;}
    if(!store){const char *home=getenv("HOME");if(!home)fail("HOME not set");join(store_default,home,".fmg-chromium");store=store_default;}
    if(*store!='/' || store[strlen(store)-1]=='/' || strstr(store,"//") || strstr(store,"/../") || strstr(store,"/./") || !strcmp(store+ (strlen(store)>=3 ? strlen(store)-3 : 0),"/..") || !strcmp(store+(strlen(store)>=2 ? strlen(store)-2 : 0),"/."))fail("use a normalized absolute --store path");
    if(i+1>=argc||strcmp(argv[i],"run"))fail("usage: pd-chromium-fast [--store ABSOLUTE] run ID [--profile NAME] [--low-memory | --cache-mib N] [--url HTTP(S)] [--new-window] [--dry-run]");
    id=argv[i+1];i+=2;if(!hexid(id))fail("invalid installation ID");
    for(;i<argc;i++){
        if(!strcmp(argv[i],"--dry-run"))dry=1;
        else if(!strcmp(argv[i],"--low-memory"))low=1;
        else if(!strcmp(argv[i],"--new-window"))new_window=1;
        else if(!strcmp(argv[i],"--software"))software=1;
        else if(!strcmp(argv[i],"--profile")&&i+1<argc&&!profile)profile=argv[++i];
        else if(!strcmp(argv[i],"--url")&&i+1<argc&&!url)url=argv[++i];
        else if(!strcmp(argv[i],"--cache-mib")&&i+1<argc&&!cache){char *end;const char *v=argv[++i];errno=0;long x=strtol(v,&end,10);if(errno||end==v||*end||x<64||x>1024)fail("cache size must be 64..1024 MiB");cache=(int)x;}
        else fail("unsupported or duplicate option; use pd-chromium for the full CLI");
    }
    if(low&&cache)fail("--low-memory and --cache-mib are mutually exclusive");
    if(url&&!url_ok(url))fail("unsupported URL; use pd-chromium for other valid HTTP(S) URLs");
    if(!dry){
#if !defined(__linux__) || !defined(__x86_64__)
        fail("native fast launcher requires x86-64 Linux; XNU execution is not validated");
#endif
        if(getuid()==0||geteuid()!=getuid()||getegid()!=getgid())fail("requires ordinary unprivileged user");
    }
    if(low)cache=128;
    if(!profile){if(low)profile="lowmem";else if(cache){snprintf(profile_default,sizeof profile_default,"cache-%d",cache);profile=profile_default;}else profile="default";}
    if(!profile_ok(profile))fail("invalid profile");
    private_dir(store,0);join(apps,store,"apps");private_dir(apps,0);join(entry,apps,id);private_dir(entry,0);join(root,entry,"runtime");runtime(root,exe);
    join(profiles,store,"profiles");private_dir(profiles,1);join(profile_path,profiles,profile);private_dir(profile_path,1);
    option_arg(profile_arg,"--user-data-dir=",profile_path);
    char *args[10];int n=0;args[n++]=exe;args[n++]=profile_arg;args[n++]="--no-first-run";args[n++]="--no-default-browser-check";
    if(cache){snprintf(cache_arg,sizeof cache_arg,"--disk-cache-size=%lld",(long long)cache*1048576);args[n++]=cache_arg;}
    if(software)args[n++]="--disable-gpu";
    if(new_window)args[n++]="--new-window";
    if(url)args[n++]=(char *)url;
    args[n]=NULL;
    if(dry){printf("{\"argv\":[");for(int k=0;k<n;k++){if(k)putchar(',');json_string(args[k]);}puts("]}");return 0;}
    if(access("/etc/fonts/fonts.conf",R_OK)==0&&setenv("FONTCONFIG_FILE","/etc/fonts/fonts.conf",0)<0)fail("cannot configure font environment");
    execv(exe,args);perror("execv");return 1;
}
