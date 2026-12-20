# Software (`sw/`)

Contains the bit-accurate C golden reference, the reusable AXI4-Lite FIR driver, and the standalone PC verification harnesses for the **T-1 Zynq 16-Tap Fixed-Point FIR Accelerator**.

## Files

| File | Week | Description |
| :--- | :--- | :--- |
| `fir_ref.h`, `fir_ref.c` | Week 1 | Pure C reference implementation of the 16-tap Q1.15 fixed-point FIR filter (matches `scripts/golden_model.py` and serves as the ARM software baseline). |
| `verify_golden.c` | Week 1 | Cross-checks `fir_ref.c` bit-for-bit against the 5 Python-generated `.hex` test vector sets in `../vectors/`. |
| `fir_driver.h`, `fir_driver.c` | Week 2 | Portable, hardware-agnostic AXI4-Lite C driver (`fir_init`, `fir_set_coefs`, `fir_load`, `fir_start`, `fir_is_done`, `fir_read`, `fir_get_cycles`, `fir_run`). Uses `read32`/`write32` function pointers so the **exact same unmodified source** runs in PC simulation and on Zynq-7000 hardware in Vitis. |
| `test_driver.c` | Week 2 | Mock AXI4-Lite register test harness verifying the unmodified `fir_driver.c` across 4 directed cases (`01_zeros`, `02_impulse`, `03_max_sat`, `04_alt_minmax`) and 100 random blocks. |

## How to Build & Run (PC / VS Code)

### Week 1: Golden Reference Verification
Run from the repository root:
```bash
gcc -Wall -Wextra -O2 sw/fir_ref.c sw/verify_golden.c -o verify_golden && ./verify_golden
