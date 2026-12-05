#ifndef PD_APP_INTENTS_H
#define PD_APP_INTENTS_H
/* SPDX-License-Identifier: MIT */
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Source-compatible with programs using this header, not Apple's Swift ABI. */
#define PD_INTENT_MAX_ACTIONS 128U
#define PD_INTENT_MAX_ARGS 16U
#define PD_INTENT_MAX_NAME 80U
#define PD_INTENT_MAX_TEXT 1024U

typedef enum {
    PD_INTENT_OK = 0,
    PD_INTENT_UNKNOWN,
    PD_INTENT_INVALID_ARGUMENT,
    PD_INTENT_PERMISSION_DENIED,
    PD_INTENT_CANCELLED,
    PD_INTENT_UNAVAILABLE,
    PD_INTENT_INVALID_SCHEMA
} pd_intent_status;

typedef enum {
    PD_INTENT_NONE = 0,
    PD_INTENT_BOOLEAN,
    PD_INTENT_INTEGER,
    PD_INTENT_TEXT
} pd_intent_kind;

typedef struct {
    const char *data;
    size_t length;
} pd_intent_text;

typedef struct {
    pd_intent_kind type;
    union {
        int boolean;
        int64_t integer;
        pd_intent_text text;
    } data;
} pd_intent_value;

typedef struct {
    const char *name;
    pd_intent_value value;
} pd_intent_argument;

typedef struct {
    const char *name;
    pd_intent_kind type;
    int required; /* 0 or 1 */
    int64_t minimum, maximum; /* integer only */
    size_t max_text_bytes; /* text only; payload is non-NUL bytes */
} pd_intent_parameter;

/* The app supplies permission/context from its trusted frontend, never request input. */
typedef struct {
    int foreground;
    int user_activated;
    int (*is_cancelled)(void *context);
    void *cancellation_context;
} pd_intent_context;

/* A handler may check cancellation before touching app state, but is not preempted.
 * Any successful text result must reference storage valid until the caller uses it. */
typedef pd_intent_status (*pd_intent_handler)(
    const pd_intent_argument *arguments, size_t count,
    const pd_intent_context *context, void *state, pd_intent_value *result);

typedef struct {
    const char *id;
    const pd_intent_parameter *parameters;
    size_t parameter_count;
    pd_intent_kind result_kind;
    pd_intent_handler handler;
    void *state;
} pd_intent_descriptor;

typedef struct {
    const pd_intent_descriptor *intents;
    size_t count;
} pd_intent_registry;

/* No memory allocation, global registry, IPC, subprocesses, or backend negotiation. */
pd_intent_status pd_intent_invoke(const pd_intent_registry *registry, const char *id,
    const pd_intent_argument *arguments, size_t count,
    const pd_intent_context *context, pd_intent_value *result);
int pd_intent_is_cancelled(const pd_intent_context *context);
const pd_intent_value *pd_intent_arg(const pd_intent_argument *arguments, size_t count,
    const char *name);
const char *pd_intent_status_name(pd_intent_status status);

#ifdef __cplusplus
}
#endif
#endif
