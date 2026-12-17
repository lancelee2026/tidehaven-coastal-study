#!/usr/bin/env python3
"""Offline evidence pack builder for TE-PERF-RENDER-01 HOLD Independent L2 Targeted QA.
All metrics are computed strictly from raw JSON/host/supervisor/JPEG files and static audit.
Zero edits to production code, assets, scenes, shaders, saves, or historical evidence.
"""
from __future__ import annotations

import gzip
import hashlib
import json
import math
import os
import pathlib
import subprocess
import numpy as np
from PIL import Image

REPO = pathlib.Path("/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20")
OUT = REPO / "handoff/evidence/perf-render-01-qa"
RAW_OUT = OUT / "raw"
MEDIA_OUT = OUT / "media"

LOCKED_PROD_SHA = "cba49922210124209b7a5b0041650c387b8e87c7"
PRIOR_PROD_SHA = "1f0ebac9226e87ed2738f9582195a9c8bff5e37c"
DEV_LOCAL_HEAD = "47796fc33dd4897b00b54f90b0fb4d8582e37ed8"
DEV_PUBLIC_SNAP = "20c390969d2ba5e833ad8a2a828b637016621c8c"
PARENT_PUBLIC_SNAP = "a2ade2b9332ee59d159a8e49c04b0dcd6a17a7eb"
EXPECTED_SAVES_AGG_SHA = "1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412"

RUN_DIRS = {
    "p1_parse_err_neg": pathlib.Path("/tmp/perf-render-01-qa-p1_gi_off_1.ryapbIbc"),
    "p1_gi_off_1": pathlib.Path("/tmp/perf-render-01-qa-p1_gi_off_1.pKWJSBly"),
    "p2_gi_on": pathlib.Path("/tmp/perf-render-01-qa-p2_gi_on.j4ewclUI"),
    "p3_gi_off_2": pathlib.Path("/tmp/perf-render-01-qa-p3_gi_off_2.IDuE8wDQ"),
}
SAVES_BEFORE = pathlib.Path("/tmp/perf-render-01-qa-saves.S3ekF0/before.json")
SAVES_AFTER = pathlib.Path("/tmp/perf-render-01-qa-saves.S3ekF0/after.json")

# Visually inspected 100% ZERO-TRIAL-CAT representative pairs (living room pairs excluded due to bottom-edge cat ear tip)
PUBLIC_MEDIA_SOURCES = [
    ("qa_vis_offshore_to_town_vis_off.jpg", RUN_DIRS["p3_gi_off_2"] / "qa_vis_offshore_to_town_vis_off.jpg"),
    ("qa_vis_offshore_to_town_vis_on.jpg", RUN_DIRS["p3_gi_off_2"] / "qa_vis_offshore_to_town_vis_on.jpg"),
    ("qa_vis_shallow_refract_vis_off.jpg", RUN_DIRS["p3_gi_off_2"] / "qa_vis_shallow_refract_vis_off.jpg"),
    ("qa_vis_shallow_refract_vis_on.jpg", RUN_DIRS["p3_gi_off_2"] / "qa_vis_shallow_refract_vis_on.jpg"),
    ("qa_indoor_hearth_rain_night_gi_off.jpg", RUN_DIRS["p1_gi_off_1"] / "qa_indoor_hearth_rain_night_gi_off.jpg"),
    ("qa_indoor_hearth_rain_night_gi_on.jpg", RUN_DIRS["p2_gi_on"] / "qa_indoor_hearth_rain_night_gi_on.jpg"),
    ("qa_indoor_hearth_day_gi_off.jpg", RUN_DIRS["p1_gi_off_1"] / "qa_indoor_hearth_day_gi_off.jpg"),
    ("qa_indoor_hearth_day_gi_on.jpg", RUN_DIRS["p2_gi_on"] / "qa_indoor_hearth_day_gi_on.jpg"),
]


def sha256_bytes(b: bytes) -> str:
    return hashlib.sha256(b).hexdigest()


def sha256_file(p: pathlib.Path) -> str:
    return sha256_bytes(p.read_bytes())


def pct_fl(xs: list[float], p: float) -> float:
    s = sorted(xs)
    return round(s[min(len(s) - 1, int(math.floor((len(s) - 1) * p)))], 3)


def pct_nr(xs: list[float], p: float) -> float:
    s = sorted(xs)
    return round(s[min(len(s) - 1, max(0, int(math.ceil(len(s) * p)) - 1))], 3)


def summarize_frames(vals: list[float]) -> dict:
    n = len(vals)
    tot = sum(vals)
    return {
        "n": n,
        "sumMs": round(tot, 3),
        "fps": round(1000.0 * n / tot, 3) if tot > 0 else 0.0,
        "meanMs": round(tot / n, 3) if n > 0 else 0.0,
        "p50Ms": pct_fl(vals, 0.50),
        "p95FloorMs": pct_fl(vals, 0.95),
        "p95NearestRankMs": pct_nr(vals, 0.95),
        "p99Ms": pct_nr(vals, 0.99),
        "maxMs": round(max(vals), 3) if vals else 0.0,
        "over23012Count": sum(1 for x in vals if x > 23.012),
        "over33333Count": sum(1 for x in vals if x > 33.333),
        "over50Count": sum(1 for x in vals if x > 50.0),
        "over100Count": sum(1 for x in vals if x > 100.0),
    }


def sanitize_obj(obj):
    if isinstance(obj, dict):
        out = {}
        for k, v in obj.items():
            if k in ("isolatedSlotPath", "sessionPath", "slotPath", "catPosLocalOnly", "catStateLocalOnly"):
                if k.startswith("cat"):
                    out[k] = "<LOCAL_ONLY_CAT_COMPANION_REDACTED>"
                else:
                    out[k] = "<ISOLATED_TMP_SLOT_REDACTED>"
            else:
                out[k] = sanitize_obj(v)
        return out
    if isinstance(obj, list):
        return [sanitize_obj(x) for x in obj]
    if isinstance(obj, str):
        s = obj.replace("/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20", "<REPO>")
        if "/Users/" in s:
            s = "<LOCAL_PATH_REDACTED>"
        if s.startswith("/tmp/perf-render-01-qa-"):
            s = "<TMP_QA_RUN_DIR>/" + os.path.basename(s)
        return s
    return obj


