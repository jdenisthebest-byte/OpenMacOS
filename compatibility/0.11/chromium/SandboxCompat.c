#include "SandboxCompat.h"

/* Use PureDarwin's parser and its kernel policy format in the same translation unit. */
#include "sbpl.c"

extern int __mac_syscall(const char *, int, void *);

struct sandbox_params_t {
    const char **values;
    size_t count;
    size_t capacity;
};

sandbox_params_t *sandbox_create_params(void)
{
    return calloc(1, sizeof(sandbox_params_t));
}

int sandbox_set_param(sandbox_params_t *params, const char *key, const char *value)
{
    if (params == NULL || key == NULL || *key == '\0' || value == NULL ||
        strlen(key) > 256 || strlen(value) >= PATH_MAX) {
        errno = EINVAL;
        return -1;
    }
    for (size_t i = 0; i < params->count; i += 2) {
        if (strcmp(params->values[i], key) == 0) {
            char *replacement = strdup(value);
            if (replacement == NULL) return -1;
            free((void *)params->values[i + 1]);
            params->values[i + 1] = replacement;
            return 0;
        }
    }
    if (params->count >= 512) {
        errno = E2BIG;
        return -1;
    }
    if (params->count + 3 > params->capacity) {
        size_t capacity = params->capacity != 0 ? params->capacity * 2 : 8;
        const char **values = realloc(params->values, capacity * sizeof(*values));
        if (values == NULL) return -1;
        params->values = values;
        params->capacity = capacity;
    }
    char *name = strdup(key);
    char *data = strdup(value);
    if (name == NULL || data == NULL) {
        free(name);
        free(data);
        return -1;
    }
    params->values[params->count++] = name;
    params->values[params->count++] = data;
    params->values[params->count] = NULL;
    return 0;
}

void sandbox_free_params(sandbox_params_t *params)
{
    if (params != NULL) {
        for (size_t i = 0; i < params->count; ++i) free((void *)params->values[i]);
        free(params->values);
        free(params);
    }
}

static bool symbol(const struct node *node, const char *name)
{
    return node->type == NODE_SYMBOL && strcmp(node->text, name) == 0;
}

static bool fileRule(const struct node *form, sandbox_params_t *params)
{
    if (form->count != 3 || !(symbol(form->items[0], "allow") || symbol(form->items[0], "deny"))) {
        return false;
    }
    const struct node *op = form->items[1];
    if (!(symbol(op, "file-read-data") || symbol(op, "file-read-metadata") || symbol(op, "file-read*"))) {
        return false;
    }
    const struct node *filter = form->items[2];
    if (filter->type != NODE_LIST || filter->count != 2 ||
        !(symbol(filter->items[0], "literal") || symbol(filter->items[0], "subpath"))) {
        return false;
    }
    const struct node *path = filter->items[1];
    if (path->type == NODE_STRING) {
        return path->text[0] == '/';
    }
    if (params == NULL || path->type != NODE_LIST || path->count != 2 ||
        !symbol(path->items[0], "param") || path->items[1]->type != NODE_STRING) {
        return false;
    }
    for (size_t i = 0; i < params->count; i += 2) {
        if (strcmp(params->values[i], path->items[1]->text) == 0) {
            return params->values[i + 1][0] == '/';
        }
    }
    return false;
}

static bool supportedProfile(const char *source, sandbox_params_t *params)
{
    /* This backend can enforce explicit file rules. It cannot enforce a general default-deny policy. */
    struct compiler c = { .source = source, .line = 1 };
    unsigned index = 0;
    for (;;) {
        skip_space(&c);
        if (c.source[c.pos] == '\0') {
            return index > 2;
        }
        struct node *form = parse_node(&c, 0);
        bool accepted = false;
        if (form != NULL && form->type == NODE_LIST && !c.failed) {
            if (index == 0) {
                accepted = form->count == 2 && symbol(form->items[0], "version") &&
                           symbol(form->items[1], "1");
            } else if (index == 1) {
                accepted = form->count == 2 && symbol(form->items[0], "allow") &&
                           symbol(form->items[1], "default");
            } else {
                accepted = index <= 128 && fileRule(form, params);
            }
        }
        node_free(form);
        free(c.error);
        c.error = NULL;
        if (!accepted) return false;
        ++index;
    }
}

sandbox_profile_t *sandbox_compile_string(const char *source, sandbox_params_t *params, char **error)
{
    if (error != NULL) *error = NULL;
    if (source == NULL || strnlen(source, 65537) >= 65537 ||
        !supportedProfile(source, params)) {
        if (error != NULL) *error = strdup("The kernel cannot enforce this sandbox profile");
        errno = ENOTSUP;
        return NULL;
    }
    void *data;
    size_t size;
    char *compileError;
    if (sbpl_compile(source, params != NULL ? params->values : NULL, NULL,
                     &data, &size, &compileError) != 0) {
        if (error != NULL) *error = compileError;
        else free(compileError);
        errno = EINVAL;
        return NULL;
    }
    sandbox_profile_t *profile = calloc(1, sizeof(*profile));
    if (profile == NULL) {
        free(data);
        return NULL;
    }
    profile->data = data;
    profile->size = size;
    return profile;
}

void sandbox_free_profile(sandbox_profile_t *profile)
{
    if (profile != NULL) {
        free((void *)profile->data);
        free(profile);
    }
}

static bool supportedBinary(const sandbox_profile_t *profile)
{
    struct sb_profile_header header;
    if (profile == NULL || profile->builtin != NULL || profile->data == NULL ||
        profile->size < sizeof(header) || profile->size > SB_PROFILE_MAX_SIZE) return false;
    memcpy(&header, profile->data, sizeof(header));
    if (header.magic != SB_PROFILE_MAGIC || header.version != SB_PROFILE_VERSION ||
        header.default_action != SB_ACTION_ALLOW || header.reserved != 0 ||
        header.rule_count < 2 || header.rule_count > 129) return false;
    size_t rulesEnd = sizeof(header) + header.rule_count * sizeof(struct sb_rule);
    if (rulesEnd > profile->size || header.strings_size != profile->size - rulesEnd) return false;
    for (size_t i = 0; i < header.rule_count; ++i) {
        struct sb_rule rule;
        memcpy(&rule, profile->data + sizeof(header) + i * sizeof(rule), sizeof(rule));
        if (rule.reserved != 0 || rule.action > SB_ACTION_DENY) return false;
        if (i == 0 && rule.ops == SB_OP_ALL && rule.action == SB_ACTION_ALLOW &&
            rule.filter == SB_FILTER_ANY && rule.str_offset == 0 && rule.str_length == 0) continue;
        if (rule.ops == 0 || (rule.ops & ~SB_OP_FILE_READ_ALL) != 0 ||
            (rule.filter != SB_FILTER_LITERAL && rule.filter != SB_FILTER_SUBPATH) ||
            rule.str_offset >= header.strings_size || rule.str_length == 0 ||
            rule.str_length >= header.strings_size - rule.str_offset) return false;
        const unsigned char *path = profile->data + rulesEnd + rule.str_offset;
        if (path[0] != '/' || path[rule.str_length] != '\0' ||
            memchr(path, '\0', rule.str_length) != NULL) return false;
    }
    return true;
}

int sandbox_apply(sandbox_profile_t *profile)
{
    if (!supportedBinary(profile)) {
        errno = EINVAL;
        return -1;
    }
    struct sb_set_profile_args args = {
        .profile = (uint64_t)(uintptr_t)profile->data,
        .size = profile->size,
    };
    return __mac_syscall(SB_POLICY_NAME, SB_CALL_SET_PROFILE, &args);
}
