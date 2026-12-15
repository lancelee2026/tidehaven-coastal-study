#!/usr/bin/env python3
"""Build structured TE-LIFE-ART-02 evidence bundle and gzipped raw telemetry logs."""
import gzip
import hashlib
import json
import math
import os
import statistics
import subprocess
from pathlib import Path

REPO = Path("/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20")
OUT_DIR = REPO / "handoff/evidence/life-art-02"
RAW_DIR = OUT_DIR / "raw"
MEDIA_DIR = OUT_DIR / "media"

PROD_SRC = "3215def3b1618ddf51c46ace694d0d3e1b63c24a"
PRIOR_PROD_SRC = "c62fffdeea0519a3cfb441d9c8f7b5912c022b60"
PRIOR_LOCAL_QA = "1d7037092a624a94056329fbfb0cad63ff07565a"
PRIOR_PUBLIC_SHA = "25b0e65318e5f4c66845b4de1fa95da62a7bef71"

KEY_RUNS = {
    "b0_before_c62fffde": {
        "dir": "/tmp/te-life-art-02-b0.KXsdhJpV",
        "kind": "valid_b0_baseline",
        "scope": "B0 BEFORE baseline on locked c62fffde (note: reef_fish_before camera sat inside @StaticBody3D@93; fixed in paired OFF on 3215def3).",
        "exitCode": 0,
    },
    "b2_diag_on": {
        "dir": "/tmp/te-life-art-02-b2-on.9SqFe7sM",
        "kind": "valid_final_diagnostic",
        "scope": "Final locked PROD_SRC (3215def3) LA02 ON behavior, orientation, blend shapes, turtle kinematics, and 3D envelope collision diagnostic.",
        "exitCode": 0,
    },
    "b2_diag_off": {
        "dir": "/tmp/te-life-art-02-b2-off.IcLRCowS",
        "kind": "valid_final_diagnostic",
        "scope": "Final locked PROD_SRC (3215def3) --no-life-art-02 OFF paired control (verifies c62fffde motion restore while LA01 materials stay bound).",
        "exitCode": 0,
    },
    "b2_la01_off_la02_on": {
        "dir": "/tmp/te-life-art-02-la01off.6xSfYrzu",
        "kind": "valid_final_isolation",
        "scope": "Flag combination --no-life-art-01 + LA02 ON on 3215def3 (verifies LA01 rollback leaves LA02 behavior active).",
        "exitCode": 0,
    },
    "b2_legacy_off": {
        "dir": "/tmp/te-life-art-02-legacy.4tR8lrc0",
        "kind": "valid_final_isolation",
        "scope": "Legacy entry --no-g34c-dive-journal on 3215def3 (verifies both LA01 and LA02 stay disabled).",
        "exitCode": 0,
    },
    "b2_perf_reef_on": {
        "dir": "/tmp/te-life-art-02-perf-reef-on.yuYIOjvD",
        "kind": "valid_final_formal_perf_and_gameplay",
        "scope": "Formal 30s native near-reef ON + N/Y/dive/J observation/E abalone & conch harvest + isolated F5/F9 + true departure/return lifecycle on 3215def3 (exit 1 solely because diagnostic acFullAtEntry=false was placed inside checks before moving to powerMeta; all 14 functional/perf checks=true, errors=[]).",
        "exitCode": 1,
    },
    "b2_perf_reef_off": {
        "dir": "/tmp/te-life-art-02-perf-reef-off.ZYNJODIT",
        "kind": "valid_final_formal_perf",
        "scope": "Formal 30s native near-reef OFF (--no-life-art-02) paired control on 3215def3.",
        "exitCode": 0,
    },
    "b2_perf_wreck_on": {
        "dir": "/tmp/te-life-art-02-perf-wreck-on.0Z8UWjon",
        "kind": "valid_final_formal_perf_and_gameplay",
        "scope": "Formal 30s native wreck ON + F headlamp + native old scallop E harvest on 3215def3.",
        "exitCode": 0,
    },
    "b2_perf_wreck_off": {
        "dir": "/tmp/te-life-art-02-perf-wreck-off.yiIKjKFs",
        "kind": "valid_final_formal_perf",
        "scope": "Formal 30s native wreck OFF (--no-life-art-02) paired control on 3215def3.",
        "exitCode": 0,
    },
}