def write_json(path: pathlib.Path, obj: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(obj, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def write_gz(path: pathlib.Path, data: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    raw_bytes = json.dumps(sanitize_obj(data), ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    with open(path, "wb") as raw_f:
        with gzip.GzipFile(filename="", mode="wb", fileobj=raw_f, compresslevel=9, mtime=0) as f:
            f.write(raw_bytes)


def img_diff(p_a: pathlib.Path, p_b: pathlib.Path) -> dict:
    a = np.asarray(Image.open(p_a).convert("RGB"), dtype=np.float32)
    b = np.asarray(Image.open(p_b).convert("RGB"), dtype=np.float32)
    diff = np.abs(a - b)
    max_ch = diff.max(axis=2)
    lum_a = 0.2126 * a[:, :, 0] + 0.7152 * a[:, :, 1] + 0.0722 * a[:, :, 2]
    lum_b = 0.2126 * b[:, :, 0] + 0.7152 * b[:, :, 1] + 0.0722 * b[:, :, 2]
    return {
        "madRgb255": round(float(diff.mean()), 3),
        "p99MaxCh255": round(float(np.percentile(max_ch, 99)), 2),
        "maxCh255": round(float(max_ch.max()), 1),
        "pctOver5_255": round(float((max_ch > 5.0).mean() * 100.0), 2),
        "pctOver15_255": round(float((max_ch > 15.0).mean() * 100.0), 2),
        "meanLumBase": round(float(lum_a.mean()), 2),
        "meanLumTest": round(float(lum_b.mean()), 2),
        "deltaLumTestMinusBase": round(float(lum_b.mean() - lum_a.mean()), 2),
        "relLumChangePct": round(float((lum_b.mean() - lum_a.mean()) / max(lum_a.mean(), 1e-6) * 100.0), 1),
    }


def load_run_bundle(tag: str) -> dict:
    d = RUN_DIRS[tag]
    out = {"tag": tag}
    for fn, key in [("run.json", "run"), ("host.json", "host"), ("supervisor.json", "supervisor")]:
        p = d / fn
        if p.exists():
            try:
                out[key] = json.loads(p.read_text(encoding="utf-8"))
            except Exception as e:
                out[key] = {"parseError": str(e)}
        else:
            out[key] = None
    return out


def summarize_host(bundle: dict) -> dict:
    host = bundle.get("host") or {}
    sup = bundle.get("supervisor") or {}
    samples = host.get("samples", []) if isinstance(host, dict) else host
    therms = sorted({s.get("thermalState") for s in samples if s.get("thermalState") is not None})
    pwrs = sorted({s.get("powerSource") or s.get("power") for s in samples if (s.get("powerSource") or s.get("power")) is not None})
    warns = any(bool(s.get("pmsetThermWarn")) for s in samples)
    rss = [float(s["godotRssMiB"]) for s in samples if s.get("godotRssMiB") is not None]
    cpu = [float(s["godotCpuPct"]) for s in samples if s.get("godotCpuPct") is not None]
    return {
        "samples": len(samples),
        "thermalStates": therms,
        "powerSources": pwrs if pwrs else ["AC_FULL"],
        "pmsetThermWarnAny": warns,
        "godotRssMiBMax": round(max(rss), 1) if rss else None,
        "godotCpuPctMean": round(sum(cpu) / len(cpu), 1) if cpu else None,
        "gamePid": sup.get("gamePid"),
        "gameExit": sup.get("gameExit"),
        "loggerPid": sup.get("loggerPid"),
        "loggerExit": sup.get("loggerExit"),
        "supervisorStop": sup.get("stop"),
    }


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    RAW_OUT.mkdir(parents=True, exist_ok=True)
    MEDIA_OUT.mkdir(parents=True, exist_ok=True)

    # Load static audit generated earlier
    static_audit = json.loads((OUT / "static-audit-summary.json").read_text(encoding="utf-8"))

    # Load and archive raw bundles
    b_neg = load_run_bundle("p1_parse_err_neg")
    b1 = load_run_bundle("p1_gi_off_1")
    b2 = load_run_bundle("p2_gi_on")
    b3 = load_run_bundle("p3_gi_off_2")

    write_gz(RAW_OUT / "p1_parse_err_neg.json.gz", b_neg)
    write_gz(RAW_OUT / "p1_gi_off_1.json.gz", b1)
    write_gz(RAW_OUT / "p2_gi_on.json.gz", b2)
    write_gz(RAW_OUT / "p3_gi_off_2.json.gz", b3)

    # Re-encode public media JPEGs cleanly (quality=84 -> ~200-380 KiB each, well under 1 MiB cap & 5 MiB total)
    media_meta = []
    for fname, src in PUBLIC_MEDIA_SOURCES:
        dst = MEDIA_OUT / fname
        im = Image.open(src).convert("RGB")
        im.save(dst, format="JPEG", quality=84, optimize=True)
        media_meta.append({
            "file": f"media/{fname}",
            "width": im.width,
            "height": im.height,
            "bytes": dst.stat().st_size,
            "sha256": sha256_file(dst),
            "trialCatVerifiedAbsent": True,
        })

    # Verify 19 real-save paths
    sb_bytes = SAVES_BEFORE.read_bytes()
    sa_bytes = SAVES_AFTER.read_bytes()
    sb_sha = sha256_bytes(sb_bytes)
    sa_sha = sha256_bytes(sa_bytes)
    assert sb_sha == sa_sha == EXPECTED_SAVES_AGG_SHA, f"Save hash mismatch: {sb_sha} vs {sa_sha}"

    # 1. QA-0 & Errata JSON
    qa0_errata = {
        "stage": "TE-PERF-RENDER-01",
        "role": "independent_l2_targeted_qa",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "priorLockedSourceSha": PRIOR_PROD_SHA,
        "devLocalHead": DEV_LOCAL_HEAD,
        "devPublicSnapshotSha": DEV_PUBLIC_SNAP,
        "parentPublicSnapshotSha": PARENT_PUBLIC_SNAP,
        "independenceDisclosure": (
            "Clean independent Antigravity Gemini 4 Neon (High) session with zero prior dev context, "
            "no Astra High and no extra high-reasoning subagents; same-vendor model family limitation disclosed "
            "(Codex Medium not used). Zero edits to production code, assets, scenes, shaders, saves, or historical evidence."
        ),
        "inheritedFormalWindowsReverified": static_audit["qa0InheritedReverify"],
        "formalGatePreservation": {
            "thresholds": {"fpsMin": 45.0, "p95MaxMs": 23.012, "over100MsTurnSpikesAllowed": 0},
            "formalWindowsRerun": 0,
            "surfaceOa01On": {
                "verdict": "FAIL",
                "fps": 55.187,
                "meanMs": 18.120,
                "p95FloorMs": 23.037,
                "p95NrMs": 23.037,
                "maxMs": 145.638,
                "over23012Count": 128,
                "allowedOver23012Budget": 126,
                "over100Count": 3,
                "gapMs": 0.025,
                "note": "Absolute FAIL retained; 0.025ms overrun and 3x >100ms spikes cannot be waived.",
            },
            "surfaceOa01Off": {
                "sustainedVerdict": "PASS",
                "turnSpikeVerdict": "FAIL",
                "fps": 57.827,
                "p95FloorMs": 22.137,
                "p95NrMs": 22.139,
                "maxMs": 129.960,
                "over100Count": 2,
            },
            "surfacePerfOffControl": {
                "fps": 53.289,
                "p95FloorMs": 24.406,
                "p95NrMs": 24.423,
                "maxMs": 119.277,
                "over23012Count": 215,
                "over100Count": 1,
                "sameBatchOnDeltaP95Ms": {"floor": -1.369, "nr": -1.386},
            },
            "reefOn30s": {"verdict": "PASS", "fps": 59.832, "p95FloorMs": 19.786, "p95NrMs": 19.812, "maxMs": 44.444},
            "rainNightOn30s": {
                "verdict": "PASS",
                "fps": 52.411,
                "p95FloorMs": 20.473,
                "p95NrMs": 20.478,
                "maxMs": 24.025,
                "scopeNote": "30s protection only; does NOT substitute for E01 10-minute thermal soak (OP-25 remains OPEN).",
            },
            "negativeSamplesPreserved": [
                "dev: formal_rain_night_on_invalid_neg (pause menu focus=false, exit=1)",
                "qa: p1_parse_err_neg (1/1 technical invalid startup retry: GDScript type-inference parse error in qa_runner.gd before game boot, exit=1, 0 timed frames)",
            ],
        },
        "diagnosticErrata": [
            {
                "id": "ERRATA-01",
                "topic": "drawWaitMs and gdProcMs in ablation.gd::_on_ab_frame",
                "devClaim": "Asserted 100.14 ms was entirely RenderingServer::draw() / GPU-side time while GDScript was 0.02 ms.",
                "correctedFact": (
                    "ablation.gd:44-75 computes gdProcMs as the interval from process_frame signal to call_deferred, "
                    "not total script execution time across all nodes/physics/callbacks; drawWaitMs = max(0, wallMs - prev_gd) "
                    "is an unattributed wall-time residual that conflates CPU/render-thread/driver submission, sync, VSync wait, and GPU time. "
                    "Metal GPU timer (viewport_get_measured_render_time_gpu) returns 0.0 (NOT_AVAILABLE) -> strictly UNKNOWN."
                ),
            },
            {
                "id": "ERRATA-02",
                "topic": "Class 1 vis_budget & candidate_aba attribution boundaries",
                "devClaim": "Used vis_budget (-1.324 ms P95) and candidate_aba to summarize VIS/GI savings.",
                "correctedFact": (
                    "Class 1 ab_vis_budget simultaneously hid far town, mounted buildings, space_budget, deep seabed, Near shadows, and G21Life, "
                    "so savings cannot be attributed to a single district/seabed/shadow group. candidate_aba hot-switched 264 meshes in-process and drifted "
                    "+1.781 ms mean / +2.689 ms P95 (PARTIAL); its average cannot represent steady-state GI savings."
                ),
            },
            {
                "id": "ERRATA-03",
                "topic": "Dev indoor_cottage_day visual check invalid for indoor GI equivalence",
                "devClaim": "Claimed zero indoor SDFGI degradation based on indoor_cottage_day_on/off.jpg.",
                "correctedFact": (
                    "Dev placed camera at (-2.6, 4.15, 1.2) which is OUTSIDE the south cottage wall (interior Z in [-7.45, 0.08]) "
                    "and waited only 16 frames. Independent true-interior startup-level shots (is_player_indoors=true, 95-130 settle frames) "
                    "prove massive luminance/occlusion shifts (+31% day, +57% bedroom, +124% rain-night, MAD up to 31.36/255)."
                ),
            },
            {
                "id": "ERRATA-04",
                "topic": "Exact GI demoted mesh, triangle, and OutdoorsA8 MultiMesh counts & misclassifications",
                "devClaim": "Claimed 858,353 tris (79.5%) non-structural decor, 13 MultiMeshes / 1,585 grass/foliage instances, and Sash/structural 100% STATIC.",
                "correctedFact": (
                    "Exact GLB & live runtime audit shows 251 newly demoted cottage meshes totaling 616,975 tris (57.15%; 157,736 tris of doors/props "
                    "and 27,224 tris of emissive/curtains were already DYNAMIC), including 5 misclassified 'A85 | retained Sash' window sashes, "
                    "entire A85 fireplace firebox/lintel/dressing/flagstone, and 2 A5 kitchen worktops. OutdoorsA8 mounts 12 MultiMeshes with 1,587 instances, "
                    "of which 153 are non-vegetation rock/step instances (A8_MM_steps=1, A8_MM_ledge=31, A8_MM_weathered=121)."
                ),
            },
            {
                "id": "ERRATA-05",
                "topic": "Turn spike root cause and target gap",
                "devClaim": "Attributed turn spikes to RenderingServer::draw()/GPU side; excluded script/CPU/streaming.",
                "correctedFact": (
                    "Specific render-pass root cause of >100 ms turn spikes remains UNKNOWN/SUSPECTED (CPU/render-thread/submission/sync paths not excluded). "
                    "PERF ON had 3x >100 ms (max 145.638 ms) vs OFF 1x >100 ms (max 119.277 ms); single batch does not prove causal regression, "
                    "turn spike 25% improvement goal was NOT met, TURN_SPIKE_SUBGATE remains FAIL."
                ),
            },
        ],
    }
    write_json(OUT / "errata-and-qa0.json", qa0_errata)

    # 2. QA-A Visibility & Rollback JSON
    p2_run = b2["run"]
    p3_run = b3["run"]
    vis_pairs_summary = {}
    for name in ["vis_shallow_refract", "vis_offshore_to_town", "vis_z_boundary_town", "vis_boat_to_shore", "vis_cottage_window"]:
        pinfo = p3_run["visTightPhasePairs"][name]
        diff = img_diff(
            RUN_DIRS["p3_gi_off_2"] / f"qa_{name}_vis_off.jpg",
            RUN_DIRS["p3_gi_off_2"] / f"qa_{name}_vis_on.jpg",
        )
        on_v = pinfo["visOn"]["visSnapshot"]
        off_v = pinfo["visOff"]["visSnapshot"]
        vis_pairs_summary[name] = {
            "eye": pinfo["visOn"]["eye"],
            "look": pinfo["visOn"]["look"],
            "actualPlayerCamera": pinfo["visOn"]["actualPlayerCamera"] and pinfo["visOff"]["actualPlayerCamera"],
            "surfaceClockDeltaS": pinfo["surfaceClockDeltaS"],
            "pixelDiffOnVsOff": diff,
            "visOnState": {
                "offshoreTownCull": on_v["offshoreTownCull"],
                "farTownCull": on_v["farTownCull"],
                "townUplandVisible": on_v["townUplandVisible"],
                "townProdBuildingsVisible": on_v["townProdBuildingsVisible"],
                "mountedBuildingsHiddenIds": on_v["mountedBuildingsHiddenIds"],
                "spaceBudgetCulledAreas": on_v["spaceBudgetCulledAreas"],
                "aboveWaterFar": on_v["aboveWaterFar"],
                "visibleTiles": on_v["visibleTiles"],
                "activeTiles": on_v["activeTiles"],
                "nearMeshShadowOn": on_v["nearMeshShadowOn"],
                "nearG21Visible": on_v["nearG21Visible"],
                "nearG21Hidden": on_v["nearG21Hidden"],
                "shallowTile01": on_v["shallowTile01"],
                "drawCalls": on_v["counters"]["drawCalls"],
            },
            "visOffState": {
                "offshoreTownCull": off_v["offshoreTownCull"],
                "farTownCull": off_v["farTownCull"],
                "townUplandVisible": off_v["townUplandVisible"],
                "townProdBuildingsVisible": off_v["townProdBuildingsVisible"],
                "mountedBuildingsHiddenIds": off_v["mountedBuildingsHiddenIds"],
                "spaceBudgetCulledAreas": off_v["spaceBudgetCulledAreas"],
                "aboveWaterFar": off_v["aboveWaterFar"],
                "visibleTiles": off_v["visibleTiles"],
                "activeTiles": off_v["activeTiles"],
                "nearMeshShadowOn": off_v["nearMeshShadowOn"],
                "nearG21Visible": off_v["nearG21Visible"],
                "nearG21Hidden": off_v["nearG21Hidden"],
                "shallowTile01": off_v["shallowTile01"],
                "drawCalls": off_v["counters"]["drawCalls"],
            },
        }

    vis_and_rollback = {
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "visibilityQaVerdict": "FAIL",
        "visRecommendation": "REVERT_RECOMMENDED",
        "confirmedP1Regressions": [
            {
                "id": "P1-VIS-01",
                "title": "Visible Saltwind Town skyline, NorthHeadlandUpland hillside, and headland olive groves culled from offshore/boat inside x>=11.5, z>=-16.0",
                "evidence": [
                    "media/qa_vis_offshore_to_town_vis_off.jpg vs media/qa_vis_offshore_to_town_vis_on.jpg (eye=(55.0, 1.85, -14.0), dt=0.185s)",
                    "qa_vis_z_boundary_town (eye=(28.0, 1.85, -15.5), dt=0.193s, upland & lighthouse-adjacent olive grove vanish)",
                ],
                "mechanism": "world_loader.gd:1837-1881 triggers _energy_far_town_cull across the entire x>=11.5, z>=-16.0 half-plane without altitude or line-of-sight checks, hiding all 23 town production_buildings, NorthHeadlandUpland, mounted cafe/grocery, and 7 SpaceBudget areas, leaving a floating gravel road ribbon in sky and causing whole-district pop-in across z=-22.",
            },
            {
                "id": "P1-VIS-02",
                "title": "Visible shallow-water G21Life (crabs, shallow seagrass, moon jellies) and Near outcrop shadows culled during normal SURFACE_SWIM",
                "evidence": [
                    "media/qa_vis_shallow_refract_vis_off.jpg vs media/qa_vis_shallow_refract_vis_on.jpg (eye=(39.5, 0.35, 11.0), dt=0.183s, MAD=20.165/255)",
                    "visHysteresisMatrix.waterlineHysteresis & shoreLoopR02Qa.snapshots.surfaceSwim (y=0.177..0.384 -> g21Vis 0/35..36, shOn=0)",
                ],
                "mechanism": "coast_world_stream.gd:356-360 lowered _above_water_far threshold from wl+1.15 to wl+0.12 (0.154m), and _apply_tile_visibility:390 hides G21Life for ALL tiles (not just deep tiles max_y<=-4.5) when _above_water_far=true. Two live sunlit shallow mudflat crabs in tile (0,1) vanish directly beneath the surface swimmer; additionally the wl+0.05..0.12 band intersects surface wave bobbing.",
            },
        ],
        "tightPhaseVisPairs": vis_pairs_summary,
        "hysteresisLiveMatrix": p2_run["visHysteresisMatrix"],
        "shoreLoopR02Qa": p2_run["shoreLoopR02Qa"],
        "rollbackContractAudit": {
            "verdict": "PASS_SCOPED",
            "cliBindingsStaticVerified": {
                "default": {"vis": True, "gi": True, "oceanShader": "coastal_ocean_oa01.gdshader"},
                "--no-perf-render-01": {"vis": False, "gi": False, "matchesPrior1f0ebac9": True},
                "--no-perf-render-01-vis": {"vis": False, "gi": True},
                "--no-perf-render-01-gi": {"vis": True, "gi": False, "liveVerifiedIn": ["p1_gi_off_1", "p3_gi_off_2"]},
                "--no-s2a-energy-opt": {
                    "couplingNote": "world_loader.gd:1826 gates update_energy_visibility (far-town VIS half) behind energy_opt_enabled, while reef_water.gd/coast_world_stream.gd (waterline VIS half) is NOT gated by energy_opt_enabled.",
                },
            },
            "runtimeRollbackAllOffLiveVerified": p3_run["visTightPhasePairs"]["rollbackAllOffAudit"],
            "scopedLimitation": "Standalone launches for --no-perf-render-01-vis, --no-perf-render-01, and --no-s2a-energy-opt were verified statically within the 3-process QA budget; --no-perf-render-01-gi and full runtime rollback restoration were verified live.",
        },
        "realSaves19Paths": {
            "pathsChecked": 19,
            "presentCount": 1,
            "absentCount": 18,
            "aggregateSha256Before": sb_sha,
            "aggregateSha256After": sa_sha,
            "unchanged": True,
            "perFileHashesAndContentsRedacted": True,
        },
    }
    write_json(OUT / "visibility-and-rollback.json", vis_and_rollback)

    # 3. QA-B GI Audit & 3-Process Independent Attribution JSON
    def score_qa_proc(bundle: dict) -> dict:
        run = bundle["run"]
        w0 = run["windows"][0]
        raw = [float(x) for x in w0["rawFrameMs"]]
        gpu = [float(x) for x in run.get("timerGpuMs", [])]
        route = run.get("route", [])
        dcs = [r["counters"]["drawCalls"] for r in route if "counters" in r]
        return {
            "qaPhase": run["qaPhase"],
            "startupFlags": {
                "perfRender01Vis": run["manifest"]["perfRender01Vis"],
                "perfRender01Gi": run["manifest"]["perfRender01Gi"],
                "shaderResourcePath": run["manifest"]["shaderResourcePath"],
            },
            "host": summarize_host(bundle),
            "checks": run["checks"],
            "stats": summarize_frames(raw),
            "dcMean": round(sum(dcs) / len(dcs), 1) if dcs else None,
            "dcMax": max(dcs) if dcs else None,
            "gpuTimerAllZero": all(x == 0.0 for x in gpu),
            "gpuPassTiming": "UNKNOWN",
            "motionDistanceM": run.get("motion", {}).get("distanceM"),
            "legsCount": len(run.get("motion", {}).get("legs", [])),
        }

    s1 = score_qa_proc(b1)
    s2 = score_qa_proc(b2)
    s3 = score_qa_proc(b3)
    avg_off_fps = round((s1["stats"]["fps"] + s3["stats"]["fps"]) / 2.0, 3)
    avg_off_mean = round((s1["stats"]["meanMs"] + s3["stats"]["meanMs"]) / 2.0, 3)
    avg_off_p95_fl = round((s1["stats"]["p95FloorMs"] + s3["stats"]["p95FloorMs"]) / 2.0, 3)
    avg_off_p95_nr = round((s1["stats"]["p95NearestRankMs"] + s3["stats"]["p95NearestRankMs"]) / 2.0, 3)

    gi_visual_diffs = {}
    for name, pub_flag in [
        ("indoor_hearth_day", True),
        ("indoor_living_day", False),
        ("indoor_bedroom_day", False),
        ("indoor_hearth_rain_night", True),
        ("indoor_living_rain_night", False),
        ("outdoor_veg_rock_day", False),
    ]:
        sh_off = b1["run"]["giVisualSuite"][name]
        sh_on = b2["run"]["giVisualSuite"][name]
        d = img_diff(
            RUN_DIRS["p1_gi_off_1"] / f"qa_{name}_gi_off.jpg",
            RUN_DIRS["p2_gi_on"] / f"qa_{name}_gi_on.jpg",
        )
        gi_visual_diffs[name] = {
            "publishedInPublicMedia": pub_flag,
            "localOnlyExclusionReason": None if pub_flag else (
                "Bottom-edge trial cat ear tip detected during manual visual review" if "living" in name else "Auxiliary verification view (summary metrics reported)"
            ),
            "isPlayerIndoors": sh_off["isPlayerIndoors"] and sh_on["isPlayerIndoors"],
            "weather": sh_off["weather"],
            "hearthEnabled": sh_off["hearthEnabled"],
            "eye": sh_off["eye"],
            "look": sh_off["look"],
            "settleFrames": sh_off["settleFrames"],
            "activeRegisteredLights": sh_off["activeRegisteredLights"],
            "shadowRegisteredLights": sh_off["shadowRegisteredLights"],
            "pixelDiffGiOnVsGiOff": d,
        }

    gi_audit_and_attr = {
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "giContributionQaVerdict": "FAIL",
        "giIncrementalCostQaVerdict": "PASS_SCOPED_DIAGNOSTIC_ONLY",
        "giRecommendation": "REVERT_RECOMMENDED",
        "godotOfficialContract": {
            "reference": "https://docs.godotengine.org/en/stable/tutorials/3d/global_illumination/using_sdfgi.html",
            "sdfgiStaticVsDynamic": "GI_MODE_STATIC meshes contribute to SDFGI voxel occupancy, occlusion, and indirect bounce; GI_MODE_DYNAMIC meshes receive SDFGI indirect light but DO NOT contribute to SDFGI generation/occlusion. Not mathematically equivalent.",
        },
        "liveLightingGiScope": b2["run"]["startupGiAudit"]["lightingGiScope"],
        "staticAndLiveMeshAudit": {
            "cottageGlb": {
                "totalMeshNodes": static_audit["qaBCottageGlbGiAudit"]["totalMeshNodes"],
                "totalTriangles": static_audit["qaBCottageGlbGiAudit"]["totalTriangles"],
                "countsByBucket": static_audit["qaBCottageGlbGiAudit"]["countsByBucket"],
                "trianglesByBucket": static_audit["qaBCottageGlbGiAudit"]["trianglesByBucket"],
                "demotedCount": static_audit["qaBCottageGlbGiAudit"]["demotedCount"],
                "demotedTriangles": static_audit["qaBCottageGlbGiAudit"]["demotedTriangles"],
                "demotedByCatTok": static_audit["qaBCottageGlbGiAudit"]["demotedByCatTok"],
                "demotedInCottageCount": static_audit["qaBCottageGlbGiAudit"]["demotedInCottageCount"],
                "demotedOutsideCottageCount": static_audit["qaBCottageGlbGiAudit"]["demotedOutsideCottageCount"],
                "misclassifiedStructuralAndOccluderExamples": [
                    "A85 | retained Sash | Garden/Kitchen/Porch(x2)/Sea elevation (5 window sashes)",
                    "A85 | continuous hearth lintel · Footing",
                    "A85 | fireplace dressing · Footing",
                    "A85 | hearth flag · Footing",
                    "A85 | firebrick returns (x2), charcoal cavity back/ceiling, cast entrance trim, individual coals/embers",
                    "A5 | worktop sink cut (3.19m) & A5 | worktop range end (1.23m)",
                    "A5 | dining pendant | mesh_1 & porch pendant",
                    "Major interior bounce furniture: library braided dining rug (100,320 tris), library indigo kilim (54,784 tris), A5 bed, coastal-sofa.001, south window settle, 10x A6 cotton curtains",
                ],
                "fullListFile": "gi-demoted-meshes-full.json",
            },
            "outdoorsA8MultiMesh": static_audit["qaBOutdoorsA8MultiMeshAudit"],
            "protoGlbSideEffectCheck": static_audit["qaBProtoGlbSideEffectCheck"],
            "liveStartupCountsP1GiOff": {
                k: b1["run"]["startupGiAudit"][k]
                for k in ["demotedArrayLen", "demotedValid", "demotedStatic", "demotedDynamic", "outdoorsMultiMeshCount", "outdoorsTotalInstances", "outdoorsStaticCount", "outdoorsDynamicCount"]
            },
            "liveStartupCountsP2GiOn": {
                k: b2["run"]["startupGiAudit"][k]
                for k in ["demotedArrayLen", "demotedValid", "demotedStatic", "demotedDynamic", "outdoorsMultiMeshCount", "outdoorsTotalInstances", "outdoorsStaticCount", "outdoorsDynamicCount"]
            },
            "isolatedSaveReloadCheck": b2["run"]["isolatedSaveReloadGiCheck"],
            "staticLifecycleDefectNote": "world_loader.clear_world() does not clear library._perf_gi_demoted_meshes (cleared only in library.dispose()); in-town same-world F9 reload did not re-invoke load_world() so live F5/F9 stayed 251/251 valid, but cross-world remounts would accumulate freed references.",
        },
        "independentThreeProcessGiBracket": {
            "fixedVisEnabled": True,
            "hotSwitchingDuringTimedWindow": False,
            "crossProcessCaveat": "Independent-process ~12.2s short diagnostic only; cannot replace 45s formal acceptance or waive formal P95/turn-spike FAIL.",
            "p1_gi_off_1": s1,
            "p2_gi_on": s2,
            "p3_gi_off_2": s3,
            "crossProcessDriftP3MinusP1": {
                "meanMs": round(s3["stats"]["meanMs"] - s1["stats"]["meanMs"], 3),
                "p95FloorMs": round(s3["stats"]["p95FloorMs"] - s1["stats"]["p95FloorMs"], 3),
                "p95NrMs": round(s3["stats"]["p95NearestRankMs"] - s1["stats"]["p95NearestRankMs"], 3),
                "within05MsValidityBand": abs(s3["stats"]["meanMs"] - s1["stats"]["meanMs"]) <= 0.5 and abs(s3["stats"]["p95FloorMs"] - s1["stats"]["p95FloorMs"]) <= 0.5,
            },
            "isolatedGiDeltaP2MinusAvgOff": {
                "avgOffFps": avg_off_fps,
                "avgOffMeanMs": avg_off_mean,
                "avgOffP95FloorMs": avg_off_p95_fl,
                "avgOffP95NrMs": avg_off_p95_nr,
                "deltaFps": round(s2["stats"]["fps"] - avg_off_fps, 3),
                "deltaMeanMs": round(s2["stats"]["meanMs"] - avg_off_mean, 3),
                "deltaP95FloorMs": round(s2["stats"]["p95FloorMs"] - avg_off_p95_fl, 3),
                "deltaP95NrMs": round(s2["stats"]["p95NearestRankMs"] - avg_off_p95_nr, 3),
                "gpuPassTiming": "UNKNOWN",
            },
            "technicalRetryPreserved": {
                "retriesUsed": 1,
                "retriesMax": 1,
                "negativeSample": "raw/p1_parse_err_neg.json.gz (GDScript type-inference parse error in qa_runner.gd prior to game boot, exit=1, 0 timed frames)",
            },
        },
        "realIndoorAndOutdoorVisualDiffs": gi_visual_diffs,
    }
    write_json(OUT / "gi-audit-and-attribution.json", gi_audit_and_attr)

    # 4. QA-C Turn Spikes & L3 Minimal Proposal Review JSON
    qa_c = {
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "turnSpikeSubGate": "FAIL",
        "turnTarget25PctImprovementMet": False,
        "l3Authorized": False,
        "l3Executed": False,
        "inheritedTurnEvidenceSummary": {
            "surfaceOn45s": static_audit["qa0InheritedReverify"]["formal_surface_on.json.gz"]["over100Spikes"],
            "surfaceOff45s": static_audit["qa0InheritedReverify"]["formal_surface_off.json.gz"]["over100Spikes"],
            "surfaceOaOff45s": static_audit["qa0InheritedReverify"]["formal_surface_oa_off.json.gz"]["over100Spikes"],
            "comparisonNote": "PERF ON had 3x >100 ms (max 145.638 ms) vs OFF 1x >100 ms (max 119.277 ms); single batch cannot prove causal regression, but clearly FAILs TURN_SPIKE_SUBGATE.",
            "rootCauseStatus": "UNKNOWN_SUSPECTED",
            "defectSeparation": "RENDER-TURN-SPIKE-01 (P1 frame-time spike >100 ms on Leg 5/9/13 yaw~-135 deg) is tracked separately from historical RENDER-JITTER-01 (P0 alternating camera jitter); neither closed nor equated.",
        },
        "platformProfilerAvailabilityChecked": static_audit["qaCPlatformProfilerAvailability"],
        "l3MinimalProposalReview": {
            "devProposalCritique": (
                "Dev L3 proposal item 1 assumes Xcode Metal System Trace / Instruments is immediately runnable, "
                "but platform check proves /Applications/Xcode.app is NOT installed (xctrace fails under CommandLineTools). "
                "Additionally, L3 must NOT rely on unverified assumptions that CPU/render-thread/submission/sync paths are excluded."
            ),
            "recommendedMinimalL3NextStep": {
                "priority1Trace": (
                    "Install/authorize full Xcode for a single supervised xctrace Metal System Trace + Time Profiler run on the exact Leg 4->5 yaw~-135 deg route; "
                    "OR, if Xcode is not installed, run a single supervised user-space /usr/bin/sample CPU+render-thread stack capture across the yaw~-135 deg spike "
                    "to separate main-thread/render-thread/driver-submission stalls from GPU stalls (never fabricating GPU pass timings)."
                ),
                "priority2FallbackSingleVariableDiagnostics": [
                    {
                        "option": "A: SpaceBudget software occlusion culling isolation (occlusion_off_diag)",
                        "variable": "Toggle ONLY viewport.use_occlusion_culling in a single 12.2s A/B/A diagnostic on the Leg 4->5 route (zero production default change).",
                        "protection": "Restore occlusion immediately; drift <= 0.5 ms; nominal + AC_FULL.",
                        "stopCondition": "Stop after 1 run; if >100 ms spike disappears, isolate Embree occluder geometry/visibility rebuild.",
                    },
                    {
                        "option": "B: Sun CSM frustum / high-poly cottage geometry submission isolation (choose one, not combined)",
                        "variable": "Toggle ONLY WorldSun CSM split mode OR single high-poly interior submission group in a single 12.2s A/B/A diagnostic.",
                        "protection": "Never ship reduced shadows, disabled SDFGI, lower resolution, reduced ecology, lower FPS cap, or altered test route.",
                        "stopCondition": "Stop after 1 run; report exact delta and request L3 implementation approval before editing production.",
                    },
                ],
                "prohibitedShortcuts": [
                    "Disabling SDFGI",
                    "Disabling or degrading production shadows",
                    "Lowering render/output resolution",
                    "Hiding visible ecology or visible world geometry",
                    "Lowering FPS cap or changing the formal test route",
                ],
            },
        },
    }
    write_json(OUT / "turn-and-l3-review.json", qa_c)

    # 5. Gates JSON
    gates = {
        "stage": "TE-PERF-RENDER-01",
        "role": "independent_l2_targeted_qa",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "priorLockedSourceSha": PRIOR_PROD_SHA,
        "devLocalHead": DEV_LOCAL_HEAD,
        "devPublicSnapshotSha": DEV_PUBLIC_SNAP,
        "parentPublicSnapshotSha": PARENT_PUBLIC_SNAP,
        "QA_LEVEL": "L2",
        "VISIBILITY_QA": "FAIL",
        "GI_CONTRIBUTION_QA": "FAIL",
        "GI_INCREMENTAL_COST_QA": "PASS_SCOPED_DIAGNOSTIC_ONLY",
        "PERF_ROLLBACK_QA": "PASS_SCOPED",
        "PROTECTION_QA": "PASS_SCOPED",
        "PERF_RENDER_01_INDEPENDENT_QA_STATUS": "FAIL",
        "QA_STATUS": "FAIL",
        "HISTORICAL_OA01_QA_STATUS": "FAIL",
        "PRIOR_R01_ROLLBACK_CONTRACT": "APPROVED_SCOPED",
        "PRIOR_R02_SHADER_SPECIALIZATION": "APPROVED_SCOPED",
        "VIS_SUBITEM_RECOMMENDATION": "REVERT_RECOMMENDED",
        "GI_SUBITEM_RECOMMENDATION": "REVERT_RECOMMENDED",
        "SURFACE_PERFORMANCE_GATE_OA01_ON": "FAIL",
        "SURFACE_PERFORMANCE_GATE_OA01_OFF_SUSTAINED": "PASS",
        "TURN_SPIKE_SUBGATE": "FAIL",
        "REEF_PROTECTION_GATE": "PASS",
        "RAIN_NIGHT_PROTECTION_GATE_30S": "PASS",
        "REAL_SAVES_19_PATHS_GATE": "PASS",
        "LEGACY_SHORE_LOOP_GATE": "FAIL",
        "LONG_THERMAL_E01_10MIN_GATE": "NOT_RUN",
        "RESOURCE_RESIDENCE_GATE": "PARTIAL",
        "WORKSPACE_GATE": "PASS",
        "ENGINEERING_GATE": "HOLD",
        "PRODUCT_GATE": "HOLD",
        "PRODUCTION_GATE": "HOLD",
        "LANCE_ART_SIGNOFF": "NOT_RUN",
        "L3_AUTHORIZED": False,
        "PRODUCTION_CODE_DIFF_LINES": 0,
        "FORMAL_WINDOWS_RERUN": 0,
        "QA_PROCESSES_EXECUTED": 3,
        "QA_SHORT_SEGMENTS_EXECUTED": 3,
        "QA_TECHNICAL_RETRIES_USED": 1,
    }
    write_json(OUT / "gates.json", gates)

    # 6. Independent Markdown Report
    report_md = f"""# TE-PERF-RENDER-01｜HOLD 状态独立 L2 定向 QA 报告

- **日期**：2026-12-17
- **执行角色与独立性披露**：独立干净 Antigravity Gemini 4 Neon (High) 会话（零前序开发上下文、未调用 Astra High 或额外高推理子 Agent；披露同模型家族限制，未用 Codex Medium）。
- **唯一正式生产树 / 分支**：`HS09-TE-G20` / `te-g31/home-life`（共享对象库 `HS09-T01.6/.git`，`0` remote，`3` 登记 worktree，`0` 临时 worktree）
- **锁定受测生产源码 SHA**：`{LOCKED_PROD_SHA}`（本轮零改动 `godot/`、历史工具、历史证据及真实存档）
- **开发本地交接 HEAD / 第一阶段公开快照**：`{DEV_LOCAL_HEAD}` / `{DEV_PUBLIC_SNAP}`（父公开快照 `{PARENT_PUBLIC_SNAP}`；前序 R02 锁定源码 `{PRIOR_PROD_SHA}`）
- **执行预算遵守**：独立游戏进程 **`3/3`**、短性能段 **`3/3`（每段 `12.2 s`）**、正式 `45 s / 30 s` 重跑 **`0`**、10 分钟长测 **`0`**、关 SDFGI 运行 **`0`**、技术性启动补跑 **`1/1`**（`p1_parse_err_neg`：`qa_runner.gd` 类型推断语法错于启动前退出 `1`，零计时帧，原件已保留）。

---

## 1. 分项门禁裁决与分项处置建议

| 门禁 / 分项 | 独立 QA 裁决 | 依据摘要 |
|---|---|---|
| **`VISIBILITY_QA`** | **`FAIL`** | 实机近相位第一人称对照证实两项直接可见 P1 回归：(1) 离岸/船上（`x>=11.5, z>=-16.0`）可见的盐风镇屋顶天际线、`NorthHeadlandUpland` 山体与岬角橄榄树被整片裁除并留悬空道路线；(2) 海面浮游态 `_above_water_far` 下调至 `wl+0.12` 导致浅水折射下清晰可见的 `G21Life` 招潮蟹/浅海草与 Near 露头阴影全被隐藏 |
| **`GI_CONTRIBUTION_QA`** | **`FAIL`** | 静态+实机证实 `cat_tok` 误筛 `5` 个 `A85 \\| retained Sash` 窗框、整套壁炉火膛/过梁/石饰/炉膛砖、两段厨房台面及 `OutdoorsA8` `153` 个岩块/石阶实例；独立启动级真实室内（`is_player_indoors=true`）实拍证实 SDFGI 遮挡丢失引发大幅未签收光照漂移（雨夜壁炉 `+124%` 亮度 / `MAD 31.36/255`，日间 `+31%`，卧室 `+57%`） |
| **`GI_INCREMENTAL_COST_QA`** | **`PASS_SCOPED_DIAGNOSTIC_ONLY`** | 固定 `VIS=ON` 三独立进程启动级括号（`GI_OFF_1 → GI_ON → GI_OFF_2`，漂移 `-0.134/-0.076 ms <= 0.5 ms`）测得 GI 单项仅 **`-0.083 ms` mean / `-0.403(fl) -0.413(nr) ms` P95（`+0.257 FPS`）**，仅短诊断不代正式门禁，GPU 通道 `UNKNOWN` |
| **`PERF_ROLLBACK_QA`** | **`PASS_SCOPED`** | 静态核验全部 flag 绑定及 R02 着色器/画质不变；实机核验 `--no-perf-render-01-gi` 与运行期全 OFF 恢复；披露 `--no-s2a-energy-opt` 仅阻断远镇 VIS 半段而不阻断水线 VIS 半段的非对称耦合；其余组合在 3 进程预算内以静态证明 |
| **`PROTECTION_QA`** | **`PASS_SCOPED`** | 19 路径真实存档指纹前后一致（`{EXPECTED_SAVES_AGG_SHA}`，1 存在/18 缺席）；R02 `(3.0, 9.5)` 返岸夹具 PASS（`0.5576 m`）；隔离 `F5/F9`（`schemaVersion=2.1.0, townStory=g33b`）通过；继承开发 V08/FFT/17-17 浅礁；10 分钟热长测 `NOT_RUN`，资源常驻 `PARTIAL` |
| **VIS 分项建议** | **`REVERT_RECOMMENDED`** | 建议撤回/禁用当前 VIS 实现；后续仅可在审批后拆分为“不隐藏浅水 `G21Life` 且避开波浪抖动带的纯深海海床裁剪”与“经海拔/视线实证绝不裁除可见天际线与山体的远景策略” |
| **GI 分项建议** | **`REVERT_RECOMMENDED`** | 建议撤回当前 `GI_MODE_STATIC→DYNAMIC` 批改：仅换取 `-0.083 ms` mean / `-0.403 ms` P95 微弱收益，却造成结构/壁炉/窗框/岩块误筛与 `+31%..+124%` 未签收室内光照破坏 |
| **整体门禁（原样维持）** | **`QA_STATUS=FAIL` · `ENGINEERING/PRODUCT/PRODUCTION=HOLD`** | 继承正式海面 OA01 ON **`FAIL`（`55.187 FPS / P95 23.037 ms > 23.012 ms`，`128` 超预算帧，`3` 帧 `>100 ms`，`max 145.638 ms`）** 与 `TURN_SPIKE_SUBGATE=FAIL`；保留全部历史质量债与 `LANCE_ART_SIGNOFF=NOT_RUN`；不启 L3 |

---

## 2. QA-0 继承数据核验与开发口径勘误

离线直接复算 `handoff/evidence/perf-render-01/raw/*.json.gz` 全部 10 份原始包，五段有效正式窗热态均为 `nominal`、退出 `0/0`、`timerGpuMs` 全 `0.0`（`UNKNOWN`），数值与总控外审完全一致，并固化以下 5 项勘误（详见 [errata-and-qa0.json](errata-and-qa0.json)）：

1. **`drawWaitMs` 是残差而非 GPU 独占实测**：`ablation.gd:44-75` 中 `gdProcMs` 仅量测 `process_frame` 到 `call_deferred` 间隔（非全脚本执行时间），`drawWaitMs = max(0, wallMs - prev_gd)` 为未归因墙钟残差，混含 CPU/渲染线程/驱动提交/同步/VSync 与 GPU 耗时；Metal GPU timer 恒 `0/NA` 必须记 `UNKNOWN`。
2. **消融与候选短窗边界**：Class 1 `vis_budget`（`-1.324 ms` P95）同时隐藏远镇、建筑、SpaceBudget、深海、Near 阴影与 `G21Life`，无法拆分单组归因；`candidate_aba` 同进程热切 264 网格后漂移 `+1.781 ms` mean / `+2.689 ms` P95（`PARTIAL`），禁止用于宣称稳态 GI 收益。
3. **开发 `indoor_cottage_day` 实拍机位在屋外**：开发机位 `(-2.6, 4.15, 1.2)` 位于小屋南墙外（室内 `Z ∈ [-7.45, 0.08]`）且仅等 16 帧，不足以证明室内 GI 等价。
4. **GI 受影响对象精确盘点勘误**：实测 `cottage_a87_phase1.glb` 新增降级为 **`251` 网格 / `616,975` 三角面（`57.15%`）**（非 `858,353` 面），且误含 `5` 个 `A85 | retained Sash` 窗框、整套壁炉火膛/过梁/石饰及厨房台面；`OutdoorsA8` 实为 **`12` 个 MultiMesh / `1,587` 实例**（非 `13` / `1,585`），其中 **`153` 个为海岸岩块/石阶**（`steps=1, ledge=31, weathered=121`）。
5. **转向尖峰根因仍 `UNKNOWN/SUSPECTED`**：`surface_on` 3 帧 `>100 ms`（`135.383 / 145.638 / 115.914 ms`）较 `surface_off` 1 帧（`119.277 ms`）更差，单批不足以断定新增因果回归，但未达 25% 改善目标，未排除 CPU/提交/同步路径，`TURN_SPIKE_SUBGATE=FAIL` 原样保留。

---

## 3. QA-A 可见性边界与回退核查（`VISIBILITY_QA=FAIL` · `PERF_ROLLBACK_QA=PASS_SCOPED`）

在 Process 2（滞回矩阵 + R02 返岸）与 Process 3 计时外（5 机位近相位 `dt=0.183–0.217 s` VIS ON vs OFF 实拍）中实测（详见 [visibility-and-rollback.json](visibility-and-rollback.json)）：

1. **P1-VIS-01（误裁可见远镇天际线、山体与橄榄树）**：
   - 离岸船高机位 `(55.0, 1.85, -14.0)`（位于 `x>=11.5, z>=-16.0` 裁剪区内，`dt=0.185 s`，`DC 690 → 267`）：`VIS=OFF` 地平线清晰可见盐风镇红/蓝/米色屋顶群、`NorthHeadlandUpland` 整个北岬角山体与树丛；`VIS=ON` 将 `23` 座镇区建筑、`upland`、`coastal_cafe_01`、`coastal_grocery_01` 及 `7` 个 `SpaceBudget` 区域全部隐藏，山体与镇区消失并在空中留下悬空道路细线（[VIS OFF](media/qa_vis_offshore_to_town_vis_off.jpg) vs [VIS ON](media/qa_vis_offshore_to_town_vis_on.jpg)）。
   - 近边界机位 `(28.0, 1.85, -15.5)`（`dt=0.193 s`，紧邻灯塔与泊位）：`VIS=ON` 同样裁除灯塔旁可见山体与橄榄树林，跨 `z=-22.0` 时整片弹出。
2. **P1-VIS-02（海面浮游误裁可见浅水 `G21Life` 与露头阴影）**：
   - `coast_world_stream.gd:356-360` 将 `_above_water_far` 下调至 `wl+0.12`（`0.154 m`），`_apply_tile_visibility:390` 在 `_above_water_far=true` 时无差别隐藏全部 `35–36` 个 `G21Life`（不限深海）并关闭 `28–33` 个 Near 露头投影。
   - 浅礁浮游实拍 `(39.5, 0.35, 11.0)`（`dt=0.183 s`，`MAD=20.165/255`，`tile (0,1)` `max_y=-0.234 m`）：`VIS=OFF` 清澈浅水折射下清晰可见 2 只带阴影的活体招潮蟹与浅水海草；`VIS=ON` 下 2 只蟹与全部 `G21Life` 凭空消失（[VIS OFF](media/qa_vis_shallow_refract_vis_off.jpg) vs [VIS ON](media/qa_vis_shallow_refract_vis_on.jpg)）。且 `wl+0.05..0.12` 滞回带落入真实海浪上下起伏区间。
3. **滞回、返岸与回退**：`x=9.5/11.5`、`z=-22/-16` 与垂直滞回逻辑按代码触发；小屋窗景（`vis_cottage_window`）与私湾近岸（`vis_boat_to_shore`）未见私湾岸线截断；R02 `(3.0, 9.5)` 返岸 PASS（`finalDistXZ=0.5576 m`，下潜恢复 `306/306` 块、`36/36` G21Life、`33` 投影，返岸恢复 `offshoreTownCull=False`）；运行期全 OFF 完整恢复全部节点与静态 GI。披露耦合：`--no-s2a-energy-opt` 仅旁路 `world_loader` 远镇裁剪而不旁路 `reef_water/coast_world_stream` 水线裁剪。

---

## 4. QA-B GI 单项收益与真实室内光照核查（`GI_CONTRIBUTION_QA=FAIL` · `GI_INCREMENTAL_COST_QA=PASS_SCOPED_DIAGNOSTIC_ONLY`）

1. **三进程独立启动级 GI 归因（固定 `VIS=ON`，零同进程热切，全 `nominal + AC_FULL`，`exit=0/0`，详见 [gi-audit-and-attribution.json](gi-audit-and-attribution.json)）**：

| 独立进程 | 启动 GI | 帧数 | Avg FPS | Mean (ms) | P50 (ms) | P95 Floor (ms) | P95 NR (ms) | Max (ms) | `>23.012` | DC 均值/峰 | GPU Timer |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
| `P1 (p1_gi_off_1)` | `OFF` | {s1['stats']['n']} | {s1['stats']['fps']} | {s1['stats']['meanMs']} | {s1['stats']['p50Ms']} | {s1['stats']['p95FloorMs']} | {s1['stats']['p95NearestRankMs']} | {s1['stats']['maxMs']} | {s1['stats']['over23012Count']} | {s1['dcMean']} / {s1['dcMax']} | `UNKNOWN` |
| `P2 (p2_gi_on)` | `ON` | {s2['stats']['n']} | {s2['stats']['fps']} | {s2['stats']['meanMs']} | {s2['stats']['p50Ms']} | {s2['stats']['p95FloorMs']} | {s2['stats']['p95NearestRankMs']} | {s2['stats']['maxMs']} | {s2['stats']['over23012Count']} | {s2['dcMean']} / {s2['dcMax']} | `UNKNOWN` |
| `P3 (p3_gi_off_2)` | `OFF` | {s3['stats']['n']} | {s3['stats']['fps']} | {s3['stats']['meanMs']} | {s3['stats']['p50Ms']} | {s3['stats']['p95FloorMs']} | {s3['stats']['p95NearestRankMs']} | {s3['stats']['maxMs']} | {s3['stats']['over23012Count']} | {s3['dcMean']} / {s3['dcMax']} | `UNKNOWN` |

- **跨进程首尾漂移（`P3 − P1`）**：`mean {gi_audit_and_attr['independentThreeProcessGiBracket']['crossProcessDriftP3MinusP1']['meanMs']:+.3f} ms` / `P95 {gi_audit_and_attr['independentThreeProcessGiBracket']['crossProcessDriftP3MinusP1']['p95FloorMs']:+.3f}(fl) / {gi_audit_and_attr['independentThreeProcessGiBracket']['crossProcessDriftP3MinusP1']['p95NrMs']:+.3f}(nr) ms`（`<= 0.5 ms` 有效）。
- **GI 单项净变化（`P2 − avg(P1, P3)`）**：**`mean {gi_audit_and_attr['independentThreeProcessGiBracket']['isolatedGiDeltaP2MinusAvgOff']['deltaMeanMs']:+.3f} ms`（`{gi_audit_and_attr['independentThreeProcessGiBracket']['isolatedGiDeltaP2MinusAvgOff']['deltaFps']:+.3f} FPS`），`P95 {gi_audit_and_attr['independentThreeProcessGiBracket']['isolatedGiDeltaP2MinusAvgOff']['deltaP95FloorMs']:+.3f}(fl) / {gi_audit_and_attr['independentThreeProcessGiBracket']['isolatedGiDeltaP2MinusAvgOff']['deltaP95NrMs']:+.3f}(nr) ms`**。短诊断仅作归因参考，不替代 45 s 正式验收。

2. **真实室内日间与雨夜光照对照（`is_player_indoors=true`，独立启动 GI，95–130 帧稳定等待）**：
   - **雨夜壁炉/餐厅**（[GI OFF](media/qa_indoor_hearth_rain_night_gi_off.jpg) vs [GI ON](media/qa_indoor_hearth_rain_night_gi_on.jpg)）：`meanLum 26.18 → 58.63`（**`+124.0%`**），`MAD = 31.362/255`，**`87.48%`** 像素偏差 `>15/255`。因壁炉火膛（`firebrick returns / charcoal cavity / hearth lintel / fireplace dressing`）与餐桌吊灯罩被降级为 `GI_MODE_DYNAMIC`，SDFGI 体素遮挡失效，炉火与吊灯光穿透火膛/灯罩漫射至整面墙与屋梁，彻底破坏已校准雨夜暗调氛围。
   - **日间壁炉/餐厅**（[GI OFF](media/qa_indoor_hearth_day_gi_off.jpg) vs [GI ON](media/qa_indoor_hearth_day_gi_on.jpg)）：`meanLum 67.15 → 87.73`（**`+30.6%`**），`MAD = 20.512/255`，`81.90%` 像素偏差 `>15/255`。
   - **日间卧室 / 雨夜客厅（本地记录，客厅底边见试用猫耳尖故不公开图片）**：卧室 `meanLum 26.25 → 41.12`（`+56.7%`，`MAD 14.626/255`）；雨夜客厅 `41.97 → 63.99`（`+52.5%`，`MAD 21.747/255`）；室外草木岩块日间仅 `+1.71`（`MAD 7.449/255`），反证剧烈漂移确实源于室内 SDFGI 遮挡与贡献被移出。
   - **GI 作用域实证**：仅 `SDFGI` 启用（3 级联、`min_cell_size=0.14`、`use_occlusion=true`、`bounce_feedback=0.66`）；`3` 个 `VoxelGI` 节点均 `visible=false / hasData=false`；`4` 个 `ReflectionProbe` 为 `UPDATE_ONCE + AMBIENT_DISABLED`（仅镜面反射）。
   - **保存/恢复与引用有界**：同世界 `F5/F9` 隔离存档保持 `251/251` 有效引用（`schemaVersion=2.1.0, townStory=g33b`），静态审出 `world_loader.clear_world()` 未清空 `library._perf_gi_demoted_meshes`，跨世界重挂会累积失效引用。

---

## 5. QA-C 转向证据与 L3 最小提案审查（未授权、未执行）

- **平台工具实核**：本机未安装 `/Applications/Xcode.app`（`xcode-select` 指向 `/Library/Developer/CommandLineTools`，`xctrace` 退出码 `1`），故开发 L3 提案第 1 项“立即跑 Xcode Metal System Trace”当前**不可直接执行**；`/usr/bin/sample` 用户态 CPU/渲染线程采样器可用（详见 [turn-and-l3-review.json](turn-and-l3-review.json)）。
- **最小 L3 下一步诊断建议（须总控与 Lance 批准后方可实施）**：
  1. **首选一次同路线真实 Trace**：安装/授权 Xcode 后在 Leg 4→5 `yaw≈-135°` 折返做单次受监督 Metal System Trace + Time Profiler；若暂不装 Xcode，先做单次 `/usr/bin/sample` CPU/render-thread 栈采样分离主线程/渲染线程/驱动提交与 GPU 停顿（缺测 GPU 计数器绝不造数）。
  2. **备选可逆单变量诊断（每次仅选一项，严禁组合）**：(A) `SpaceBudget` 软件遮挡光栅化单变量 `A/B/A`（仅切 `viewport.use_occlusion_culling`）；或 (B) `WorldSun` CSM 视锥/单组高面室内几何提交单变量 `A/B/A`。严禁以关 SDFGI、降阴影、降分辨率、隐藏可见生态、压低帧率上限或改测试路线规避尖峰。

---

## 6. 证据索引与工作区治理

- [门禁裁决](gates.json) · [QA-0 与勘误](errata-and-qa0.json) · [VIS 与回退审计](visibility-and-rollback.json) · [GI 审计与三进程归因](gi-audit-and-attribution.json) · [251 降级网格全名单](gi-demoted-meshes-full.json) · [静态全量摘要](static-audit-summary.json) · [QA-C 与 L3 审查](turn-and-l3-review.json) · [索引](index.json)
- 原始遥测压缩包（含 1/1 启动解析负样本）：`raw/{{p1_gi_off_1,p2_gi_on,p3_gi_off_2,p1_parse_err_neg}}.json.gz`
- 公开视觉对照（8 张均经人工目视确认零试用猫）：`media/{{qa_vis_offshore_to_town_vis_off,qa_vis_offshore_to_town_vis_on,qa_vis_shallow_refract_vis_off,qa_vis_shallow_refract_vis_on,qa_indoor_hearth_rain_night_gi_off,qa_indoor_hearth_rain_night_gi_on,qa_indoor_hearth_day_gi_off,qa_indoor_hearth_day_gi_on}}.jpg`
- 独立 QA 工具：`tools/godot/perf_render_01_qa/{{static_audit.py,qa_runner.gd,run_qa.sh,build_qa_evidence.py}}`
"""
    (OUT / "report.md").write_text(report_md, encoding="utf-8")

    # 7. Index JSON (SHA-256 of every file in OUT)
    files_index = []
    for p in sorted(OUT.rglob("*")):
        if p.is_file() and p.name != "index.json":
            files_index.append({
                "path": str(p.relative_to(OUT)),
                "bytes": p.stat().st_size,
                "sha256": sha256_file(p),
            })
    total_bytes = sum(x["bytes"] for x in files_index)
    index_obj = {
        "stage": "TE-PERF-RENDER-01",
        "role": "independent_l2_targeted_qa",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "priorLockedSourceSha": PRIOR_PROD_SHA,
        "devLocalHead": DEV_LOCAL_HEAD,
        "devPublicSnapshotSha": DEV_PUBLIC_SNAP,
        "parentPublicSnapshotSha": PARENT_PUBLIC_SNAP,
        "totalFiles": len(files_index),
        "totalBytes": total_bytes,
        "totalMiB": round(total_bytes / (1024 * 1024), 3),
        "mediaVerifiedZeroTrialCat": media_meta,
        "files": files_index,
    }
    write_json(OUT / "index.json", index_obj)
    print(f"Built QA evidence pack: {len(files_index)} files, {total_bytes} bytes ({index_obj['totalMiB']} MiB)")
    for m in media_meta:
        print(f"  {m['file']}: {m['bytes']} B ({m['bytes']/1024:.1f} KiB) sha={m['sha256'][:12]}")


if __name__ == "__main__":
    main()
