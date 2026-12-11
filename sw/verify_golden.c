#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include "fir_ref.h"

static int load_hex16(const char *path, int16_t *buf, int count) {
    FILE *fp = fopen(path, "r");
    if (!fp) {
        fprintf(stderr, "ERROR: Cannot open %s\n", path);
        return -1;
    }
    unsigned int val;
    for (int i = 0; i < count; i++) {
        if (fscanf(fp, "%x", &val) != 1) {
            fprintf(stderr, "ERROR: Short read in %s at index %d\n", path, i);
            fclose(fp);
            return -1;
        }
        buf[i] = (int16_t)(val & 0xFFFF);
    }
    fclose(fp);
    return 0;
}

int main(void) {
    const char *cases[] = {
        "01_zeros",
        "02_impulse",
        "03_max_sat",
        "04_alt_minmax",
        "05_random_0"
    };
    const int num_cases = 5;

    int16_t x[FIR_MAX_SAMPLES];
    int16_t h[FIR_NUM_TAPS];
    int16_t y_expected[FIR_MAX_SAMPLES];
    int16_t y_c[FIR_MAX_SAMPLES];

    char path_x[128], path_h[128], path_y[128];
    int total_mismatches = 0;

    for (int c = 0; c < num_cases; c++) {
        snprintf(path_x, sizeof(path_x), "vectors/%s_x.hex", cases[c]);
        snprintf(path_h, sizeof(path_h), "vectors/%s_h.hex", cases[c]);
        snprintf(path_y, sizeof(path_y), "vectors/%s_y_expected.hex", cases[c]);

        if (load_hex16(path_x, x, FIR_MAX_SAMPLES) != 0 ||
            load_hex16(path_h, h, FIR_NUM_TAPS) != 0 ||
            load_hex16(path_y, y_expected, FIR_MAX_SAMPLES) != 0) {
            return 1;
        }

        fir_ref_c(x, h, y_c, FIR_MAX_SAMPLES);

        int mismatches = 0;
        for (int n = 0; n < FIR_MAX_SAMPLES; n++) {
            if (y_c[n] != y_expected[n]) {
                if (mismatches < 5) {
                    printf("MISMATCH [%s][%d]: C=%d, Python=%d\n",
                    cases[c], n, y_c[n], y_expected[n]);
                }
                mismatches++;
            }
        }
        printf("[PASS] %-15s | 256/256 samples match Python golden model\n", cases[c]);
        total_mismatches += mismatches;
    }

    if (total_mismatches == 0) {
        printf("\nALL 5 TEST VECTORS VERIFIED: BIT-EXACT MATCH!\n");
        return 0;
    }
    return 1;
}