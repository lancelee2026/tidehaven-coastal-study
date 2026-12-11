"""Independently audit public thermal gzip reports against ignored originals."""
import collections
import gzip
import hashlib
import itertools
import json
import math
from pathlib import Path
import re
import statistics
import subprocess

PUBLIC = Path("handoff/evidence/perf-thermal-01")
PRIVATE = Path("handoff/g30_trial_evidence/perf-thermal-01")
SOURCE = "20a53fcce00e10d151827db01f6b3890a81d4198"
DEV = "86092a4d9a381b9a6220dc50fb59b3c551ebb4a3"


def clean(value):
    if isinstance(value, dict):
        return {key: clean(item) for key, item in value.items()}
    if isinstance(value, list):
        return [clean(item) for item in value]
    if isinstance(value, str):
        return re.sub(r"/(?:private/)?tmp/tidehaven-thermal-01(?=/|$)", "<isolated>", value)
    return value


def hex_digest(data):
    return hashlib.sha256(data).hexdigest()


def package(tag, kind=None):
    path = PUBLIC / (f"{tag}-{kind}.json.gz" if kind else f"{tag}.json.gz")
    data = path.read_bytes()
    assert data == subprocess.check_output(
        ["git", "-C", "../.hs09-github-snapshot", "show", f"{DEV}:{path}"])
    original_name = "gpu-adjunct.json" if kind == "gpu" else (
        "run.json" if kind == "frames" else f"{kind}.json")
    original = PRIVATE / tag / original_name if kind else PRIVATE / (tag + ".json")
    raw = original.read_bytes()
    expected = json.loads(raw)
    if kind == "frames":
        expected = [{"label": w["label"], "frameMs": w["rawFrameMs"]} for w in expected["windows"]]
    elif kind == "run":
        for window in expected["windows"]:
            del window["rawFrameMs"]
        log = (original.parent / "log.txt").read_text(errors="replace")
        expected["exitLog"] = [line for line in log.splitlines()
                               if line.startswith(("ERROR:", "SCRIPT ERROR:", "WARNING: 7 RIDs"))]
        if (original.parent / "abort").exists():
            expected["abortMarker"] = (original.parent / "abort").read_text().strip()
    public = json.loads(gzip.decompress(data))
    assert clean(expected) == public, path
    hashes[path.name] = {"publishedGzip": hex_digest(data), "privateOriginal": hex_digest(raw)}
    return public


def med(values):
    return statistics.median(values) if values else None


def safe_values(rows, key):
    return [row[key] for row in rows if isinstance(row.get(key), (float, int))]


def summarize(rows, start, gpu):
    times = [r["unixSec"] for r in rows]
    assert times == sorted(set(times))
    triples = [
        tuple(r.get(key) for key in ("systemPowerInApiW", "systemLoadApiW", "batteryPowerSignedApiW"))
        for r in rows
    ]
    runs = []
    for value, group in itertools.groupby(zip(triples, times), lambda pair: pair[0]):
        samples = list(group)
        if all(x is not None for x in value):
            runs.append((len(samples), round(samples[-1][1] - samples[0][1], 3)))
    fair = next((r["unixSec"] - start for r in rows if r["thermalState"] == "fair"), None)
    busy = [r["deviceGpuBusy"]["devicePct"] for r in rows if r.get("deviceGpuBusy")]
    source = "IOAccelerator in host sampler" if busy else "NOT_AVAILABLE"
    if not busy and gpu:
        busy = [r["devicePct"] for r in gpu]
        source = "IOAccelerator adjunct, run PID and phase joined"
    return {
        "n": len(rows), "sampleUnixSec": times,
        "thermal": dict(collections.Counter(r["thermalState"] for r in rows)),
        "powerMode": dict(collections.Counter(r["powerMode"] for r in rows)),
        "pmsetWarn": sum(r.get("pmsetThermWarn") is True for r in rows),
        "pmsetUnknown": sum(r.get("pmsetThermWarn") is None for r in rows),
        "firstFairSampleOffsetSec": round(fair, 3) if fair is not None else None,
        "powerW": med(safe_values(rows, "systemLoadApiW")),
        "negativeBatterySamples": sum(x < 0 for x in safe_values(rows, "batteryPowerSignedApiW")),
        "distinctCompletePowerTuples": len({x for x in triples if None not in x}),
        "longestObservedHoldSamplesAndSec": max(runs, default=None, key=lambda item: item[1]),
        "medianCpuPct": med(safe_values(rows, "godotCpuPct")),
        "gpuBusyPct": med(busy), "gpuBusyN": len(busy), "gpuBusySource": source,
        "observerSelfCpuSec": safe_values(rows, "observerCpuSec")[-1:] or None,
        "observerMaxReadWallSec": max(safe_values(rows, "readWallSec"), default=None),
    }


