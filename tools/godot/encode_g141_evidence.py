#!/usr/bin/env python3
"""Encode the diagnostic Godot JPEG sequence on its recorded clock, with the Master mix."""
import argparse
import json
import subprocess
import tempfile
from pathlib import Path


def encode(root, label, destination):
    data = json.loads((root / "quality.json").read_text())[label]
    times = data["image_seconds"]
    if len(times) < 2:
        raise ValueError("No continuous render capture")
    frames = root / label
    with tempfile.TemporaryDirectory(prefix="tidehaven-encode-") as scratch:
        manifest = Path(scratch) / "frames.ffconcat"
        entries = ["ffconcat version 1.0"]
        for index, (start, end) in enumerate(zip(times, times[1:])):
            entries += [f"file '{frames / f'{index:04}.jpg'}'", f"duration {end - start:.6f}"]
        entries += [f"file '{frames / f'{len(times) - 1:04}.jpg'}'"]
        manifest.write_text("\n".join(entries) + "\n")
        subprocess.run([
            "ffmpeg", "-v", "error", "-f", "concat", "-safe", "0", "-i", str(manifest),
            "-ss", str(times[0]), "-i", str(root / (label + "-video-master.wav")),
            "-vf", "fps=25,format=yuv420p", "-c:v", "libx264", "-crf", "24",
            "-c:a", "aac", "-b:a", "96k", "-shortest", "-movflags", "+faststart",
            str(destination),
        ], check=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("capture", type=Path)
    parser.add_argument("view", choices=("side", "rear"))
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    encode(args.capture.resolve(), args.view, args.output)
