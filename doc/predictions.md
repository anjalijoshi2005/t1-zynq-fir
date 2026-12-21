# Pre-Measurement Predictions — `t1-zynq-fir`

## 1. Functional Accuracy
- **Output equivalence:** Hardware `OUT_BUF[0..N-1]` values from `fir_accel_0` will match the Python golden model and C reference (`sw/fir_ref.c`) across directed (impulse, step, alternating) and random test vectors.
- **Bit exactness:** 0 mismatches (exact integer equality within the fixed-point format) for `N_SAMPLES` in `[1, 256]`.

## 2. Timing Closure & Operating Frequency (100 MHz Target)
- **Target PL clock (`FCLK_CLK0`):** `100 MHz` (`10.000 ns` period).
- **Expected post-implementation slack:** Setup `WNS >= 0.000 ns` and Hold `WHS >= 0.000 ns`, with `0` failing endpoints and `0` unconstrained paths.
- **Critical path:** Expected inside the pipelined multiply-accumulate (MAC) / adder tree of `core_fir` or the AXI4-Lite write/read decode path in `fir_accel`.

## 3. Resource Utilization (Zynq-7000 PL)
- **DSP48E1 slices:** Up to `16` DSP slices (one per tap for the 16-tap parallel/pipelined FIR core, depending on synthesis inference).
- **Flip-Flops & LUTs:** Low-to-moderate footprint dominated by the `IN_BUF`/`OUT_BUF` storage (256 entries each), 16 coefficient registers, and AXI4-Lite slave handshake logic.
- **BRAM:** `0` or minimal (depending on whether `IN_BUF`/`OUT_BUF` infer as distributed LUTRAM/registers vs. Block RAM).

## 4. Latency & Throughput
- **Streaming core latency:** Constant pipeline fill delay (3 cycles in `core_fir`) plus `1` sample per clock cycle (`100 MSPS` theoretical core peak at `100 MHz`).
- **End-to-end PS-to-PL block execution:** Dominated by AXI4-Lite CPU register writes/reads (`Xil_Out32`/`Xil_In32`) over `M_AXI_GP0` rather than the PL compute time itself, since the PS transfers `IN_BUF` and `OUT_BUF` one 32-bit word at a time.
- **Speedup expectation:** Compute inside PL is significantly faster than the C loop for the MAC operations alone, though total wall-clock time including AXI4-Lite polling and word-by-word buffer copies will reflect bus overhead.