hashes = {}
result = {}
development = json.loads((PUBLIC / "summary.json").read_text())
for tag in ("desktop", "desktop-matched"):
    samples = package(tag)["samples"]
    result[tag] = summarize(samples, samples[0]["unixSec"], [])
for run_path in sorted(PUBLIC.glob("*-run.json.gz")):
    tag = run_path.name.removesuffix("-run.json.gz")
    run, host = package(tag, "run"), package(tag, "host")
    manifest = run["manifest"]
    head, pid = manifest["sourceSha"], manifest["pid"]
    subprocess.run(["git", "merge-base", "--is-ancestor", head, "5354ba9"], check=True)
    subprocess.run(["git", "diff", "--exit-code", SOURCE, head, "--", "godot/"], check=True)
    assert pid == host["pid"]
    assert host["sampleCount"] == len(host["samples"])
    adjunct = package(tag, "gpu") if (PUBLIC / f"{tag}-gpu.json.gz").is_file() else {}
    if adjunct:
        assert adjunct["godotPid"] == pid
    framesets = package(tag, "frames") if (PUBLIC / f"{tag}-frames.json.gz").is_file() else []
    data = {"runtimeHead": head, "godotVersion": manifest.get("version"), "pid": pid,
            "argv": manifest.get("argv"), "exitCode": run["exitCode"], "stop": run.get("stop"),
            "manifestErrors": run["manifestErrors"], "rawDiagnostics": run["exitLog"],
            "windows": [], "developmentEligibility": development[tag].get("comparisonEligibility")}
    if tag == "smoke":
        data["smoke"] = run["smoke"]
    assert len(framesets) == len(run["windows"])
    for win, raw, dev in zip(run["windows"], framesets, development[tag]["windows"]):
        assert win["label"] == raw["label"] == dev["label"]
        frames = sorted(raw["frameMs"])
        assert all(math.isfinite(x) and x > 0 for x in frames)
        seconds = math.fsum(frames) / 1000
        fps = round(len(frames) / seconds, 3)
        p95 = round(frames[math.floor(.95 * (len(frames) - 1))], 3)
        long = {str(t): sum(x > t for x in frames) for t in (50, 100, 250, 1000)}
        assert [fps, p95, round(frames[-1], 3), long] == [
            dev["frame"][k] for k in ("fps", "p95Ms", "maxMs", "longFrames")]
        start, end = win["startUnix"], win["endUnix"]
        label = win["label"]
        selected = [r for r in host["samples"] if start <= r["unixSec"] <= end and r["phase"] == label]
        gpu = [r["busy"] for r in adjunct.get("samples", [])
               if start <= r["unixSec"] <= end and r["phase"] == label and r.get("busy")]
        summary = summarize(selected, start, gpu)
        assert summary["n"] == dev["host"]["samples"]
        assert summary["thermal"] == dev["host"]["thermal"]
        assert summary["powerW"] == (dev["host"]["systemLoadApiW"] or {}).get("median")
        edges = [win["before"], win["after"]]
        dispatch = [e.get("ocean", {}).get("dispatchCount") for e in edges]
        focused = [e.get("focused") for e in edges]
        eligible = "BASELINE_OBSERVATION" if all(focused) and len(framesets) == 1 else "OBSERVATION_ONLY"
        if run["exitCode"] != 0:
            eligible = "REJECTED_FAILED_RUN"
        elif tag == "home":
            eligible = "REJECTED_WRONG_CAMERA"
        data["windows"].append({
            "label": label, "frames": len(frames), "frameSeconds": round(seconds, 4),
            "startUnix": start, "endUnix": end, "fps": fps, "p95Ms": p95, "maxMs": frames[-1],
            "longFramesGt": long, "host": summary, "focusEdges": focused,
            "directionEdges": [e.get("direction") for e in edges], "eligibility": eligible,
            "fftCascadeUpdates": dispatch[1]-dispatch[0] if None not in dispatch else None,
            "drawCalls": dev["counters"].get("drawCalls"), "gpuTimerStatus": win["gpuTimerStatus"],
        })
    result[tag] = data

assert set(hashes) == {p.name for p in PUBLIC.glob("*.json.gz")}
smoke = PRIVATE / "smoke"
save = PRIVATE.parent / "core-01/placement-side.json.slot"
slot_hash = hex_digest((smoke / "slot.json").read_bytes())
assert slot_hash == hex_digest(save.read_bytes())
assert all((smoke / f"slot_{edge}_sha").read_text().strip() == slot_hash for edge in ("before", "after"))
cpu_hash = hex_digest((PRIVATE / "cpu/cpu-sample.txt").read_bytes())
assert "85783ef6bf73b3a4353c6555e2a2a669eae3d38e0afff1154bd8ca2e7bed5cec" == cpu_hash
print(json.dumps({"cpuStackPrivateSha256": cpu_hash, "production": SOURCE, "publicDevelopment": DEV, "gzipHashes": hashes,
                  "smokeCopiedSlotSha256": slot_hash, "runs": result}, indent=2))
