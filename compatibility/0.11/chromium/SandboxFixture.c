#include "SandboxCompat.h"

#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

int main(void)
{
    char denied[] = "/tmp/openmac-protected.XXXXXX";
    char allowed[] = "/tmp/openmac-readable.XXXXXX";
    int deniedFD = mkstemp(denied);
    int allowedFD = mkstemp(allowed);
    char *error = NULL;
    sandbox_params_t *params = NULL;
    sandbox_profile_t *profile = NULL;
    int result = 1;

    if (deniedFD < 0 || allowedFD < 0) goto done;
    close(deniedFD);
    close(allowedFD);
    deniedFD = allowedFD = -1;

    params = sandbox_create_params();
    if (params == NULL || sandbox_set_param(params, "PROTECTED", denied) != 0) goto done;
    errno = 0;
    profile = sandbox_compile_string("(version 1) (deny default)", params, &error);
    if (profile != NULL || errno != ENOTSUP || error == NULL) goto done;
    free(error);
    error = NULL;
    profile = sandbox_compile_string(
        "(version 1) (allow default) (deny file-read-data (literal (param \"PROTECTED\")))",
        params, &error);
    if (profile == NULL || sandbox_apply(profile) != 0) goto done;

    deniedFD = open(denied, O_RDONLY);
    if (deniedFD >= 0 || (errno != EACCES && errno != EPERM)) goto done;
    allowedFD = open(allowed, O_RDONLY);
    if (allowedFD < 0) goto done;

    puts("OPENMAC_SANDBOX_ENFORCEMENT_PASS");
    result = 0;

done:
    if (result != 0) fprintf(stderr, "Sandbox fixture: %s\n", error != NULL ? error : strerror(errno));
    sandbox_free_profile(profile);
    sandbox_free_params(params);
    free(error);
    if (deniedFD >= 0) close(deniedFD);
    if (allowedFD >= 0) close(allowedFD);
    unlink(denied);
    unlink(allowed);
    return result;
}
