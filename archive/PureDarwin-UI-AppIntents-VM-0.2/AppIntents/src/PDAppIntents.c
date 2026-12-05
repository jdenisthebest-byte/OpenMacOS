/* SPDX-License-Identifier: MIT */
#include "PDAppIntents.h"

static int name_ok(const char *name) {
    if (!name) return 0;
    for (size_t i = 0; i <= PD_INTENT_MAX_NAME; ++i) {
        unsigned char c = (unsigned char)name[i];
        if (!c) return i > 0;
        if (!(c >= 'a' && c <= 'z') && !(c >= 'A' && c <= 'Z') &&
            !(c >= '0' && c <= '9') && c != '.' && c != '-' && c != '_') return 0;
    }
    return 0;
}

static int same(const char *a, const char *b) {
    for (size_t i = 0; i <= PD_INTENT_MAX_NAME; ++i) {
        if (a[i] != b[i]) return 0;
        if (!a[i]) return 1;
    }
    return 0;
}

static void clear_value(pd_intent_value *value) {
    value->type = PD_INTENT_NONE;
    value->data.text.data = NULL;
    value->data.text.length = 0;
}

static int value_ok(const pd_intent_value *value, pd_intent_kind kind, size_t max_text) {
    if (value->type != kind) return 0;
    switch (kind) {
        case PD_INTENT_NONE:
        case PD_INTENT_INTEGER: return 1;
        case PD_INTENT_BOOLEAN: return value->data.boolean == 0 || value->data.boolean == 1;
        case PD_INTENT_TEXT: {
            pd_intent_text s = value->data.text;
            if (s.length > max_text || (!s.data && s.length)) return 0;
            for (size_t i = 0; i < s.length; ++i) if (!s.data[i]) return 0;
            return 1;
        }
        default: return 0;
    }
}

int pd_intent_is_cancelled(const pd_intent_context *context) {
    return context && context->is_cancelled && context->is_cancelled(context->cancellation_context);
}

const pd_intent_value *pd_intent_arg(const pd_intent_argument *arguments, size_t count, const char *name) {
    if (!name_ok(name) || !arguments || count > PD_INTENT_MAX_ARGS) return NULL;
    for (size_t i = 0; i < count; ++i)
        if (name_ok(arguments[i].name) && same(arguments[i].name, name)) return &arguments[i].value;
    return NULL;
}

static int schema_ok(const pd_intent_descriptor *intent) {
    if (!intent->handler || intent->parameter_count > PD_INTENT_MAX_ARGS ||
        (intent->parameter_count && !intent->parameters) ||
        intent->result_kind < PD_INTENT_NONE || intent->result_kind > PD_INTENT_TEXT) return 0;
    for (size_t i = 0; i < intent->parameter_count; ++i) {
        const pd_intent_parameter *p = &intent->parameters[i];
        if (!name_ok(p->name) || p->type < PD_INTENT_BOOLEAN || p->type > PD_INTENT_TEXT ||
            (p->required != 0 && p->required != 1) ||
            (p->type == PD_INTENT_INTEGER && p->minimum > p->maximum) ||
            (p->type == PD_INTENT_TEXT && p->max_text_bytes > PD_INTENT_MAX_TEXT)) return 0;
        for (size_t j = 0; j < i; ++j)
            if (same(p->name, intent->parameters[j].name)) return 0;
    }
    return 1;
}

pd_intent_status pd_intent_invoke(const pd_intent_registry *registry, const char *id,
    const pd_intent_argument *arguments, size_t count,
    const pd_intent_context *context, pd_intent_value *result) {
    if (!result) return PD_INTENT_INVALID_ARGUMENT;
    clear_value(result);
    if (!context || context->foreground != 1 || context->user_activated != 1)
        return PD_INTENT_PERMISSION_DENIED;
    if (pd_intent_is_cancelled(context)) return PD_INTENT_CANCELLED;
    if (!name_ok(id) || count > PD_INTENT_MAX_ARGS || (!arguments && count))
        return PD_INTENT_INVALID_ARGUMENT;
    if (!registry || registry->count > PD_INTENT_MAX_ACTIONS ||
        (registry->count && !registry->intents)) return PD_INTENT_INVALID_SCHEMA;

    const pd_intent_descriptor *intent = NULL;
    for (size_t i = 0; i < registry->count; ++i) {
        const pd_intent_descriptor *candidate = &registry->intents[i];
        if (!name_ok(candidate->id)) return PD_INTENT_INVALID_SCHEMA;
        if (!same(id, candidate->id)) continue;
        if (intent) return PD_INTENT_INVALID_SCHEMA;
        intent = candidate;
    }
    if (!intent) return PD_INTENT_UNKNOWN;
    if (!schema_ok(intent)) return PD_INTENT_INVALID_SCHEMA;

    uint32_t seen = 0;
    for (size_t i = 0; i < count; ++i) {
        const pd_intent_argument *arg = &arguments[i];
        if (!name_ok(arg->name)) return PD_INTENT_INVALID_ARGUMENT;
        size_t j;
        for (j = 0; j < intent->parameter_count; ++j)
            if (same(arg->name, intent->parameters[j].name)) break;
        if (j == intent->parameter_count || (seen & (UINT32_C(1) << j)))
            return PD_INTENT_INVALID_ARGUMENT;
        seen |= UINT32_C(1) << j;
        const pd_intent_parameter *p = &intent->parameters[j];
        if (!value_ok(&arg->value, p->type, p->max_text_bytes)) return PD_INTENT_INVALID_ARGUMENT;
        if (p->type == PD_INTENT_INTEGER &&
            (arg->value.data.integer < p->minimum || arg->value.data.integer > p->maximum))
            return PD_INTENT_INVALID_ARGUMENT;
    }
    for (size_t j = 0; j < intent->parameter_count; ++j)
        if (intent->parameters[j].required && !(seen & (UINT32_C(1) << j)))
            return PD_INTENT_INVALID_ARGUMENT;

    if (pd_intent_is_cancelled(context)) return PD_INTENT_CANCELLED;
    pd_intent_value response;
    clear_value(&response);
    pd_intent_status status = intent->handler(arguments, count, context, intent->state, &response);
    if (status != PD_INTENT_OK)
        return status > PD_INTENT_OK && status <= PD_INTENT_INVALID_SCHEMA ? status : PD_INTENT_UNAVAILABLE;
    if (!value_ok(&response, intent->result_kind, PD_INTENT_MAX_TEXT)) return PD_INTENT_INVALID_SCHEMA;
    *result = response;
    return PD_INTENT_OK;
}

const char *pd_intent_status_name(pd_intent_status status) {
    switch (status) {
        case PD_INTENT_OK: return "ok";
        case PD_INTENT_UNKNOWN: return "unknown";
        case PD_INTENT_INVALID_ARGUMENT: return "invalid_argument";
        case PD_INTENT_PERMISSION_DENIED: return "permission_denied";
        case PD_INTENT_CANCELLED: return "cancelled";
        case PD_INTENT_UNAVAILABLE: return "unavailable";
        case PD_INTENT_INVALID_SCHEMA: return "invalid_schema";
        default: return "invalid_status";
    }
}
