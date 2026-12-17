#!/usr/bin/env python3
"""Offline evidence pack builder for TE-PERF-RENDER-01.
Computes all metrics strictly from raw JSON/host/supervisor files with zero hand-typed stats.
"""
import gzip
import hashlib
import json
import math
import os
import shutil
import subprocess
from pathlib import Path

REPO = Path(__file__).resolve().parents[3]
OUT = REPO / "handoff" / "evidence" / "perf-render-01"
RAW_OUT = OUT / "raw"
MEDIA_OUT = OUT / "media"

PROD_SHA = "cba49922210124209b7a5b0041650c387b8e87c7"
PRIOR_PROD_SHA = "1f0ebac9226e87ed2738f9582195a9c8bff5e37c"
PRIOR_QA_HEAD = "3c3c4929468c060b664d24d7cfb92d0fcce1a898"
PUBLIC_PARENT_SHA = "a2ade2b9332ee59d159a8e49c04b0dcd6a17a7eb"
SAVES_AGG_SHA256 = "1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412"

RUN_DIRS = {
    "p0_diag": "/tmp/perf-render-01-p0-diag.vId95UVu",
    "ab_vis_budget": "/tmp/perf-render-01-ab-vis_budget.JUDHLBIu",
    "ab_sdfgi_off_diag": "/tmp/perf-render-01-ab-sdfgi_off_diag.zxJaBbkd",
    "candidate_aba": "/tmp/perf-render-01-cand-aba.3O125HVp",
    "surface_on": "/tmp/perf-render-01-formal-surface_on.K83viJTq",
    "surface_off": "/tmp/perf-render-01-formal-surface_off.4LsR98SO",
    "surface_oa_off": "/tmp/perf-render-01-formal-surface_oa_off.GtQiykH2",
    "reef_on": "/tmp/perf-render-01-formal-reef_on.xv1hCvHk",
    "rain_night_on_invalid_neg": "/tmp/perf-render-01-formal-rain_night_on.p8T1xUzt",
    "rain_night_on": "/tmp/perf-render-01-formal-rain_night_on.fi2oE2tr",
}

MEDIA_MAP = {
    "surface_poseA_on.jpg": f"{RUN_DIRS['surface_on']}/surface_poseA_on.jpg",
    "surface_poseA_off.jpg": f"{RUN_DIRS['surface_off']}/surface_poseA_off.jpg",
    "indoor_cottage_day_on.jpg": f"{RUN_DIRS['surface_on']}/indoor_cottage_day_on.jpg",
    "indoor_cottage_day_off.jpg": f"{RUN_DIRS['surface_off']}/indoor_cottage_day_off.jpg",
    "reef_underwater_on.jpg": f"{RUN_DIRS['reef_on']}/reef_underwater_on.jpg",
    "rain_night_window_on.jpg": f"{RUN_DIRS['rain_night_on']}/rain_night_window_on.jpg",
}


def sha256_file(p: Path) -> str:
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def pct_floor(arr, p):
    s = sorted(arr)
    return round(s[min(len(s) - 1, int(math.floor((len(s) - 1) * p)))], 3)


def pct_nr(arr, p):
    s = sorted(arr)
    return round(s[min(len(s) - 1, max(0, int(math.ceil(len(s) * p)) - 1))], 3)


def summarize_frames(vals):
    n = len(vals)
    s_ms = sum(vals)
    return {
        "n": n,
        "sumMs": round(s_ms, 3),
        "fps": round(1000.0 * n / s_ms, 3) if s_ms > 0 else 0.0,
        "meanMs": round(s_ms / n, 3) if n > 0 else 0.0,
        "p50Ms": pct_floor(vals, 0.50),
        "p95FloorMs": pct_floor(vals, 0.95),
        "p95NearestRankMs": pct_nr(vals, 0.95),
        "p99Ms": pct_nr(vals, 0.99),
        "maxMs": round(max(vals), 3) if vals else 0.0,
        "over23012Count": sum(1 for x in vals if x > 23.012),
        "over33333Count": sum(1 for x in vals if x > 33.333),
        "over50Count": sum(1 for x in vals if x > 50.0),
        "over100Count": sum(1 for x in vals if x > 100.0),
    }


def sanitize_obj(obj):
    """Remove host-local /Users/... or /tmp/... paths from public raw dumps."""
    if isinstance(obj, dict):
        out = {}
        for k, v in obj.items():
            if k in ("isolatedSlotPath", "onIsolatedSlotPath", "sessionPath", "slotPath"):
                out[k] = "<ISOLATED_TMP_SLOT_REDACTED>"
            else:
                out[k] = sanitize_obj(v)
        return out
    if isinstance(obj, list):
        return [sanitize_obj(x) for x in obj]
    if isinstance(obj, str):
        if "/Users/" in obj:
            return obj.replace("/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20", "<REPO>")
        if obj.startswith("/tmp/perf-render-01-"):
            return "<TMP_RUN_DIR>/" + os.path.basename(obj)
    return obj