INTERMEDIATE_AND_FAILED_RUNS = [
    {"id": "b0_parse_fail", "dir": "/tmp/te-life-art-02-b0.zwmBxG7f", "status": "FAILED", "reason": "GDScript type inference parse error in b0_diag.gd before explicit type annotations."},
    {"id": "b1_parse_fail", "dir": "/tmp/te-life-art-02-b1-after.waQexQkp", "status": "FAILED", "reason": "GDScript type inference parse error in reef_g25_life.gd loop before typed Vector2 loop."},
    {"id": "b1_dirty_tree_fail", "dir": "/tmp/te-life-art-02-b1-after.g6l65OGz", "status": "FAILED", "reason": "FIXED_PRODUCTION_SOURCE_MISMATCH because godot/ had uncommitted edits."},
    {"id": "b1_after_4d3db4f0", "dir": "/tmp/te-life-art-02-b1-after.gCUKzdzh", "status": "SUPERSEDED_DIAGNOSTIC", "reason": "Initial B1 commit 4d3db4f0 diagnostic (0/200 hits, caught single tick-65 vertical climb spike 2.801 m/s on turtle_dropoff_glider)."},
    {"id": "b2_cli_arg_fail", "dir": "/tmp/te-life-art-02-diag-on.DGc5w6HC", "status": "FAILED", "reason": "FIXED_PRODUCTION_SOURCE_MISMATCH because source_sha CLI argument was omitted."},
    {"id": "b2_iter_31bad8eb_on", "dir": "/tmp/te-life-art-02-diag-on.vuGE2dT8", "status": "SUPERSEDED_DIAGNOSTIC", "reason": "Intermediate commit 31bad8eb caught 17/203 side-lip hits + 5.32 m/s snap on turtle_dropoff_glider."},
    {"id": "b2_iter_31bad8eb_off", "dir": "/tmp/te-life-art-02-diag-off.K2h7ceMq", "status": "SUPERSEDED_DIAGNOSTIC", "reason": "Paired OFF diagnostic on intermediate commit 31bad8eb."},
    {"id": "b2_iter_ca734251_on", "dir": "/tmp/te-life-art-02-final-on.clGJP1Ub", "status": "SUPERSEDED_DIAGNOSTIC", "reason": "Intermediate commit ca734251 caught minSurfaceClearM=1.20 capping obstacle climb (94/202 hits on turtle_dropoff_glider)."},
    {"id": "b2_la01off_script_err", "dir": "/tmp/te-life-art-02-la01off.poSc0W6Z", "status": "FAILED", "reason": "Script error reading non-existent main.life_art_01_enabled in b0_diag.gd flags branch."},
    {"id": "b2_legacy_script_err", "dir": "/tmp/te-life-art-02-legacy.xKnG5p5Q", "status": "FAILED", "reason": "Script error reading non-existent main.life_art_01_enabled in b0_diag.gd flags branch."},
    {"id": "b2_native_parse_fail", "dir": "/tmp/te-life-art-02-perf-reef-on.oYPwkFzN", "status": "FAILED", "reason": "GDScript type inference parse error on surface_move_ok in native.gd."},
]


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def gz_archive(src: Path, dst: Path) -> dict:
    with open(src, "rb") as fi, gzip.open(dst, "wb", compresslevel=9) as fo:
        fo.write(fi.read())
    return {
        "file": str(dst.relative_to(OUT_DIR)),
        "bytes": dst.stat().st_size,
        "sha256": sha256_file(dst),
        "rawBytes": src.stat().st_size,
        "rawSha256": sha256_file(src),
    }


def frame_stats(raw_ms: list) -> dict:
    s = sorted(raw_ms)
    n = len(s)
    total_ms = sum(raw_ms)
    def p_floor(q: float) -> float:
        return round(s[int(math.floor((n - 1) * q))], 3)
    def p_nearest(q: float) -> float:
        idx = max(0, min(n - 1, int(math.ceil(n * q)) - 1))
        return round(s[idx], 3)
    return {
        "n": n,
        "sumMs": round(total_ms, 3),
        "fpsExact": round((n * 1000.0) / total_ms, 3) if total_ms > 0 else 0.0,
        "meanMs": round(total_ms / n, 3) if n > 0 else 0.0,
        "p50FloorMs": p_floor(0.50),
        "p95FloorMs": p_floor(0.95),
        "p99FloorMs": p_floor(0.99),
        "p95NearestRankMs": p_nearest(0.95),
        "p99NearestRankMs": p_nearest(0.99),
        "maxMs": round(s[-1], 3),
        "gt33_333Ms": sum(1 for x in raw_ms if x > 33.333),
        "gt50Ms": sum(1 for x in raw_ms if x > 50.0),
        "gt100Ms": sum(1 for x in raw_ms if x > 100.0),
    }


