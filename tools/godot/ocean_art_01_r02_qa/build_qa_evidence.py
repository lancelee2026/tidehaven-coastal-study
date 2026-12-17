#!/usr/bin/env python3
"""Build TE-OCEAN-ART-01-R02 HOLD Independent Targeted QA (L2) evidence pack
strictly offline from final raw run outputs and independent static audit.
"""
from __future__ import annotations

import gzip
import hashlib
import json
import math
import pathlib
import subprocess
import numpy as np
from PIL import Image

REPO = pathlib.Path("/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20")
OUT = REPO / "handoff/evidence/ocean-art-01-r02-qa"
RAW_OUT = OUT / "raw"
MEDIA_OUT = OUT / "media"

LOCKED_PROD_SHA = "1f0ebac9226e87ed2738f9582195a9c8bff5e37c"
DEV_LOCAL_HEAD = "8d008215177f723fa3d00924835a9e2dfc57459b"
DEV_PUBLIC_SNAP = "2d45f4b4ee10abee29304116a13648866d8b7f4f"
PARENT_PUBLIC_SNAP = "27aaccfdc82ae13ac45baffdbac698270d8caa24"
R01_PROD_SHA = "26b08b63a9db1f0c3e27241d77d334912c94aa9d"
HIST_LOCAL_SHA = "8848c1f22a7bd1fa1d2f4b584a629fd587a4a5cf"
HIST_PUBLIC_SHA = "0296d6c20f1ddc6149a0e090f701776409ab3262"
EXPECTED_SAVES_AGG_SHA = "1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412"

RUNS = {
    "qa_b_cnc": pathlib.Path("/tmp/oa01-r02-qa-b-cnc.U8lMwRio"),
    "qa_c_on": pathlib.Path("/tmp/oa01-r02-qa-c-on.YuotAxTA"),
    "qa_c_off": pathlib.Path("/tmp/oa01-r02-qa-c-off.dMEDCtcQ"),
}
SAVES_BEFORE = pathlib.Path("/tmp/oa01-r02-qa-saves-before.mXI9LE")
SAVES_AFTER = pathlib.Path("/tmp/oa01-r02-qa-saves-after.ZNBCVj")


def sha256_bytes(b: bytes) -> str:
    return hashlib.sha256(b).hexdigest()


def sha256_file(p: pathlib.Path) -> str:
    return sha256_bytes(p.read_bytes())


def load_json(p: pathlib.Path) -> dict:
    return json.loads(p.read_text(encoding="utf-8"))


