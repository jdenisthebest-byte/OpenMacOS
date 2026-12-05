#include <math.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>

typedef ptrdiff_t Stride;
typedef size_t Length;
typedef struct { float real, imag; } Complex;
typedef struct { double real, imag; } ComplexD;
typedef struct { float *realp, *imagp; } Split;
typedef struct { double *realp, *imagp; } SplitD;

typedef struct {
    Length bits;
    Length size;
    double roots[];
} FFTSetup;

FFTSetup *vDSP_create_fftsetup(Length bits, int radix) {
    if (radix != 0 || bits < 1 || bits > 24) return NULL;
    Length size = (Length)1 << bits;
    FFTSetup *plan = malloc(sizeof(*plan) + size * sizeof(double));
    if (!plan) return NULL;
    plan->bits = bits;
    plan->size = size;
    for (Length k = 0; k < size / 2; k++) {
        double angle = 2 * M_PI * (double)k / (double)size;
        plan->roots[2 * k] = cos(angle);
        plan->roots[2 * k + 1] = sin(angle);
    }
    return plan;
}
FFTSetup *vDSP_create_fftsetupD(Length bits, int radix) { return vDSP_create_fftsetup(bits, radix); }
void vDSP_destroy_fftsetup(FFTSetup *plan) { free(plan); }
void vDSP_destroy_fftsetupD(FFTSetup *plan) { free(plan); }

static void FFT(const FFTSetup *plan, double *real, double *imag, Length size, int inverse) {
    for (Length k = 1, rev = 0; k < size; k++) {
        Length bit = size >> 1;
        for (; rev & bit; bit >>= 1) rev ^= bit;
        rev ^= bit;
        if (k < rev) {
            double r = real[k], i = imag[k];
            real[k] = real[rev]; imag[k] = imag[rev];
            real[rev] = r; imag[rev] = i;
        }
    }
    for (Length len = 2; len <= size; len <<= 1) {
        Length half = len / 2;
        Length step = plan->size / len;
        for (Length start = 0; start < size; start += len) {
            for (Length k = 0; k < half; k++) {
                double c = plan->roots[2 * step * k];
                double s = plan->roots[2 * step * k + 1] * (inverse ? 1 : -1);
                Length lo = start + k, hi = lo + half;
                double r = real[hi] * c - imag[hi] * s;
                double i = real[hi] * s + imag[hi] * c;
                real[hi] = real[lo] - r; imag[hi] = imag[lo] - i;
                real[lo] += r; imag[lo] += i;
            }
        }
    }
}

#define PACKED_FFT(fn, SplitType) \
void fn(const FFTSetup *plan, const SplitType *data, Stride stride, const SplitType *scratch, Length bits, int direction) { \
    (void)scratch; \
    if (!plan || !data || bits == 0 || bits > plan->bits || (direction != 1 && direction != -1)) return; \
    Length size = (Length)1 << bits, half = size / 2; \
    double *storage = calloc(size * 2, sizeof(double)); \
    if (!storage) return; \
    double *real = storage, *imag = storage + size; \
    if (direction == 1) { \
        for (Length k = 0; k < half; k++) { \
            real[2*k] = data->realp[(Stride)k * stride]; \
            real[2*k+1] = data->imagp[(Stride)k * stride]; \
        } \
        FFT(plan, real, imag, size, 0); \
        data->realp[0] = 2 * real[0]; \
        data->imagp[0] = 2 * real[half]; \
        for (Length k = 1; k < half; k++) { \
            data->realp[(Stride)k * stride] = 2 * real[k]; \
            data->imagp[(Stride)k * stride] = 2 * imag[k]; \
        } \
    } else { \
        real[0] = data->realp[0]; \
        real[half] = data->imagp[0]; \
        for (Length k = 1; k < half; k++) { \
            real[k] = real[size-k] = data->realp[(Stride)k * stride]; \
            imag[k] = data->imagp[(Stride)k * stride]; \
            imag[size-k] = -imag[k]; \
        } \
        FFT(plan, real, imag, size, 1); \
        for (Length k = 0; k < half; k++) { \
            data->realp[(Stride)k * stride] = real[2*k]; \
            data->imagp[(Stride)k * stride] = real[2*k+1]; \
        } \
    } \
    free(storage); \
}
PACKED_FFT(vDSP_fft_zript, Split)
PACKED_FFT(vDSP_fft_zriptD, SplitD)

