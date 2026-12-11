#ifndef FIR_REF_H
#define FIR_REF_H

#include <stdint.h>

#define FIR_NUM_TAPS 16
#define FIR_MAX_SAMPLES 256

void fir_ref_c(const int16_t *x, const int16_t h[FIR_NUM_TAPS], int16_t *y, int n_samples);

#endif /* FIR_REF_H */
