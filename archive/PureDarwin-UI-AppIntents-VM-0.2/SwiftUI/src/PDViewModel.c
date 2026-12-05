#include "PDViewModel.h"
#include <limits.h>
#include <stdio.h>
#include <string.h>

static bool valid_utf8(const unsigned char *p, size_t n) {
    size_t i = 0;
    while (i < n) {
        unsigned char a = p[i++];
        if (a <= 0x7f) continue;
        size_t count;
        unsigned char lo = 0x80, hi = 0xbf;
        if (a >= 0xc2 && a <= 0xdf) count = 1;
        else if (a >= 0xe0 && a <= 0xef) {
            count = 2;
            if (a == 0xe0) lo = 0xa0;
            if (a == 0xed) hi = 0x9f;
        } else if (a >= 0xf0 && a <= 0xf4) {
            count = 3;
            if (a == 0xf0) lo = 0x90;
            if (a == 0xf4) hi = 0x8f;
        } else return false;
        if (count > n - i || p[i] < lo || p[i] > hi) return false;
        ++i;
        for (size_t j = 1; j < count; ++j) {
            if (p[i] < 0x80 || p[i] > 0xbf) return false;
            ++i;
        }
    }
    return true;
}

void pd_model_init(PDViewModel *model) { *model = (PDViewModel){0}; }

bool pd_model_set_input(PDViewModel *model, const char *input) {
    if (!input) return false;
    size_t n = 0;
    while (n < PD_VIEW_TEXT_CAP && input[n]) ++n;
    if (n == PD_VIEW_TEXT_CAP || !valid_utf8((const unsigned char *)input, n))
        return false;
    if (!strcmp(model->input, input)) return true;
    if (model->revision == UINT64_MAX) return false;
    memmove(model->input, input, n + 1);
    ++model->revision;
    return true;
}

static bool space(char a) {
    return a == ' ' || a == '\t' || a == '\r' || a == '\n';
}

bool pd_model_submit(PDViewModel *model) {
    size_t start = 0, end = strlen(model->input);
    while (start < end && space(model->input[start])) ++start;
    while (end > start && space(model->input[end - 1])) --end;
    if (start == end || model->clicks == UINT_MAX || model->revision == UINT64_MAX)
        return false;
    memcpy(model->submitted, model->input + start, end - start);
    model->submitted[end - start] = '\0';
    ++model->clicks;
    ++model->revision;
    return true;
}

void pd_model_describe(const PDViewModel *model, char *out, size_t size) {
    if (model->clicks == 0) {
        snprintf(out, size, "Waiting for input");
    } else {
        snprintf(out, size, "Submitted %u: %s", model->clicks, model->submitted);
    }
}
