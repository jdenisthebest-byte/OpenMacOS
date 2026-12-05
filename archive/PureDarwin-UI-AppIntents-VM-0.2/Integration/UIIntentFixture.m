#include "PDSwiftUI.h"
#include "PDAppIntents.h"
#include <stdio.h>
#include <string.h>

typedef struct { unsigned accepted, rejected; } Counts;
typedef struct { PDViewModel *model; Counts *counts; } State;

static pd_intent_status local_submit(const pd_intent_argument *args, size_t count,
    const pd_intent_context *context, void *opaque, pd_intent_value *result) {
    (void)context;
    State *state = opaque;
    const pd_intent_value *text = pd_intent_arg(args, count, "text");
    if (!text || !pd_model_submit(state->model)) {
        ++state->counts->rejected;
        return PD_INTENT_INVALID_ARGUMENT;
    }
    ++state->counts->accepted;
    *result = (pd_intent_value){.type = PD_INTENT_INTEGER, .data.integer = state->model->clicks};
    return PD_INTENT_OK;
}

static pd_intent_status invoke(PDViewModel *model, Counts *counts, bool user_activated) {
    const pd_intent_parameter params[] = {
        {.name = "text", .type = PD_INTENT_TEXT, .required = 1, .max_text_bytes = PD_VIEW_TEXT_CAP - 1}
    };
    State state = {model, counts};
    const pd_intent_descriptor action = {
        "fixture.submit", params, 1, PD_INTENT_INTEGER, local_submit, &state
    };
    const pd_intent_registry registry = {&action, 1};
    const pd_intent_context context = {.foreground = 1, .user_activated = user_activated};
    const pd_intent_argument args[] = {
        {"text", {.type = PD_INTENT_TEXT, .data.text = {model->input, strlen(model->input)}}}
    };
    pd_intent_value result = {0};
    pd_intent_status status = pd_intent_invoke(&registry, action.id, args, 1, &context, &result);
    if (status == PD_INTENT_OK && (result.type != PD_INTENT_INTEGER || result.data.integer != model->clicks))
        return PD_INTENT_UNAVAILABLE;
    return status;
}

static bool button_submit(PDViewModel *model, void *opaque) {
    return invoke(model, opaque, true) == PD_INTENT_OK;
}

int main(int argc, char **argv) {
    const bool selfTest = argc == 2 && strcmp(argv[1], "--self-test") == 0;
    if (!selfTest && argc != 1) return 64;
    Counts counts = {0};
    if (selfTest) {
        PDViewModel denied;
        pd_model_init(&denied);
        if (!pd_model_set_input(&denied, "not approved") ||
            invoke(&denied, &counts, false) != PD_INTENT_PERMISSION_DENIED ||
            denied.clicks || counts.accepted || counts.rejected) return 3;
        puts("PD_UI_INTENT_NO_ACTIVATION_REJECTED");
    }
    const PDViewSpec controls[] = {{PD_TEXT_FIELD, "", NULL, 0}, {PD_BUTTON, "Update", NULL, 0}};
    const PDViewSpec body[] = {
        {PD_LABEL, "Type a note and choose Update", NULL, 0},
        {PD_HSTACK, NULL, controls, 2},
        {PD_OUTPUT, "", NULL, 0}
    };
    const PDViewSpec root = {PD_VSTACK, NULL, body, 3};
    int code = pd_appkit_run_with_submit("PureDarwin UI and Local Intents", &root, selfTest, button_submit, &counts);
    if (selfTest && !code) {
        if (counts.accepted != 2 || counts.rejected != 1) return 4;
        puts("PD_UI_INTENT_WINDOW_PASS");
    }
    return code;
}
