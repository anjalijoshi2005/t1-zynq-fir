# T-1: Zynq-7000 16-Tap Fixed-Point FIR Accelerator

Hardware–software co-design of a 16-tap Q1.15 fixed-point Finite Impulse Response (FIR) filter accelerator on the **Zynq-7000 (`xc7z020clg400-1`)** SoC, integrating a custom AXI4-Lite slave IP (`fir_accel_ip`) with a bare-metal ARM Cortex-A9 driver.

## Team Members
* **Member A (Hardware — RTL Design, Vivado Integration, Timing & Utilization):** Kashyapi Mahajan
* **Member B (Software — Golden Model, Bare-Metal Driver & Host Verification):** Anjali Joshi

## Repository Structure
* `doc/interface_freeze.md` — Frozen kernel math specification, AXI4-Lite register map, and team sign-off
* `doc/fir_engine_sketch.png` — Initial 16-tap FIR accelerator microarchitecture block diagram
* `scripts/golden_model.py` — Bit-accurate Python Q1.15 reference model and deterministic test vector generator
* `sw/` — C golden reference (`fir_ref.c`, `fir_ref.h`) and verification harness (`verify_golden.c`)
* `vectors/` — 5 deterministic 256-sample Q1.15 test vector sets (`01_zeros` through `05_random_0`)
* `results/day0_log/` — Day-0 Vivado/Vitis tool verification logs and simulation waveforms

## AI Usage Statement

### Member B 
AI assistance (Gemini) was used during Week 1 and Week 2 as a learning and prototyping aid to:
- Troubleshoot Vivado/xsim setup and port-mapping errors during the Day-0 AXI VIP simulation check.
- Help draft initial templates for the Interface Freeze register map (`docs/interface_freeze.md`), Python golden model (`scripts/golden_model.py`), C reference (`sw/fir_ref.c`, `sw/fir_ref.h`), reusable AXI4-Lite C driver (`sw/fir_driver.c`, `sw/fir_driver.h`), and mock-register test harnesses (`sw/verify_golden.c`, `sw/test_driver.c`).

All code, simulations, and verification logs were personally executed, tested, and verified in Vivado (`xsim`) and VS Code (`gcc`/Python) with zero mismatches across all directed and random test vectors.

### Member A 
During Weeks 1 and 2, Gemini was used for learning, debugging, and prototyping support across the following tasks:

- **Debugging & Learning:** Troubleshooting Vivado setup, module hierarchy, and Block Design integration (assigning top modules, setting `FCLK_CLK0` to 100 MHz, connecting the AXI SmartConnect, and verifying the `0x4000_0000` address range).
- **Initial RTL Drafts:** Generating initial drafts for `fir_core.v` and the AXI4-Lite slave wrapper `fir_accel.v` (including register-map decoding for `CTRL`, `STATUS`, `N_SAMPLES`, `COEF`, `IN_BUF`, and `OUT_BUF`).
- **Diagram Generation:** Generating `FIR_sketch.png` for project documentation.

All RTL implementation, simulations, synthesis/implementation runs, 100 MHz timing checks, and the `.xsa` export were carried out and verified independently in Vivado.
