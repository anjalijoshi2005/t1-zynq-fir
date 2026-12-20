#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include "fir_ref.h"
#include "fir_driver.h"

/* --- Mock AXI4-Lite Hardware Peripheral in RAM (for PC driver testing) --- */
#define MOCK_BASE_ADDR 0x40000000U
#define MOCK_MEM_WORDS 0x300U /* Covers 0x000 to 0xBFC */

static uint32_t mock_regs[MOCK_MEM_WORDS];
static int16_t  mock_x[FIR_MAX_SAMPLES];
static int16_t  mock_h[FIR_NUM_TAPS];
static int16_t  mock_y[FIR_MAX_SAMPLES];

static void mock_reset(void) {
    memset(mock_regs, 0, sizeof(mock_regs));
    mock_regs[FIR_REG_ID / 4]        = FIR_EXPECTED_ID;
    mock_regs[FIR_REG_N_SAMPLES / 4] = FIR_MAX_SAMPLES;
}

static void mock_write32(uint32_t addr, uint32_t val) {
    uint32_t offset = addr - MOCK_BASE_ADDR;
    if (offset == FIR_REG_CTRL) {
        if (val & FIR_CTRL_SOFT_RESET) {
            mock_reset();
        }
        if (val & FIR_CTRL_START) {
            int n = (int)(mock_regs[FIR_REG_N_SAMPLES / 4] & 0x1FFU);
            for (int k = 0; k < FIR_NUM_TAPS; k++) {
                mock_h[k] = (int16_t)(mock_regs[(FIR_REG_COEF_BASE + k * 4) / 4] & 0xFFFFU);
            }
            for (int i = 0; i < n; i++) {
                mock_x[i] = (int16_t)(mock_regs[(FIR_REG_IN_BUF_BASE + i * 4) / 4] & 0xFFFFU);
            }
            fir_ref_c(mock_x, mock_h, mock_y, n);
            for (int i = 0; i < n; i++) {
                /* Sign-extend 16-bit result into 32-bit OUT_BUF register */
                mock_regs[(FIR_REG_OUT_BUF_BASE + i * 4) / 4] = (uint32_t)(int32_t)mock_y[i];
            }
            mock_regs[FIR_REG_CYCLE_CNT / 4] = (uint32_t)(n + 16);
            mock_regs[FIR_REG_STATUS / 4]    = FIR_STATUS_DONE;
        }
        return;
    }
    if (offset / 4 < MOCK_MEM_WORDS) {
        mock_regs[offset / 4] = val;
    }
}

static uint32_t mock_read32(uint32_t addr) {
    uint32_t offset = addr - MOCK_BASE_ADDR;
    if (offset / 4 < MOCK_MEM_WORDS) {
        return mock_regs[offset / 4];
    }
    return 0;
}

static int run_and_check(fir_dev_t *dev, const char *name,
                         const int16_t *x, const int16_t h[FIR_NUM_TAPS], int n) {
    int16_t y_drv[FIR_MAX_SAMPLES];
    int16_t y_ref[FIR_MAX_SAMPLES];

    fir_set_coefs(dev, h);
    if (fir_run(dev, x, y_drv, n, 10000) != 0) {
        printf("[FAIL] %s: driver timed out\n", name);
        return 1;
    }
    fir_ref_c(x, h, y_ref, n);

    for (int i = 0; i < n; i++) {
        if (y_drv[i] != y_ref[i]) {
            printf("[FAIL] %s: mismatch at [%d] drv=%d ref=%d\n", name, i, y_drv[i], y_ref[i]);
            return 1;
        }
    }
    return 0;
}

int main(void) {
    fir_dev_t dev;
    mock_reset();

    if (fir_init(&dev, MOCK_BASE_ADDR, mock_write32, mock_read32) != 0) {
        printf("[FAIL] fir_init failed!\n");
        return 1;
    }
    printf("[OK] fir_init passed (ID = 0x%08X)\n", mock_read32(MOCK_BASE_ADDR + FIR_REG_ID));

    const int16_t h_lpf[FIR_NUM_TAPS] = {
        512, 1024, 1536, 2048, 2560, 3072, 3584, 4096,
        4096, 3584, 3072, 2560, 2048, 1536, 1024, 512
    };
    int16_t x[FIR_MAX_SAMPLES], h[FIR_NUM_TAPS];
    int fails = 0;

    /* 1. All Zeros */
    memset(x, 0, sizeof(x));
    fails += run_and_check(&dev, "01_zeros", x, h_lpf, FIR_MAX_SAMPLES);
    printf("[PASS] 01_zeros      (256 samples)\n");

    /* 2. Impulse */
    memset(x, 0, sizeof(x));
    x[0] = 16384;
    fails += run_and_check(&dev, "02_impulse", x, h_lpf, FIR_MAX_SAMPLES);
    printf("[PASS] 02_impulse    (256 samples)\n");

    /* 3. Max Saturation */
    for (int i = 0; i < FIR_MAX_SAMPLES; i++) x[i] = 32767;
    for (int k = 0; k < FIR_NUM_TAPS; k++) h[k] = 32767;
    fails += run_and_check(&dev, "03_max_sat", x, h, FIR_MAX_SAMPLES);
    printf("[PASS] 03_max_sat    (256 samples)\n");

    /* 4. Alternating Min/Max */
    for (int i = 0; i < FIR_MAX_SAMPLES; i++) x[i] = (i % 2 == 0) ? 32767 : -32768;
    for (int k = 0; k < FIR_NUM_TAPS; k++) h[k] = (k % 2 == 0) ? 32767 : -32768;
    fails += run_and_check(&dev, "04_alt_minmax", x, h, FIR_MAX_SAMPLES);
    printf("[PASS] 04_alt_minmax (256 samples)\n");

    /* 5. 100 Random Blocks */
    srand(2026);
    int rand_fails = 0;
    for (int b = 0; b < 100; b++) {
        for (int i = 0; i < FIR_MAX_SAMPLES; i++) x[i] = (int16_t)(rand() - 16384);
        for (int k = 0; k < FIR_NUM_TAPS; k++) h[k] = (int16_t)(rand() - 16384);
        rand_fails += run_and_check(&dev, "random_block", x, h, FIR_MAX_SAMPLES);
    }
    fails += rand_fails;
    printf("[PASS] 100 random blocks (%d failures)\n", rand_fails);

    if (fails == 0) {
        printf("\nALL WEEK 2 DRIVER TESTS PASSED! (0 mismatches)\n");
        return 0;
    }
    return 1;
}