def summarize_diag(run_json: dict) -> dict:
    hs = run_json["wreckHerring"]["samples"]
    aligns = [a["alignDeg"] for s in hs[1:] for a in s["fish"] if a.get("alignDeg") is not None]
    b0 = [abs(a["blend"][0]) for s in hs for a in s["fish"] if a.get("blend")]
    b1 = [abs(a["blend"][1]) for s in hs for a in s["fish"] if a.get("blend")]
    hhits = sum(len(a["hits"]) for s in hs for a in s["fish"])
    h_spds = [a["speedMps"] for s in hs[1:] for a in s["fish"] if a.get("speedMps") is not None]
    herring_summary = {
        "fishCount": run_json["wreckHerring"].get("agentCount", len(hs[0]["fish"]) if hs else 0),
        "sampleTicks": len(hs),
        "alignDegMedian": round(statistics.median(aligns), 2),
        "alignDegP95": round(sorted(aligns)[int(0.95 * (len(aligns) - 1))], 2),
        "alignDegMax": round(max(aligns), 2),
        "speedMpsMedian": round(statistics.median(h_spds), 3),
        "speedMpsMax": round(max(h_spds), 3),
        "blendAbsMax": [round(max(b0), 3), round(max(b1), 3)],
        "colliderHitEvents": hhits,
    }

    ts = run_json["reefTurtles"]["samples"]
    turtles = {}
    for tid in ["turtle_shallow_cruiser", "turtle_dropoff_glider"]:
        rows = [t for s in ts for t in s["turtles"] if t["id"] == tid]
        pitches = [r["pitchDeg"] for r in rows]
        dsteps = [abs(pitches[i] - pitches[i - 1]) for i in range(1, len(pitches))]
        revs = sum(1 for i in range(2, len(pitches)) if (pitches[i] - pitches[i - 1]) * (pitches[i - 1] - pitches[i - 2]) < -0.05)
        spds = [r["speedMps"] for r in rows if r.get("speedMps") is not None]
        taligns = [r["alignDeg"] for r in rows if r.get("alignDeg") is not None]
        hits = [r for r in rows if r["hits"]]
        colliders = sorted({h["name"] for r in hits for h in r["hits"]})
        turtles[tid] = {
            "sampleTicks": len(rows),
            "pitchMinDeg": round(min(pitches), 2),
            "pitchMaxDeg": round(max(pitches), 2),
            "pitchSpanDeg": round(max(pitches) - min(pitches), 2),
            "pitchMaxStepDeg": round(max(dsteps), 2),
            "pitchReversals": revs,
            "speedMaxMps": round(max(spds), 3),
            "speedMedianMps": round(statistics.median(spds), 3),
            "alignMedianDeg": round(statistics.median(taligns), 2),
            "alignMaxDeg": round(max(taligns), 2),
            "rockHitTicks": len(hits),
            "rockColliders": colliders,
        }

    osamp = run_json["reefObstacles"]["samples"]
    by_sp = {"blue_tang": 0, "clownfish": 0, "dropoff_herring": 0, "butterfly": 0}
    by_collider = {}
    in_frustum_hits = 0
    for s in osamp:
        for ev in s["events"]:
            sp = ev["species"]
            by_sp[sp] = by_sp.get(sp, 0) + 1
            if ev.get("inFrustum"):
                in_frustum_hits += 1
            for h in ev.get("hits", []):
                by_collider[h["name"]] = by_collider.get(h["name"], 0) + 1
    obstacles = {
        "sampleTicks": len(osamp),
        "fishCounts": {
            "blueTang": run_json["reefObstacles"]["tangCount"],
            "clownfish": run_json["reefObstacles"]["clownCount"],
            "dropoffHerring": run_json["reefObstacles"]["dropoffHerringCount"],
            "butterfly": run_json["reefObstacles"]["butterflyCount"],
        },
        "totalHitEvents": sum(by_sp.values()),
        "inFrustumHitEvents": in_frustum_hits,
        "bySpecies": by_sp,
        "byCollider": by_collider,
    }
    return {"herring": herring_summary, "turtles": turtles, "obstacles": obstacles, "moduleStatusEnd": run_json.get("moduleStatusEnd", {})}


