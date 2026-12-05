/* Same-account terminal sessions for the macOS login -flp calling convention. */
#include <pwd.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

int main(int argc, char *argv[])
{
    int index = 1;
    if (index < argc && strcmp(argv[index], "-q") == 0) ++index;
    if (argc - index < 3 || strcmp(argv[index], "-flp") != 0) {
        fputs("login: expected [-q] -flp account command [args ...]\n", stderr);
        return 64;
    }
    uid_t user = getuid();
    if (user != geteuid() || getgid() != getegid() || !isatty(STDIN_FILENO) || !isatty(STDOUT_FILENO)) {
        fputs("login: a same-account terminal session is required\n", stderr);
        return 77;
    }

    char storage[16384];
    struct passwd record;
    struct passwd *entry;
    if (getpwuid_r(user, &record, storage, sizeof(storage), &entry) != 0 || entry == NULL ||
        strcmp(argv[index + 1], entry->pw_name) != 0 || entry->pw_dir[0] != '/') {
        fputs("login: the account must match the current process\n", stderr);
        return 77;
    }

    const char *shell = entry->pw_shell[0] == '/' ? entry->pw_shell : "/bin/sh";
    if (setenv("LOGNAME", entry->pw_name, 1) != 0 || setenv("USER", entry->pw_name, 1) != 0 ||
        setenv("HOME", entry->pw_dir, 1) != 0 || setenv("SHELL", shell, 1) != 0) {
        perror("login: setenv");
        return 71;
    }
    char **command = argv + index + 2;
    execvp(command[0], command);
    perror(command[0]);
    return 126;
}
