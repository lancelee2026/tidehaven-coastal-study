"""Copy raw evidence to the ignored archive and publish its path-scrubbed subset."""
import argparse
import gzip
import hashlib
import json
import math
from pathlib import Path
import re
import shutil
import subprocess

from package_development import ROOT, safe, shared

SOURCE = "1e0019e7683d526d362ba7b2369095e458efe9b1"
LOCAL_DEV = "441961d1e55ec01fd01bbb2c2087d071c012f971"
PUBLIC_DEV = "ea18fedfc07a5bb798c0db5db4c99619acc71bb6"
PRIOR = "934658a7b88eef051c148b4bb955d505d69dc79f"
OUT = ROOT / "handoff/evidence/g34c/independent"


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT)


def write_gzip(leaf, value):
    if not isinstance(value, str):
        value = json.dumps(value, ensure_ascii=False, separators=(",", ":"))
    out = OUT / leaf
    out.write_bytes(gzip.compress(value.encode(), mtime=0))
    return {"file": leaf, "sha256": shared.sha(out), "bytes": out.stat().st_size}


def record_window(window, host, game, attested):
    frames = window["rawFrameMs"]
    sorted_frames = sorted(frames)
    stats = shared.metrics(frames)
    for q in (95, 99):
        stats[f"nearestRankP{q}Ms"] = sorted_frames[math.ceil(q / 100 * len(frames)) - 1]
    samples = [row for row in host["samples"] if window["startUnix"] <= row["unixSec"] <= window["endUnix"]]
    stats.update({
        "durationSec": stats["sumMs"] / 1000,
        "startUnix": window["startUnix"], "endUnix": window["endUnix"],
        "distanceM": game["windowValidation"]["distanceM"],
        "hostSamples": len(samples),
        "thermalStates": sorted({row["thermalState"] for row in samples}),
        "powerModes": sorted({row["powerMode"] for row in samples}),
        "renderCounters": window["finalCounters"],
        "gpuTimeStatus": window["gpuTimerStatus"],
        "gpuRenderMs": window.get("gpuRenderMs"),
        "longFrames": {"over33.333Ms": sum(x > 100 / 3 for x in frames),
                       "over50Ms": sum(x > 50 for x in frames),
                       "over100Ms": sum(x > 100 for x in frames)},
        "valid": bool(attested and len(samples) >= 5 and game["checks"]["validWindow"]),
    })
    stats["pass"] = stats["valid"] and stats["fps"] >= 45 and stats["p95Ms"] <= 23.012
    return stats


