# T-1: Zynq 16-Tap Fixed-Point FIR Accelerator — Interface Freeze

## 1. Kernel Definition
* **Filter Type:** 16-tap Finite Impulse Response (FIR) filter ($k = 0, 1, \dots, 15$).
* **Block Length:** $N \in [1, 256]$ samples per block (default $N = 256$). Filter state clears at the beginning of every block ($x[m] = 0$ for all $m < 0$).
* **Data Representations:**
  * Input samples $x[n]$: 16-bit signed integer (`int16_t`).
  * Coefficients $h[k]$: 16-bit signed Q1.15 fixed-point (`int16_t`, range $[-1.0, 1 - 2^{-15}]$).
  * Products & Accumulator: Signed arithmetic with 36-bit intermediate headroom (exceeding 32-bit requirement so worst-case 16-tap sums cannot wrap before saturation).
* **Exact Mathematical Operation:**

$$
y[n] = \mathrm{saturate}_{16}\left(
\left(
\sum_{k=0}^{15} h[k] \cdot x[n-k] + 0x4000
\right) \gg 15
\right)
$$
  * `0x4000` ($= 16384 = 2^{14}$) adds half-LSB rounding prior to the arithmetic right shift (`>> 15`).
  * `saturate16(v)` clamps $v > 32767$ to `32767` (`0x7FFF`) and $v < -32768$ to `-32768` (`0x8000`).

---

## 2. AXI4-Lite Register Map (32-Bit Data Bus, Byte-Addressed)

| Offset | Name | Access | Reset Value | Bit Fields & Functional Description |
| :--- | :--- | :--- | :--- | :--- |
| `0x000` | `CTRL` | W | `0x00000000` | `[0]`: `start` — Write `1` to start block processing (self-clearing).<br>`[1]`: `soft_reset` — Write `1` to clear FSM, buffers, and status flags (self-clearing).<br>`[31:2]`: Reserved (ignored on write). |
| `0x004` | `STATUS` | R | `0x00000000` | `[0]`: `busy` (`1` while FIR engine is running; `0` in IDLE/DONE).<br>`[1]`: `done` (`1` when all $N$ outputs are written to `OUT_BUF`; cleared on next `start` or `soft_reset`).<br>`[2]`: `error` (`1` if `start` is written while `busy == 1`; cleared on `soft_reset`).<br>`[31:3]`: Reserved (read as `0`). |
| `0x008` | `N_SAMPLES` | R/W | `0x00000100` | `[8:0]`: Active sample count $N$ ($1 \le N \le 256$, default `256`).<br>`[31:9]`: Reserved (read as `0`). |
| `0x00C` | `ID` | R | `0xF1A00001` | Read-only IP signature and hardware revision (`0xF1A0_0001`). |
| `0x010`–`0x04C` | `COEF[0..15]` | R/W | `0x00000000` | Word-aligned (`0x010 + 4*k`). Lower 16 bits `[15:0]` store `h[k]` (`int16_t`). Reads return `h[k]` sign-extended to 32 bits. |
| `0x050` | `CYCLE_CNT` | R | `0x00000000` | Elapsed PL clock cycles between `CTRL.start` assertion and `STATUS.done` assertion (for Week 4 compute benchmarking). |
| `0x400`–`0x7FC` | `IN_BUF[0..255]` | W | `0x00000000` | Word-aligned (`0x400 + 4*n`). Lower 16 bits `[15:0]` store `x[n]` (`int16_t`). Requires `WSTRB[1:0] == 2'b11`. |
| `0x800`–`0xBFC` | `OUT_BUF[0..255]` | R | `0x00000000` | Word-aligned (`0x800 + 4*n`). Returns computed output `y[n]` in `[15:0]` sign-extended to 32 bits. |

---
> **Note on `CYCLE_CNT` (`0x050`):** Resets to `0` when `CTRL.start` or `CTRL.soft_reset` is asserted, increments every PL clock cycle while `STATUS.busy == 1`, and holds its final value once `STATUS.done == 1`.

---

## 3. Week 1 Interface Freeze Sign-Off
* **Member A (Hardware — RTL, Vivado, Timing & Integration):** Kashyapi Mahajan — Signed off on `2026-12-12`
* **Member B (Software — Golden Model, C Reference, Bare-Metal Driver & Vectors):** Anjali Joshi — Signed off on `2026-12-12`