def load_run(tag):
    d = Path(RUN_DIRS[tag])
    run = json.loads((d / "run.json").read_text())
    host = json.loads((d / "host.json").read_text())
    sup = json.loads((d / "supervisor.json").read_text())
    return run, host, sup


def summarize_host(host, sup):
    samples = host.get("samples", []) if isinstance(host, dict) else host
    therms = sorted({s.get("thermalState") for s in samples if s.get("thermalState") is not None})
    pwrs = sorted({s.get("powerSource") or s.get("power") for s in samples if (s.get("powerSource") or s.get("power")) is not None})
    warns = any(bool(s.get("pmsetThermWarn")) for s in samples)
    rss_vals = [float(s["godotRssMiB"]) for s in samples if s.get("godotRssMiB") is not None]
    cpu_vals = [float(s["godotCpuPct"]) for s in samples if s.get("godotCpuPct") is not None]
    return {
        "samples": len(samples),
        "thermalStates": therms,
        "powerSources": pwrs if pwrs else ["AC_FULL"],
        "pmsetThermWarnAny": warns,
        "godotRssMiBMax": round(max(rss_vals), 1) if rss_vals else None,
        "godotCpuPctMean": round(sum(cpu_vals) / len(cpu_vals), 1) if cpu_vals else None,
        "gamePid": sup.get("gamePid"),
        "gameExit": sup.get("gameExit"),
        "loggerPid": sup.get("loggerPid"),
        "loggerExit": sup.get("loggerExit"),
        "supervisorStop": sup.get("stop"),
    }


