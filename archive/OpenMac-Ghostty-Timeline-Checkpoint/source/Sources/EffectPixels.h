#ifndef PD_EFFECT_PIXELS_H
#define PD_EFFECT_PIXELS_H
#include <stddef.h>
#include <stdint.h>
int pd_blur_rgba(uint8_t *, size_t, size_t, size_t, unsigned, int);
void pd_mask_rgba(uint8_t *, size_t, const uint8_t *, size_t, size_t, size_t);
#endif
