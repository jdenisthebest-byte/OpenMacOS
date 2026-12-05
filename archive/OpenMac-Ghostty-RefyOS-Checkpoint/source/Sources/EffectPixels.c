#include "EffectPixels.h"
#include <stdlib.h>

/* Bounded, separable tent blur on premultiplied RGBA; no allocation per pixel. */
static void box(uint8_t *out, const uint8_t *in, size_t n, size_t lines,
                size_t step, size_t stepLine, unsigned r, int extend) {
    unsigned divisor = 2*r + 1;
    for (size_t line = 0; line < lines; line++, out += stepLine, in += stepLine) {
        unsigned sum[4] = {0};
        for (size_t i = 0; i <= r; i++) {
            if (i >= n && !extend) break;
            const uint8_t *px = in + (i < n ? i : n-1)*step;
            for (unsigned k=0;k<4;k++) sum[k]+=px[k];
        }
        if (extend) for (unsigned k=0;k<4;k++) sum[k]+=r*in[k];
        for (size_t i = 0; i < n; i++) {
            for (unsigned k=0;k<4;k++) out[i*step+k]=(uint8_t)((sum[k]+divisor/2)/divisor);
            size_t hi = i+r+1;
            const uint8_t *add = hi<n ? in+hi*step : extend ? in+(n-1)*step : NULL;
            const uint8_t *sub = i>=r ? in+(i-r)*step : extend ? in : NULL;
            for (unsigned k=0;k<4;k++) sum[k]=sum[k]+(add?add[k]:0)-(sub?sub[k]:0);
        }
    }
}
int pd_blur_rgba(uint8_t *pixels,size_t w,size_t h,size_t stride,unsigned r,int extend) {
    if (!pixels || !w || !h || w>4096 || h>4096 || stride<w*4 || stride>SIZE_MAX/h || r>128)
        return 0;
    if (!r) return 1;
    uint8_t *tmp=malloc(stride*h);
    if (!tmp) return 0;
    for(unsigned pass=0;pass<2;pass++) {
        box(tmp,pixels,w,h,4,stride,r,extend);
        box(pixels,tmp,h,w,stride,4,r,extend);
    }
    free(tmp);
    return 1;
}
void pd_mask_rgba(uint8_t *dst,size_t ds,const uint8_t *mask,size_t ms,size_t w,size_t h) {
    if (!dst || !mask || !w || !h || w>4096 || h>4096 || ds<w*4 || ms<w*4 ||
        ds>SIZE_MAX/h || ms>SIZE_MAX/h) return;
    for (size_t y=0;y<h;y++) for (size_t x=0;x<w;x++) {
        unsigned a=mask[y*ms+x*4+3];
        for (unsigned k=0;k<4;k++) {
            uint8_t *v=&dst[y*ds+x*4+k];
            *v=(uint8_t)((*v*a+127)/255);
        }
    }
}