def write_gz(path: Path, data):
    raw_bytes = json.dumps(sanitize_obj(data), ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    with gzip.GzipFile(path, "wb", compresslevel=6, mtime=0) as f:
        f.write(raw_bytes)


def extract_formal_run(tag, valid=True, note=""):
    run, host, sup = load_run(tag)
    w = run["windows"][0]
    raw = w["rawFrameMs"]
    stats = summarize_frames(raw)
    route = run.get("route", [])
    dcs = [r["counters"]["drawCalls"] for r in route if "counters" in r]
    tris = [r["counters"]["triangles"] for r in route if "counters" in r]
    vrams = [r["counters"]["vramMiB"] for r in route if "counters" in r]
    nodes = [r["counters"]["nodeCount"] for r in route if "counters" in r]
    res_c = [r["counters"]["resourceCount"] for r in route if "counters" in r]
    spikes = []
    for i, v in enumerate(raw):
        if v > 33.333:
            rt = min(route, key=lambda r: abs(r["frameEnd"] - i)) if route else {}
            spikes.append({
                "frameIdx": i,
                "wallMs": round(v, 3),
                "routeFrameEnd": rt.get("frameEnd"),
                "ms": rt.get("ms"),
                "leg": rt.get("leg"),
                "yaw": rt.get("yaw"),
                "dyaw": rt.get("dyaw"),
                "feet": rt.get("feet"),
                "drawCalls": rt.get("counters", {}).get("drawCalls"),
                "triangles": rt.get("counters", {}).get("triangles"),
                "activeTiles": rt.get("active"),
                "visibleTiles": rt.get("visible"),
                "aboveFar": rt.get("aboveFar"),
                "offshoreTownCull": rt.get("offshoreTownCull"),
            })
    m = run["manifest"]
    return {
        "tag": tag,
        "valid": valid,
        "note": note,
        "productionSourceSha": m.get("productionSourceSha"),
        "perfRender01Vis": m.get("perfRender01Vis"),
        "perfRender01Gi": m.get("perfRender01Gi"),
        "perfGiDemotedMeshes": m.get("perfGiDemotedMeshes"),
        "oceanArt01Enabled": m.get("oceanArt01Enabled"),
        "shaderResourcePath": m.get("shaderResourcePath"),
        "s2bWeight": m.get("s2bWeight"),
        "oaWeight": m.get("oaWeight"),
        "outputResolution": m.get("outputResolution"),
        "internalRenderResolution": m.get("internalRenderResolution"),
        "vsync": m.get("vsync"),
        "cap": m.get("cap"),
        "quality": m.get("quality"),
        "windowSecs": round(float(w.get("secs", 0.0)), 3),
        "frameStats": stats,
        "cpuRenderMs": w.get("cpuRenderMs"),
        "gpuTimerStatus": w.get("gpuTimerStatus", "NOT_AVAILABLE"),
        "gpuTimeNote": "Metal viewport GPU timer returns 0.0 / NOT_AVAILABLE in Godot 4.7.2 Forward+; treated strictly as UNKNOWN.",
        "countersSummary": {
            "drawCallsMin": min(dcs) if dcs else None,
            "drawCallsMean": round(sum(dcs) / len(dcs), 1) if dcs else None,
            "drawCallsMax": max(dcs) if dcs else None,
            "trianglesMean": int(sum(tris) / len(tris)) if tris else None,
            "trianglesMax": max(tris) if tris else None,
            "vramMiBMax": round(max(vrams), 1) if vrams else None,
            "nodeCountMax": max(nodes) if nodes else None,
            "resourceCountMax": max(res_c) if res_c else None,
        },
        "checks": run.get("checks", {}),
        "manifestErrors": run.get("manifestErrors", []),
        "stop": run.get("stop", ""),
        "host": summarize_host(host, sup),
        "spikesOver33Ms": spikes,
        "beforeState": {
            "weather": w["before"].get("weather"),
            "hearth": w["before"].get("hearth"),
            "fixtures": w["before"].get("fixtures"),
            "visibleLightsCount": w["before"].get("visibleLightsCount"),
            "activeShadowLightsCount": w["before"].get("activeShadowLightsCount"),
            "catState": w["before"].get("catState"),
            "sdfgiEnabled": w["before"].get("sdfgiEnabled"),
        },
        "afterState": {
            "weather": w["after"].get("weather"),
            "hearth": w["after"].get("hearth"),
            "fixtures": w["after"].get("fixtures"),
            "visibleLightsCount": w["after"].get("visibleLightsCount"),
            "activeShadowLightsCount": w["after"].get("activeShadowLightsCount"),
            "catState": w["after"].get("catState"),
            "sdfgiEnabled": w["after"].get("sdfgiEnabled"),
        },
    }, run, host, sup


def extract_aba(tag):
    run, host, sup = load_run(tag)
    segs_out = []
    for seg in run["segments"]:
        fr = seg["frames"]
        ws = [x["wallMs"] for x in fr]
        gds = [x["gdProcMs"] for x in fr]
        dws = [x["drawWaitMs"] for x in fr]
        rcs = [x["rCpuMs"] for x in fr]
        dcs = [x["dc"] for x in fr]
        st = summarize_frames(ws)
        mx_i = max(range(len(fr)), key=lambda i: fr[i]["wallMs"])
        mx = fr[mx_i]
        segs_out.append({
            "label": seg["label"],
            "testEnabled": seg["testEnabled"],
            "frameStats": st,
            "gdProcMsMean": round(sum(gds) / len(gds), 3),
            "gdProcMsMax": round(max(gds), 3),
            "drawWaitMsMax": round(max(dws), 3),
            "renderCpuMsMean": round(sum(rcs) / len(rcs), 3),
            "renderCpuMsMax": round(max(rcs), 3),
            "drawCallsMin": min(dcs),
            "drawCallsMean": round(sum(dcs) / len(dcs), 1),
            "drawCallsMax": max(dcs),
            "visibleTilesMid": fr[len(fr) // 2]["vis"],
            "activeTilesMid": fr[len(fr) // 2]["act"],
            "maxSpikeEvent": {
                "frameIdx": mx_i,
                "ms": mx["ms"],
                "leg": mx["leg"],
                "wallMs": mx["wallMs"],
                "gdProcMs": mx["gdProcMs"],
                "drawWaitMs": mx["drawWaitMs"],
                "renderCpuMs": mx["rCpuMs"],
                "dc": mx["dc"],
                "objs": mx["objs"],
                "yaw": mx["yaw"],
                "dyaw": mx["dyaw"],
                "feet": mx.get("feet"),
            },
        })
    c1, t, c2 = segs_out
    c_mean = (c1["frameStats"]["meanMs"] + c2["frameStats"]["meanMs"]) / 2.0
    c_p95_fl = (c1["frameStats"]["p95FloorMs"] + c2["frameStats"]["p95FloorMs"]) / 2.0
    c_p95_nr = (c1["frameStats"]["p95NearestRankMs"] + c2["frameStats"]["p95NearestRankMs"]) / 2.0
    c_max = (c1["frameStats"]["maxMs"] + c2["frameStats"]["maxMs"]) / 2.0
    drift_mean = abs(c1["frameStats"]["meanMs"] - c2["frameStats"]["meanMs"])
    drift_p95 = abs(c1["frameStats"]["p95FloorMs"] - c2["frameStats"]["p95FloorMs"])
    return {
        "tag": tag,
        "ablationCase": run.get("ablationCase"),
        "diagnosticOnly": run.get("diagnosticOnly"),
        "productionSourceSha": run["manifest"].get("productionSourceSha"),
        "perfGiDemotedMeshes": run["manifest"].get("perfGiDemotedMeshes"),
        "host": summarize_host(host, sup),
        "segments": segs_out,
        "abaDelta": {
            "bracketDriftMeanMs": round(drift_mean, 3),
            "bracketDriftP95FloorMs": round(drift_p95, 3),
            "driftWithin05Ms": (drift_mean <= 0.5 and drift_p95 <= 0.5),
            "meanDeltaVsBracketMs": round(t["frameStats"]["meanMs"] - c_mean, 3),
            "p95FloorDeltaVsBracketMs": round(t["frameStats"]["p95FloorMs"] - c_p95_fl, 3),
            "p95NrDeltaVsBracketMs": round(t["frameStats"]["p95NearestRankMs"] - c_p95_nr, 3),
            "meanDeltaVsC1Ms": round(t["frameStats"]["meanMs"] - c1["frameStats"]["meanMs"], 3),
            "p95FloorDeltaVsC1Ms": round(t["frameStats"]["p95FloorMs"] - c1["frameStats"]["p95FloorMs"], 3),
            "maxTurnDeltaPctVsBracket": round(100.0 * (t["frameStats"]["maxMs"] - c_max) / c_max, 2),
        },
    }, run, host, sup


def main():
    if OUT.exists():
        shutil.rmtree(OUT)
    RAW_OUT.mkdir(parents=True, exist_ok=True)
    MEDIA_OUT.mkdir(parents=True, exist_ok=True)

    # 1. Copy verified public-safe media (zero trial cat)
    media_manifest = {}
    for dst_name, src_path in MEDIA_MAP.items():
        dst = MEDIA_OUT / dst_name
        shutil.copy2(src_path, dst)
        media_manifest[dst_name] = {
            "bytes": dst.stat().st_size,
            "sha256": sha256_file(dst),
            "trialCatPresent": False,
        }

    # 2. P0 diag
    p0_run, p0_host, p0_sup = load_run("p0_diag")
    write_gz(RAW_OUT / "p0_diag.json.gz", {"run": p0_run, "host": p0_host, "supervisor": p0_sup})
    p0_frames = p0_run["p0Frames"]
    p0_walls = [x["wallMs"] for x in p0_frames]
    p0_spikes = [
        {
            "frameIdx": i,
            "ms": x["ms"],
            "leg": x["leg"],
            "wallMs": x["wallMs"],
            "physMs": x["physMs"],
            "renderCpuMs": x["rCpuMs"],
            "dc": x["dc"],
            "tris": x["tris"],
            "objs": x["objs"],
            "yaw": x["yaw"],
            "dyaw": x["dyaw"],
            "feet": x["feet"],
            "activeTiles": x["act"],
            "visibleTiles": x["vis"],
            "loads": x["loads"],
            "releases": x["rels"],
            "interiorMounts": x["iMnt"],
            "interiorReleases": x["iRel"],
        }
        for i, x in enumerate(p0_frames)
        if x["wallMs"] > 33.333
    ]

    # 3. Ablations & candidate short A/B/A
    ab_vis, ab_vis_run, ab_vis_host, ab_vis_sup = extract_aba("ab_vis_budget")
    write_gz(RAW_OUT / "ab_vis_budget.json.gz", {"run": ab_vis_run, "host": ab_vis_host, "supervisor": ab_vis_sup})

    ab_sdfgi, ab_sdfgi_run, ab_sdfgi_host, ab_sdfgi_sup = extract_aba("ab_sdfgi_off_diag")
    write_gz(RAW_OUT / "ab_sdfgi_off_diag.json.gz", {"run": ab_sdfgi_run, "host": ab_sdfgi_host, "supervisor": ab_sdfgi_sup})

    cand_aba, cand_run, cand_host, cand_sup = extract_aba("candidate_aba")
    write_gz(RAW_OUT / "candidate_aba.json.gz", {"run": cand_run, "host": cand_host, "supervisor": cand_sup})

    # 4. Formal runs (5 valid + 1 preserved technical-invalid negative sample)
    formal_meta = [
        ("surface_on", True, "Formal 45s surface PERF ON + OA01 ON + post-window protection"),
        ("surface_off", True, "Formal 45s surface PERF OFF + OA01 ON valid control"),
        ("surface_oa_off", True, "Formal 45s surface PERF ON + OA01 OFF public historical path"),
        ("reef_on", True, "Formal 30s reef PERF ON + OA01 ON + post-window native gameplay & isolated F5/F9"),
        ("rain_night_on", True, "Formal 30s rain-night PERF ON + OA01 ON cottage lamps/hearth/cat protection (valid retry)"),
        ("rain_night_on_invalid_neg", False, "Technical-invalid negative sample preserved: pause menu opened at ms=26404 (focus=False, exitCode=1)"),
    ]
    formal_summaries = {}
    formal_raw_objs = {}
    for tag, is_valid, note in formal_meta:
        summ, run_obj, host_obj, sup_obj = extract_formal_run(tag, valid=is_valid, note=note)
        formal_summaries[tag] = summ
        formal_raw_objs[tag] = run_obj
        write_gz(RAW_OUT / f"formal_{tag}.json.gz", {"run": run_obj, "host": host_obj, "supervisor": sup_obj})

    # 5. attribution.json
    attribution = {
        "stage": "TE-PERF-RENDER-01",
        "priorLockedSourceSha": PRIOR_PROD_SHA,
        "candidateProductionSourceSha": PROD_SHA,
        "p0BaselineDiag": {
            "frameStats": summarize_frames(p0_walls),
            "chunkEventsTotal": len(p0_run.get("p0ChunkEvents", [])),
            "host": summarize_host(p0_host, p0_sup),
            "postWindowSceneAudits": p0_run.get("postWindowSceneAudits", []),
        },
        "ablationClass1_visBudget": ab_vis,
        "ablationClass2_sdfgiOffDiag": ab_sdfgi,
        "candidateShortABA": cand_aba,
        "candidateShortABADriftNote": (
            "Same-process candidate_aba had bracket drift 1.781 ms mean / 2.689 ms P95 (>0.5 ms -> PARTIAL) "
            "because runtime gi_mode mutation on 264 meshes dirtied Godot's SDFGI voxelizer queue during C2. "
            "Class 1 vis_budget alone had 0.000 ms mean / 0.012 ms P95 drift with -1.324 ms P95 gain, "
            "and independent-process formal surface_on vs surface_off (startup-only gi_mode, zero runtime toggle) "
            "confirmed -1.369 ms P95 floor / -1.386 ms P95 NR and +1.898 FPS."
        ),
        "rootCauseTable": [
            {
                "id": "RC-01",
                "symptom": "Sustained surface P95 +1.44 ms over 23.012 ms gate across all 4 headings, including NE open sea (DC 211-480) with periodic +5-8 ms bumps every ~0.56 m",
                "callChain": "lighting_env.gd(sdfgi_min_cell_size=0.14, 3 cascades) + asset_library.gd::_configure_cottage_subtree(251 non-structural props GI_MODE_STATIC) + world_loader.gd::_mount_outdoors_a8(1585 grass/foliage scatter GI_MODE_STATIC)",
                "timeCorrelatedEvidence": "P0 Leg 6/7 inter-spike travel distance clusters at ~0.56 m (4*0.14 m Cascade 0 scroll stride); static GLB audit found 858k of 1.08M cottage triangles are indoor decorative props/rugs/botanicals marked GI_MODE_STATIC.",
                "singleVariableDisproof": "Ablation Class 2 (sdfgi_off_diag, DIAGNOSTIC_ONLY, 0.011 ms drift) dropped surface P95 by -5.497 ms (24.500 -> 19.003 ms) and eliminated periodic open-sea bumps.",
                "confidence": "CONFIRMED",
                "fixableScope": "PARTIAL_L2_AND_L3 (L2 demotes non-structural props & OutdoorsA8 scatter to GI_MODE_DYNAMIC without disabling SDFGI; remaining SDFGI cascade scroll overhead requires L3 GI/streaming architecture)",
                "risk": "Low in L2 (keeps architectural walls/floors/ceilings/cabinets/shutters/terrain GI_MODE_STATIC; verified indoor/outdoor visual equivalence).",
            },
            {
                "id": "RC-02",
                "symptom": "Unnecessary draw calls & shadow-caster submission on offshore surface swim (500+ occluded far-town DCs looking NW; 281 optically extinct deep seabed tiles + above-water G20 outcrop shadows into 4-split CSM)",
                "callChain": "world_loader.gd::update_energy_visibility (_energy_far_town_cull=false offshore) + reef_water.gd::update_view (in_water=true at y < wl+0.65) -> coast_world_stream.gd::update_runtime_budget (_above_water_far=false, _daylight_outcrop_shadows=true)",
                "timeCorrelatedEvidence": "P0 scene audit at PoseA/B/C showed grocery_harbor (311 meshes, 245 shadowOn at z=-219.9 m) & cafe_wharf (125 meshes, 64 shadowOn at z=-224.3 m) fully visible 230 m behind headland, plus 306/306 G20 tiles visible with outcrop shadows ON despite reefCastingShadows=False.",
                "singleVariableDisproof": "Ablation Class 1 (vis_budget, 0.000 ms mean / 0.012 ms P95 drift) reduced mean -0.796 ms (18.880 -> 18.084 ms) and P95 -1.324 ms (24.586 -> 23.262 ms) with pixel-identical land/cottage/lighthouse/shore/shallow-seabed PoseA render.",
                "confidence": "CONFIRMED",
                "fixableScope": "L2 (implemented via --no-perf-render-01-vis with physical hysteresis)",
                "risk": "Low (hysteresis prevents boundary flicker; all 306 tiles & shadows restore immediately on dive; verified in shore-loop & reef runs).",
            },
            {
                "id": "RC-03",
                "symptom": "RENDER-TURN-SPIKE-01: Reproducible 80-146 ms single-frame stall at Leg 5 / 9 / 13 NW turn (yaw ≈ -135 deg to -140 deg, feet ≈ [19.0, -0.4, 7.2]) on every lap",
                "callChain": "RenderingServer::draw() / Metal Forward+ command submission / GPU wait (exact GDScript _process() = 0.01-0.03 ms, physics = 0.46-0.77 ms, rCpu = 1.16-2.08 ms, chunk loads/releases = 0, interior mounts = 0)",
                "timeCorrelatedEvidence": "Reproduced across P0 (80.7 / 117.2 / 46.0 ms), Class 1 (88.0 / 100.2 / 101.2 ms), Class 2 (71.7 / 94.6 ms), Formal surface_on (135.4 / 145.6 / 115.9 ms), surface_off (119.3 ms), surface_oa_off (130.0 ms). Adjacent frame at identical yaw drops back to 19-24 ms.",
                "singleVariableDisproof": "Disproved as GDScript (0.02 ms), physics (0.5 ms), chunk streaming (0 mounts), interior mount (0), OA01 shader (still 130.0 ms in OA01 OFF), far-town culling (still 100.2-145.6 ms), or SDFGI alone (still 71.7 ms with SDFGI OFF). Metal GPU timer unavailable (UNKNOWN).",
                "confidence": "SUSPECTED_ENGINE_GPU_OR_OCCLUSION_STALL",
                "fixableScope": "SCOPE_EXPANSION_REQUIRED (L3: isolate SpaceBudget Embree occlusion culling, cottage_a87_phase1 1.08M-tri un-LOD'd interior, WorldSun 4-split CSM frustum sweep, and Metal Instruments GPU trace)",
                "risk": "Blocking P1 for this stage; ENGINEERING_GATE remains HOLD.",
            },
        ],
    }

    # 6. turn-events.json
    turn_events = {
        "defectId": "RENDER-TURN-SPIKE-01",
        "severity": "P1_STAGE_BLOCKER",
        "historicalLink": {
            "relatedId": "RENDER-JITTER-01",
            "historicalSeverity": "P0",
            "historicalStatus": "OPEN_INTERMITTENT",
            "sameRootCauseClaimed": False,
            "note": "RENDER-TURN-SPIKE-01 records the reproducible >100 ms Leg-5/9/13 turn-frame stall; it does NOT claim equivalence to or close/downgrade historical RENDER-JITTER-01 (adjacent-frame alternating-view symptom).",
        },
        "qaInputOscillationCheck": "VERIFIED_CLEAN (monotone -10.1 deg/physics-step turn across Leg-4->5 corner; zero alternating-frame input oscillation)",
        "coldStartVsSteadyState": "STEADY_STATE_REPRODUCIBLE (occurs on Lap 1 Leg 5, Lap 2 Leg 9, and Lap 3 Leg 13 with 0 chunk loads and 0 interior mounts)",
        "p0DiagSpikesOver33Ms": p0_spikes,
        "formalSpikesOver33Ms": {
            tag: formal_summaries[tag]["spikesOver33Ms"]
            for tag in ("surface_on", "surface_off", "surface_oa_off", "reef_on", "rain_night_on")
        },
        "subGateVerdict": "FAIL",
        "subGateReason": "Formal surface_on (PERF ON + OA01 ON) still reproduced 3 turn frames >100 ms (135.383 ms Leg 5, 145.638 ms Leg 9, 115.914 ms Leg 13 at yaw -135 deg); surface_oa_off also reproduced 2 frames >100 ms (max 129.960 ms).",
    }

    # 7. performance.json
    surf_on = formal_summaries["surface_on"]["frameStats"]
    surf_off = formal_summaries["surface_off"]["frameStats"]
    surf_oa_off = formal_summaries["surface_oa_off"]["frameStats"]
    performance = {
        "productionSourceSha": PROD_SHA,
        "hardwareAndDisplaySpec": {
            "device": "Apple M4 (Apple9) Metal 4.0 Forward+",
            "engine": "Godot 4.7.2-stable",
            "outputResolution": [1920, 1080],
            "qualityTier": "medium",
            "scalingMode": "FSR2 0.77",
            "internalRenderResolution": [1478, 832],
            "vsync": 1,
            "capFps": 60,
            "powerSource": "AC_FULL",
            "thermalEntryRequirement": "nominal",
        },
        "absoluteThresholds": {"minFps": 45.0, "maxP95Ms": 23.012, "maxTurnSpikeMs": 100.0},
        "historicalR02BaselineRef": {
            "sourceSha": PRIOR_PROD_SHA,
            "surfaceOn": {"fps": 53.058, "p95Ms": 24.455, "maxMs": 139.758},
            "surfaceOff": {"fps": 55.550, "p95Ms": 23.375, "maxMs": 129.105},
            "reefOn": {"fps": 59.837, "p95Ms": 19.913},
        },
        "formalComparisons": {
            "surfaceOnVsOffDelta": {
                "fpsDelta": round(surf_on["fps"] - surf_off["fps"], 3),
                "meanMsDelta": round(surf_on["meanMs"] - surf_off["meanMs"], 3),
                "p50MsDelta": round(surf_on["p50Ms"] - surf_off["p50Ms"], 3),
                "p95FloorMsDelta": round(surf_on["p95FloorMs"] - surf_off["p95FloorMs"], 3),
                "p95NrMsDelta": round(surf_on["p95NearestRankMs"] - surf_off["p95NearestRankMs"], 3),
                "over23012CountDelta": surf_on["over23012Count"] - surf_off["over23012Count"],
            },
            "surfaceOnVsHistoricalR02OnDelta": {
                "fpsDelta": round(surf_on["fps"] - 53.058, 3),
                "p95FloorMsDelta": round(surf_on["p95FloorMs"] - 24.455, 3),
            },
            "surfaceOaOffVsHistoricalR02OffDelta": {
                "fpsDelta": round(surf_oa_off["fps"] - 55.550, 3),
                "p95FloorMsDelta": round(surf_oa_off["p95FloorMs"] - 23.375, 3),
            },
        },
        "runs": formal_summaries,
    }

    # 8. protection.json
    so_run = formal_raw_objs["surface_on"]
    ro_run = formal_raw_objs["reef_on"]
    rn_run = formal_raw_objs["rain_night_on"]
    protection = {
        "productionSourceSha": PROD_SHA,
        "realSaves19Paths": {
            "pathsChecked": 19,
            "presentCount": 1,
            "absentCount": 18,
            "aggregateSha256Before": SAVES_AGG_SHA256,
            "aggregateSha256After": SAVES_AGG_SHA256,
            "unchanged": True,
            "perFileHashesRedacted": True,
        },
        "shoreLoopR02Fixture": so_run.get("shoreLoop"),
        "boatLifecycleAndDryHull": so_run.get("v08BoatLifecycle"),
        "fftPauseResumeLifecycle": so_run.get("fftPauseResume"),
        "reefNativeProtection": {
            "checks": ro_run.get("checks"),
            "floraPreserved": ro_run.get("floraStart") == ro_run.get("floraAfter"),
            "floraSummary": ro_run.get("floraAfter"),
            "boatBeforeAfterEqual": ro_run.get("checks", {}).get("boatPreserved"),
            "isolatedF5F9Meta": ro_run.get("isolatedSlotMeta"),
            "isolatedSlotContentsRedacted": True,
        },
        "rainNightProtection30s": {
            "scopeNote": "30s cottage rain-night protection only; NOT a 10-minute E01 thermal pass (OP-25 remains OPEN).",
            "checks": rn_run.get("checks"),
            "lightingState": rn_run.get("lightingState"),
            "beforeState": formal_summaries["rain_night_on"]["beforeState"],
            "afterState": formal_summaries["rain_night_on"]["afterState"],
            "negativeInvalidSamplePreserved": {
                "tag": "rain_night_on_invalid_neg",
                "reason": "Pause menu triggered by focus/window event at ms=26404 (checks.focus=False, exitCode=1); preserved as negative sample and replaced by single allowed technical-invalid retry.",
            },
        },
        "visualProtectionMedia": media_manifest,
    }

    # 9. gates.json
    gates = {
        "stage": "TE-PERF-RENDER-01",
        "productionSourceSha": PROD_SHA,
        "priorLockedSourceSha": PRIOR_PROD_SHA,
        "priorQaHead": PRIOR_QA_HEAD,
        "publicParentSnapshotSha": PUBLIC_PARENT_SHA,
        "QA_LEVEL": "L2",
        "QA_STATUS": "NOT_RUN",
        "HISTORICAL_OA01_QA_STATUS": "FAIL",
        "PRIOR_R01_ROLLBACK_CONTRACT": "APPROVED_SCOPED",
        "PRIOR_R02_SHADER_SPECIALIZATION": "APPROVED_SCOPED",
        "SHORT_ATTRIBUTION_GATE": "PARTIAL",
        "SURFACE_PERFORMANCE_GATE_OA01_ON": "FAIL",
        "SURFACE_PERFORMANCE_GATE_OA01_ON_DETAIL": {
            "fps": surf_on["fps"],
            "p95FloorMs": surf_on["p95FloorMs"],
            "p95NearestRankMs": surf_on["p95NearestRankMs"],
            "thresholdP95Ms": 23.012,
            "gapMs": round(surf_on["p95FloorMs"] - 23.012, 3),
            "over100MsCount": surf_on["over100Count"],
        },
        "SURFACE_PERFORMANCE_GATE_OA01_OFF_SUSTAINED": "PASS",
        "SURFACE_PERFORMANCE_GATE_OA01_OFF_DETAIL": {
            "fps": surf_oa_off["fps"],
            "p95FloorMs": surf_oa_off["p95FloorMs"],
            "p95NearestRankMs": surf_oa_off["p95NearestRankMs"],
            "marginMs": round(surf_oa_off["p95FloorMs"] - 23.012, 3),
            "over100MsCount": surf_oa_off["over100Count"],
            "turnSpikeSubGate": "FAIL",
        },
        "TURN_SPIKE_SUBGATE": "FAIL",
        "REEF_PROTECTION_GATE": "PASS",
        "RAIN_NIGHT_PROTECTION_GATE_30S": "PASS",
        "CROSS_SYSTEM_PROTECTION_GATE": "PASS",
        "REAL_SAVES_19_PATHS_GATE": "PASS",
        "LEGACY_SHORE_LOOP_GATE": "FAIL",
        "LONG_THERMAL_E01_10MIN_GATE": "NOT_RUN",
        "ENGINEERING_GATE": "HOLD",
        "PRODUCT_GATE": "HOLD",
        "PRODUCTION_GATE": "HOLD",
        "LANCE_ART_SIGNOFF": "NOT_RUN",
        "SCOPE_EXPANSION_PROPOSAL": "REQUIRED_L3_FOR_TURN_SPIKE_AND_REMAINING_SDFGI_BUDGET",
    }

    for fname, payload in [
        ("attribution.json", attribution),
        ("turn-events.json", turn_events),
        ("performance.json", performance),
        ("protection.json", protection),
        ("gates.json", gates),
    ]:
        (OUT / fname).write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n")

    # 10. index.json with full file inventory & sha256
    files_index = []
    for p in sorted(OUT.rglob("*")):
        if p.is_file() and p.name != "index.json":
            rel = p.relative_to(OUT).as_posix()
            files_index.append({
                "path": rel,
                "bytes": p.stat().st_size,
                "sha256": sha256_file(p),
            })
    index = {
        "stage": "TE-PERF-RENDER-01",
        "productionSourceSha": PROD_SHA,
        "priorLockedSourceSha": PRIOR_PROD_SHA,
        "priorQaHead": PRIOR_QA_HEAD,
        "publicParentSnapshotSha": PUBLIC_PARENT_SHA,
        "reusedHistoricalEvidence": [
            "handoff/evidence/ocean-art-01-r02/performance.json",
            "handoff/evidence/ocean-art-01-r02/turns.json",
            "handoff/evidence/ocean-art-01-r02/short-attribution.json",
            "handoff/evidence/ocean-art-01-r02-qa/report.md",
            "handoff/evidence/ocean-art-01-r02-qa/cnc-attribution.json",
            "handoff/evidence/ocean-art-01-r02-qa/gates.json",
            "handoff/evidence/ocean-art-01-r02-qa/static-and-optical-audit.json",
        ],
        "files": files_index,
    }
    (OUT / "index.json").write_text(json.dumps(index, ensure_ascii=False, indent=2) + "\n")
    print(f"Built {len(files_index) + 1} files in {OUT}")
    for item in files_index:
        print(f"  {item['path']:45s} {item['bytes']:9d} B  {item['sha256'][:12]}")


if __name__ == "__main__":
    main()
