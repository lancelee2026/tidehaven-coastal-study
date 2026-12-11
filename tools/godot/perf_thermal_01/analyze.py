#!/usr/bin/env python3
"""Align host samples with their measured viewport window and summarize raw frames."""
import argparse
import json
import math
import statistics
from collections import Counter
from pathlib import Path


def load(path):
    return json.loads(path.read_text())


def frame_summary(frames):
    if not frames:
        return None
    ordered = sorted(frames)
    seconds = sum(frames) / 1000
    return {
        "frames": len(frames),
        "seconds": round(seconds, 4),
        "fps": round(len(frames) / seconds, 3),
        "p50Ms": round(ordered[math.floor((len(ordered) - 1) * 0.50)], 3),
        "p95Ms": round(ordered[math.floor((len(ordered) - 1) * 0.95)], 3),
        "p99Ms": round(ordered[math.floor((len(ordered) - 1) * 0.99)], 3),
        "maxMs": round(ordered[-1], 3),
        "longFrames": {str(limit): sum(x > limit for x in frames) for limit in (50, 100, 250, 1000)},
    }


def numeric(samples, key):
    values = [sample[key] for sample in samples if isinstance(sample.get(key), (float, int))]
    if not values:
        return None
    return {
        "n": len(values), "mean": round(statistics.mean(values), 3),
        "median": round(statistics.median(values), 3), "min": min(values), "max": max(values),
    }


def host_summary(samples, window_start=None):
    fair = next((sample["unixSec"] for sample in samples if sample.get("thermalState") == "fair"), None)
    fields = ("systemPowerInApiW", "systemLoadApiW", "batteryPowerSignedApiW")
    tuple_count = len({tuple(sample.get(key) for key in fields) for sample in samples if sample.get(fields[1]) is not None})
    return {
        "samples": len(samples),
        "distinctPowerTuples": tuple_count,
        "powerModes": dict(Counter(sample.get("powerMode") for sample in samples)),
        "thermal": dict(Counter(sample.get("thermalState") for sample in samples)),
        "thermalWarnings": sum(sample["pmsetThermWarn"] is True for sample in samples),
        "thermalWarningUnavailable": sum(sample["pmsetThermWarn"] is None for sample in samples),
        "firstFairOffsetSec": round(fair - window_start, 3) if fair is not None and window_start is not None else None,
        "systemLoadApiW": numeric(samples, "systemLoadApiW"),
        "systemPowerInApiW": numeric(samples, "systemPowerInApiW"),
        "batteryPowerSignedApiW": numeric(samples, "batteryPowerSignedApiW"),
        "godotCpuPct": numeric(samples, "godotCpuPct"),
        "godotRssMiB": numeric(samples, "godotRssMiB"),
        "wholeDeviceGpuBusy": {field: numeric([x["deviceGpuBusy"] for x in samples if x.get("deviceGpuBusy")], field)
                               for field in ("devicePct", "rendererPct", "tilerPct")},
    }


def minute_buckets(frames, samples, window_start):
    minute = []
    index = 0
    elapsed = 0
    rows = []
    for frame in frames:
        minute.append(frame)
        elapsed += frame * 0.001
        if elapsed < (index + 1) * 60:
            continue
        rows.append(_minute_summary(index, minute, samples, window_start, True))
        minute = []
        index += 1
    if minute:
        rows.append(_minute_summary(index, minute, samples, window_start, False))
    return rows


def _minute_summary(index, frames, samples, start, full):
    frame = frame_summary(frames)
    begin = start + index * 60
    host = host_summary([sample for sample in samples if begin <= sample["unixSec"] < begin + 60], begin)
    return {"minute": index + 1, "fullMinute": full, "frame": frame, "host": host}


