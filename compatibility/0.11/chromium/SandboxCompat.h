#ifndef OPENMAC_SANDBOX_COMPAT_H
#define OPENMAC_SANDBOX_COMPAT_H

#include <stddef.h>
#include <stdint.h>

typedef struct sandbox_params_t sandbox_params_t;

typedef struct sandbox_profile_t {
    char *builtin;
    const uint8_t *data;
    size_t size;
} sandbox_profile_t;

sandbox_params_t *sandbox_create_params(void);
int sandbox_set_param(sandbox_params_t *params, const char *key, const char *value);
void sandbox_free_params(sandbox_params_t *params);
sandbox_profile_t *sandbox_compile_string(const char *source, sandbox_params_t *params, char **error);
void sandbox_free_profile(sandbox_profile_t *profile);
int sandbox_apply(sandbox_profile_t *profile);

#endif
