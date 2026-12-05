#include <sys/stat.h>

extern int native_stat(const char *, struct stat *) __asm("_stat$INODE64");
extern int native_fstat(int, struct stat *) __asm("_fstat$INODE64");
extern int native_lstat(const char *, struct stat *) __asm("_lstat$INODE64");
extern int native_fstatat(int, const char *, struct stat *, int) __asm("_fstatat$INODE64");

int pd_stat64(const char *path, struct stat *out) __asm("_stat64");
int pd_fstat64(int fd, struct stat *out) __asm("_fstat64");
int pd_lstat64(const char *path, struct stat *out) __asm("_lstat64");
int pd_fstatat64(int fd, const char *path, struct stat *out, int flags) __asm("_fstatat64");

int pd_stat64(const char *path, struct stat *out) { return native_stat(path, out); }
int pd_fstat64(int fd, struct stat *out) { return native_fstat(fd, out); }
int pd_lstat64(const char *path, struct stat *out) { return native_lstat(path, out); }
int pd_fstatat64(int fd, const char *path, struct stat *out, int flags) { return native_fstatat(fd, path, out, flags); }
