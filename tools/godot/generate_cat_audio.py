#!/usr/bin/env python3
"""TE-G04 Deterministic CC0-1.0 Original Procedural Cat Companion Audio Synthesizer.

Generates two gentle, low-fatigue domestic cat sound effects explicitly documented
as procedural CC0-1.0 original synthesis (never pretending to be external recordings):
  1. cat_purr.wav  - 6.0 s seamless warm 26 Hz feline purr with inhale/exhale breathing envelope
  2. cat_chirp.wav - 0.65 s soft affectionate feline greeting trill ("mrrp?")
Also writes godot/assets/audio/cat_audio_licenses.json.
"""
import hashlib
import json
import math
import os
import random
import struct
import wave

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(REPO_ROOT, "godot", "assets", "audio")
SR = 22050


def write_wav_mono(path, samples):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    peak = max(1e-6, max(abs(x) for x in samples))
    scale = min(1.0, 0.85 / peak)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        buf = bytearray()
        for s in samples:
            v = int(max(-32767, min(32767, round(s * scale * 32767.0))))
            buf += struct.pack("<h", v)
        wf.writeframes(bytes(buf))
    h = hashlib.sha256(open(path, "rb").read()).hexdigest()
    return os.path.getsize(path), h


def synth_cat_purr(duration=6.0):
    rng = random.Random(20260401)
    n = int(SR * duration)
    out = [0.0] * n
    lp1 = 0.0
    lp2 = 0.0
    for i in range(n):
        t = float(i) / SR
        # 2.0 s natural feline breathing cycle (inhale slightly brighter, exhale slightly warmer)
        breath_ph = (t * 0.5) * 2.0 * math.pi
        inhale = 0.5 + 0.5 * math.sin(breath_ph)
        exhale = 0.5 - 0.5 * math.sin(breath_ph)
        env = 0.42 + 0.52 * (0.65 * inhale + 0.35 * exhale)

        # 26 Hz fundamental laryngeal purr vibration + warm 52 Hz & 78 Hz overtones
        f_purr = 25.5 + 1.8 * math.sin(breath_ph)
        pulse = (
            0.55 * math.sin(2.0 * math.pi * f_purr * t)
            + 0.30 * math.sin(2.0 * math.pi * f_purr * 2.0 * t + 0.4)
            + 0.15 * math.sin(2.0 * math.pi * f_purr * 3.0 * t + 1.1)
        )
        # Soft gated chest rumble noise filtered to 80-420 Hz
        w = rng.uniform(-1.0, 1.0)
        lp1 += 0.10 * (w - lp1)
        lp2 += 0.05 * (lp1 - lp2)
        tex = lp2 * (0.55 + 0.45 * max(0.0, pulse))
        out[i] = (0.34 * pulse + 0.66 * tex) * env

    # Seamless loop crossfade (0.25 s)
    xf = int(SR * 0.25)
    for k in range(xf):
        a = float(k) / float(xf)
        out[k] = out[k] * a + out[n - xf + k] * (1.0 - a)
    return out


def synth_cat_chirp(duration=0.62):
    rng = random.Random(20260402)
    n = int(SR * duration)
    out = [0.0] * n
    phase = 0.0
    lp = 0.0
    for i in range(n):
        t = float(i) / SR
        u = t / duration
        # Smooth attack & gentle decay
        env = math.sin(min(1.0, u / 0.18) * math.pi * 0.5) * (1.0 - max(0.0, (u - 0.45) / 0.55) ** 1.6)
        # Rising affectionate feline trill ("mrrp?"): 340 Hz -> 590 Hz with 32 Hz rolled throat vibrato
        base_f = 335.0 + 255.0 * (u ** 1.15)
        trill = 1.0 + 0.11 * math.sin(2.0 * math.pi * 31.0 * t) * (1.0 - 0.4 * u)
        f = base_f * trill
        phase += 2.0 * math.pi * f / SR
        tone = (
            0.55 * math.sin(phase)
            + 0.28 * math.sin(phase * 2.0 + 0.3)
            + 0.12 * math.sin(phase * 3.0)
            + 0.05 * math.sin(phase * 4.0)
        )
        # Soft breathy consonant onset
        w = rng.uniform(-1.0, 1.0)
        lp += 0.16 * (w - lp)
        out[i] = (tone * 0.85 + lp * 0.20) * env
    return out


def main():
    files = {}
    for fname, samples, desc in [
        ("cat_purr.wav", synth_cat_purr(6.0), "6.0 s seamless warm 26 Hz feline purr loop"),
        ("cat_chirp.wav", synth_cat_chirp(0.62), "0.62 s soft affectionate feline greeting trill"),
    ]:
        p = os.path.join(OUT_DIR, fname)
        sz, sha = write_wav_mono(p, samples)
        files[fname] = {
            "bytes": sz,
            "sha256": sha,
            "sampleRateHz": SR,
            "channels": 1,
            "license": "CC0-1.0",
            "origin": "Original deterministic procedural audio synthesized by tools/godot/generate_cat_audio.py (NOT an external field recording)",
            "description": desc,
        }
        print(f"CAT_AUDIO {fname}: {sz / 1024:.1f} KB sha256={sha[:16]}...")

    lic_path = os.path.join(OUT_DIR, "cat_audio_licenses.json")
    with open(lic_path, "w") as f:
        json.dump({
            "schemaVersion": "1.0.0",
            "license": "CC0-1.0",
            "generator": "tools/godot/generate_cat_audio.py",
            "files": files,
        }, f, indent=2, ensure_ascii=False)
        f.write("\n")
    print("WROTE", lic_path)


if __name__ == "__main__":
    main()
