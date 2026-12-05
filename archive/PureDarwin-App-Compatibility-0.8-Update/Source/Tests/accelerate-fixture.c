#include <math.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>

typedef struct FFTSetup FFTSetup;
typedef struct { double *realp, *imagp; } SplitD;
typedef struct { void *data; size_t height, width, rowBytes; } ImageBuffer;

FFTSetup *vDSP_create_fftsetupD(size_t, int);
void vDSP_destroy_fftsetupD(FFTSetup *);
void vDSP_fft_zriptD(const FFTSetup *, const SplitD *, ptrdiff_t, const SplitD *, size_t, int);
ptrdiff_t vImageConvert_16Uto16F(const ImageBuffer *, const ImageBuffer *, uint32_t);

int main(void) {
    double real[] = {0, 2, 4, 6}, imag[] = {1, 3, 5, 7};
    SplitD split = {real, imag};
    FFTSetup *plan = vDSP_create_fftsetupD(3, 0);
    if (!plan) return 1;
    vDSP_fft_zriptD(plan, &split, 1, NULL, 3, 1);
    if (fabs(real[0] - 56) > 1e-10 || fabs(imag[0] + 8) > 1e-10) return 2;
    vDSP_fft_zriptD(plan, &split, 1, NULL, 3, -1);
    vDSP_destroy_fftsetupD(plan);
    for (int i = 0; i < 4; i++) {
        if (fabs(real[i] / 16 - 2 * i) > 1e-10 || fabs(imag[i] / 16 - 2 * i - 1) > 1e-10) return 3;
    }
    uint16_t pixels[] = {0, 1, 32768, 65535}, half[4] = {0};
    ImageBuffer source = {pixels, 1, 4, sizeof(pixels)}, dest = {half, 1, 4, sizeof(half)};
    if (vImageConvert_16Uto16F(&source, &dest, 0) ||
        half[0] != 0 || half[1] != 0x0100 || half[2] != 0x3800 || half[3] != 0x3c00) return 4;
    puts("PD_ACCELERATE_PASS packed real FFT and inverse, normalized half-float conversion");
    return 0;
}
