"""Encode the contiguous native QA capture and retain actual wall-clock timing."""
import argparse
import json
from pathlib import Path
import subprocess


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("route", type=Path, help="QA evidence directory with frames and g07_input.json")
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    route = args.route.resolve()
    output = args.output.resolve()
    output.parent.mkdir(parents=True, exist_ok=True)
    report = json.loads((route / "g07_input.json").read_text())
    timing = report["video_timestamps_us"]
    frames = sorted((route / "frames").glob("*.jpg"))
    if len(frames) != len(timing) or len(frames) < 2 or not all(a < b for a, b in zip(timing, timing[1:])):
        raise SystemExit("Missing frames or invalid capture clocks")
    if "'" in str(route):
        raise SystemExit("Use an evidence directory without single quotes")
    timeline = route / "route.ffconcat"
    with timeline.open("w") as f:
        f.write("ffconcat version 1.0\n")
        for index, image in enumerate(frames):
            end = timing[index + 1] if index + 1 < len(timing) else round(report["elapsed_sec"] * 1_000_000)
            duration = max(0.02, (end - timing[index]) * 1e-6)
            f.write(f"file '{image}'\nduration {duration:.6f}\n")
        f.write(f"file '{frames[-1]}'\n")
    subprocess.run([
        "ffmpeg", "-y", "-v", "warning", "-threads", "2", "-f", "concat", "-safe", "0", "-i", str(timeline),
        "-f", "s16le", "-ar", str(int(report["audio_rate"])), "-ac", "2", "-i", str(route / "route-stereo.pcm"),
        "-af", "apad", "-t", f'{report["elapsed_sec"]:.3f}', "-vf", "fps=20,format=yuv420p",
        "-c:v", "libx264", "-threads", "2", "-preset", "veryfast", "-crf", "20", "-c:a", "aac", "-b:a", "128k",
        "-movflags", "+faststart", str(output)
    ], check=True)


if __name__ == "__main__":
    main()