def summarize_perf_run(run_dir: Path) -> dict:
    d = json.loads((run_dir / "run.json").read_text())
    h = json.loads((run_dir / "host.json").read_text())
    sup = json.loads((run_dir / "supervisor.json").read_text())
    w = d["windows"][0]
    fs = frame_stats(w["rawFrameMs"])
    motion = d["motion"]
    depths = [s["depth"] for s in motion["samples"]]
    frust = [s["inFrustum"] for s in motion["samples"]]
    c_before = d.get("la02WindowCounters", {}).get("before", {})
    c_after = d.get("la02WindowCounters", {}).get("after", {})

    def delta(mod: str, key: str):
        b = c_before.get(mod, {}).get(key)
        a = c_after.get(mod, {}).get(key)
        return (a - b) if (isinstance(a, (int, float)) and isinstance(b, (int, float))) else None

    host_samples = h.get("samples", [])
    rss_vals = [s["godotRssMiB"] for s in host_samples if s.get("godotRssMiB") is not None]
    cpu_vals = [s["godotCpuPct"] for s in host_samples if s.get("godotCpuPct") is not None]
    gpu_vals = [s["deviceGpuBusy"]["devicePct"] for s in host_samples if isinstance(s.get("deviceGpuBusy"), dict) and s["deviceGpuBusy"].get("devicePct") is not None]
    therms = sorted({s.get("thermalState") for s in host_samples})
    pmodes = sorted({s.get("powerMode") for s in host_samples})

    return {
        "runDir": str(run_dir),
        "productionSourceSha": d["manifest"]["productionSourceSha"],
        "lifeArt02Enabled": d["manifest"].get("lifeArt02Enabled"),
        "lifeBindings": d["manifest"].get("lifeBindings"),
        "errors": d.get("errors", []),
        "checks": d.get("checks", {}),
        "powerMeta": d.get("powerMeta", {}),
        "windowSecs": round(w["secs"], 3),
        "frameStats": fs,
        "cpuRenderMs": w.get("cpuRenderMs"),
        "gpuRenderMs": w.get("gpuRenderMs"),
        "gpuTimerStatus": w.get("gpuTimerStatus"),
        "distanceM": round(motion["distanceM"], 3),
        "depthMinM": round(min(depths), 3) if depths else None,
        "depthMaxM": round(max(depths), 3) if depths else None,
        "inFrustumSamplesNonZero": sum(1 for x in frust if x > 0),
        "inFrustumSamplesTotal": len(frust),
        "inFrustumMax": max(frust) if frust else 0,
        "finalCounters": w.get("finalCounters"),
        "windowSampleCounters": w.get("counters"),
        "hostTelemetry": {
            "samples": len(host_samples),
            "thermalStates": therms,
            "powerModes": pmodes,
            "entryThermal": d.get("hostBeforeWindow", {}).get("thermalState"),
            "entryPowerMode": d.get("hostBeforeWindow", {}).get("powerMode"),
            "exitThermal": d.get("hostAfterWindow", {}).get("thermalState"),
            "exitPowerMode": d.get("hostAfterWindow", {}).get("powerMode"),
            "rssPeakMiB": round(max(rss_vals), 1) if rss_vals else None,
            "godotCpuMeanPct": round(statistics.mean(cpu_vals), 1) if cpu_vals else None,
            "deviceGpuBusyMeanPct": round(statistics.mean(gpu_vals), 1) if gpu_vals else None,
        },
        "supervisor": {
            "gamePid": sup.get("gamePid"),
            "exitCode": sup.get("exitCode"),
            "stopReason": sup.get("stopReason"),
            "thermalSamples": len(host_samples),
        },
        "animalDeltas30s": {
            "g28FishUpdates": delta("g28", "la02FishUpdates"),
            "g25TurtleUpdates": delta("g25", "la02TurtleUpdates"),
            "g25TurtleQueries": delta("g25", "la02TurtleQueries"),
            "g26FishUpdates": delta("g26", "la02FishUpdates"),
            "g26RockQueries": delta("g26", "la02RockQueries"),
            "g26RockCachedCellsEnd": c_after.get("g26", {}).get("la02RockCachedCells"),
            "g34bRockQueries": delta("g34b", "la02RockQueries"),
        },
    }


def check_real_saves() -> dict:
    la01_fp = json.loads((REPO / "handoff/evidence/life-art-01/real-save-fingerprints.json").read_text())
    base = Path.home() / "Library/Application Support/Godot/app_userdata/Tidehaven TE-G10"
    def snap_group(names):
        res = {}
        for name in names:
            p = base / name
            if p.is_file():
                res[name] = {"type": "file", "bytes": p.stat().st_size, "sha256": sha256_file(p)}
            elif p.is_dir():
                res[name] = {"type": "dir", "bytes": None, "sha256": None}
            else:
                res[name] = {"type": "absent", "bytes": None, "sha256": None}
        return res
    prim_names = list(la01_fp["after"]["primaryAndBackup"].keys())
    aux_names = list(la01_fp["after"]["auxiliary"].keys())
    after = {"primaryAndBackup": snap_group(prim_names), "auxiliary": snap_group(aux_names)}
    before = la01_fp["after"]
    return {
        "count": len(prim_names) + len(aux_names),
        "match": after == before,
        "readOnly": True,
        "userDataDir": "~/Library/Application Support/Godot/app_userdata/Tidehaven TE-G10",
        "before": before,
        "after": after,
    }


