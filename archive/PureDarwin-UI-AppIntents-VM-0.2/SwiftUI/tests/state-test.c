#include "../src/PDViewModel.h"
#include <assert.h>
#include <limits.h>
#include <stdio.h>
#include <string.h>

int main(void) {
    char rendered[320];
    PDViewModel model;
    pd_model_init(&model);
    assert(!pd_model_submit(&model));
    pd_model_describe(&model, rendered, sizeof rendered);
    assert(!strcmp(rendered, "Waiting for input"));
    assert(pd_model_set_input(&model, " \tcafé 🏀 \r"));
    assert(pd_model_set_input(&model, " \tcafé 🏀 \r"));
    assert(model.revision == 1);
    assert(pd_model_submit(&model));
    assert(model.revision == 2);
    assert(model.clicks == 1);
    pd_model_describe(&model, rendered, sizeof rendered);
    assert(!strcmp(rendered, "Submitted 1: café 🏀"));
    assert(pd_model_set_input(&model, " \n\t "));
    assert(!pd_model_submit(&model));
    assert(!strcmp(model.submitted, "café 🏀"));
    assert(!pd_model_set_input(&model, "\xed\xa0\x80"));
    assert(!pd_model_set_input(&model, "\xf4\x90\x80\x80"));
    assert(!pd_model_set_input(&model, "\xf0\x9f\x8f"));
    assert(!pd_model_set_input(&model, "\xc0\xaf"));
    assert(!pd_model_set_input(&model, NULL));
    char max[PD_VIEW_TEXT_CAP + 1];
    memset(max, 'x', sizeof max);
    max[PD_VIEW_TEXT_CAP] = 0;
    assert(!pd_model_set_input(&model, max));
    max[PD_VIEW_TEXT_CAP - 1] = 0;
    assert(pd_model_set_input(&model, max));
    assert(strlen(model.input) == PD_VIEW_TEXT_CAP - 1);
    model.clicks = UINT_MAX;
    assert(!pd_model_submit(&model));
    puts("PD_SWIFTUI_MODEL_OK");
}
