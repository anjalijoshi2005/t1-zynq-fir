#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include "fir_ref.h"
#include "fir_driver.h"

#define MOCK_BASE_ADDR 0x40000000U
#define MOCK_MEM_WORDS 0x300U
#define NUM_BLOCKS     1000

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
        if (val & FIR_CTRL_SOFT_RESET) mock_reset();
        if (val & FIR_CTRL_START) {
            int n = (int)(mock_regs[FIR_REG_N_SAMPLES / 4] & 0x1FFU);
            for (int k = 0; k < FIR_NUM_TAPS; k++)
                mock_h[k] = (int16_t)(mock_regs[(FIR_REG_COEF_BASE + k * 4) / 4] & 0xFFFFU);
            for (int i = 0; i < n; i++)
                mock_x[i] = (int16_t)(mock_regs[(FIR_REG_IN_BUF_BASE + i * 4) / 4] & 0xFFFFU);
            fir_ref_c(mock_x, mock_h, mock_y, n);
            for (int i = 0; i < n; i++)
                mock_regs[(FIR_REG_OUT_BUF_BASE + i * 4) / 4] = (uint32_t)(int32_t)mock_y[i];
            mock_regs[FIR_REG_CYCLE_CNT / 4] = (uint32_t)(n + 16);
            mock_regs[FIR_REG_STATUS / 4]    = FIR_STATUS_DONE;
        }
        return;
    }
    if (offset / 4 < MOCK_MEM_WORDS) mock_regs[offset / 4] = val;
}

static uint32_t mock_read32(uint32_t addr) {
    uint32_t offset = addr - MOCK_BASE_ADDR;
    return (offset / 4 < MOCK_MEM_WORDS) ? mock_regs[offset / 4] : 0;
}

int main(void) {
    fir_dev_t dev;
    mock_reset();

    if (fir_init(&dev, MOCK_BASE_ADDR, mock_write32, mock_read32) != 0) {
        printf("[FAIL] fir_init failed!\n");
        return 1;
    }
    printf("=== WSS T-1 Week 3: 1,000-Block Random Verification ===\n");
    printf("[OK] fir_init passed (ID = 0x%08X)\n", mock_read32(MOCK_BASE_ADDR + FIR_REG_ID));

    int16_t x[FIR_MAX_SAMPLES], h[FIR_NUM_TAPS];
    int16_t y_drv[FIR_MAX_SAMPLES], y_ref[FIR_MAX_SAMPLES];
    int total_mismatches = 0;

    srand(2026);
    for (int b = 0; b < NUM_BLOCKS; b++) {
        for (int i = 0; i < FIR_MAX_SAMPLES; i++) x[i] = (int16_t)(rand() - 16384);
        for (int k = 0; k < FIR_NUM_TAPS; k++)    h[k] = (int16_t)(rand() - 16384);

        fir_set_coefs(&dev, h);
        if (fir_run(&dev, x, y_drv, FIR_MAX_SAMPLES, 10000) != 0) {
            printf("[FAIL] Block %d timed out!\n", b);
            return 1;
        }
        fir_ref_c(x, h, y_ref, FIR_MAX_SAMPLES);

        for (int i = 0; i < FIR_MAX_SAMPLES; i++) {
            if (y_drv[i] != y_ref[i]) {
                if (total_mismatches < 10)
                    printf("[MISMATCH] Block %d idx %d: drv=%d ref=%d\n", b, i, y_drv[i], y_ref[i]);
                total_mismatches++;
            }
        }
    }

    printf("Blocks tested    : %d\n", NUM_BLOCKS);
    printf("Samples verified : %d\n", NUM_BLOCKS * FIR_MAX_SAMPLES);
    printf("Total mismatches : %d\n", total_mismatches);

    if (total_mismatches == 0) {
        printf("STATUS: PASS (1,000/1,000 RANDOM BLOCKS BIT-EXACT)\n");
        return 0;
    }
    return 1;
}