def paired(result):
    if len(result) < 2:
        return None
    control, diagnostic, *after = result
    a, b = control["host"], diagnostic["host"]
    a_load, b_load = a["systemLoadApiW"], b["systemLoadApiW"]
    if not a_load or not b_load:
        return {"status": "INSUFFICIENT_POWER_SAMPLES"}
    supply = set(a["powerModes"]) == set(b["powerModes"]) and len(a["powerModes"]) == 1
    thermal = set(a["thermal"]) == set(b["thermal"]) and len(a["thermal"]) == 1
    returned = after[0]["host"]["systemLoadApiW"] if after else None
    low_effective_count = min(a["distinctPowerTuples"], b["distinctPowerTuples"]) < 3
    status = "OBSERVATIONAL_STATE_MISMATCH" if not (supply and thermal) else (
        "OBSERVATIONAL_HELD_POWER_API" if low_effective_count else "MATCHED_REPORTED_STATE"
    )
    return {
        "status": status,
        "supplyMatched": supply, "singleThermalStateMatched": thermal,
        "diagnosticMinusAMedianW": round(b_load["median"] - a_load["median"], 3),
        "diagnosticMinusA2MedianW": round(b_load["median"] - returned["median"], 3) if returned else None,
        "A2MinusAMedianW": round(returned["median"] - a_load["median"], 3) if returned else None,
        "diagnosticMinusAP95Ms": round(diagnostic["frame"]["p95Ms"] - control["frame"]["p95Ms"], 3),
    }


def analyze(directory):
    host = load(directory / "host.json")
    run = load(directory / "run.json")
    samples = host["samples"]
    adjunct_path = directory / "gpu-adjunct.json"
    adjunct = load(adjunct_path) if adjunct_path.is_file() else {}
    adjunct_samples = adjunct.get("samples", []) if adjunct.get("godotPid") == host["pid"] else []
    result = {"mode": run["mode"], "scene": run["scene"], "runHead": run["manifest"]["sourceSha"],
              "pidMatched": host["pid"] == run["manifest"]["pid"], "stop": run.get("stop"),
              "manifestErrors": run["manifestErrors"], "exitCode": run.get("exitCode"), "windows": []}
    for window in run["windows"]:
        start, end = window["startUnix"], window["endUnix"]
        effective = [sample for sample in samples if start <= sample["unixSec"] <= end and sample["phase"] == window["label"]]
        frame = frame_summary(window["rawFrameMs"])
        system = host_summary(effective, start)
        adjunct_window = [x["busy"] for x in adjunct_samples
                          if start <= x["unixSec"] <= end and x["phase"] == window["label"] and x.get("busy")]
        if adjunct_window and not system["wholeDeviceGpuBusy"]["devicePct"]:
            system["wholeDeviceGpuBusy"] = {field: numeric(adjunct_window, field)
                                            for field in ("devicePct", "rendererPct", "tilerPct")}
            system["wholeDeviceGpuBusySource"] = "IOAccelerator companion sampler"
        audit = {key: [window[edge].get(key) for edge in ("before", "after")]
                 for key in ("eye", "direction", "focused", "activeCameraSdfgi", "activeShadowLightsCount",
                             "cap", "vsync", "scale", "chunkLoads", "chunkActive", "catState", "visibleMultiMeshes")}
        oceans = [window[key].get("ocean", {}) for key in ("before", "after")]
        dispatches = [ocean.get("dispatchCount") for ocean in oceans]
        row = {
            "label": window["label"], "frame": frame, "host": system, "audit": audit,
            "gpuTimerStatus": window["gpuTimerStatus"], "counters": window["finalCounters"],
            "fftDispatchDelta": dispatches[1] - dispatches[0] if None not in dispatches else None,
            "measuredStartUnix": start, "measuredEndUnix": end,
            "minutes": minute_buckets(window["rawFrameMs"], effective, start),
        }
        load_stats = system["systemLoadApiW"]
        if (frame and load_stats and load_stats["n"] >= 5 and system["distinctPowerTuples"] >= 3
                and len(system["thermal"]) == 1 and len(system["powerModes"]) == 1):
            row["observedSystemApiJPerFrame"] = round(load_stats["mean"] * frame["seconds"] / frame["frames"], 3)
        result["windows"].append(row)
    if directory.name == "home" and result["windows"] and result["windows"][0]["audit"]["direction"][0][0] < 0.98:
        result["comparisonEligibility"] = "REJECTED_HOME_CAMERA_FACING_AWAY_FROM_SEA"
    result["pair"] = paired(result["windows"])
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run_directory", type=Path)
    args = parser.parse_args()
    base = args.run_directory
    result = {p.name: analyze(p) for p in sorted(base.iterdir()) if (p / "run.json").is_file() and (p / "host.json").is_file()}
    for name in ("desktop", "desktop-matched"):
        path = base / (name + ".json")
        if path.is_file():
            result[name] = host_summary(load(path)["samples"])
    print(json.dumps(result, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
