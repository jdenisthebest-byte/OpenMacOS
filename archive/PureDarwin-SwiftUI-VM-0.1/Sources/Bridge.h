#ifndef PD_NATIVE_SUI_H
#define PD_NATIVE_SUI_H
#include <stdint.h>
typedef struct PDUI PDUI;
typedef void (*PDUIEvent)(void *, int32_t, const char *);
PDUI *pdui_create(const char *title, int32_t width, int32_t height, void *ctx, PDUIEvent event);
void pdui_begin(PDUI *);
void pdui_leaf(PDUI *, int32_t index, int32_t kind, const char *, double x, double y, double w, double h, int32_t alignment);
void pdui_end(PDUI *);
void pdui_run(PDUI *);
void pdui_destroy(PDUI *);
int32_t pdui_click(PDUI *, int32_t);
int32_t pdui_type(PDUI *, int32_t, const char *);
int32_t pdui_text_equals(PDUI *, int32_t, const char *);
int32_t pdui_is_visible(PDUI *);
#endif
