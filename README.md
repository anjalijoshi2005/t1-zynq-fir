# T-1: Zynq-7000 16-Tap Fixed-Point FIR Accelerator

Hardware–software co-design of a 16-tap Q1.15 fixed-point Finite Impulse Response (FIR) filter accelerator on the **Zynq-7000 (`xc7z020clg400-1`)** SoC, integrating a custom AXI4-Lite slave IP (`fir_accel_ip`) with a bare-metal ARM Cortex-A9 driver.

## Team Members
* **Member A (Hardware — RTL Design, Vivado Integration, Timing & Utilization):** Kashyapi Swapan Mahajan
* **Member B (Software — Golden Model, Bare-Metal Driver & Host Verification):** Anjali Joshi

## Repository Structure
* `doc/interface_freeze.md` — Frozen kernel math specification, AXI4-Lite register map, and team sign-off
* `doc/fir_engine_sketch.png` — Initial 16-tap FIR accelerator microarchitecture block diagram
* `scripts/golden_model.py` — Bit-accurate Python Q1.15 reference model and deterministic test vector generator
* `sw/` — C golden reference (`fir_ref.c`, `fir_ref.h`) and verification harness (`verify_golden.c`)
* `vectors/` — 5 deterministic 256-sample Q1.15 test vector sets (`01_zeros` through `05_random_0`)
* `results/day0_log/` — Day-0 Vivado/Vitis tool verification logs and simulation waveforms