#define CONVERT_COMPLEX(ctoz, ztoc, T, complex, split) \
void ctoz(const complex *source, Stride sourceStride, const split *destination, Stride stride, Length length) { \
    const T *values = (const T *)source; \
    for (Length n = 0; n < length; n++) { \
        destination->realp[(Stride)n * stride] = values[(Stride)n * sourceStride]; \
        destination->imagp[(Stride)n * stride] = values[(Stride)n * sourceStride + 1]; \
    } \
} \
void ztoc(const split *source, Stride stride, complex *destination, Stride destinationStride, Length length) { \
    T *values = (T *)destination; \
    for (Length n = 0; n < length; n++) { \
        values[(Stride)n * destinationStride] = source->realp[(Stride)n * stride]; \
        values[(Stride)n * destinationStride + 1] = source->imagp[(Stride)n * stride]; \
    } \
}
CONVERT_COMPLEX(vDSP_ctoz, vDSP_ztoc, float, Complex, Split)
CONVERT_COMPLEX(vDSP_ctozD, vDSP_ztocD, double, ComplexD, SplitD)

#define VDSP_SCALAR(clr, div, mags, T, split) \
void clr(T *dest, Stride stride, Length length) { for (Length i = 0; i < length; i++, dest += stride) *dest = 0; } \
void div(const T *source, Stride stride, const T *scale, T *dest, Stride destStride, Length length) { \
    T divisor = *scale; \
    for (Length i = 0; i < length; i++, source += stride, dest += destStride) *dest = *source / divisor; \
} \
void mags(const split *source, Stride stride, T *dest, Stride destStride, Length length) { \
    for (Length i = 0; i < length; i++, dest += destStride) { \
        T real = source->realp[(Stride)i * stride], imag = source->imagp[(Stride)i * stride]; \
        *dest = real*real + imag*imag; \
    } \
}
VDSP_SCALAR(vDSP_vclr, vDSP_vsdiv, vDSP_zvmags, float, Split)
VDSP_SCALAR(vDSP_vclrD, vDSP_vsdivD, vDSP_zvmagsD, double, SplitD)

void vDSP_dotpr(const float *a, Stride as, const float *b, Stride bs, float *dest, Length length) {
    float sum = 0;
    for (Length i=0; i<length; i++, a+=as, b+=bs) sum += *a * *b;
    *dest = sum;
}
void vDSP_vdpsp(const double *a, Stride as, float *b, Stride bs, Length length) {
    for (Length i=0; i<length; i++, a+=as, b+=bs) *b = (float)*a;
}
void vDSP_vspdp(const float *a, Stride as, double *b, Stride bs, Length length) {
    for (Length i=0; i<length; i++, a+=as, b+=bs) *b = (double)*a;
}
#define VEC(fn, operation, T) \
void fn(T *out, const T *in, const int *n) { for (int i = 0; i < *n; i++) out[i] = operation(in[i]); }
VEC(vvexp, exp, double)
VEC(vvlog, log, double)
VEC(vvlogf, logf, float)
VEC(vvsqrt, sqrt, double)
VEC(vvsqrtf, sqrtf, float)
void vvatan2(double *out, const double *y, const double *x, const int *n) { for (int i=0;i<*n;i++) out[i]=atan2(y[i], x[i]); }
void vvatan2f(float *out, const float *y, const float *x, const int *n) { for (int i=0;i<*n;i++) out[i]=atan2f(y[i], x[i]); }
void vvsincos(double *s, double *c, const double *x, const int *n) { for (int i=0;i<*n;i++) { double v=x[i]; s[i]=sin(v); c[i]=cos(v); } }
void vvsincosf(float *s, float *c, const float *x, const int *n) { for (int i=0;i<*n;i++) { float v=x[i]; s[i]=sinf(v); c[i]=cosf(v); } }

typedef struct { void *data; Length height, width, rowBytes; } ImageBuffer;

static uint16_t NormalizedHalf(uint16_t value) {
    if (!value) return 0;
    const uint64_t max = UINT16_MAX;
    int exponent = 15 - __builtin_clz((unsigned)value);
    unsigned shift = exponent < -14 ? 24 : (unsigned)(10 - exponent);
    uint64_t numerator = (uint64_t)value << shift;
    uint64_t nearest = (numerator + max / 2) / max;
    if (exponent < -14) return (uint16_t)nearest;
    return (uint16_t)(((exponent + 14) << 10) + nearest);
}

ptrdiff_t vImageConvert_16Uto16F(const ImageBuffer *source, const ImageBuffer *dest, uint32_t flags) {
    (void)flags;
    if (!source || !dest || !source->data || !dest->data) return -21772;
    if (dest->width > source->width || dest->height > source->height ||
        dest->width > source->rowBytes / 2 || dest->width > dest->rowBytes / 2) return -21766;
    for (Length row = 0; row < dest->height; row++) {
        const uint16_t *input = (const uint16_t *)((const char *)source->data + row * source->rowBytes);
        uint16_t *output = (uint16_t *)((char *)dest->data + row * dest->rowBytes);
        for (Length i = 0; i < dest->width; i++) output[i] = NormalizedHalf(input[i]);
    }
    return 0;
}
