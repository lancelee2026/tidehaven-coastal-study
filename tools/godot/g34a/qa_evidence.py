"""Package scoped QA measurements with private filesystem paths removed."""
import argparse
import gzip
import hashlib
import json
import math
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[3]
DEVELOPMENT = "6ad6e318b69203e2c3d2b420afd975421aed9225"
SOURCE = "039200119b52cfa404c1d746258063d44434f246"
RUNS = ("route-1", "route-2", "voyage-1", "voyage-2", "route-3", "off-1", "restore-1", "off-2", "lifecycle-1", "lifecycle-2", "redive-1")
OUT = ROOT / "handoff/evidence/g34a/independent"


def write_json(path, data):
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def scrub(value, run_path):
    if isinstance(value, dict):
        return {key: scrub(item, run_path) for key, item in value.items()}
    if isinstance(value, list):
        return [scrub(item, run_path) for item in value]
    if isinstance(value, str):
        safe = value.replace(str(ROOT), "<production-worktree>")
        safe = safe.replace(str(run_path), "/tmp/<isolated-run>")
        safe = re.sub(r"/Users/[^/\s]+/Library/Application Support/Godot/app_userdata/[^\n\"]+",
                      "<real-user-data-path>", safe)
        return safe.replace(str(Path.home()), "<home>")
    return value


def metrics(samples):
    summed = math.fsum(samples)
    ordered = sorted(samples)
    return {
        "n": len(samples), "sumMs": summed, "meanMs": summed / len(samples),
        "fps": 1000 * len(samples) / summed,
        "p95Ms": ordered[math.floor(0.95 * (len(samples) - 1))],
        "p99Ms": ordered[math.floor(0.99 * (len(samples) - 1))],
        "maxMs": ordered[-1], "over50Ms": sum(x > 50 for x in samples),
        "over100Ms": sum(x > 100 for x in samples),
        "over250Ms": sum(x > 250 for x in samples),
    }


def package(archive):
    OUT.mkdir(parents=True, exist_ok=True)
    rows = {}
    perf = {}
    for label in RUNS:
        marker = archive / f"{label}.directory"
        if not marker.exists():
            continue
        run = Path(marker.read_text().strip())
        if (archive / label).is_dir():
            run = archive / label
        console = archive / f"{label}.console"
        row = {"files": {}, "consoleSha256": sha(console), "consoleBytes": console.stat().st_size}
        lines = console.read_text(errors="replace").splitlines()
        row["startOrDriverMessages"] = [
            scrub(line.strip(), run) for line in lines
            if line.startswith(("Godot Engine", "Metal ", "TE_G08_READY", "SCRIPT ERROR", "THERMAL "))
        ][:35]
        raw = {}
        for kind in ("run", "host", "supervisor"):
            path = run / f"{kind}.json"
            if not path.is_file():
                continue
            value = json.loads(path.read_bytes())
            raw[kind] = value
            original = run
            if marker.exists():
                original = Path(marker.read_text().strip())
            rewritten = scrub(value, original)
            leaf = f"{label}-{kind}.json.gz"
            (OUT / leaf).write_bytes(gzip.compress(json.dumps(
                rewritten, separators=(",", ":"), ensure_ascii=False).encode(), mtime=0))
            row["files"][kind] = {"file": leaf, "privateSha256": sha(path), "publishedSha256": sha(OUT / leaf)}
        report = raw.get("run", {})
        host = raw.get("host", {})
        sup = raw.get("supervisor", {})
        row["checks"] = report.get("checks", {})
        row["manifestErrors"] = report.get("manifestErrors", [])
        row["supervisorStop"] = sup.get("stop")
        row["gameExit"] = sup.get("gameExit")
        row["supervised"] = bool(
            sup.get("gamePid") and sup.get("gameBirth") and sup.get("loggerPid")
            and host.get("pid") == sup["gamePid"]
            and report.get("manifest", {}).get("pid") == sup["gamePid"]
            and all(sample.get("godotCpuPct") is not None for sample in host.get("samples", []))
        )
        rows[label] = row
        formal = report.get("formal", {})
        if formal.get("framesMs"):
            stat = metrics(formal["framesMs"])
            window_host = [x for x in host.get("samples", []) if x.get("phase") == "qa_formal_underwater"]
            times = [x["tSec"] for x in window_host]
            track = formal["tracks"]
            movement = math.fsum(math.dist(a["feet"], b["feet"]) for a, b in zip(track, track[1:]))
            active = [math.dist(a["feet"], b["feet"]) for a, b in zip(track, track[1:])]
            gpu = [x["render"]["gpuRenderMs"] for x in track if "render" in x]
            stat.update({"movementM": movement, "samplesMovingAtLeast1cm": sum(x >= .01 for x in active),
                         "trackIntervals": len(active), "badStateFrames": formal["badStateFrames"],
                         "hostSamples": window_host,
                         "maxHostSampleIntervalS": max((b - a for a, b in zip(times, times[1:])), default=None),
                         "gpuMinMaxMs": [min(gpu), max(gpu)] if gpu and max(gpu) > 0 else "NA",
                         "valid": stat["sumMs"] >= 30000 and movement >= 30 and formal["badStateFrames"] == 0
                         and row["supervised"] and sup.get("stop") is None and len(times) >= 6
                         and all(x.get("externalConnected") and x.get("thermalState") in ("nominal", "fair")
                                 for x in window_host)})
            stat["budgetPass"] = stat["valid"] and stat["fps"] >= 45 and stat["p95Ms"] <= 23.012
            perf[label] = stat
    write_json(OUT / "performance.json", {"definition": "frame interval microseconds converted to ms; order statistic floor((N-1)*q); FPS=N/sum seconds", "runs": perf})
    before = json.loads((archive / "real-before.json").read_bytes())
    after = json.loads((archive / "real-after.json").read_bytes())
    write_json(OUT / "real-save-fingerprints.json", {"scope": "user://, five real slots plus backups; read-only", "before": before,
                                                   "after": after, "identical": before == after, "pathCount": len(before)})
    return rows


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("private_archive", type=Path)
    args = cli.parse_args()
    write_json(OUT / "runs.json", {"productionSource": SOURCE, "developmentSnapshot": DEVELOPMENT,
                                  "runs": package(args.private_archive)})