def write_json(p: pathlib.Path, obj: dict) -> None:
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(json.dumps(obj, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def write_gz(src: pathlib.Path, dst: pathlib.Path) -> dict:
    dst.parent.mkdir(parents=True, exist_ok=True)
    raw = src.read_bytes()
    with open(dst, "wb") as raw_f:
        with gzip.GzipFile(filename="", mode="wb", fileobj=raw_f, compresslevel=9, mtime=0) as f:
            f.write(raw)
    return {
        "file": str(dst.relative_to(OUT)),
        "rawBytes": len(raw),
        "gzBytes": dst.stat().st_size,
        "rawSha256": sha256_bytes(raw),
        "gzSha256": sha256_file(dst),
    }


def pct_fl(xs: list[float], p: float) -> float:
    s = sorted(xs)
    return float(s[min(len(s) - 1, int(math.floor(len(s) * p)))])


def pct_nr(xs: list[float], p: float) -> float:
    s = sorted(xs)
    return float(s[min(len(s) - 1, max(0, int(math.ceil(len(s) * p)) - 1))])


def score_window(w: dict) -> dict:
    xs = [float(x) for x in w["rawFrameMs"]]
    n = len(xs)
    tot = sum(xs)
    fps = n / (tot / 1000.0)
    return {
        "label": w.get("label", w.get("name")),
        "frames": n,
        "measuredSecs": round(float(w.get("secs", tot / 1000.0)), 3),
        "fps": round(fps, 3),
        "meanMs": round(tot / n, 3),
        "p50Ms": round(pct_fl(xs, 0.50), 3),
        "p95FloorMs": round(pct_fl(xs, 0.95), 3),
        "p95NearestRankMs": round(pct_nr(xs, 0.95), 3),
        "p99FloorMs": round(pct_fl(xs, 0.99), 3),
        "p99NearestRankMs": round(pct_nr(xs, 0.99), 3),
        "maxMs": round(max(xs), 3),
        "over23_012Ms": sum(1 for x in xs if x > 23.012),
        "over33_333Ms": sum(1 for x in xs if x > 33.333),
        "over50Ms": sum(1 for x in xs if x > 50.0),
        "over100Ms": sum(1 for x in xs if x > 100.0),
    }


def summarize_host(host: dict) -> dict:
    samples = host.get("samples", [])
    states = [str(s.get("thermalState", "unknown")) for s in samples]
    powers = sorted(set(str(s.get("powerSource", s.get("powerMode", "unknown"))) for s in samples))
    warns = [bool(s.get("pmsetThermWarn", False)) for s in samples]
    smc_vals = [float(s["smcWallW"]) for s in samples if isinstance(s.get("smcWallW"), (int, float))]
    return {
        "sampleCount": len(samples),
        "thermalStates": sorted(set(states)),
        "allNominal": (len(states) > 0 and all(s == "nominal" for s in states)),
        "powerModes": powers,
        "anyThermWarn": any(warns),
        "smcWallWRange": [round(min(smc_vals), 3), round(max(smc_vals), 3)] if smc_vals else None,
        "smcWallWNote": "Whole-system SMC wall power, NOT game-exclusive wattage.",
    }


def main() -> int:
    RAW_OUT.mkdir(parents=True, exist_ok=True)
    MEDIA_OUT.mkdir(parents=True, exist_ok=True)

    # 1. Archive raw run/host/supervisor files as deterministic gzip
    raw_archives = {}
    run_records = []
    for key, rdir in RUNS.items():
        for kind in ["run", "host", "supervisor"]:
            src = rdir / f"{kind}.json"
            dst = RAW_OUT / f"{key}_{kind}.json.gz"
            raw_archives[f"{key}_{kind}"] = write_gz(src, dst)
        sup = load_json(rdir / "supervisor.json")
        run = load_json(rdir / "run.json")
        run_records.append({
            "id": key,
            "tmpDir": str(rdir),
            "gamePid": sup.get("gamePid"),
            "gameBirth": sup.get("gameBirth"),
            "gameExit": sup.get("gameExit"),
            "loggerPid": sup.get("loggerPid"),
            "loggerExit": sup.get("loggerExit"),
            "stop": sup.get("stop"),
            "windows": len(run.get("windows", [])),
            "shaderResourcePath": run.get("manifest", {}).get("shaderResourcePath"),
            "note": (
                "Functional OFF binding, cross-variant ON->OFF isolated save F9/F5/F9, and (3.0,9.5) shore-loop ALL verified; gameExit=1 arose solely from QA script checking schema/story keys instead of slot.json's actual schemaVersion/townStory keys (verified offline as schemaVersion=2.1.0, townStory=g33b). Original exit=1 retained honestly with zero rerun."
                if key == "qa_c_off"
                else "Clean exit=0, loggerExit=0, all checks true."
            ),
        })

    # 2. QA-B cnc-attribution.json
    b_run = load_json(RUNS["qa_b_cnc"] / "run.json")
    b_host = load_json(RUNS["qa_b_cnc"] / "host.json")
    b_sup = load_json(RUNS["qa_b_cnc"] / "supervisor.json")
    w_stats = [score_window(w) for w in b_run["windows"]]
    c1, n_seg, c2 = w_stats
    avg_fps = 0.5 * (c1["fps"] + c2["fps"])
    avg_mean = 0.5 * (c1["meanMs"] + c2["meanMs"])
    avg_p95_fl = 0.5 * (c1["p95FloorMs"] + c2["p95FloorMs"])
    avg_p95_nr = 0.5 * (c1["p95NearestRankMs"] + c2["p95NearestRankMs"])
    drift_mean = c2["meanMs"] - c1["meanMs"]
    drift_p95_fl = c2["p95FloorMs"] - c1["p95FloorMs"]
    drift_p95_nr = c2["p95NearestRankMs"] - c1["p95NearestRankMs"]
    d_mean = n_seg["meanMs"] - avg_mean
    d_p95_fl = n_seg["p95FloorMs"] - avg_p95_fl
    d_p95_nr = n_seg["p95NearestRankMs"] - avg_p95_nr

    seg_meta = []
    for seg in b_run.get("qaSegments", []):
        gpu_buf = seg.get("timerGpuMs", [])
        cpu_buf = seg.get("timerCpuMs", [])
        seg_meta.append({
            "label": seg["label"],
            "tag": seg["tag"],
            "binding": seg["binding"],
            "warmup": {
                "targetSec": seg["warmup"]["targetSec"],
                "frameCount": seg["warmup"]["frameCount"],
                "maxMs": seg["warmup"]["maxMs"],
            },
            "before": {
                "eye": seg["before"]["eye"],
                "look": seg["before"]["look"],
                "weather": seg["before"]["weather"],
                "chunkActive": seg["before"]["chunkActive"],
                "chunkVisible": seg["before"]["chunkVisible"],
                "chunkLoads": seg["before"]["chunkLoads"],
                "chunkReleases": seg["before"]["chunkReleases"],
                "surfaceClock": seg["before"]["surfaceClock"],
                "counters": seg["before"]["counters"],
            },
            "after": {
                "chunkActive": seg["after"]["chunkActive"],
                "chunkVisible": seg["after"]["chunkVisible"],
                "chunkLoads": seg["after"]["chunkLoads"],
                "chunkReleases": seg["after"]["chunkReleases"],
                "surfaceClock": seg["after"]["surfaceClock"],
                "counters": seg["after"]["counters"],
            },
            "fftDelta": seg["fftDelta"],
            "cpuTimerP95Ms": round(pct_fl(cpu_buf, 0.95), 3) if cpu_buf else None,
            "gpuTimerMaxMs": round(max(gpu_buf), 3) if gpu_buf else None,
        })

    cnc_out = {
        "task": "TE-OCEAN-ART-01-R02",
        "phase": "HOLD_INDEPENDENT_TARGETED_QA_L2",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "referenceR01SourceSha": R01_PROD_SHA,
        "vantage": b_run["vantage"],
        "renderConfig": {
            "hardware": "Apple M4 (Apple9), Metal 4.0 Forward+",
            "outputResolution": b_run["manifest"]["outputResolution"],
            "internalRenderResolution": b_run["manifest"]["internalRenderResolution"],
            "quality": "medium",
            "upsampling": "fsr2-77",
            "vsyncCap60": True,
        },
        "supervisor": b_sup,
        "host": summarize_host(b_host),
        "liveStartupBindingOn": b_run["liveStartupBindingOn"],
        "postWindowWeatherUniformAudit": b_run["postWindowWeatherUniformAudit"],
        "checks": b_run["checks"],
        "segments": w_stats,
        "segmentRuntimeMetadata": seg_meta,
        "attribution": {
            "driftC2MinusC1": {
                "meanMs": round(drift_mean, 3),
                "p95FloorMs": round(drift_p95_fl, 3),
                "p95NearestRankMs": round(drift_p95_nr, 3),
                "within0500MsThreshold": (abs(drift_mean) <= 0.5 and abs(drift_p95_fl) <= 0.5 and abs(drift_p95_nr) <= 0.5),
            },
            "nMinusAvgC1C2": {
                "fpsDelta": round(n_seg["fps"] - avg_fps, 3),
                "meanMs": round(d_mean, 3),
                "p95FloorMs": round(d_p95_fl, 3),
                "p95NearestRankMs": round(d_p95_nr, 3),
                "meetsGainThreshold0800Ms": ((d_mean <= -0.800 and d_p95_nr <= 0.200) or (d_p95_nr <= -0.800 and d_mean <= 0.200)),
                "bothMeanAndP95Exceed0800Ms": (d_mean <= -0.800 and d_p95_fl <= -0.800 and d_p95_nr <= -0.800),
            },
            "devR1Comparison": {
                "devC1MeanMs": 19.873,
                "devNMeanMs": 19.195,
                "devC2MeanMs": 19.949,
                "devDeltaMeanMs": -0.716,
                "devDeltaP95FloorMs": -0.843,
                "devDeltaP95NrMs": -0.841,
                "sessionBaselineShiftNote": "Absolute V01 frame time in this QA session (~21.10 ms C1/C2, ~20.24 ms N) is ~1.1 ms higher than dev R1 (~19.91 ms C1/C2, ~19.20 ms N), reflecting cross-session host/sea-clock/wildlife variance and confirming why short windows cannot replace formal absolute gates.",
            },
        },
        "honestDisclosures": {
            "seaClockAndWildlifeFrozen": False,
            "metalPassGpuTiming": "UNKNOWN (Godot 4.7.2 Metal viewport_get_measured_render_time_gpu returns 0.0 across all segments)",
            "replacesFormal45sGate": False,
            "liftsHold": False,
        },
        "inheritedFormalPerformanceFromDev": {
            "sourceEvidence": "handoff/evidence/ocean-art-01-r02/performance.json (recomputed independently from raw/*.json.gz in static-and-optical-audit.json)",
            "surfaceOn45s": {"fps": 53.058, "p95Ms": 24.455, "over23_012": 206, "maxMs": 139.758, "gate": "FAIL", "shortfallMs": 1.443},
            "surfaceOff45s": {"fps": 55.550, "p95Ms": 23.375, "over23_012": 159, "maxMs": 129.105, "gate": "FAIL", "shortfallMs": 0.363},
            "reefOn30s": {"fps": 59.837, "p95Ms": 19.913, "over23_012": 6, "maxMs": 55.439, "gate": "PASS_SCOPED_DEV_INHERITED"},
            "reefOff30s": {"fps": 59.999, "p95Ms": 19.864, "over23_012": 2, "maxMs": 29.085, "gate": "PASS_SCOPED_DEV_INHERITED"},
            "v09On15sDiagnostic": {"fps": 51.873, "p95Ms": 20.677, "gate": "PASS_DIAGNOSTIC_ONLY_NOT_E01"},
        },
    }
    write_json(OUT / "cnc-attribution.json", cnc_out)

    # 3. QA-C visual-fixture-save.json
    c_on_run = load_json(RUNS["qa_c_on"] / "run.json")
    c_on_host = load_json(RUNS["qa_c_on"] / "host.json")
    c_on_sup = load_json(RUNS["qa_c_on"] / "supervisor.json")
    c_off_run = load_json(RUNS["qa_c_off"] / "run.json")
    c_off_host = load_json(RUNS["qa_c_off"] / "host.json")
    c_off_sup = load_json(RUNS["qa_c_off"] / "supervisor.json")

    visual_summary = {}
    for vid, pair in c_on_run.get("visualPairs", {}).items():
        r2, r1 = pair["r02_on"], pair["r01_on"]
        dt = abs(float(r1["clock"]) - float(r2["clock"]))
        im2 = np.asarray(Image.open(RUNS["qa_c_on"] / r2["photo"]).convert("RGB"), dtype=np.float32)
        im1 = np.asarray(Image.open(RUNS["qa_c_on"] / r1["photo"]).convert("RGB"), dtype=np.float32)
        diff = np.abs(im2 - im1)
        visual_summary[vid] = {
            "weather": r2["weather"],
            "r02Clock": r2["clock"],
            "r01Clock": r1["clock"],
            "deltaClockSec": round(dt, 3),
            "madRgb255": round(float(diff.mean()), 3),
            "p95AbsDiff255": round(float(np.percentile(diff, 95)), 1),
            "r02DrawCalls": r2["counters"]["drawCalls"],
            "r01DrawCalls": r1["counters"]["drawCalls"],
            "r02WaterBlend": r2["waterBlend"],
            "r01WaterBlend": r1["waterBlend"],
            "r02UnderwaterEnvStrict": r2["underwaterEnvStrict"],
            "r01UnderwaterEnvStrict": r1["underwaterEnvStrict"],
            "r02A01ArtWeight": r2["a01ArtWeight"],
            "r02Storm": r2["storm"],
            "r02Sunlight": r2["sunlight"],
            "actualPlayerCamera": bool(r2["actualPlayerCamera"] and r1["actualPlayerCamera"]),
        }

    on_slot_json = load_json(RUNS["qa_c_on"] / "slot.json")
    off_slot_json = load_json(RUNS["qa_c_off"] / "slot.json")

    saves_before_sha = sha256_file(SAVES_BEFORE)
    saves_after_sha = sha256_file(SAVES_AFTER)
    assert saves_before_sha == EXPECTED_SAVES_AGG_SHA and saves_after_sha == EXPECTED_SAVES_AGG_SHA

    pub_media = {}
    for fname in ["V01_surface_day_qa_r02_vs_r01_on.jpg", "V05_seabed_up_day_qa_r02_vs_r01_on.jpg"]:
        p = MEDIA_OUT / fname
        pub_media[fname] = {"file": f"media/{fname}", "bytes": p.stat().st_size, "sha256": sha256_file(p)}

    vfs_out = {
        "task": "TE-OCEAN-ART-01-R02",
        "phase": "HOLD_INDEPENDENT_TARGETED_QA_L2",
        "tightPhaseVisualVerification": {
            "sourceRun": "qa_c_on",
            "cameraClassification": "REAL_PLAYER_CAMERA_DIAGNOSTIC_VANTAGE",
            "phaseDisclosure": "Live sea clock, FFT wave phase, clouds, and fish are NOT frozen; switching interval reduced from dev's ~8.3s (interleaved clip) to 0.059-0.092s. Pixel identity is NOT claimed; visual structure equivalence across V01/V05 and boundary vantages (V06 waterline, overcast transition, V07 shore foam, V08 hull collar) is verified without visible shader regression. Overall art sign-off remains LANCE_ART_SIGNOFF=NOT_RUN.",
            "v05DevDiscrepancyResolved": {
                "devV05DeltaClockSec": 8.284,
                "devV05MadRgb255": 39.524,
                "qaV05DeltaClockSec": visual_summary["V05_seabed_up_day"]["deltaClockSec"],
                "qaV05MadRgb255": visual_summary["V05_seabed_up_day"]["madRgb255"],
                "conclusion": "Dev's 39.524/255 V05 color/brightness disparity was caused by the 8.284s interleaved clip changing overhead FFT wave/Snell's window phase, NOT an R02 ON shader defect.",
            },
            "trialCatInPublicMedia": False,
            "publicRepresentativeMediaMax2": pub_media,
            "vantages": visual_summary,
        },
        "fixedFixtureShoreLoop": {
            "legacyShoreLoopStatus": "FAIL (preserved unchanged; (4.5, 2.2) rock/shallow mismatch retained)",
            "routeScopeNote": "R02 private fixture (3.0, 9.5) uses walkInSec=8.5s (vs legacy 5.0s) as geometry adaptation; keeps original -1.35m dive target, 0.65m return radius, 14.0s timeout, native input, and zero mid-route teleport. Evaluated as scoped fixture verification, NOT equivalence proof for legacy route.",
            "afterDownModeTimingArtifactNote": "In both dev r2_r3_protect.gd and qa_c_on/off.gd, afterDownMode/afterRiseMode in shoreLoopResult read pilot.water_mode at dict construction time (after return to LAND=0); actual submerged/surface states were enforced live inside _descend() (WaterMode.SUBMERGED=2, y<=-1.35) and _rise() (checks.nativeSurface=true, WaterMode.SURFACE_SWIM=1).",
            "on": {
                "supervisor": c_on_sup,
                "host": summarize_host(c_on_host),
                "precheck": c_on_run["shoreFixturePrecheck"],
                "result": c_on_run["shoreLoopResult"],
                "pass": bool(c_on_run["checks"]["shoreLoopR02Fixture"] and c_on_run["checks"]["shoreFixturePrecheck"]),
            },
            "off": {
                "supervisor": c_off_sup,
                "host": summarize_host(c_off_host),
                "liveStartupBindingOff": c_off_run["liveStartupBindingOff"],
                "precheck": c_off_run["shoreFixturePrecheck"],
                "result": c_off_run["shoreLoopResult"],
                "pass": bool(c_off_run["checks"]["shoreLoopR02Fixture"] and c_off_run["checks"]["shoreFixturePrecheck"]),
            },
        },
        "isolatedSaveAndCrossVariantCompatibility": {
            "onNativeReefAndSave": {
                "sourceRun": "qa_c_on",
                "gameExit": c_on_sup["gameExit"],
                "loggerExit": c_on_sup["loggerExit"],
                "checks": {k: c_on_run["checks"][k] for k in ["nativeDiveReef", "reefReady", "torch", "observedButterfly", "nativeAbalone", "nativeConch", "nativeJournal", "nativeIsolatedF5F9", "boatPreserved"]},
                "isolatedNestedChecks": c_on_run["isolated"]["checks"],
                "inventory": c_on_run["isolated"]["inventory"],
                "observed": c_on_run["isolated"]["observed"],
                "slotSchemaVersion": on_slot_json.get("schemaVersion"),
                "slotTownStory": on_slot_json.get("townStory"),
                "slotDiveJournal": on_slot_json.get("diveJournal"),
                "slotTopLevelKeyCount": len(on_slot_json.keys()),
            },
            "offLoadOfOnWrittenSlot": {
                "sourceRun": "qa_c_off",
                "gameExit": c_off_sup["gameExit"],
                "loggerExit": c_off_sup["loggerExit"],
                "exit1CauseDisclosure": "qa_c_off.gd checked staged_state.get('schema') and .get('story') instead of the actual JSON keys 'schemaVersion' and 'townStory', causing two QA boolean assertions to evaluate false (gameExit=1). All functional runtime assertions passed live, and offline inspection of both isolated slot.json files verified schemaVersion='2.1.0', townStory='g33b', diveJournal='g34c'. Original exit=1 retained without rerun.",
                "liveCrossSaveTelemetry": c_off_run["crossVariantIsolatedSave"],
                "offlineVerifiedOffRoundtripSlotMeta": {
                    "schemaVersion": off_slot_json.get("schemaVersion"),
                    "townStory": off_slot_json.get("townStory"),
                    "diveJournal": off_slot_json.get("diveJournal"),
                    "topLevelKeyCount": len(off_slot_json.keys()),
                    "topLevelKeysIdenticalToOnSlot": (sorted(on_slot_json.keys()) == sorted(off_slot_json.keys())),
                },
                "functionalVerdict": "PASS_SCOPED",
            },
            "realSaves19Paths": {
                "pathCount": 19,
                "presentCount": 1,
                "absentCount": 18,
                "beforeAggregateSha256": saves_before_sha,
                "afterAggregateSha256": saves_after_sha,
                "byteIdenticalBeforeAfter": (saves_before_sha == saves_after_sha == EXPECTED_SAVES_AGG_SHA),
                "perFileHashesOrContentsPublished": False,
            },
        },
        "inheritedProtectionNotRerunInQa": {
            "g34cOffCleanProbe": "Inherited PASS from dev g34c_off (outer-off, gameExit=0, loggerExit=0, coastal_ocean.gdshader, s2b=1, oa01=0, la02/03=false) + static main.gd/world_loader.gd audit.",
            "v06WaterlineCrossings3of3": "Inherited PASS_SCOPED from dev protect_on (3/3 subBlend=1.0 -> surfBlend=0.0).",
            "v08BoatLifecycle1386m": "Inherited PASS_SCOPED from dev protect_on (13.86m sail, dryHullActive=true, reboardedSameHull=true); QA independently verified V08 hull collar visuals and boat snapshot preservation across ON->OFF save/load.",
            "fftPauseResume": "Inherited PASS_SCOPED from dev protect_on (away delta=0, sea resume delta=+63, 128x128 2 cascades 30Hz).",
            "la01La02La03AndCat": "QA independently confirmed liveStartupBindingOff (lifeArt02=true, lifeArt03=true, catG30Active=true, catClips=51) and native reef abalone/conch/butterfly under ON.",
        },
    }
    write_json(OUT / "visual-fixture-save.json", vfs_out)

    # 4. gates.json
    gates = {
        "task": "TE-OCEAN-ART-01-R02",
        "phase": "HOLD_INDEPENDENT_TARGETED_QA_L2",
        "date": "2026-12-17",
        "independenceDisclosure": {
            "sessionType": "Clean independent Antigravity Gemini 4 Neon (High) session with zero prior development context; no Astra High or extra high-reasoning subagents invoked.",
            "modelIndependenceBoundary": "Codex Medium was not used; same-vendor model family boundary explicitly disclosed per Section 0.",
            "productionCodeDiffLines": 0,
            "formalWindowsRerun": 0,
            "technicalRetriesUsed": 0,
            "performanceRetriesUsed": 0,
        },
        "anchors": {
            "lockedProductionSourceSha": LOCKED_PROD_SHA,
            "devLocalHead": DEV_LOCAL_HEAD,
            "firstPublicDevSnapshot": DEV_PUBLIC_SNAP,
            "parentPublicSnapshot": PARENT_PUBLIC_SNAP,
            "priorR01ProductionSourceSha": R01_PROD_SHA,
            "historicalLocalBaseline": HIST_LOCAL_SHA,
            "historicalPublicBaseline": HIST_PUBLIC_SHA,
        },
        "gates": {
            "VARIANT_SPECIALIZATION_QA": "PASS_SCOPED",
            "ROLLBACK_EQUIVALENCE_QA": "PASS_SCOPED",
            "ON_OPTICAL_BOUNDARY_QA": "PASS_SCOPED",
            "CNC_SHORT_ATTRIBUTION_QA": "PASS_SCOPED_DIAGNOSTIC_ONLY",
            "VISUAL_BOUNDARY_QA": "PASS_SCOPED",
            "FIXED_FIXTURE_SHORE_LOOP_QA": "PASS_SCOPED",
            "CROSS_VARIANT_ISOLATED_SAVE_QA": "PASS_SCOPED",
            "G34C_OFF_CASCADE_QA": "PASS_SCOPED",
            "LEGACY_SHORE_LOOP_GATE": "FAIL",
            "SURFACE_PERFORMANCE_GATE": "FAIL",
            "REEF_PERFORMANCE_GATE": "PASS_SCOPED",
            "V09_RISK_SCREEN_15S": "PASS_DIAGNOSTIC_ONLY",
            "RESOURCE_RESIDENCE_GATE": "PARTIAL",
            "WORKSPACE_GATE": "PASS",
            "QA_LEVEL": "L2",
            "R02_VARIANT_SUBITEM_QA_STATUS": "PASS_SCOPED",
            "QA_STATUS": "FAIL",
            "PRIOR_OA01_QA_STATUS": "FAIL",
            "R01_ROLLBACK_SUBITEM_STATUS": "APPROVED_SCOPED",
            "ENGINEERING_GATE": "HOLD",
            "PRODUCT_GATE": "HOLD",
            "PRODUCTION_GATE": "HOLD",
            "LANCE_ART_SIGNOFF": "NOT_RUN",
        },
        "holdReasons": [
            "Absolute 45s formal surface performance remains FAIL for both R02 ON (53.058 FPS / P95 24.455 ms, +1.443 ms over 23.012 ms, 206 frames over budget) and R02 OFF (55.550 FPS / P95 23.375 ms, +0.363 ms over 23.012 ms, 159 frames over budget), with shared >100 ms Leg-5 turn spikes (RENDER-JITTER-01 P0).",
            "Short C1/N/C2 ON diagnostic gain (-0.862 ms mean / -1.178 ms P95 in QA; -0.716 / -0.841 ms in dev) confirms real variant efficiency improvement but NEVER substitutes for formal absolute gates or lifts HOLD.",
            "Prior OA01 QA_STATUS=FAIL, LEGACY_SHORE_LOOP_GATE=FAIL, commercial cat asset license P0 (G30-GTM-COMMERCIAL-CAT-LICENSE), and all historical technical/art/thermal/resource debts remain open.",
        ],
        "retainedDebtAndBlockers": [
            "PRIOR_OA01_QA_STATUS=FAIL",
            "LEGACY_SHORE_LOOP_GATE=FAIL",
            "SURFACE_PERFORMANCE_GATE=FAIL",
            "RENDER-JITTER-01 (P0, OPEN)",
            "PERF-THERMAL-01 (OPEN)",
            "ENG-12 (Texture RID / ObjectDB exit warnings, OPEN; observed 7 Texture RIDs / 5 ObjectDB instances in QA runs)",
            "SEA-01-LIFECYCLE-EQUIV (OPEN)",
            "OUT-05 / REEF-OPTICS / OP-11 / OP-14 / OP-16 / OP-17 / OP-25 (OPEN)",
            "G30-GTM-COMMERCIAL-CAT-LICENSE (P0 commercial release blocker, OPEN)",
        ],
        "recommendation": "Retain 1f0ebac9 compile-time variant specialization as a verified scoped optimization under HOLD, and transition to bounded public surface performance governance (RENDER-JITTER-01 P0 & shared surface frame budget) upon R&D control review and Lance approval. Do NOT auto-start R03, PERF, OA02, or CAT-ART.",
        "authorizedNextStage": False,
    }
    write_json(OUT / "gates.json", gates)

    # 5. index.json (indexes every file under handoff/evidence/ocean-art-01-r02-qa including report.md)
    files_map = {}
    total_bytes = 0
    for p in sorted(OUT.rglob("*")):
        if not p.is_file() or p.name == "index.json":
            continue
        rel = str(p.relative_to(OUT))
        sz = p.stat().st_size
        total_bytes += sz
        files_map[rel] = {"bytes": sz, "sha256": sha256_file(p)}

    index_obj = {
        "task": "TE-OCEAN-ART-01-R02",
        "phase": "HOLD_INDEPENDENT_TARGETED_QA_L2",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "devLocalHead": DEV_LOCAL_HEAD,
        "firstPublicDevSnapshot": DEV_PUBLIC_SNAP,
        "parentPublicSnapshot": PARENT_PUBLIC_SNAP,
        "formalWindowsRerun": 0,
        "technicalInvalidRetriesUsed": 0,
        "performanceRetriesUsed": 0,
        "runs": run_records,
        "rawGzipArchives": raw_archives,
        "files": files_map,
        "totalEvidenceBytes": total_bytes,
    }
    write_json(OUT / "index.json", index_obj)
    print(f"WROTE index.json ({len(files_map)} files, {total_bytes} total bytes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
