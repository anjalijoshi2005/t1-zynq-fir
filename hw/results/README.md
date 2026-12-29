# Hardware Reports & Simulation Logs

This folder contains the post-implementation Vivado reports and the `xsim` simulation log for the 16-tap Q1.15 FIR accelerator (`fir_system_wrapper` / `fir_accel`)

## Files

- **`timing_summary.rpt`** — Post-route timing summary from Vivado v2026.1. All user-specified constraints are met at 100 MHz (`WNS = +0.071 ns`, `WHS = +0.054 ns`, `WPWS = +3.750 ns`, 0 failing endpoints across 5,557 total).
- **`utilization.rpt`** — Post-route resource utilization report. Everything fits comfortably on the Zynq-7020 with 0 black boxes:
  - **Slice LUTs:** 1,189 / 53,200 (2.23%) — includes 264 distributed RAM LUTs for the input/output buffers
  - **Slice Registers:** 974 / 106,400 (0.92%)
  - **DSP48E1:** 16 / 220 (7.27%) — one per FIR tap
  - **Block RAM:** 0 / 140 (0.00%)
- **`simulate.log`** — Full Vivado `xsim` transcript from the self-checking AXI4-Lite + `core_fir` testbench (`../tb_fir_accel.v`). All 6/6 vector sets (`01_zeros`, `02_impulse`, `03_max_sat`, `04_alt_minmax`, `05_random_0`, and the worst-case `-32768` corner case) passed with 0 mismatches across 1,536 total samples.
