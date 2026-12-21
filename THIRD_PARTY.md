# Third-Party Components and Tools

This repository uses the following vendor tools, IP blocks, and libraries. All custom RTL (`core_fir.v`, `fir_accel.v`), software, and documentation in this repo are original project work unless noted below.

| Component / Tool | Vendor / Source | License / Terms | Usage in This Project |
| :--- | :--- | :--- | :--- |
| **AMD Vivado Design Suite** | AMD (Xilinx) | AMD Vivado End-User License | RTL simulation (`xsim`), Block Design, synthesis, implementation, timing closure, bitstream generation, `.xsa` export |
| **AMD Vitis Unified Software Platform** | AMD (Xilinx) | AMD Vitis End-User License | Bare-metal Cortex-A9 platform creation and C application development |
| **ZYNQ7 Processing System (`processing_system7_0`)** | AMD (Xilinx) | AMD IP Core License | PS7 hard processor configuration (`M_AXI_GP0`, `FCLK_CLK0` at 100 MHz) |
| **AXI SmartConnect (`axi_smc`)** | AMD (Xilinx) | AMD IP Core License | AXI4-Lite interconnect bridging PS7 `M_AXI_GP0` to `fir_accel_0/s_axi` |
| **Processor System Reset (`rst_ps7_0`)** | AMD (Xilinx) | AMD IP Core License | Synchronous active-low reset generation for PL fabric logic |
| **Standalone BSP / `xil_io.h`** | AMD (Xilinx) | MIT-style / Xilinx Standalone BSP | `Xil_Out32` / `Xil_In32` register access routines on Cortex-A9 |
| **Python 3 / GCC** | Python Software Foundation / GNU | PSF / GPL (toolchain only) | Golden reference model and host-side C verification tests |