def package(archive, screenshot_pairs):
    OUT.mkdir(parents=True, exist_ok=True)
    items, performance, shots = {}, {}, {}
    for path in sorted(archive.glob("*.path")):
        label = path.stem
        run = Path(path.read_text().strip())
        original = archive / "originals" / label
        if not original.exists():
            shutil.copytree(run, original)
        row = {"files": {}, "launcherExit": int((archive / f"{label}.exit").read_text())}
        raw = {}
        for kind in ("run", "host", "supervisor"):
            source = original / f"{kind}.json"
            if source.is_file():
                raw[kind] = json.loads(source.read_bytes())
                row["files"][kind] = write_gzip(f"{label}-{kind}.json.gz", safe(raw[kind], run))
                row["files"][kind]["rawSha256"] = shared.sha(source)
        game, host, sup = (raw.get(kind, {}) for kind in ("run", "host", "supervisor"))
        samples = host.get("samples", [])
        valid_intervals = all(0 < b["tSec"] - a["tSec"] <= 15 for a, b in zip(samples, samples[1:]))
        match = bool(sup.get("gamePid") and sup.get("gameBirth") and sup.get("loggerPid")
                     and sup["gamePid"] == host.get("pid") == game.get("manifest", {}).get("pid")
                     and len(samples) >= 2 and valid_intervals
                     and all(x["godotCpuPct"] is not None and x["thermalStateRaw"] is not None for x in samples))
        row.update({"manifestErrors": game.get("manifestErrors"), "supervisorStop": sup.get("stop"),
                    "supervised": match, "gameExit": sup.get("gameExit"), "checks": game.get("checks", {})})
        log = archive / f"{label}.console.log"
        scrubbed = safe(log.read_text(errors="replace"), run)
        scrubbed = re.sub(r"/(?:private/)?tmp/te-g34c-[\w.-]+", "/tmp/<run-or-fixture>", scrubbed)
        if row["launcherExit"] != 0:
            row["files"]["launcher"] = write_gzip(f"{label}-launcher.txt.gz", scrubbed)
            row["files"]["launcher"]["rawSha256"] = shared.sha(log)
        items[label] = row
        windows = [window for window in game.get("windows", []) if window.get("rawFrameMs")]
        if windows:
            performance[label] = [record_window(window, host, game, match and sup.get("stop") is None) for window in windows]

    for pair in screenshot_pairs:
        label, name = pair.split(":",1)
        original = archive / "originals" / label / f"{name}.jpg"
        assert items[label]["supervised"] and items[label]["supervisorStop"] is None
        shutil.copyfile(original, OUT / original.name)
        shots[original.name] = {"run": label, "camera": "player.camera", "sha256": shared.sha(original)}

    before = json.loads((archive / "real-before.json").read_bytes())
    after = json.loads((archive / "real-after.json").read_bytes())
    shared.write_json(OUT / "real-save-fingerprints.json",
                      {"before": before, "after": after, "paths": len(before), "identical": before == after})
    assert len(before) == len(after) == 12
    roots = ("godot", "docs/story")
    locked = git("ls-tree", "-r", SOURCE, "--", *roots)
    working = git("diff", "--name-only", SOURCE, "--", *roots)
    track_extra = git("ls-files", "--others", "--exclude-standard", "--", *roots)
    story = git("diff", "--name-only", PRIOR, SOURCE, "--", "docs/story")
    boat = git("diff", "--name-only", PRIOR, SOURCE, "--", "godot/scripts/coastal_boat.gd")
    assert not (working or track_extra or story or boat)
    shared.write_json(OUT / "production-proof.json", {
        "productionSource": SOURCE, "developmentHead": LOCAL_DEV, "priorSource": PRIOR,
        "productionTreeSHA256": hashlib.sha256(locked).hexdigest(), "lockedEntries": len(locked.splitlines()),
        "trackedDiff": [], "untrackedProductionPaths": [], "frozenStoryDiff": [], "previousBoatDiff": [],
        "boatBlob": git("rev-parse", SOURCE+":godot/scripts/coastal_boat.gd").decode().strip(),
    })
    shared.write_json(OUT / "performance.json", {
        "method": "N/sum seconds. Historical floor((N-1)*p) and nearest rank, recomputed from full original frame intervals.",
        "gates": {"fpsMin": 45, "p95MsMax": 23.012, "durationMinSec": 30}, "runs": performance})
    shared.write_json(OUT / "index.json", {
        "role": "independent L3 QA", "productionSource": SOURCE, "developmentHead": LOCAL_DEV,
        "developmentSnapshot": PUBLIC_DEV, "runs": items, "screenshots": shots,
        "report": "REVIEW.md", "performance": "performance.json", "workspace": "workspace.json",
        "productionProof": "production-proof.json", "realSaveProof": "real-save-fingerprints.json",
        "gates": "gates.json", "saveFieldDiff": "save-field-diff.json",
        "assetCheck": "asset-check.json", "launchFailures": "launch-failures.json",
        "licenseScope": "Player-camera JPEGs individually reviewed. No real or isolated save payloads or restricted assets."
    })


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("archive", type=Path)
    cli.add_argument("--shot", action="append", default=[])
    args = cli.parse_args()
    package(args.archive, args.shot)
