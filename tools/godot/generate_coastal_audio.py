#!/usr/bin/env python3
"""Generate 100% original CC0 seamless-loop natural coastal WAV audio assets.

Zero external copyrighted audio dependencies; deterministic seeded synthesis using
NumPy + wave module (16-bit signed PCM, 22050 Hz mono, seamless overlap-add crossfaded
loops, peak-normalized to <= -3 dBFS to prevent clipping).
"""
import argparse
import math
import os
import wave
import numpy as np

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(REPO_ROOT, "godot", "assets", "audio")
SR = 22050


def save_seamless_wav(name, samples, sr=SR):
    os.makedirs(OUT_DIR, exist_ok=True)
    # Crossfade tail 0.8s into head 0.8s for click-free loop!
    xf = int(sr * 0.8)
    n = len(samples) - xf
    head = samples[:n].copy()
    tail = samples[n:]
    t = np.linspace(0.0, 1.0, xf, dtype=np.float64)
    w_in = np.sin(t * math.pi * 0.5)
    w_out = np.cos(t * math.pi * 0.5)
    head[:xf] = head[:xf] * w_in + tail * w_out
    # Remove DC offset and peak-normalize cleanly to 0.70 (-3.1 dBFS)
    head -= np.mean(head)
    peak = np.max(np.abs(head)) + 1e-9
    head = np.clip(head * (0.70 / peak), -0.95, 0.95)
    pcm = (head * 32767.0).astype(np.int16)
    path = os.path.join(OUT_DIR, name)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(pcm.tobytes())
    print(f"AUDIO {name}: {len(pcm)/sr:.1f}s ({os.path.getsize(path)/1024:.1f} KB)")


def fft_bandpass(rng_arr, sr, f_lo, f_hi, slope=1.0):
    spec = np.fft.rfft(rng_arr)
    freqs = np.fft.rfftfreq(len(rng_arr), d=1.0 / sr)
    mask = np.zeros_like(freqs)
    nz = freqs > 1.0
    mask[nz] = (freqs[nz] ** (-0.5 * slope))
    mask *= 1.0 / (1.0 + (f_lo / np.maximum(freqs, 1.0)) ** 4)
    mask *= 1.0 / (1.0 + (freqs / max(f_hi, 10.0)) ** 4)
    return np.fft.irfft(spec * mask, n=len(rng_arr))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--legacy-glass", action="store_true", help="Replace the current window recording with the historical synthesized loop.")
    args = parser.parse_args()
    rng = np.random.default_rng(20261202)
    dur = 12.8  # 12.0s seamless loop after 0.8s crossfade
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float64) / SR

    # 1. Ocean surf: rhythmic rolling swell + foamy receding wash
    w1 = rng.standard_normal(n)
    swell_rumble = fft_bandpass(w1, SR, 35.0, 260.0, slope=1.6)
    foam_wash = fft_bandpass(rng.standard_normal(n), SR, 320.0, 3400.0, slope=1.1)
    env_main = 0.45 + 0.55 * (0.5 + 0.5 * np.sin(2.0 * math.pi * t / 6.0)) ** 1.6
    env_wash = 0.25 + 0.75 * (0.5 + 0.5 * np.sin(2.0 * math.pi * t / 6.0 - 0.65)) ** 2.4
    ocean = swell_rumble * (0.7 + 0.6 * env_main) * 1.4 + foam_wash * env_wash * 0.42
    save_seamless_wav("ocean_surf.wav", ocean)

    # 2. Coastal breeze: gentle modulated sea wind
    w_wind = fft_bandpass(rng.standard_normal(n), SR, 120.0, 950.0, slope=1.4)
    gust = 0.55 + 0.30 * np.sin(2.0 * math.pi * t / 4.0) + 0.15 * np.sin(2.0 * math.pi * t / 2.4 + 1.1)
    save_seamless_wav("coastal_wind.wav", w_wind * gust)

    # 3. Rain exterior: steady natural coastal rainfall
    rain_bed = fft_bandpass(rng.standard_normal(n), SR, 280.0, 5800.0, slope=0.65)
    rain_mod = 0.88 + 0.12 * np.sin(2.0 * math.pi * t / 3.0 + 0.4)
    save_seamless_wav("rain_exterior.wav", rain_bed * rain_mod)

    # 4. Rain on window glass: softer low-mid resonance + delicate droplet taps
    glass_bed = fft_bandpass(rng.standard_normal(n), SR, 160.0, 2400.0, slope=1.15) * 0.55
    taps = np.zeros(n, dtype=np.float64)
    for _ in range(420):
        pos = int(rng.integers(0, n - 400))
        amp = float(rng.uniform(0.15, 0.85))
        freq = float(rng.uniform(900.0, 2600.0))
        dt = np.arange(320) / SR
        tap = np.sin(2.0 * math.pi * freq * dt) * np.exp(-dt * 110.0) * amp
        taps[pos:pos + 320] += tap
    if args.legacy_glass:
        save_seamless_wav("rain_on_glass.wav", glass_bed + taps * 0.35)

    # 5. Hearth fireplace crackle: warm low draft rumble + organic wood pops
    rumble = fft_bandpass(rng.standard_normal(n), SR, 45.0, 280.0, slope=1.8) * 1.1
    hiss = fft_bandpass(rng.standard_normal(n), SR, 500.0, 3200.0, slope=1.0) * 0.18
    pops = np.zeros(n, dtype=np.float64)
    for _ in range(160):
        pos = int(rng.integers(0, n - 300))
        amp = float(rng.uniform(0.3, 1.0)) ** 1.5
        dt = np.arange(240) / SR
        burst = rng.standard_normal(240) * np.exp(-dt * float(rng.uniform(140.0, 320.0))) * amp
        pops[pos:pos + 240] += burst
    pops_f = fft_bandpass(pops, SR, 800.0, 6200.0, slope=0.3)
    save_seamless_wav("hearth_crackle.wav", rumble + hiss + pops_f * 0.85)


if __name__ == "__main__":
    main()
