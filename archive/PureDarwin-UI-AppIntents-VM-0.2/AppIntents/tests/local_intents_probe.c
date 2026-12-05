/* SPDX-License-Identifier: MIT */
#include "PDAppIntents.h"

/* Declare just the libc entry we need, also usable for a cross-linked smoke test. */
extern int puts(const char *);

struct session {
    int64_t focused_tab;
    unsigned dispatches;
    int palette_visible;
};

static pd_intent_status focus(const pd_intent_argument *args, size_t count,
    const pd_intent_context *context, void *state, pd_intent_value *result) {
    const pd_intent_value *tab = pd_intent_arg(args, count, "tab");
    if (pd_intent_is_cancelled(context)) return PD_INTENT_CANCELLED;
    if (!tab || !state) return PD_INTENT_UNAVAILABLE;
    struct session *session = state;
    ++session->dispatches;
    session->focused_tab = tab->data.integer;
    result->type = PD_INTENT_INTEGER;
    result->data.integer = session->focused_tab;
    return PD_INTENT_OK;
}

static pd_intent_status details(const pd_intent_argument *args, size_t count,
    const pd_intent_context *context, void *state, pd_intent_value *result) {
    (void)args;
    (void)count;
    if (pd_intent_is_cancelled(context)) return PD_INTENT_CANCELLED;
    if (!state) return PD_INTENT_UNAVAILABLE;
    struct session *session = state;
    result->type = PD_INTENT_INTEGER;
    result->data.integer = session->focused_tab;
    ++session->dispatches;
    return PD_INTENT_OK;
}

static pd_intent_status show_palette(const pd_intent_argument *args, size_t count,
    const pd_intent_context *context, void *state, pd_intent_value *result) {
    (void)args;
    (void)count;
    if (pd_intent_is_cancelled(context)) return PD_INTENT_CANCELLED;
    struct session *session = state;
    if (!session || session->focused_tab == 0) return PD_INTENT_UNAVAILABLE;
    session->palette_visible = 1;
    ++session->dispatches;
    result->type = PD_INTENT_BOOLEAN;
    result->data.boolean = session->palette_visible;
    return PD_INTENT_OK;
}

static int cancelled(void *context) { return *(int *)context; }
static int cancel_after_validation(void *context) { return ++*(unsigned *)context >= 2; }

#define CHECK(expr) do { if (!(expr)) { puts("PD_APPINTENTS_FAIL " #expr); return 1; } } while (0)
#define CALL(name, args, count, ctx) pd_intent_invoke(&registry, name, args, count, ctx, &out)

int main(void) {
    struct session session = {0, 0, 0};
    const pd_intent_parameter focus_args[] = {
        {.name = "tab", .type = PD_INTENT_INTEGER, .required = 1, .minimum = 1, .maximum = 8}
    };
    const pd_intent_descriptor actions[] = {
        {"terminal.focus", focus_args, 1, PD_INTENT_INTEGER, focus, &session},
        {"terminal.details", NULL, 0, PD_INTENT_INTEGER, details, &session},
        {"terminal.palette", NULL, 0, PD_INTENT_BOOLEAN, show_palette, &session}
    };
    pd_intent_registry registry = {actions, sizeof(actions) / sizeof(actions[0])};
    int no = 0, yes = 1;
    unsigned polls = 0;
    const pd_intent_context active = {1, 1, cancelled, &no};
    const pd_intent_context background = {0, 1, cancelled, &no};
    const pd_intent_context no_gesture = {1, 0, NULL, NULL};
    const pd_intent_context stopping = {1, 1, cancelled, &yes};
    const pd_intent_context late_stop = {1, 1, cancel_after_validation, &polls};
    const pd_intent_argument tab_ok[] = {
        {.name = "tab", .value = {.type = PD_INTENT_INTEGER, .data.integer = 3}}
    };
    const pd_intent_argument too_high[] = {
        {.name = "tab", .value = {.type = PD_INTENT_INTEGER, .data.integer = 9}}
    };
    const pd_intent_argument wrong_type[] = {
        {.name = "tab", .value = {.type = PD_INTENT_TEXT, .data.text = {"3", 1}}}
    };
    const pd_intent_argument duplicate[] = {tab_ok[0], tab_ok[0]};
    const pd_intent_argument undeclared[] = {
        {.name = "command", .value = {.type = PD_INTENT_TEXT, .data.text = {"not dispatched", 14}}}
    };
    pd_intent_value out;

    CHECK(CALL("terminal.palette", NULL, 0, &active) == PD_INTENT_UNAVAILABLE);
    CHECK(CALL("terminal.focus", tab_ok, 1, &background) == PD_INTENT_PERMISSION_DENIED);
    CHECK(CALL("terminal.focus", tab_ok, 1, &no_gesture) == PD_INTENT_PERMISSION_DENIED);
    CHECK(CALL("terminal.focus", tab_ok, 1, &stopping) == PD_INTENT_CANCELLED);
    CHECK(CALL("terminal.focus", tab_ok, 1, &late_stop) == PD_INTENT_CANCELLED);
    CHECK(CALL("terminal.focus", NULL, 0, &active) == PD_INTENT_INVALID_ARGUMENT);
    CHECK(CALL("terminal.focus", too_high, 1, &active) == PD_INTENT_INVALID_ARGUMENT);
    CHECK(CALL("terminal.focus", wrong_type, 1, &active) == PD_INTENT_INVALID_ARGUMENT);
    CHECK(CALL("terminal.focus", duplicate, 2, &active) == PD_INTENT_INVALID_ARGUMENT);
    CHECK(CALL("terminal.focus", undeclared, 1, &active) == PD_INTENT_INVALID_ARGUMENT);
    CHECK(CALL("terminal.unknown", tab_ok, 1, &active) == PD_INTENT_UNKNOWN);
    CHECK(CALL("terminal.focus;command", tab_ok, 1, &active) == PD_INTENT_INVALID_ARGUMENT);
    CHECK(session.dispatches == 0 && session.focused_tab == 0 && out.type == PD_INTENT_NONE);
    puts("PD_APPINTENTS_REJECTION_OK");

    CHECK(CALL("terminal.focus", tab_ok, 1, &active) == PD_INTENT_OK);
    CHECK(out.type == PD_INTENT_INTEGER && out.data.integer == 3 && session.focused_tab == 3);
    CHECK(CALL("terminal.details", NULL, 0, &active) == PD_INTENT_OK);
    CHECK(out.type == PD_INTENT_INTEGER && out.data.integer == 3);
    CHECK(CALL("terminal.palette", NULL, 0, &active) == PD_INTENT_OK);
    CHECK(out.type == PD_INTENT_BOOLEAN && out.data.boolean == 1 && session.dispatches == 3);
    puts("PD_APPINTENTS_STATE_OK");
    puts("PD_APPINTENTS_FIXTURE_PASS");
    return 0;
}
