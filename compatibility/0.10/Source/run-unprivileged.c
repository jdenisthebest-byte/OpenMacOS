#include <grp.h>
#include <pwd.h>
#include <stdio.h>
#include <unistd.h>

int main(int argc, char *argv[])
{
    if (argc < 2) {
        puts("Expected an absolute executable path.");
        return 64;
    }
    struct passwd *account = getpwnam("nobody");
    if (account == NULL || account->pw_uid == 0 || account->pw_gid == 0) {
        puts("Expected a non-privileged nobody account.");
        return 77;
    }
    const uid_t uid = account->pw_uid;
    const gid_t gid = account->pw_gid;
    if (argv[1][0] != '/' || setgroups(1, &gid) != 0 || setgid(gid) != 0 ||
        setuid(uid) != 0 || getuid() != uid || geteuid() != uid ||
        getgid() != gid || getegid() != gid) {
        puts("Could not launch with the nobody account.");
        return 77;
    }
    execv(argv[1], &argv[1]);
    perror(argv[1]);
    return 126;
}
