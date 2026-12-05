#include "../Sources/EffectPixels.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>

int main(void) {
    enum { W=17,H=13,S=W*4+4 };
    uint8_t p[H][S],m[H][S], q[H][S]; memset(p,0,sizeof p);
    memset(m,0,sizeof m);
    for (size_t y=0;y<H;y++) {
        for(size_t x=0;x<W;x++) {
            if(x>=4 && x<=12 && y>=2 && y<=10)
                p[y][x*4]=p[y][x*4+3]=255;
            m[y][x*4+3] = (x==W/2 ? 128 : 0);
        }
        p[y][S-1]=99;
    }
    memcpy(q,p,sizeof p);
    assert(pd_blur_rgba(&q[0][0],W,H,S,0,0) && !memcmp(p,q,sizeof p));
    assert(pd_blur_rgba(&p[0][0],W,H,S,2,0));
    assert(p[H/2][(W/2)*4]==255);
    assert(p[H/2][3*4]>0 && p[H/2][3*4]<255);
    assert(p[0][0]==p[H-1][(W-1)*4]);
    for(size_t y=0;y<H;y++) assert(p[y][S-1]==99);
    pd_mask_rgba(&p[0][0],S,&m[0][0],S,W,H);
    assert(p[H/2][(W/2)*4]==128 && p[H/2][(W/2)*4+3]==128);
    assert(!p[H/2][3*4] && !p[H/2][3*4+3]);
    uint8_t one[] = {25,50,75,255};
    assert(pd_blur_rgba(one,1,1,4,8,1) && one[0]==25 && one[3]==255);
    assert(!pd_blur_rgba(one,2,1,4,1,0));
    puts("PD_EFFECT_PIXELS_PASS");
}
