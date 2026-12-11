import os
import numpy as np


def saturate16(val: int) -> int:
    if val > 32767:
        return 32767
    if val < -32768:
        return -32768
    return int(val)


def fir_golden(x: list[int], h: list[int]) -> list[int]:
    """Bit-accurate 16-tap Q1.15 fixed-point FIR filter."""
    assert len(h) == 16, f"Expected 16 taps, got {len(h)}"
    n_samples = len(x)
    y = []
    for n in range(n_samples):
        acc = 0
        for k in range(16):
            sample = int(x[n - k]) if (n - k) >= 0 else 0
            acc += int(h[k]) * sample
        rounded = (acc + 0x4000) >> 15
        y.append(saturate16(rounded))
    return y


def write_hex16(filepath: str, values: list[int]) -> None:
    with open(filepath, "w", encoding="utf-8") as f:
        for v in values:
            f.write(f"{int(v) & 0xFFFF:04x}\n")


def main() -> None:
    os.makedirs("vectors", exist_ok=True)
    rng = np.random.default_rng(seed=2026)
    N = 256

    # Symmetric low-pass Q1.15 filter coefficients (sum = 32768 = 1.0)
    h_lpf = [
        512, 1024, 1536, 2048, 2560, 3072, 3584, 4096,
        4096, 3584, 3072, 2560, 2048, 1536, 1024, 512,
    ]

    test_cases = {
        "01_zeros": ([0] * N, h_lpf),
        "02_impulse": ([16384] + [0] * (N - 1), h_lpf),
        "03_max_sat": ([32767] * N, [32767] * 16),
        "04_alt_minmax": (
            [32767 if i % 2 == 0 else -32768 for i in range(N)],
            [32767 if k % 2 == 0 else -32768 for k in range(16)],
        ),
        "05_random_0": (
            rng.integers(-32768, 32768, size=N, dtype=np.int16).tolist(),
            rng.integers(-32768, 32768, size=16, dtype=np.int16).tolist(),
        ),
    }

    for name, (x, h) in test_cases.items():
        y = fir_golden(x, h)
        write_hex16(f"vectors/{name}_x.hex", x)
        write_hex16(f"vectors/{name}_h.hex", h)
        write_hex16(f"vectors/{name}_y_expected.hex", y)
        print(f"[OK] {name:15s} | y[0..3] = {y[:4]}")


if __name__ == "__main__":
    main()
