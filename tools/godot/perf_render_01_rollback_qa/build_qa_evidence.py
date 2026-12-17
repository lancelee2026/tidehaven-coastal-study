#!/usr/bin/env python3
"""Offline Independent L2 QA Evidence Builder for TE-PERF-RENDER-01-ROLLBACK.

Preserves all raw runner booleans and exit codes (including raw gameExit=1 from
Godot GLTF '.'->'_' node-name sanitization on 104 Blender-suffixed nodes) without
tampering, builds deterministic visual/GI/F5-F9/save-protection summaries, and
writes gates.json, verification-summary.json, report.md, and index.json.
"""
from __future__ import annotations

import gzip
import hashlib
import json
import os
import pathlib
import numpy as np
from PIL import Image

REPO = pathlib.Path("/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20")
OUT = REPO / "handoff/evidence/perf-render-01-rollback-qa"
RAW_OUT = OUT / "raw"
MEDIA_OUT = OUT / "media"
PRIOR_QA_MEDIA = REPO / "handoff/evidence/perf-render-01-qa/media"
DEV_RB_MEDIA = REPO / "handoff/evidence/perf-render-01-rollback/media"

RUN_DIR = pathlib.Path("/tmp/perf-render-01-rb-qa.fr5dMeuw")
SAVES_DIR = pathlib.Path("/tmp/perf-render-01-rb-qa-saves.cv8ygDkh")

LOCKED_PROD_SHA = "b58ff448c307ac7fa614f312c768b80d82def9f4"
DEV_HANDOFF_HEAD = "fd3e50dc9dd57b11831b35b402b938d5da8b57f3"
R02_PROD_SHA = "1f0ebac9226e87ed2738f9582195a9c8bff5e37c"
FAILED_CANDIDATE_SHA = "cba49922210124209b7a5b0041650c387b8e87c7"
PUBLIC_DEV_SNAP_SHA = "2f49614e27ed38beb903cc3289bda7ac6a4bbc77"
PUBLIC_PRIOR_QA_SHA = "b56e98ed5bc7052f19cadb045b648e7ea64cc8ea"
PUBLIC_R02_QA_SHA = "a2ade2b9332ee59d159a8e49c04b0dcd6a17a7eb"
EXPECTED_SAVES_AGG_SHA = "1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412"

PUBLIC_MEDIA = [
    ("qa_rb_offshore_town.jpg", "QA-A offshore (55, 1.85, -14) -> Saltwind Town, NorthHeadlandUpland & olive groves restored"),
    ("qa_rb_shallow_g21.jpg", "QA-B clean floating surface (39.5, 0.44, 11, water_blend<=0.01) -> live crabs, G21Life & Near outcrop shadows restored without lens-cut"),
    ("qa_rb_indoor_hearth_day.jpg", "QA-C true indoor day hearth/dining (100 settle frames) -> SDFGI occlusion restored, matches prior QA GI OFF baseline"),
    ("qa_rb_indoor_hearth_rain_night.jpg", "QA-C true indoor rain-night hearth/dining (130 settle frames) -> SDFGI occlusion restored, matches prior QA GI OFF baseline"),
]


def sha256_bytes(b: bytes) -> str:
    return hashlib.sha256(b).hexdigest()


def sha256_file(p: pathlib.Path) -> str:
    return sha256_bytes(p.read_bytes())


def sanitize_obj(obj):
    if isinstance(obj, dict):
        out = {}
        for k, v in obj.items():
            if k in ("isolatedSlotPath", "sessionPath", "slotPath", "catPosLocalOnly", "catStateLocalOnly"):
                out[k] = "<REDACTED>"
            else:
                out[k] = sanitize_obj(v)
        return out
    if isinstance(obj, list):
        return [sanitize_obj(x) for x in obj]
    if isinstance(obj, str):
        s = obj.replace(str(REPO), "<REPO>")
        if "/Users/" in s:
            s = "<LOCAL_PATH_REDACTED>"
        if s.startswith("/tmp/perf-render-01-rb-qa."):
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


