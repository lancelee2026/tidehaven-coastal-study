#!/usr/bin/env python3
"""Reproducibly extract CC0 coastal swell and gull field recordings from frozen bluetime@72c124f6."""

import base64
import hashlib
import json
import os
import re
import subprocess
import urllib.request

COMMIT = "72c124f6d396ff4caee53944c37db42bcc63d807"
SOURCE_URL = (
    f"https://raw.githubusercontent.com/lancelee2026/bluetime/{COMMIT}/"
    "apps/blue-hour/studies/reef-canyon/surface-recordings.ts"
)
REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
AUDIO_DIR = os.path.join(REPO_ROOT, "godot", "assets", "audio")
MANIFEST_PATH = os.path.join(AUDIO_DIR, "g24_coast_audio_licenses.json")

EXPORTS = {
    "recordedSwell": {
        "filename": "coast_swell_cc0.mp3",
        "title": "Coastal ocean swell field recording (edited)",
        "creator": "SamsterBirdies",
        "source": "https://freesound.org/people/SamsterBirdies/sounds/578524/",
        "license": "CC0-1.0",
        "use": "Localized G24 nearshore surf & swash ambience along the home coastline",
    },
    "recordedGulls": {
        "filename": "coast_gulls_cc0.mp3",
        "title": "Coastal seagull calls field recording (edited)",
        "creator": "AlienXXX",
        "source": "https://freesound.org/people/AlienXXX/sounds/798340/",
        "license": "CC0-1.0",
        "use": "Spatialized 3D gull calls emitted from active G24 coastal seabirds",
    },
}


def probe_audio(path: str) -> dict:
    out = subprocess.check_output(
        [
            "ffprobe",
            "-v",
            "error",
            "-show_entries",
            "format=duration,bit_rate:stream=codec_name,sample_rate,channels",
            "-of",
            "json",
            path,
        ],
        text=True,
    )
    info = json.loads(out)
    fmt = info.get("format", {})
    st = (info.get("streams") or [{}])[0]
    return {
        "codec": st.get("codec_name"),
        "sampleRateHz": int(st.get("sample_rate", 0)),
        "channels": int(st.get("channels", 0)),
        "durationSec": round(float(fmt.get("duration", 0.0)), 3),
    }


def main() -> None:
    os.makedirs(AUDIO_DIR, exist_ok=True)
    raw_ts = urllib.request.urlopen(SOURCE_URL, timeout=30).read()
    ts_text = raw_ts.decode("utf-8")
    ts_sha = hashlib.sha256(raw_ts).hexdigest()

    manifest = {
        "schemaVersion": "1.0.0",
        "stage": "TE-G24-COAST-LIFE",
        "historicalFactSource": {
            "repo": "https://github.com/lancelee2026/bluetime",
            "commit": COMMIT,
            "file": "apps/blue-hour/studies/reef-canyon/surface-recordings.ts",
            "fileSha256": ts_sha,
            "creditsReference": "apps/blue-hour/studies/reef-canyon/REPORT.md",
        },
        "extractor": "tools/godot/g24/extract_bluetime_coast_audio.py",
        "files": {},
    }

    for var_name, meta in EXPORTS.items():
        m = re.search(rf"export const {var_name}\s*=\s*'([^']+)'", ts_text)
        if not m:
            raise RuntimeError(f"Could not find {var_name} in {SOURCE_URL}")
        payload = base64.b64decode(m.group(1))
        out_path = os.path.join(AUDIO_DIR, meta["filename"])
        with open(out_path, "wb") as f:
            f.write(payload)
        file_sha = hashlib.sha256(payload).hexdigest()
        probed = probe_audio(out_path)
        manifest["files"][meta["filename"]] = {
            **{k: v for k, v in meta.items() if k != "filename"},
            "exportSymbol": var_name,
            "bytes": len(payload),
            "sha256": file_sha,
            **probed,
        }
        print(f"Extracted {meta['filename']}: {len(payload)} bytes, {probed}")

    with open(MANIFEST_PATH, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2, ensure_ascii=False)
        f.write("\n")
    print(f"Wrote {MANIFEST_PATH}")


if __name__ == "__main__":
    main()
