# Hardware (PL) — `t1-zynq-fir`

**Owner:** Member A — Kashyapi Mahajan  
**Target Platform:** Zynq-7000 SoC (AMD Vivado)  
**Operating Clock:** `100 MHz` (`FCLK_CLK0`)

This folder contains the Programmable Logic (PL) RTL sources, testbench, and hardware export artifacts for the 16-tap signed pipelined FIR filter accelerator (`fir_accel_0`).

---

## Contents

| File | Description |
| :--- | :--- |
| `core_fir.v` | 16-tap signed pipelined FIR filter core |
| `fir_accel.v` | AXI4-Lite slave wrapper exposing control, status, coefficient, and sample buffer registers |
| `tb_core_fir.v` | Simulation testbench for verifying `core_fir.v` |
| `*.xsa` | Exported hardware platform archive (**with bitstream included**) for Vitis software integration |

*(Optional: Block Design reproduction Tcl script generated via `File → Project → Write Tcl...`)*

---

## Vivado Block Design Hierarchy

- **Top Module:** `fir_system_wrapper` (`fir_system_wrapper.v`)
  - `fir_system_i : fir_system` (`fir_system.bd`)
    - `processing_system7_0` — Zynq PS7 configured with `FCLK_CLK0 = 100 MHz` and `M_AXI_GP0`
    - `axi_smc` — AXI SmartConnect bridging PS7 `M_AXI_GP0` to `fir_accel_0/s_axi`
    - `fir_accel_0` — Module reference to `fir_accel.v` (instantiating `u_core_fir : core_fir`)
    - `rst_ps7_0_50M` — Processor System Reset *(retains default name, clocked at `100 MHz`)*

---

## Memory Map & Register Interface

- **Master Base Address:** `0x4000_0000`
- **Address Range:** `4K` (`0x4000_0000 – 0x4000_0FFF`, 12-bit offset)

| Register / Buffer | Offset | Access / Notes |
| :--- | :--- | :--- |
| `CTRL` | `0x00` | Write `1` to bit `0` to start execution |
| `STATUS` | `0x04` | Bit `0` = `busy`, bit `1` = `done` |
| `N_SAMPLES` | `0x08` | Number of samples (`1` to `256`) |
| `COEF[0..15]` | `0x10 – 0x4C` | 16 FIR filter tap coefficients (32-bit word-aligned) |
| `IN_BUF[0..255]` | `0x400 – 0x7FC` | Input sample buffer |
| `OUT_BUF[0..255]` | `0x800 – 0xBFC` | Output sample buffer |

---

## Post-Implementation Timing Summary (100 MHz)

All user-specified timing constraints are met:

| Metric | Worst Slack | Total Negative Slack | Failing Endpoints | Total Endpoints |
| :--- | :--- | :--- | :--- | :--- |
| **Setup (WNS / TNS)** | `0.071 ns` | `0.000 ns` | `0` | `5557` |
| **Hold (WHS / THS)** | `0.054 ns` | `0.000 ns` | `0` | `5557` |
| **Pulse Width (WPWS / TPWS)** | `3.750 ns` | `0.000 ns` | `0` | `1250` |

---

## How to Rebuild in Vivado

1. Add `core_fir.v`, `fir_accel.v`, and `tb_core_fir.v` to your Vivado project.
2. Recreate or open the Block Design (`fir_system.bd`), ensure `FCLK_CLK0` is set to **100 MHz**, and confirm `fir_accel_0/s_axi` is mapped to **`0x4000_0000` (`4K`)** in the **Address Editor**.
3. Run **Validate Design** (`F6`).
4. Create the HDL wrapper for `fir_system.bd` (**Let Vivado manage wrapper and auto-update**) and ensure **`fir_system_wrapper`** is **Set as Top**.
5. Click **Generate Bitstream** and verify timing closure via **Report Timing Summary**.
6. Export the hardware for Vitis via **File → Export → Export Hardware...** with **Include bitstream** checked.

---

## Handoff Notes for Member B (Software / Vitis)

- Import the exported **`.xsa`** file into Vitis to build the bare-metal Cortex-A9 platform.
- Confirm that the generated `xparameters.h` maps `fir_accel_0` to base address **`0x4000_0000`**.
- Use the register offsets in the table above to drive `COEF`, `N_SAMPLES`, `IN_BUF`, `CTRL`, poll `STATUS`, and read `OUT_BUF`.
