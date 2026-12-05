#ifndef PD_NATIVE_SUI_H
#define PD_NATIVE_SUI_H
#include <stdint.h>
#include <stddef.h>
typedef struct PDUI PDUI;
typedef void (*PDUIEvent)(void *, int32_t, const char *);
PDUI *pdui_create(const char *title, int32_t width, int32_t height, void *ctx, PDUIEvent event);
PDUI *pdui_create_embedded(void *, int32_t, int32_t, void *, PDUIEvent);
void pdui_resize(PDUI *,int32_t,int32_t);
void pdui_begin(PDUI *);
void pdui_leaf(PDUI *, int32_t index, int32_t kind, const char *, double x, double y, double w, double h, int32_t alignment);
typedef struct {
    intptr_t location, length;
    double red, green, blue, alpha, fontSize;
    uint32_t flags;
} PDLabelSpan;
void pdui_apply_label_styles(PDUI *, int32_t index, const PDLabelSpan *, intptr_t count);
uint32_t pdui_label_style_bits(PDUI *, int32_t label, intptr_t utf16);
void pdui_end(PDUI *);
int32_t pdui_focused_index(PDUI *);
int32_t pdui_focus_field(PDUI *,int32_t);

void pdui_button_style(PDUI *,int32_t,int32_t);
int32_t pdui_button_highlight(PDUI *,int32_t,int32_t);
int32_t pdui_native_button_style(PDUI *,int32_t);
void pdui_attach_native_view(PDUI *, int32_t, void *, double, double, double, double);
void pdui_run(PDUI *);
void pdui_destroy(PDUI *);
int32_t pdui_click(PDUI *, int32_t);
int32_t pdui_type(PDUI *, int32_t, const char *);
int32_t pdui_text_equals(PDUI *, int32_t, const char *);
int32_t pdui_is_visible(PDUI *);
#endif

void pdui_dismiss(PDUI *ui);
int32_t pdui_open_url(const char *url);

void pdui_set_shortcut(PDUI *ui,int32_t index,const char *key,uintptr_t modifiers);
int32_t pdui_test_shortcut(PDUI *ui,int32_t index,const char *key,uintptr_t modifiers);
void pdui_label_text_metrics(PDUI *ui,int32_t index,int32_t breakMode);
int32_t pdui_test_label_metrics(PDUI *ui,int32_t index,int32_t *alignment,int32_t *breakMode);
int32_t pdui_test_submit(PDUI *ui,int32_t index);
void pdui_label_line_limit(PDUI *ui,int32_t index,int32_t lines);
int32_t pdui_test_line_limit(PDUI *ui,int32_t index);
void pdui_button_tint(PDUI *ui,int32_t index,double r,double g,double b,double a);
int32_t pdui_format_float(double value,int32_t precision,int32_t style,char *out,size_t capacity);
void pdui_field_style(PDUI *ui,int32_t index,int32_t plain);
void pdui_label_selectable(PDUI *ui,int32_t index,int32_t value);
int32_t pdui_test_selectable(PDUI *ui,int32_t index);
double pdui_damped_step(double time,double response,double damping);
