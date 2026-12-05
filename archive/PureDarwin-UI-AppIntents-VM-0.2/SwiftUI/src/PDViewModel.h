#ifndef PD_VIEW_MODEL_H
#define PD_VIEW_MODEL_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#define PD_VIEW_TEXT_CAP 256

typedef enum {
    PD_LABEL,
    PD_TEXT_FIELD,
    PD_BUTTON,
    PD_OUTPUT,
    PD_VSTACK,
    PD_HSTACK
} PDViewKind;

typedef struct PDViewSpec {
    PDViewKind kind;
    const char *title;
    const struct PDViewSpec *children;
    size_t childCount;
} PDViewSpec;

typedef struct {
    uint64_t revision;
    unsigned clicks;
    char input[PD_VIEW_TEXT_CAP];
    char submitted[PD_VIEW_TEXT_CAP];
} PDViewModel;

void pd_model_init(PDViewModel *model);
/* Input is valid UTF-8 of at most PD_VIEW_TEXT_CAP - 1 bytes. */
bool pd_model_set_input(PDViewModel *model, const char *input);
/* Submit the trimmed input; reject an empty input or exhausted counter. */
bool pd_model_submit(PDViewModel *model);
void pd_model_describe(const PDViewModel *model, char *out, size_t size);
#endif
