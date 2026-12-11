#include "fir_ref.h"

static inline int16_t saturate16(int64_t val) {
    if (val > 32767) return 32767;
    if (val < -32768) return -32768;
    return (int16_t)val;
}

void fir_ref_c(const int16_t *x, const int16_t h[FIR_NUM_TAPS], int16_t *y, int n_samples) {
    for (int n = 0; n < n_samples; n++) {
        int64_t acc = 0;
        for (int k = 0; k < FIR_NUM_TAPS; k++) {
            int32_t sample = ((n - k) >= 0) ? (int32_t)x[n - k] : 0;
            acc += (int64_t)h[k] * (int64_t)sample;
        }
        int64_t rounded = (acc + 0x4000) >> 15;
        y[n] = saturate16(rounded);
    }
}