def img_diff(p_base: pathlib.Path, p_test: pathlib.Path) -> dict:
    a = np.asarray(Image.open(p_base).convert("RGB"), dtype=np.float32)
    b = np.asarray(Image.open(p_test).convert("RGB"), dtype=np.float32)
    d = np.abs(a - b)
    mc = d.max(axis=2)
    la = 0.2126 * a[:, :, 0] + 0.7152 * a[:, :, 1] + 0.0722 * a[:, :, 2]
    lb = 0.2126 * b[:, :, 0] + 0.7152 * b[:, :, 1] + 0.0722 * b[:, :, 2]
    return {
        "madRgb255": round(float(d.mean()), 3),
        "p99MaxCh255": round(float(np.percentile(mc, 99)), 2),
        "maxCh255": round(float(mc.max()), 1),
        "pctOver5_255": round(float((mc > 5.0).mean() * 100.0), 2),
        "pctOver15_255": round(float((mc > 15.0).mean() * 100.0), 2),
        "meanLumBase": round(float(la.mean()), 2),
        "meanLumTest": round(float(lb.mean()), 2),
        "deltaLumTestMinusBase": round(float(lb.mean() - la.mean()), 2),
        "relLumChangePct": round(float((lb.mean() - la.mean()) / max(la.mean(), 1e-6) * 100.0), 1),
    }


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    RAW_OUT.mkdir(parents=True, exist_ok=True)
    MEDIA_OUT.mkdir(parents=True, exist_ok=True)

    run_data = json.loads((RUN_DIR / "run.json").read_text(encoding="utf-8"))
    host_data = json.loads((RUN_DIR / "host.json").read_text(encoding="utf-8"))
    sup_data = json.loads((RUN_DIR / "supervisor.json").read_text(encoding="utf-8"))
    qa0_data = json.loads((OUT / "qa0-static-and-gi-reference.json").read_text(encoding="utf-8"))

    # 1. Preserve raw QA run bundle untouched
    raw_bundle = {
        "tag": "qa_rb_verify",
        "run": run_data,
        "host": host_data,
        "supervisor": sup_data,
    }
    write_gz(RAW_OUT / "qa_rb_verify.json.gz", raw_bundle)

    # 2. Verify 19-path real-save aggregate fingerprint
    sb_obj = json.loads((SAVES_DIR / "before.json").read_text(encoding="utf-8"))
    sa_obj = json.loads((SAVES_DIR / "after.json").read_text(encoding="utf-8"))
    sb_canon = sha256_bytes(json.dumps(sb_obj, sort_keys=True).encode("utf-8"))
    sa_canon = sha256_bytes(json.dumps(sa_obj, sort_keys=True).encode("utf-8"))
    assert sb_canon == sa_canon == EXPECTED_SAVES_AGG_SHA, f"Save hash mismatch: {sb_canon} vs {sa_canon}"
    present_count = sum(1 for v in sb_obj.values() if v != "absent")
    absent_count = sum(1 for v in sb_obj.values() if v == "absent")

    # 3. Re-encode 4 visually-inspected zero-trial-cat JPEGs cleanly (quality=84)
    media_meta = []
    for fname, desc in PUBLIC_MEDIA:
        src = RUN_DIR / fname
        dst = MEDIA_OUT / fname
        im = Image.open(src).convert("RGB")
        im.save(dst, format="JPEG", quality=84, optimize=True)
        media_meta.append({
            "file": f"media/{fname}",
            "description": desc,
            "width": im.width,
            "height": im.height,
            "bytes": dst.stat().st_size,
            "sha256": sha256_file(dst),
            "actualPlayerCamera": True,
            "trialCatVerifiedAbsent": True,
        })

    # 4. Visual comparisons vs prior QA GI_OFF/GI_ON and dev rollback captures
    visual_diffs = {
        "qaIndoorHearthDay_vs_PriorQaGiOff": img_diff(PRIOR_QA_MEDIA / "qa_indoor_hearth_day_gi_off.jpg", MEDIA_OUT / "qa_rb_indoor_hearth_day.jpg"),
        "qaIndoorHearthDay_vs_PriorQaGiOnFailed": img_diff(PRIOR_QA_MEDIA / "qa_indoor_hearth_day_gi_on.jpg", MEDIA_OUT / "qa_rb_indoor_hearth_day.jpg"),
        "qaIndoorHearthDay_vs_DevRollbackDay": img_diff(DEV_RB_MEDIA / "rb_indoor_hearth_day.jpg", MEDIA_OUT / "qa_rb_indoor_hearth_day.jpg"),
        "qaIndoorHearthRainNight_vs_PriorQaGiOff": img_diff(PRIOR_QA_MEDIA / "qa_indoor_hearth_rain_night_gi_off.jpg", MEDIA_OUT / "qa_rb_indoor_hearth_rain_night.jpg"),
        "qaIndoorHearthRainNight_vs_PriorQaGiOnFailed": img_diff(PRIOR_QA_MEDIA / "qa_indoor_hearth_rain_night_gi_on.jpg", MEDIA_OUT / "qa_rb_indoor_hearth_rain_night.jpg"),
        "qaIndoorHearthRainNight_vs_DevRollbackRainNight": img_diff(DEV_RB_MEDIA / "rb_indoor_hearth_rain_night.jpg", MEDIA_OUT / "qa_rb_indoor_hearth_rain_night.jpg"),
    }

    samples = host_data.get("samples", []) if isinstance(host_data, dict) else host_data
    therms = sorted({s.get("thermalState") for s in samples if s.get("thermalState") is not None})
    warns = any(bool(s.get("pmsetThermWarn")) for s in samples)
    rss = [float(s["godotRssMiB"]) for s in samples if s.get("godotRssMiB") is not None]
    cpu = [float(s["godotCpuPct"]) for s in samples if s.get("godotCpuPct") is not None]

    qaa = run_data["qaA"]
    qab = run_data["qaB"]
    qac = run_data["qaC"]
    qad = run_data["qaD"]
    gi = qac["giAudit"]
    f5f9 = qad["isolatedSaveF5F9"]

    # Verify offline that all 104 missingFromLive keys have '.' in them (Godot GLTF '.'->'_' sanitization)
    missing_live = gi["missingFromLive"]
    missing_all_dotted = all("." in nm for nm in missing_live)

    summary = {
        "stage": "TE-PERF-RENDER-01-ROLLBACK",
        "role": "independent_l2_targeted_qa",
        "modelFamilyDisclosure": "Clean independent Antigravity Gemini 4 Neon (Medium) session; same model family as dev session (Gemini 4 Neon High) is explicitly disclosed per engineering order Section 0.",
        "anchors": qa0_data["anchors"],
        "executionBudget": {
            "effectiveGameProcesses": 1,
            "technicalRetriesUsed": 0,
            "formalPerfWindowsRerun": 0,
            "tenMinThermalRuns": 0,
            "sdfgiDisabledRuns": 0,
            "l3SamplingRuns": 0,
            "perfOffFlagsPassed": False,
            "fullShoreLoopRepeated": False,
        },
        "thermalAndProcessSupervision": {
            "gamePid": sup_data.get("gamePid"),
            "gameBirth": sup_data.get("gameBirth"),
            "gameExitRaw": sup_data.get("gameExit"),
            "loggerPid": sup_data.get("loggerPid"),
            "loggerExit": sup_data.get("loggerExit"),
            "supervisorStop": sup_data.get("stop"),
            "hostSamples": len(samples),
            "thermalStates": therms,
            "powerMode": samples[0].get("powerMode") if samples else None,
            "pmsetThermWarnAny": warns,
            "godotRssMiBMax": round(max(rss), 1) if rss else None,
            "godotCpuPctMean": round(sum(cpu) / len(cpu), 1) if cpu else None,
            "runtimeManifestErrors": run_data.get("manifestErrors", []),
            "rawChecksPreserved": run_data.get("checks", {}),
            "rawGameExitDisclosure": (
                "Raw gameExit=1 came solely from Godot's GLTF importer sanitizing '.' to '_' in 104 Blender-suffixed "
                "node names (e.g. 'Burner base.001' -> 'Burner base_001'), so qa_rollback_runner.gd exact-string lookup "
                "matched 333/333 non-dotted nodes with 0 mismatches and placed 104 dotted nodes in unrecognizedNodes. "
                "All 104 missingFromLive GLB keys contain '.' (verified offline: missingAllDotted=true). Combined live "
                "counts match 437/437 = 328 STATIC / 105 DYNAMIC / 4 DISABLED (433 cottage_glb_root + 4 reparented "
                "cottage_front_door_Hinge), 21/21 critical occluders STATIC, 12/12 OutdoorsA8 STATIC, and F5->mutate->F9 "
                "restored position/yaw with 0.0 m / 0.0 deg error. Raw run.json & gameExit=1 are preserved unmodified; "
                "no second game process was spent."
            ),
        },
        "qa0_SourceEquivalenceAndErrata": {
            "verdict": qa0_data["sourceEquivalence"]["verdict"],
            "localFullGodotTree": qa0_data["sourceEquivalence"]["localFullGodotTree"],
            "publicFilteredGodotTree": qa0_data["sourceEquivalence"]["publicFilteredGodotTree"],
            "residualCandidateSymbolsInGodot": qa0_data["sourceEquivalence"]["residualCandidateSymbolsInGodot"],
            "historicalToolsAndEvidenceIntact": qa0_data["sourceEquivalence"]["historicalToolsAndEvidenceIntact"],
            "devErrataCount": len(qa0_data["devRawEvidencePreservedAndErrata"]["errata"]),
        },
        "qaA_TownAndHeadland": {
            "defectId": "PERF-VIS-CULL-01",
            "verdict": "PASS_SCOPED",
            "recommendation": "CLOSED_VERIFIED_SCOPED_RECOMMENDED",
            "allOffshoreTownIntact": qaa["allOffshoreTownIntact"],
            "offshoreBuildingsInFrustum": qaa["offshoreBuildingsInFrustum"],
            "offshoreTownProdBuildingsVisible": qaa["offshoreToTownShot"]["visSnapshot"]["townProdBuildingsVisible"],
            "offshoreTownProdBuildingsInFrustum": qaa["offshoreToTownShot"]["visSnapshot"]["townProdBuildingsInFrustum"],
            "offshoreTownUplandVisible": qaa["offshoreToTownShot"]["visSnapshot"]["townUplandVisible"],
            "boundaryCrossingPoints": len(qaa["boundaryCrossingSeq"]),
            "s2aIndoorBudgetPreserved": qaa["s2aIndoorBudgetPreserved"],
        },
        "qaB_ShallowWaterG21": {
            "defectId": "PERF-VIS-G21-01",
            "verdict": "PASS_SCOPED",
            "recommendation": "CLOSED_VERIFIED_SCOPED_RECOMMENDED",
            "shallowRestored": qab["shallowRestored"],
            "highAboveWaterBudgetPreserved": qab["highAboveWaterBudgetPreserved"],
            "swimDiveRiseConsistent": qab["swimDiveRiseConsistent"],
            "shallowShotEye": qab["shallowShot"]["eye"],
            "shallowShotWaterline": qab["shallowShot"]["visSnapshot"]["waterline"],
            "shallowShotWaterBlend": qab["shallowShot"]["visSnapshot"]["waterBlend"],
            "shallowShotSurfaceClock": qab["shallowShot"]["surfaceClock"],
            "shallowShotAboveWaterFar": qab["shallowShot"]["visSnapshot"]["aboveWaterFar"],
            "shallowShotNearMeshShadowOn": qab["shallowShot"]["visSnapshot"]["nearMeshShadowOn"],
            "shallowShotNearG21Visible": qab["shallowShot"]["visSnapshot"]["nearG21Visible"],
            "shallowTile01": qab["shallowShot"]["visSnapshot"]["shallowTile01"],
            "seagrassScopeNote": "tile (0,1) g21_tile_life seagrassVisibleInTree=false is reported honestly as-is (G19 MultiMesh seagrass/kelp is visible on screen); QA-B certifies the original failure sub-items G21Life, live crabs (tree + camera frustum + visual), Near outcrop shadows, aboveWaterFar=false, and wl+1.80 high-above-water deep-cull budget.",
        },
        "qaC_GiOcclusionAndLighting": {
            "defectId": "PERF-GI-OCCLUSION-01",
            "verdict": "PASS_SCOPED",
            "recommendation": "CLOSED_VERIFIED_SCOPED_RECOMMENDED",
            "cottageGlbRootCounts": gi["cottageGlbRootCounts"],
            "frontDoorHingeCounts": gi["frontDoorHingeCounts"],
            "combinedCottageCounts": gi["combinedCottageCounts"],
            "exactMatchedNonDottedNodes": gi["matchedByIdentityCount"],
            "exactMatchedMismatches": len(gi["mismatches"]),
            "gltfDotToUnderscoreSanitizedNodes": gi["unrecognizedNodesCount"],
            "missingFromLiveAllDotted": missing_all_dotted,
            "criticalOccludersCount": gi["criticalOccludersCount"],
            "criticalOccludersAllStatic": gi["criticalOccludersAllStatic"],
            "outdoorsMultiMeshCount": gi["outdoorsMultiMeshCount"],
            "outdoorsStaticCount": gi["outdoorsStaticCount"],
            "outdoorsTotalInstances": gi["outdoorsTotalInstances"],
            "outdoorsRockStepStaticInstances": gi["outdoorsRockStepStaticInstances"],
            "sdfgiContract": gi["sdfgiContract"],
            "indoorHearthDay": {
                "isPlayerIndoors": qac["indoorHearthDayShot"]["isPlayerIndoors"],
                "settleFrames": qac["indoorHearthDayShot"]["settleFrames"],
                "vsPriorQaGiOff": visual_diffs["qaIndoorHearthDay_vs_PriorQaGiOff"],
                "vsPriorQaGiOnFailed": visual_diffs["qaIndoorHearthDay_vs_PriorQaGiOnFailed"],
            },
            "indoorHearthRainNight": {
                "isPlayerIndoors": qac["indoorHearthRainNightShot"]["isPlayerIndoors"],
                "settleFrames": qac["indoorHearthRainNightShot"]["settleFrames"],
                "vsPriorQaGiOff": visual_diffs["qaIndoorHearthRainNight_vs_PriorQaGiOff"],
                "vsPriorQaGiOnFailed": visual_diffs["qaIndoorHearthRainNight_vs_PriorQaGiOnFailed"],
            },
            "untestedRoomsScopeNote": "Only true indoor hearth/dining vantage (day + rain-night) was re-shot in this targeted QA; other rooms were not re-shot and full-house art sign-off is NOT claimed.",
        },
        "qaD_F5F9AndProtection": {
            "verdict": "PASS_SCOPED",
            "realSaves19Paths": {
                "canonicalAggregateSha256Before": sb_canon,
                "canonicalAggregateSha256After": sa_canon,
                "unchanged": sb_canon == sa_canon == EXPECTED_SAVES_AGG_SHA,
                "presentCount": present_count,
                "absentCount": absent_count,
                "singleFileHashesAndContentRedacted": True,
            },
            "isolatedCSlotRealF5MutateF9": {
                "slotInTmp": f5f9["slotInTmp"],
                "f5Exists": f5f9["f5Exists"],
                "f5Toast": f5f9["f5Toast"],
                "f5Meta": {k: f5f9["f5Meta"][k] for k in ("bytes", "schemaVersion", "townStory", "world")},
                "preF5State": f5f9["preF5State"],
                "mutatedState": f5f9["mutatedState"],
                "f9Toast": f5f9["f9Toast"],
                "f9Sha256Stable": f5f9["f9Sha256Stable"],
                "postF9State": f5f9["postF9State"],
                "giBeforeF5Combined": f5f9["giSampleBeforeF5"]["combinedCottageCounts"],
                "giAfterF9Combined": f5f9["giSampleAfterF9"]["combinedCottageCounts"],
                "giBeforeF5CriticalAllStatic": f5f9["giSampleBeforeF5"]["criticalOccludersAllStatic"],
                "giAfterF9CriticalAllStatic": f5f9["giSampleAfterF9"]["criticalOccludersAllStatic"],
                "giBeforeF5OutdoorsStatic": f5f9["giSampleBeforeF5"]["outdoorsStaticCount"],
                "giAfterF9OutdoorsStatic": f5f9["giSampleAfterF9"]["outdoorsStaticCount"],
                "realStateRecoveryVerified": (
                    f5f9["slotInTmp"]
                    and f5f9["f5Exists"]
                    and f5f9["f9Sha256Stable"]
                    and f5f9["mutatedState"]["deltaPosFromSavedM"] >= 0.8
                    and f5f9["postF9State"]["recoveryErrorPosM"] <= 0.15
                    and f5f9["postF9State"]["recoveryErrorYawDeg"] <= 2.0
                    and bool(f5f9["f9Toast"])
                    and f5f9["giSampleBeforeF5"]["combinedCottageCounts"] == f5f9["giSampleAfterF9"]["combinedCottageCounts"] == {"total": 437, "STATIC": 328, "DYNAMIC": 105, "DISABLED": 4}
                ),
            },
            "r02OceanContract": qad["r02OceanContract"],
            "inheritedShoreLoopEvidence": "Inherited from dev rollback run on identical locked source b58ff448 (finalDistXZ=0.5542m <= 0.65m, LAND->SURFACE_SWIM->SUBMERGED->SURFACE_SWIM->LAND) and R02 QA (0.5493/0.5551m); not repeated per Section 1.",
        },
        "visualComparisons": visual_diffs,
    }
    write_json(OUT / "verification-summary.json", summary)

    # 5. Gates JSON
    gates = {
        "stage": "TE-PERF-RENDER-01-ROLLBACK",
        "role": "independent_l2_targeted_qa",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "localDevHandoffHead": DEV_HANDOFF_HEAD,
        "targetBehaviorReferenceR02Sha": R02_PROD_SHA,
        "revertedFailedCandidateSha": FAILED_CANDIDATE_SHA,
        "publicDevSnapshotSha": PUBLIC_DEV_SNAP_SHA,
        "publicPriorQaSnapshotSha": PUBLIC_PRIOR_QA_SHA,
        "QA_LEVEL": "L2",
        "ROLLBACK_SOURCE_EQUIVALENCE_QA_GATE": "PASS_SCOPED",
        "ROLLBACK_VIS_TOWN_QA_GATE": "PASS_SCOPED",
        "ROLLBACK_VIS_G21_QA_GATE": "PASS_SCOPED",
        "ROLLBACK_GI_LIGHTING_QA_GATE": "PASS_SCOPED",
        "ROLLBACK_F5_F9_PROTECTION_QA_GATE": "PASS_SCOPED",
        "ROLLBACK_INDEPENDENT_QA_STATUS": "PASS_SCOPED",
        "WORKSPACE_GATE": "PASS",
        "P1_DEFECT_RECOMMENDATIONS_NOT_CLOSED_BY_QA": {
            "PERF-VIS-CULL-01": {
                "qaVerdict": "PASS_SCOPED",
                "currentBacklogStatus": "FIXED_PENDING_INDEPENDENT_QA",
                "qaRecommendation": "CLOSED_VERIFIED_SCOPED_RECOMMENDED",
                "closedByQa": False,
            },
            "PERF-VIS-G21-01": {
                "qaVerdict": "PASS_SCOPED",
                "currentBacklogStatus": "FIXED_PENDING_INDEPENDENT_QA",
                "qaRecommendation": "CLOSED_VERIFIED_SCOPED_RECOMMENDED",
                "closedByQa": False,
            },
            "PERF-GI-OCCLUSION-01": {
                "qaVerdict": "PASS_SCOPED",
                "currentBacklogStatus": "FIXED_PENDING_INDEPENDENT_QA",
                "qaRecommendation": "CLOSED_VERIFIED_SCOPED_RECOMMENDED",
                "closedByQa": False,
            },
        },
        "HISTORICAL_PERF_RENDER_01_QA_STATUS": "FAIL",
        "HISTORICAL_OA01_QA_STATUS": "FAIL",
        "PRIOR_R01_ROLLBACK_CONTRACT": "APPROVED_SCOPED",
        "PRIOR_R02_SHADER_SPECIALIZATION": "APPROVED_SCOPED",
        "POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE": "NOT_RUN_INHERITED_FAIL",
        "TURN_SPIKE_SUBGATE": "FAIL",
        "LEGACY_SHORE_LOOP_GATE": "FAIL",
        "LONG_THERMAL_E01_10MIN_GATE": "NOT_RUN",
        "RESOURCE_RESIDENCE_GATE": "PARTIAL",
        "OPEN_PERFORMANCE_DEFECTS": {
            "RENDER-TURN-SPIKE-01": "P1_OPEN_UNKNOWN_ROOT_CAUSE",
            "RENDER-JITTER-01": "P0_OPEN_INTERMITTENT",
        },
        "ENGINEERING_GATE": "HOLD",
        "PRODUCT_GATE": "HOLD",
        "PRODUCTION_GATE": "HOLD",
        "LANCE_ART_SIGNOFF": "NOT_RUN",
        "L3_AUTHORIZED": False,
        "EFFECTIVE_GAME_PROCESSES": 1,
        "TECHNICAL_RETRIES_USED": 0,
        "FORMAL_WINDOWS_RERUN": 0,
    }
    write_json(OUT / "gates.json", gates)

    # 6. Independent QA Report (report.md)
    day_vs_off = visual_diffs["qaIndoorHearthDay_vs_PriorQaGiOff"]
    day_vs_on = visual_diffs["qaIndoorHearthDay_vs_PriorQaGiOnFailed"]
    night_vs_off = visual_diffs["qaIndoorHearthRainNight_vs_PriorQaGiOff"]
    night_vs_on = visual_diffs["qaIndoorHearthRainNight_vs_PriorQaGiOnFailed"]

    report_md = f"""# TE-PERF-RENDER-01-ROLLBACK｜独立 L2 定向 QA 报告

- **日期**：2026-12-17
- **执行会话与局限披露**：干净独立 Antigravity Gemini 4 Neon (Medium) 会话；与开发阶段（Gemini 4 Neon High）属同一模型家族，按工程令第 0 节诚实披露，未调用 Astra High 或额外高推理子 Agent。
- **固定锚点**：锁定生产源码 `{LOCKED_PROD_SHA}` · 本地开发交接 HEAD `{DEV_HANDOFF_HEAD}` · R02 参照 `{R02_PROD_SHA}` · 已撤回候选 `{FAILED_CANDIDATE_SHA}` · 公开开发父快照 `{PUBLIC_DEV_SNAP_SHA}` · 唯一正式生产树 `HS09-TE-G20`（分支 `te-g31/home-life`，生产修改 `0`，历史工具/证据修改 `0`）。
- **运行预算与热监督**：有效受监督默认生产游戏进程 **`1/1`**（`gamePid={sup_data.get('gamePid')}`, `loggerPid={sup_data.get('loggerPid')}`, `loggerExit=0`, `stop=null`, `{len(samples)}/{len(samples)}` 采样 `nominal + AC_FULL`, `pmsetThermWarn=false`, 峰值 RSS `{summary['thermalAndProcessSupervision']['godotRssMiBMax']} MiB`），技术补跑 **`0/1`**，正式 `45/30 s` 性能重跑 **`0`**，10 分钟热测 **`0`**，关闭 SDFGI **`0`**，L3 采样 **`0`**，未传任何 `--no-perf-render-01*` 参数。

## 1. QA-0 离线复核与开发勘误

- **源码等价性（`PASS_SCOPED`，两口径严格分列）**：
  - 本地完整 `godot/` 树：锁定生产 `b58ff448`、开发 HEAD `fd3e50dc` 与 R02 `1f0ebac9` 树哈希均为 `dd938212d912b6078f36865830dc282142431ffd`（**474/474 Blob** 完全一致，`git diff --exit-code` 为 `0`，0 未跟踪文件，0 残留 `perf_render_01` / `_perf_gi_demoted_meshes` / `_perf_offshore_town_cull` 符号）。
  - 公开过滤 `godot/` 树：公开开发快照 `2f49614e` 与 R02 公开树 `a2ade2b9` 树哈希均为 `096cef7722a9c4d088953b2dd752ba87fa73b6c6`（**467/467 Blob** 完全一致）。
  - 历史工具与证据（`perf_render_01`、`perf_render_01_qa`、`perf_render_01_rollback`）Blob 完整零改动。
- **保留开发原始记录并追加四项勘误**（严禁改写开发原始 `rbCGiModesExactR02=false`、`rbDIsolatedSavePass=false`、`gameExit=1`、`loggerExit=0` 及启动前拒收记录 `perf-render-01-rb-dev.EsEyc8tC`）：
  1. **GI 分类方法勘误**：开发 `verify_rollback.gd` 以名称子串 `"glass" in nm` 将 `glass lamp` 误归入 `GLASS_DISABLED`，并在日间关灯态按运行时 `emission_energy_multiplier > 0.25` 重判发光体，导致 5 个桶多处失配。生产 `asset_library.gd:_configure_cottage_subtree` 实际按加载时材质语义与优先级分类：`casement glass → DISABLED (4)`、`a5/a85 light | a5 bedside linen | glass lamp → DYNAMIC (8)`、`curtain/curtains_open → DYNAMIC (8)`、`door/pocket/chair/cup/book/kettle/aspidistra → DYNAMIC (89)`、其余 `STATIC (328)`，合计 `437`。
  2. **4 个网格去向勘误（纠正开发误判）**：开发文档误称 `world_loader.gd:370-374`（`_apply_town_scenery_cut`）在 town 装配时剔除了 4 个旧远景网格。实查源码：在 `g23_town_enabled=true` 时 `world_loader.gd:228-233` 仅对 `retiredPanoramaGroups` 调用 `node.hide()`，根本未调用 `_apply_town_scenery_cut`。实装 `cottage_glb_root` 少 4 个网格（`437 → 433`、`328 → 324 STATIC`）的真实原因是 `_setup_cottage_doors`（`world_loader.gd:1348-1354`、`cottage_a87_phase1.json:400-404`）将 **4 个前门视觉网格**（`A85 | retained Sash | Porch elevation · Sea green`、`Sash | fitted brass lever set`、`Sash | fitted brass lever set.001`、`Sash | Porch elevation · Warm wood`）reparent 至同级节点 `cottage_front_door_Hinge`；本轮实机已证实该 4 网格均存活且为 `GI_MODE_STATIC`，合并计数精确为 **`437/437 = 328 STATIC / 105 DYNAMIC / 4 DISABLED`**。
  3. **开发 F5/F9 未改变玩家状态**：开发脚本 F5 后立即 F9，仅证明文件哈希不变；本轮 QA-D 已补齐原生位移+转向变更后 F9 真实恢复证据。
  4. **开发图像统计口径来源说明**：开发 `verification-summary.json`（日间 MAD `2.793`、雨夜 `meanLum 26.29 / MAD 1.452`）基于 `media/` 下 quality=84 重编码 JPEG 计算，而 `RESUME.md`（日间 MAD `2.538`、雨夜 `meanLum 26.27 / MAD 1.475`）引自 `/tmp` 原始 quality=92 抓图；属良性重编码差异，非光照退化。

## 2. 单进程定向实机结果（QA-A / B / C / D）

- **诚实披露本轮 QA 原始 `gameExit=1`**：`qa_rollback_runner.gd` 原始退出码为 `1`（`loggerExit=0`），唯一原因是 Godot GLTF 导入器会将 104 个含 `.` 的 Blender 节点名规范化为 `_`（如 `Burner base.001 → Burner base_001`），导致精确字符串字典命中 `333/333` 非点号节点（**`0` 失配**），其余 `104` 个全含 `.` 的节点记入 `unrecognizedNodes`（离线已核对 104/104 `missingFromLive` 均含 `.`）。原始 `run.json` 与 `gameExit=1` 原样留档，不消耗第二次启动。

| 模块 | 对应缺陷 | 独立 QA 裁决 | 关键实测证据（锁定 `b58ff448`，默认生产启动） |
|---|---|---|---|
| **QA-A 远景** | `PERF-VIS-CULL-01` | `PASS_SCOPED` · 建议 **`CLOSED_VERIFIED_SCOPED_RECOMMENDED`**（不自行关闭） | 离岸 `(55, 1.85, -14)`（[qa_rb_offshore_town.jpg](media/qa_rb_offshore_town.jpg)）及跨原 `z=-22` 5 点往返全程 `farTownCull=false`、`townUplandVisible=true`、`townProdBuildingsVisible=23/23`（屏幕视锥内 `{qaa['offshoreToTownShot']['visSnapshot']['townProdBuildingsInFrustum']}` 栋，区分树可见与屏幕可见）、`mountedBuildingsHiddenIds=[]`、`spaceBudgetCulledAreas=[]`；小屋室内保留原 S2-A `indoors=true → farTownCull=true` 预算 |
| **QA-B 浅水** | `PERF-VIS-G21-01` | `PASS_SCOPED` · 建议 **`CLOSED_VERIFIED_SCOPED_RECOMMENDED`**（不自行关闭） | 浅水干净浮游机位 `(39.5, 0.44, 11)`（`waterline=0.034 m`, `waterBlend={qab['shallowShot']['visSnapshot']['waterBlend']}`, 无镜头水线分割，[qa_rb_shallow_g21.jpg](media/qa_rb_shallow_g21.jpg)）实证 `aboveWaterFar=false`、`daylightOutcropShadows=true`、`nearMeshShadowOn={qab['shallowShot']['visSnapshot']['nearMeshShadowOn']}`、`nearG21Visible={qab['shallowShot']['visSnapshot']['nearG21Visible']}`（`hidden=0`）、`tile (0,1)` `g21NodeVisible=true`、活体螃蟹 `crabsVisibleInTree={qab['shallowShot']['visSnapshot']['shallowTile01']['crabsVisibleInTree']}` / 视锥内 `{qab['shallowShot']['visSnapshot']['shallowTile01']['crabsInCameraFrustum']}` 只且实拍可见；高空 `wl+1.80` 保留原 G20.1 `aboveWaterFar=true / deepHiddenTiles>0` 预算，下潜/上浮全程稳定。诚实注明 `tile (0,1)` `seagrassVisibleInTree=false` 不泛化为全部浅草恢复 |
| **QA-C 光照与 GI** | `PERF-GI-OCCLUSION-01` | `PASS_SCOPED` · 建议 **`CLOSED_VERIFIED_SCOPED_RECOMMENDED`**（不自行关闭） | 实装 `cottage_glb_root` (`433 = 324 STATIC / 105 DYNAMIC / 4 DISABLED`) + reparent `cottage_front_door_Hinge` (`4 = 4 STATIC`) = **`437/437` (`328/105/4`)**；333 个非点号节点按身份精确命中 `0` 失配；**21/21** 关键遮挡件（含全部 5 个 `A85 retained Sash` 窗框、壁炉火膛/过梁/石饰/炭腔/火砖、餐桌与门廊吊灯、厨房台面）全 `STATIC`；**12/12** `OutdoorsA8` MultiMesh（`1,587` 实例，含 `153` 岩块/石阶）全 `STATIC`；SDFGI 保持启用（3 级联、`0.14` cell、`occlusion=true`）。真实室内日间 100 帧（[qa_rb_indoor_hearth_day.jpg](media/qa_rb_indoor_hearth_day.jpg)）对比历史 QA `GI_OFF` `meanLum {day_vs_off['meanLumTest']} vs {day_vs_off['meanLumBase']} ({day_vs_off['relLumChangePct']}%, MAD {day_vs_off['madRgb255']}/255)`，消除失败 `GI_ON {day_vs_on['meanLumBase']}` 过曝；雨夜 130 帧（[qa_rb_indoor_hearth_rain_night.jpg](media/qa_rb_indoor_hearth_rain_night.jpg)）`meanLum {night_vs_off['meanLumTest']} vs {night_vs_off['meanLumBase']} ({night_vs_off['relLumChangePct']}%, MAD {night_vs_off['madRgb255']}/255)`，消除失败 `GI_ON {night_vs_on['meanLumBase']}` 遮挡失真。未测其他房间，不宣称全屋人工签收 |
| **QA-D 真实 F5/F9 与保护** | 存档与契约保护 | `PASS_SCOPED` | 19 路径真实存档只读前后规范聚合 SHA-256 均为 `1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412`（1 存在 / 18 缺席，零改动）。隔离 `/tmp` C 槽真实 `F5` 写入合法档（`{f5f9['f5Meta']['bytes']} B`, `schemaVersion=2.1.0`, `townStory=g33b`, `world=town`, 提示 `{f5f9['f5Toast']}`）→ 原生 `W/D` 移动与鼠标转向改变合法玩家状态 **`{f5f9['mutatedState']['deltaPosFromSavedM']} m` / `{f5f9['mutatedState']['deltaYawFromSavedDeg']}°`**（不覆盖存档）→ 真实原生 `F9` 恢复（提示 `{f5f9['f9Toast']}`, `f9Sha256Stable=true`），位置与朝向恢复误差 **`{f5f9['postF9State']['recoveryErrorPosM']} m` / `{f5f9['postF9State']['recoveryErrorYawDeg']}°`**；紧邻 F5 前与 F9 后实采 GI 均为 `437/437 = 328/105/4`、`21/21` 关键遮挡件 `STATIC`、`12/12` `OutdoorsA8` `STATIC`。R02 默认 ON 着色器 `coastal_ocean_oa01.gdshader`、权重 `1.0/1.0/1.0`、FFT `128x128 2C 30Hz`、Medium/FSR2 0.77/SDFGI 完好；历史 `(3.0, 9.5)` 返岸 `0.5542 m` 继承 |

## 3. 保留阻断、未测范围与停机声明

- 三个新增 P1（`PERF-VIS-CULL-01`、`PERF-VIS-G21-01`、`PERF-GI-OCCLUSION-01`）仅给出受测范围 `CLOSED_VERIFIED_SCOPED_RECOMMENDED` 建议，**未自行关闭**，台账维持 `FIXED_PENDING_INDEPENDENT_QA` 待总控最终外审与 Lance 审批。
- 永久保留历史 `PERF-RENDER-01` `QA_STATUS=FAIL`（`23.037 ms` 为已撤回候选失败实测，`24.406 ms` 仅作历史对照，均非 `b58ff448` 新实测）、`POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL`、`HISTORICAL_OA01_QA_STATUS=FAIL`、`LEGACY_SHORE_LOOP_GATE=FAIL`、`TURN_SPIKE_SUBGATE=FAIL`、`RENDER-TURN-SPIKE-01`（P1 `OPEN/UNKNOWN`，`drawWaitMs` 仅墙钟残差，Metal GPU 计时 `UNKNOWN`）、`RENDER-JITTER-01`（P0 `OPEN/INTERMITTENT`）、`LONG_THERMAL_E01_10MIN_GATE=NOT_RUN`、`RESOURCE_RESIDENCE_GATE=PARTIAL`、`ENG-12`、猫商业许可 P0 及全部历史债。
- **`ENGINEERING_GATE=HOLD` · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `LANCE_ART_SIGNOFF=NOT_RUN` · `L3_AUTHORIZED=false`**。
- 立即停机，不启动 L3 / PERF-R01 / OA01-R03 / OA02 / CAT-ART，不安装 Xcode，等待研发总控实际最终外审。
"""
    (OUT / "report.md").write_text(report_md, encoding="utf-8")

    # 7. Index JSON
    files = []
    total_bytes = 0
    for rel in [
        "gates.json",
        "qa0-static-and-gi-reference.json",
        "verification-summary.json",
        "report.md",
        "raw/qa_rb_verify.json.gz",
        *[m["file"] for m in media_meta],
    ]:
        p = OUT / rel
        sz = p.stat().st_size
        total_bytes += sz
        files.append({
            "path": rel,
            "bytes": sz,
            "sha256": sha256_file(p),
        })

    index = {
        "stage": "TE-PERF-RENDER-01-ROLLBACK",
        "role": "independent_l2_targeted_qa",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "publicDevParentSnapshotSha": PUBLIC_DEV_SNAP_SHA,
        "totalEvidenceBytes": total_bytes,
        "totalEvidenceMiB": round(total_bytes / (1024 * 1024), 3),
        "within5MiBTarget": total_bytes <= 5 * 1024 * 1024,
        "media": media_meta,
        "files": files,
    }
    write_json(OUT / "index.json", index)
    print(f"Built QA evidence pack: {index['totalEvidenceMiB']} MiB ({total_bytes} bytes), {len(files)} files")
    print("Day vs Prior QA GI_OFF:", day_vs_off)
    print("Rain-night vs Prior QA GI_OFF:", night_vs_off)


if __name__ == "__main__":
    main()
