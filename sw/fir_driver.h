#ifndef FIR_DRIVER_H
#define FIR_DRIVER_H

#include <stdint.h>

/* AXI4-Lite Register Offsets (matches docs/interface_freeze.md) */
#define FIR_REG_CTRL        0x000U
#define FIR_REG_STATUS      0x004U
#define FIR_REG_N_SAMPLES   0x008U
#define FIR_REG_ID          0x00CU
#define FIR_REG_COEF_BASE   0x010U
#define FIR_REG_CYCLE_CNT   0x050U
#define FIR_REG_IN_BUF_BASE 0x400U
#define FIR_REG_OUT_BUF_BASE 0x800U

/* Register Bit Masks */
#define FIR_CTRL_START      (1U << 0)
#define FIR_CTRL_SOFT_RESET (1U << 1)

#define FIR_STATUS_BUSY     (1U << 0)
#define FIR_STATUS_DONE     (1U << 1)
#define FIR_STATUS_ERROR    (1U << 2)

#define FIR_EXPECTED_ID     0xF1A00001U
#define FIR_NUM_TAPS        16
#define FIR_MAX_SAMPLES     256

/* Function pointer types so the SAME driver runs on PC sim & Zynq hardware */
typedef void     (*fir_write32_fn)(uint32_t addr, uint32_t val);
typedef uint32_t (*fir_read32_fn)(uint32_t addr);

typedef struct {
    uint32_t       base_addr;
    fir_write32_fn write32;
    fir_read32_fn  read32;
} fir_dev_t;

/* Required Driver API */
int      fir_init(fir_dev_t *dev, uint32_t base_addr, fir_write32_fn wr, fir_read32_fn rd);
void     fir_set_coefs(fir_dev_t *dev, const int16_t h[FIR_NUM_TAPS]);
void     fir_load(fir_dev_t *dev, const int16_t *x, int n_samples);
void     fir_start(fir_dev_t *dev);
int      fir_is_done(fir_dev_t *dev);
void     fir_read(fir_dev_t *dev, int16_t *y, int n_samples);
uint32_t fir_get_cycles(fir_dev_t *dev);
int      fir_run(fir_dev_t *dev, const int16_t *x, int16_t *y, int n_samples, uint32_t timeout);

#endif /* FIR_DRIVER_H */