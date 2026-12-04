#!/usr/bin/env python3
"""Prepare the PD Cori Samuel window recording as a compact seamless mono WAV."""
import argparse
import hashlib
import subprocess
import wave
from pathlib import Path

import numpy as np

SOURCE_SHA1 = "9d37ead83781913c95c026559a9ea3490c765d72"
RATE = 22050
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("source", type=Path)
parser.add_argument("output", type=Path)
args = parser.parse_args()
if hashlib.sha1(args.source.read_bytes()).hexdigest() != SOURCE_SHA1:
    parser.error("Source checksum does not match the Wikimedia original.")

pcm = subprocess.check_output([
    "ffmpeg", "-v", "error", "-ss", "9", "-i", str(args.source), "-t", "29",
    "-af", "highpass=f=170,lowpass=f=4400", "-ar", str(RATE), "-ac", "1",
    "-f", "f32le", "-",
])
samples = np.frombuffer(pcm, "<f4").astype(np.float64)
fade = RATE
loop = samples[:-fade].copy()
theta = np.linspace(0, np.pi / 2, fade)
loop[:fade] = samples[-fade:] * np.cos(theta) + loop[:fade] * np.sin(theta)
loop -= loop.mean()
loop *= min(10 ** (-20 / 20) / np.sqrt(np.mean(loop**2)), 0.82 / np.max(np.abs(loop)))
with wave.open(str(args.output), "wb") as asset:
    asset.setparams((1, 2, RATE, len(loop), "NONE", "not compressed"))
    asset.writeframes((loop * 32767).astype("<i2").tobytes())
