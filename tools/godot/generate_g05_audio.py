#!/usr/bin/env python3
"""Generate clean CC0-1.0 coastal foraging pickup chime & grocery trade chime WAVs for TE-G05."""
import array, hashlib, json, math, os, wave

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
ADIR = os.path.join(REPO, "godot", "assets", "audio")
SR = 22050

def write_wav(path, samples):
    pcm = array.array("h", [max(-32767, min(32767, int(x * 32767.0))) for x in samples])
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    h = hashlib.sha256(open(path, "rb").read()).hexdigest()
    return os.path.getsize(path), h

def make_forage_pickup():
    dur = 0.38
    n = int(SR * dur)
    out = [0.0] * n
    # Soft warm shell marimba two-note arpeggio (D5 -> A5)
    notes = [(0.0, 587.33, 0.24), (0.075, 880.0, 0.28)]
    for t0, freq, d in notes:
        for i in range(n):
            t = i / float(SR) - t0
            if 0.0 <= t <= d:
                env = math.sin(min(1.0, t / 0.012) * math.pi * 0.5) * math.exp(-t * 11.5)
                out[i] += (0.55 * math.sin(2.0 * math.pi * freq * t) + 0.18 * math.sin(4.0 * math.pi * freq * t)) * env * 0.45
    return out

def make_trade_chime():
    dur = 0.58
    n = int(SR * dur)
    out = [0.0] * n
    # Warm coastal wooden bell triad (C5 -> E5 -> G5)
    notes = [(0.0, 523.25, 0.30), (0.09, 659.25, 0.34), (0.18, 783.99, 0.38)]
    for t0, freq, d in notes:
        for i in range(n):
            t = i / float(SR) - t0
            if 0.0 <= t <= d:
                env = math.sin(min(1.0, t / 0.014) * math.pi * 0.5) * math.exp(-t * 8.2)
                out[i] += (0.52 * math.sin(2.0 * math.pi * freq * t) + 0.16 * math.sin(3.0 * math.pi * freq * t)) * env * 0.42
    return out

os.makedirs(ADIR, exist_ok=True)
sz1, h1 = write_wav(os.path.join(ADIR, "forage_pickup.wav"), make_forage_pickup())
sz2, h2 = write_wav(os.path.join(ADIR, "trade_chime.wav"), make_trade_chime())
meta = {
    "schemaVersion": "1.0.0",
    "license": "CC0-1.0",
    "generator": "tools/godot/generate_g05_audio.py",
    "files": {
        "forage_pickup.wav": {"bytes": sz1, "sha256": h1, "license": "CC0-1.0", "origin": "Original procedural synthesis (NOT external recording)"},
        "trade_chime.wav": {"bytes": sz2, "sha256": h2, "license": "CC0-1.0", "origin": "Original procedural synthesis (NOT external recording)"},
    },
}
with open(os.path.join(ADIR, "g05_audio_licenses.json"), "w") as f:
    json.dump(meta, f, indent=2)
    f.write("\n")
print("G05_AUDIO_GENERATED:", json.dumps(meta))
