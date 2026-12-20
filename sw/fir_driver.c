#include "fir_driver.h"

int fir_init(fir_dev_t *dev, uint32_t base_addr, fir_write32_fn wr, fir_read32_fn rd) {
    if (!dev || !wr || !rd) return -1;
    dev->base_addr = base_addr;
    dev->write32   = wr;
    dev->read32    = rd;

    /* Verify IP ID register */
    uint32_t id = dev->read32(dev->base_addr + FIR_REG_ID);
    if (id != FIR_EXPECTED_ID) {
        return -2;
    }

    /* Issue soft reset */
    dev->write32(dev->base_addr + FIR_REG_CTRL, FIR_CTRL_SOFT_RESET);
    return 0;
}

void fir_set_coefs(fir_dev_t *dev, const int16_t h[FIR_NUM_TAPS]) {
    for (int k = 0; k < FIR_NUM_TAPS; k++) {
        uint32_t offset = FIR_REG_COEF_BASE + (uint32_t)(k * 4);
        dev->write32(dev->base_addr + offset, (uint32_t)(uint16_t)h[k]);
    }
}

void fir_load(fir_dev_t *dev, const int16_t *x, int n_samples) {
    if (n_samples < 1) n_samples = 1;
    if (n_samples > FIR_MAX_SAMPLES) n_samples = FIR_MAX_SAMPLES;

    dev->write32(dev->base_addr + FIR_REG_N_SAMPLES, (uint32_t)n_samples);
    for (int n = 0; n < n_samples; n++) {
        uint32_t offset = FIR_REG_IN_BUF_BASE + (uint32_t)(n * 4);
        dev->write32(dev->base_addr + offset, (uint32_t)(uint16_t)x[n]);
    }
}

void fir_start(fir_dev_t *dev) {
    dev->write32(dev->base_addr + FIR_REG_CTRL, FIR_CTRL_START);
}

int fir_is_done(fir_dev_t *dev) {
    uint32_t status = dev->read32(dev->base_addr + FIR_REG_STATUS);
    return (status & FIR_STATUS_DONE) ? 1 : 0;
}

void fir_read(fir_dev_t *dev, int16_t *y, int n_samples) {
    if (n_samples > FIR_MAX_SAMPLES) n_samples = FIR_MAX_SAMPLES;
    for (int n = 0; n < n_samples; n++) {
        uint32_t offset = FIR_REG_OUT_BUF_BASE + (uint32_t)(n * 4);
        uint32_t val = dev->read32(dev->base_addr + offset);
        y[n] = (int16_t)(val & 0xFFFFU);
    }
}

uint32_t fir_get_cycles(fir_dev_t *dev) {
    return dev->read32(dev->base_addr + FIR_REG_CYCLE_CNT);
}

int fir_run(fir_dev_t *dev, const int16_t *x, int16_t *y, int n_samples, uint32_t timeout) {
    fir_load(dev, x, n_samples);
    fir_start(dev);

    while (!fir_is_done(dev)) {
        if (timeout > 0 && --timeout == 0) {
            return -1; /* Timed out */
        }
    }

    fir_read(dev, y, n_samples);
    return 0;
}