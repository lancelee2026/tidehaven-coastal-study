#!/usr/bin/env python3
"""Compare actual Godot ground velocity and four distal support proxies in native runs."""
import argparse
import gzip
import json
from pathlib import Path

import numpy as np

BODY_LENGTH_M = 0.49
CONTACT_BAND_M = 0.008


def read_trace(path):
    if path.suffix == ".gz":
        with gzip.open(path, "rt") as stream:
            return json.load(stream)
    return json.loads(path.read_text())


def measure(trace, label):
    frames = trace["navigation"][label]["samples"]
    t = np.array([frame["time_us"] for frame in frames]) / 1e6
    speed = np.linalg.norm(np.array([frame["actual_mps"] for frame in frames])[:, [0, 2]], axis=1)
    full_speed_walk = np.array([frame["clip"] == "walk" and frame["floor"] for frame in frames])
    full_speed_walk &= (t - t[0] > .35) & (speed > .34)
    paw_results = {}
    for paw in frames[0]["feet"]:
        track = np.array([frame["feet"][paw]["body"] for frame in frames])
        ground = np.min(track[full_speed_walk, 1]) if np.any(full_speed_walk) else None
        support = (track[:, 1] <= ground + CONTACT_BAND_M) & full_speed_walk if ground is not None else full_speed_walk
        indices = np.flatnonzero(support)
        spans = np.split(indices, np.flatnonzero(np.diff(indices) > 1) + 1)
        positions = np.array([frame["feet"][paw]["world"] for frame in frames])[:, [0, 2]]
        drifts = []
        for span in spans:
            if span.size < 2 or t[span[-1]] - t[span[0]] < .12:
                continue
            drift = np.max(np.linalg.norm(positions[span] - positions[span[0]], axis=1))
            drifts.append({"start_s": round(float(t[span[0]] - t[0]), 3),
                           "end_s": round(float(t[span[-1]] - t[0]), 3),
                           "drift_cm": round(float(drift * 100), 2),
                           "body_fraction": round(float(drift / BODY_LENGTH_M), 4)})
        paw_results[paw] = drifts
    pivot = np.array([frame["clip"].startswith("turn_") for frame in frames])
    return {"clipped_motion_mps_p50": round(float(np.median(speed)), 3),
            "moving_mps_peak": round(float(np.max(speed)), 3),
            "pivot_mps_peak": round(float(np.max(speed[pivot])), 3) if pivot.any() else None,
            "supports": paw_results}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("trace", type=Path)
    parser.add_argument("case")
    args = parser.parse_args()
    print(json.dumps(measure(read_trace(args.trace), args.case), indent=2))


if __name__ == "__main__":
    main()