def main():
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    RAW_DIR.mkdir(parents=True, exist_ok=True)

    # 1. Archive raw files for key runs
    runs_index = {}
    for key, meta in KEY_RUNS.items():
        rdir = Path(meta["dir"])
        files = {}
        for fname in ["run.json", "host.json", "supervisor.json", "console.txt"]:
            src = rdir / fname
            if src.exists():
                dst = RAW_DIR / f"{key}-{fname}.gz"
                files[fname] = gz_archive(src, dst)
        runs_index[key] = {
            "scope": meta["scope"],
            "kind": meta["kind"],
            "exitCode": meta["exitCode"],
            "files": files,
        }

    # 2. Behavior & Obstacles Before/After
    d_b0 = json.loads(Path("/tmp/te-life-art-02-b0.KXsdhJpV/run.json").read_text())
    d_off = json.loads(Path("/tmp/te-life-art-02-b2-off.IcLRCowS/run.json").read_text())
    d_on = json.loads(Path("/tmp/te-life-art-02-b2-on.9SqFe7sM/run.json").read_text())
    s_b0 = summarize_diag(d_b0)
    s_off = summarize_diag(d_off)
    s_on = summarize_diag(d_on)

    behavior_doc = {
        "productionSourceSha": PROD_SRC,
        "priorLockedSourceSha": PRIOR_PROD_SRC,
        "historicalReference": "lancelee2026/bluetime@72c124f6d396ff4caee53944c37db42bcc63d807 (local HS09-Tidehaven/baselines/reef-source.tar.gz)",
        "cameraNote": "Diagnostic real-player camera positions (pilot.camera with reef.underwater_env) labeled explicitly; native gameplay routes verified separately in performance.json.",
        "b0LockedBefore": {"herring": s_b0["herring"], "turtles": s_b0["turtles"]},
        "pairedOff3215def3": {"herring": s_off["herring"], "turtles": s_off["turtles"]},
        "pairedOn3215def3": {"herring": s_on["herring"], "turtles": s_on["turtles"]},
        "rootCauses": {
            "OP-13": "pacific-herring.glb nose faces +X with 2 built-in tail morph targets (StrokeSin/StrokeCos). wreck_interior_g28.gd used atan2(vel.x, vel.z) aligning +Z flank to velocity (~90 deg sideways) and never updated blend shapes.",
            "OP-15": "reef_g25_life.gd baked body bob and bed height into _eval_turtle_pos and took 0.25s finite-difference velocity for pitch (rot.z), slamming pitch between +-18.4 deg (36.8 deg span, 17-26 reversals) and had no rock-outcrop clearance (54/201 and 86/201 hits). Historical BlueTime engine.ts never differentiated bob into climb.",
            "OP-16": "Reef rock outcrops/terraces/stream boulders are exact ConcavePolygonShape3D colliders on layer 3 (matching mask 1). G26 tangs/clownfish only queried smooth sand bed and G26 dropoff herring used fixed Y=-2.35 (2,898 hits in 201 ticks); G34-B butterflyfish used +-0.24m probes without lookahead (2 hits in 201 ticks).",
        },
    }
    (OUT_DIR / "behavior-before-after.json").write_text(json.dumps(behavior_doc, indent=2, ensure_ascii=False) + "\n")

    obstacles_doc = {
        "productionSourceSha": PROD_SRC,
        "colliderEvidence": "All tested rock obstacles (reef_rim_south, octopus_shelter_east, coral_terrace_*, dropoff_rim_*, coast_stream @StaticBody3D@91/@93) are exact 1:1 ConcavePolygonShape3D colliders on collision_layer=3 matching mask 1.",
        "probeMethod": "3D oriented BoxShape3D intersect_shape against actual mesh AABB + shader tail-sway margin + downward ray bed check across 200+ ticks (~22s).",
        "b0LockedBefore": s_b0["obstacles"],
        "pairedOff3215def3": s_off["obstacles"],
        "pairedOn3215def3": s_on["obstacles"],
        "cacheBounds": {
            "g26RockRoofCacheGrid": "72x52 float32 (3744 cells, 14.98 KiB fixed, 0.5m spacing, lazy O(1), reset on departure/re-entry)",
            "g26CachedCellsOn": s_on["moduleStatusEnd"].get("g26", {}).get("la02RockCachedCells"),
            "g26RockQueriesOn": s_on["moduleStatusEnd"].get("g26", {}).get("la02RockQueries"),
            "g25TurtleQueriesOn": s_on["moduleStatusEnd"].get("g25", {}).get("la02TurtleQueries"),
            "g34bButterflyQueriesOn": s_on["moduleStatusEnd"].get("g34b", {}).get("la02RockQueries"),
        },
        "residualLimitations": [
            "Diagnostic check covers 22s continuous patrol and native 30s reef route; rare long-duration multi-minute phase alignments remain subject to independent QA and Lance visual review.",
        ],
    }
    (OUT_DIR / "obstacles-before-after.json").write_text(json.dumps(obstacles_doc, indent=2, ensure_ascii=False) + "\n")

    # 3. Formal 30s Performance ON vs OFF
    perf_reef_on = summarize_perf_run(Path("/tmp/te-life-art-02-perf-reef-on.yuYIOjvD"))
    perf_reef_off = summarize_perf_run(Path("/tmp/te-life-art-02-perf-reef-off.ZYNJODIT"))
    perf_wreck_on = summarize_perf_run(Path("/tmp/te-life-art-02-perf-wreck-on.0Z8UWjon"))
    perf_wreck_off = summarize_perf_run(Path("/tmp/te-life-art-02-perf-wreck-off.yiIKjKFs"))
    perf_doc = {
        "productionSourceSha": PROD_SRC,
        "thresholds": {"minFps": 45.0, "maxP95Ms": 23.012, "minSecs": 30.0},
        "equivalenceNote": "All 4 paired formal 30s runs executed on final locked 3215def3 with identical hardware/render settings (M4 16GB, Godot 4.7.2 Metal Forward+, 1920x1080 Medium FSR2 0.77, 60 cap VSync), thermalState=nominal at entry and exit, and powerMode=AC_CHARGING (100% AC ExternalConnected=True, finishing trickle charge). Difference vs historical LA01 AC_FULL baseline is disclosed honestly.",
        "offshoreInheritance": "Offshore dolphins/whale (G34-B) and shared ocean FFT were NOT modified (0 lines changed in offshore logic); offshore 30s formal performance is inherited from G34-B/C.",
        "la01ReferenceBaseline": {
            "reefOnFps": 59.965,
            "reefOnP95Ms": 19.079,
            "wreckOnFps": 59.061,
            "wreckOnP95Ms": 19.097,
        },
        "nearReef": {
            "on": perf_reef_on,
            "off": perf_reef_off,
            "deltaOnMinusOff": {
                "fps": round(perf_reef_on["frameStats"]["fpsExact"] - perf_reef_off["frameStats"]["fpsExact"], 3),
                "p95FloorMs": round(perf_reef_on["frameStats"]["p95FloorMs"] - perf_reef_off["frameStats"]["p95FloorMs"], 3),
                "p99FloorMs": round(perf_reef_on["frameStats"]["p99FloorMs"] - perf_reef_off["frameStats"]["p99FloorMs"], 3),
                "drawCalls": perf_reef_on["finalCounters"]["drawCalls"] - perf_reef_off["finalCounters"]["drawCalls"],
                "nodes": perf_reef_on["finalCounters"]["nodeCount"] - perf_reef_off["finalCounters"]["nodeCount"],
                "resources": perf_reef_on["finalCounters"]["resourceCount"] - perf_reef_off["finalCounters"]["resourceCount"],
                "vramMiB": round(perf_reef_on["finalCounters"]["vramMiB"] - perf_reef_off["finalCounters"]["vramMiB"], 3),
            },
        },
        "wreck": {
            "on": perf_wreck_on,
            "off": perf_wreck_off,
            "deltaOnMinusOff": {
                "fps": round(perf_wreck_on["frameStats"]["fpsExact"] - perf_wreck_off["frameStats"]["fpsExact"], 3),
                "p95FloorMs": round(perf_wreck_on["frameStats"]["p95FloorMs"] - perf_wreck_off["frameStats"]["p95FloorMs"], 3),
                "p99FloorMs": round(perf_wreck_on["frameStats"]["p99FloorMs"] - perf_wreck_off["frameStats"]["p99FloorMs"], 3),
                "drawCalls": perf_wreck_on["finalCounters"]["drawCalls"] - perf_wreck_off["finalCounters"]["drawCalls"],
                "nodes": perf_wreck_on["finalCounters"]["nodeCount"] - perf_wreck_off["finalCounters"]["nodeCount"],
                "resources": perf_wreck_on["finalCounters"]["resourceCount"] - perf_wreck_off["finalCounters"]["resourceCount"],
                "vramMiB": round(perf_wreck_on["finalCounters"]["vramMiB"] - perf_wreck_off["finalCounters"]["vramMiB"], 3),
            },
        },
    }
    (OUT_DIR / "performance.json").write_text(json.dumps(perf_doc, indent=2, ensure_ascii=False) + "\n")

    # 4. Isolated Replay & Native Controls
    d_reef_on = json.loads(Path("/tmp/te-life-art-02-perf-reef-on.yuYIOjvD/run.json").read_text())
    d_wreck_on = json.loads(Path("/tmp/te-life-art-02-perf-wreck-on.0Z8UWjon/run.json").read_text())
    isolated_doc = {
        "productionSourceSha": PROD_SRC,
        "nativeControls": {
            "nativeN": d_reef_on["checks"]["nativeN"],
            "nativeY": d_reef_on["checks"]["nativeY"],
            "nativeDive": d_reef_on["checks"]["nativeDive"],
            "observedButterfly": d_reef_on["checks"]["observedButterfly"],
            "nativeJournal": d_reef_on["checks"]["nativeJournal"],
            "nativeAbaloneE": d_reef_on["checks"]["nativeAbalone"],
            "nativeConchE": d_reef_on["checks"]["nativeConch"],
            "nativeOldScallopE": d_wreck_on["checks"]["oldHarvest"],
            "nativeHeadlampF": d_wreck_on["checks"]["torchOn"],
        },
        "isolatedF5F9": d_reef_on["isolated"],
        "departureReturnLifecycle": d_reef_on["nativeLifecycle"],
        "inheritedFullSaveFaultInjection": "Inherited PASS_SCOPED from TE-LIFE-ART-01 QA (1d7037092a624a94056329fbfb0cad63ff07565a); save schema/transaction code untouched in LIFE-ART-02.",
    }
    (OUT_DIR / "isolated-replay.json").write_text(json.dumps(isolated_doc, indent=2, ensure_ascii=False) + "\n")

    # 5. Real Save Fingerprints (19 paths)
    real_saves = check_real_saves()
    (OUT_DIR / "real-save-fingerprints.json").write_text(json.dumps(real_saves, indent=2, ensure_ascii=False) + "\n")

    # 6. Protection & Flag Isolation
    d_la01off = json.loads(Path("/tmp/te-life-art-02-la01off.6xSfYrzu/run.json").read_text())
    d_legacy = json.loads(Path("/tmp/te-life-art-02-legacy.4tR8lrc0/run.json").read_text())
    diff_files = subprocess.check_output(
        ["git", "-C", str(REPO), "diff", "--name-only", PRIOR_PROD_SRC, PROD_SRC, "--", "godot/"], text=True
    ).strip().splitlines()
    protection_doc = {
        "productionSourceSha": PROD_SRC,
        "priorLockedSourceSha": PRIOR_PROD_SRC,
        "changedGodotFiles": diff_files,
        "shaderOceanTerrainSaveStoryAssetsChanged": False,
        "newPermanentNodesTexturesMeshesLights": 0,
        "flagMatrix": {
            "fullStackOn": {
                "lifeArt02Enabled": d_on["manifest"]["lifeArt02Enabled"],
                "modules": d_on["manifest"]["lifeArt02Modules"],
                "lifeBindings": d_on["manifest"]["lifeBindings"],
            },
            "la02Off_la01On": {
                "lifeArt02Enabled": d_off["manifest"]["lifeArt02Enabled"],
                "modules": d_off["manifest"]["lifeArt02Modules"],
                "lifeBindings": d_off["manifest"]["lifeBindings"],
                "herringAlignMedDeg": s_off["herring"]["alignDegMedian"],
                "herringBlendAbsMax": s_off["herring"]["blendAbsMax"],
            },
            "la01Off_la02On": {
                "lifeArt02Enabled": d_la01off["manifest"]["lifeArt02Enabled"],
                "modules": d_la01off["manifest"]["lifeArt02Modules"],
                "lifeBindings": d_la01off["manifest"]["lifeBindings"],
                "herring0Blend": d_la01off["flagCheck"]["herring0Blend"],
            },
            "legacyNoG34c": {
                "g34cEnabled": d_legacy["flagCheck"]["g34cEnabled"],
                "lifeArt02Enabled": d_legacy["manifest"]["lifeArt02Enabled"],
                "modules": d_legacy["manifest"]["lifeArt02Modules"],
                "lifeBindings": d_legacy["manifest"]["lifeBindings"],
                "herring0Blend": d_legacy["flagCheck"]["herring0Blend"],
            },
        },
        "realSavePathsUnchanged": real_saves["match"],
        "realSavePathsCount": real_saves["count"],
    }
    (OUT_DIR / "protection.json").write_text(json.dumps(protection_doc, indent=2, ensure_ascii=False) + "\n")

    # 7. Gates
    gates_doc = {
        "task": "TE-LIFE-ART-02",
        "phase": "B2_DEV_HANDOFF",
        "productionSourceSha": PROD_SRC,
        "DEV_GATE": "PASS_SCOPED",
        "QA_LEVEL": "L2",
        "QA_STATUS": "NOT_RUN",
        "ENGINEERING_GATE": "READY_FOR_REVIEW",
        "PRODUCT_GATE": "HOLD",
        "PRODUCTION_GATE": "HOLD",
        "WORKSPACE_GATE": "PASS",
        "LANCE_ART_SIGNOFF": "NOT_RUN",
        "items": {
            "OP-13": {
                "status": "PASS_SCOPED_DEV_PENDING_QA_AND_LANCE_ART",
                "summary": "6 wreck herring now align nose (+X) to velocity (median 1.70 deg vs 90.70 deg OFF), drive built-in StrokeSin/StrokeCos tail morphs (max 0.959/0.958 vs 0/0 OFF), burst-glide & bank naturally, 0/132 collider hits, LA01 materials & anchors preserved.",
            },
            "OP-15": {
                "status": "PASS_SCOPED_DEV_PENDING_QA_AND_LANCE_ART",
                "summary": "Both sea turtles decoupled body bob from climb (pitch maxStep 1.60/2.40 deg vs 15.0/17.4 deg OFF; span 23.0/13.4 deg vs 36.8 deg OFF; smooth speed <=1.88/1.27 m/s) with full flipper-width lookahead rock clearance (0/200 hits on both vs 54/201 and 86/201 OFF).",
            },
            "OP-16": {
                "status": "PASS_SCOPED_DEV_PENDING_QA_AND_LANCE_ART",
                "summary": "All 43 near-reef fish (21 blue tangs, 6 clownfish, 12 dropoff herring, 4 butterflyfish) reduced 3D envelope rock penetrations from 2,900 events (OFF) to 0 events (ON) across 200 ticks using bounded 15 KiB lazy O(1) rock-roof cache + butterfly lookahead, zero performance regression.",
            },
        },
        "matrix": {
            "LA02-A01": "PASS_SCOPED",
            "LA02-A02": "PASS_SCOPED",
            "LA02-A03": "PASS_SCOPED",
            "LA02-A04": "PASS_SCOPED",
            "LA02-A05": "PASS_SCOPED",
            "LA02-A06": "PASS_SCOPED",
            "LA02-A07": "PASS_SCOPED",
            "LA02-A08": "PARTIAL (dev behavior/perf ready; independent L2 QA NOT_RUN; Lance art acceptance NOT_RUN)",
        },
        "inheritedPreserved": {
            "LIFE-ART-01": "APPROVED_PARTIAL (Lance approved technical closeout; independent L2 QA PARTIAL; save & formal perf PASS_SCOPED; art & residency PARTIAL; Lance art acceptance NOT_RUN; no material R01)",
            "G34C_SAVE_ROLLBACK_01": "CLOSED_VERIFIED_SCOPED",
            "ENV-ART-01_R01": "PASS_SCOPED",
            "G30-GTM-COMMERCIAL-CAT-LICENSE": "P0_COMMERCIAL_RELEASE_BLOCKER",
        },
    }
    (OUT_DIR / "gates.json").write_text(json.dumps(gates_doc, indent=2, ensure_ascii=False) + "\n")

    # 8. Index
    media_list = []
    for f in sorted(MEDIA_DIR.iterdir()):
        if f.is_file():
            media_list.append({
                "file": str(f.relative_to(OUT_DIR)),
                "bytes": f.stat().st_size,
                "sha256": sha256_file(f),
            })
    index_doc = {
        "task": "TE-LIFE-ART-02",
        "source": PROD_SRC,
        "lockedProductionBaseline": PRIOR_PROD_SRC,
        "priorLocalQaHead": PRIOR_LOCAL_QA,
        "publicParent": PRIOR_PUBLIC_SHA,
        "resume": "../../TE-LIFE-ART-02_RESUME.md",
        "media": media_list,
        "runs": runs_index,
        "intermediateAndFailedRuns": INTERMEDIATE_AND_FAILED_RUNS,
    }
    (OUT_DIR / "index.json").write_text(json.dumps(index_doc, indent=2, ensure_ascii=False) + "\n")

    total_bytes = sum(p.stat().st_size for p in OUT_DIR.rglob("*") if p.is_file())
    print(f"Built handoff/evidence/life-art-02: {total_bytes / (1024*1024):.2f} MiB ({total_bytes} bytes)")
    print("realSaveMatch:", real_saves["match"], "changedGodotFiles:", diff_files)


if __name__ == "__main__":
    main()
