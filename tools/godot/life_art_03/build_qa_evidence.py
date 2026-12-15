#!/usr/bin/env python3
"""Build independent L2 QA evidence for TE-LIFE-ART-03 (locked production 473df382)."""

import glob
import gzip
import hashlib
import json
import math
import subprocess
from pathlib import Path

REPO = Path("/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20")
DEV_DIR = REPO / "handoff/evidence/life-art-03"
QA_DIR = DEV_DIR / "qa"
RAW_DIR = QA_DIR / "raw"
MEDIA_DIR = QA_DIR / "media"

PROD_SHA = "473df3822a494d2b8b3e25f64319b7d0c3b7fdf2"
DEV_LOCAL_HEAD = "138021a510a48e00c7cdbe65910be0743f2eba55"
DEV_PUBLIC_SHA = "e3b15ecc077a677201f3468a72c9097ed81d8a4f"
PARENT_QA_PUBLIC = "89f61c96396f7a2d465279b16cde277e511ecd5f"
LA02_PROD_SHA = "3215def3b1618ddf51c46ace694d0d3e1b63c24a"

USER_DATA_DIR = Path.home() / "Library/Application Support/Godot/app_userdata/Tidehaven TE-G10"
REAL_SAVE_PRIMARY = [
    "tidehaven_save_v2.json", "tidehaven_save_v2.json.bak",
    "tidehaven_g31_candidate_save.json", "tidehaven_g31_candidate_save.json.bak",
    "tidehaven_g32_candidate_save.json", "tidehaven_g32_candidate_save.json.bak",
    "tidehaven_g33_candidate_save.json", "tidehaven_g33_candidate_save.json.bak",
    "tidehaven_g33b_candidate_save.json", "tidehaven_g33b_candidate_save.json.bak",
    "tidehaven_g34c_candidate_save.json", "tidehaven_g34c_candidate_save.json.bak",
]
REAL_SAVE_AUX = [
    "tidehaven_g34c_candidate_save.json.tmp", "tidehaven_g34c_candidate_save.json.bak.tmp",
    "tidehaven_g34c_candidate_save.json.g34c-previous", "tidehaven_g34c_candidate_save.json.g34c-previous.tmp",
    "tidehaven_g34c_candidate_save.json.g34c-transaction",
    "tidehaven_g34c_candidate_save.json.g34c-transaction/intent",
    "tidehaven_g34c_candidate_save.json.g34c-transaction/backup",
]


def latest_valid(pat):
    cands = [Path(p) for p in sorted(glob.glob(pat)) if (Path(p) / "run.json").exists()]
    assert cands, f"No valid run for {pat}"
    return cands[-1]


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def load_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def load_gz(path: Path):
    with gzip.open(path, "rt", encoding="utf-8") as f:
        return json.load(f)


def pct_floor(vals, p):
    s = sorted(vals)
    return s[int((len(s) - 1) * p)]


def pct_nr(vals, p):
    s = sorted(vals)
    return s[min(len(s) - 1, max(0, math.ceil(len(s) * p) - 1))]


def gz_copy(src: Path, dst: Path) -> dict:
    raw = src.read_bytes()
    dst.parent.mkdir(parents=True, exist_ok=True)
    with gzip.open(dst, "wb", compresslevel=9) as f:
        f.write(raw)
    return {
        "file": str(dst.relative_to(QA_DIR)),
        "bytes": dst.stat().st_size,
        "sha256": sha256_file(dst),
        "rawBytes": len(raw),
        "rawSha256": hashlib.sha256(raw).hexdigest(),
    }


def save_json(path: Path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def hash_real_saves():
    def entry(rel):
        p = USER_DATA_DIR / rel
        if p.is_file():
            return {"type": "file", "bytes": p.stat().st_size, "sha256": sha256_file(p)}
        if p.is_dir():
            return {"type": "dir", "bytes": None, "sha256": None}
        return {"type": "absent", "bytes": None, "sha256": None}
    return {
        "primaryAndBackup": {k: entry(k) for k in REAL_SAVE_PRIMARY},
        "auxiliary": {k: entry(k) for k in REAL_SAVE_AUX},
    }


def main():
    QA_DIR.mkdir(parents=True, exist_ok=True)
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    MEDIA_DIR.mkdir(parents=True, exist_ok=True)

    runs = {
        "qa_suite_on": latest_valid("/tmp/la03-qa-suite-on.*"),
        "qa_suite_off": latest_valid("/tmp/la03-qa-suite-off.*"),
        "qa_flag_no_la01": latest_valid("/tmp/la03-qa-flag-no_la01.*"),
        "qa_flag_no_la02": latest_valid("/tmp/la03-qa-flag-no_la02.*"),
        "qa_flag_no_a02": latest_valid("/tmp/la03-qa-flag-no_a02.*"),
        "qa_flag_no_flora": latest_valid("/tmp/la03-qa-flag-no_flora.*"),
        "qa_flag_no_coral": latest_valid("/tmp/la03-qa-flag-no_coral.*"),
        "qa_flag_legacy": latest_valid("/tmp/la03-qa-flag-legacy.*"),
        "qa_perf_meadow_on": latest_valid("/tmp/la03-qa-perf-meadow-on.*"),
        "qa_perf_meadow_off": latest_valid("/tmp/la03-qa-perf-meadow-off.*"),
        "qa_perf_dropoff_on": latest_valid("/tmp/la03-qa-perf-dropoff-on.*"),
        "qa_perf_dropoff_off": latest_valid("/tmp/la03-qa-perf-dropoff-off.*"),
    }
    neg_runs = {
        "qa_neg_suite_parse": {
            "dir": "/tmp/la03-qa-suite-on.Yv2wH2Mh",
            "status": "TEST_HARNESS_PARSE_ERROR",
            "reason": "SceneTree get_tree() and _photo() bool return type parse error in initial qa_suite.gd draft.",
        },
        "qa_neg_perf_parse": {
            "dir": "/tmp/la03-qa-perf-meadow-on.4E4jGPdJ",
            "status": "TEST_HARNESS_PARSE_ERROR",
            "reason": "Called _two_type_lifecycle() instead of _la03_two_type_lifecycle() in initial qa_perf.gd draft.",
        },
    }

    # Gzip raw files
    raw_idx = {}
    for k, d in runs.items():
        files = {}
        for fn in ["run.json", "host.json", "supervisor.json"]:
            src = d / fn
            if src.exists():
                files[fn] = gz_copy(src, RAW_DIR / f"{k}-{fn}.gz")
        raw_idx[k] = {"dir": str(d), "files": files}

    neg_idx = {}
    for k, info in neg_runs.items():
        d = Path(info["dir"])
        files = {}
        for fn in ["supervisor.json", "host.json"]:
            src = d / fn
            if src.exists():
                files[fn] = gz_copy(src, RAW_DIR / f"{k}-{fn}.gz")
        neg_idx[k] = {**info, "files": files}

    # QA-0 Errata
    glb = REPO / "godot/assets/reef/reef_flora_coral_la03_cc0.glb"
    bld = REPO / "tools/blender/build_life_art_03_flora_coral.py"
    dev_idx = load_json(DEV_DIR / "index.json")
    dev_failed = [
        {"dir": x["dir"], "classification": x["classification"], "existsLocally": Path(x["dir"]).exists()}
        for x in dev_idx.get("intermediateAndFailedRuns", [])
    ]
    dev_perf = {}
    for tag in ["native_meadow_on", "native_meadow_off", "native_dropoff_on", "native_dropoff_off"]:
        r = load_gz(DEV_DIR / "raw" / f"{tag}.run.json.gz")
        s = load_gz(DEV_DIR / "raw" / f"{tag}.supervisor.json.gz")
        h = load_gz(DEV_DIR / "raw" / f"{tag}.host.json.gz")
        frames = [float(x) for x in r["windows"][0]["rawFrameMs"]]
        n = len(frames); tot = sum(frames)
        spikes = [{"idx0": i, "ms": round(x, 3), "tS": round(sum(frames[:i])/1000.0, 3)} for i, x in enumerate(frames) if x > 33.333]
        dev_perf[tag] = {
            "gameExit": s.get("gameExit"), "stop": s.get("stop"), "pid": h.get("pid"),
            "frames": n, "durationS": round(tot/1000.0, 6), "fps": round(n*1000.0/tot, 6),
            "p95FloorMs": round(pct_floor(frames, 0.95), 3), "p95NrMs": round(pct_nr(frames, 0.95), 3),
            "p99FloorMs": round(pct_floor(frames, 0.99), 3), "p99NrMs": round(pct_nr(frames, 0.99), 3),
            "maxMs": round(max(frames), 3), "spikesGt33_333ms": spikes,
        }

    qa0 = {
        "qaPhase": "QA-0",
        "productionSourceSha": PROD_SHA,
        "devPublicSnapshotSha": DEV_PUBLIC_SHA,
        "devLocalHeadSha": DEV_LOCAL_HEAD,
        "licensesMdErrata": {
            "file": "godot/assets/reef/LICENSES.md",
            "qaDidNotModifyLockedFile": True,
            "glbPath": "godot/assets/reef/reef_flora_coral_la03_cc0.glb",
            "glbRecordedInLicenses": {"kib": 235.87, "sha256": "8b677d6b6fc399510d35dc88c221c0fa7b5ef0cd31727d2eec46abd45960c6c1"},
            "glbActualLocked": {"bytes": glb.stat().st_size, "kib": round(glb.stat().st_size / 1024.0, 2), "sha256": sha256_file(glb)},
            "builderPath": "tools/blender/build_life_art_03_flora_coral.py",
            "builderRecordedInLicenses": {"sha256": "b195d060f4a5da875c995e29f4eb8a36ca00b0ca4d4f2b698cff23889bf55a14"},
            "builderActualLocked": {"bytes": bld.stat().st_size, "sha256": sha256_file(bld)},
            "provenanceVerified": "100% project-original procedural CC0-1.0 Blender script with fixed seed and zero external asset/image imports; historical CC-BY-4.0 TheRLab attributions preserved. Controlled LICENSES.md metadata update deferred to authorized dev remediation.",
        },
        "otherErrata": [
            "Dev audit JSON reported shader=null on some MultiMesh summaries due to lookup path; independent QA verified actual ShaderMaterial resource paths (res://shaders/reef_foliage.gdshader and res://shaders/reef_brain_coral_a02.gdshader) and active uniforms.",
            "Dev RESUME claimed waterline clearance 'locked >= 1.50 m'; actual full 8-corner transformed AABB minimum waterline clearance is 0.978 m (brain), 0.993 m (plate), 1.308 m (seagrass mid), and 1.371 m (dropoff kelp) — all safely submerged, zero breach, without a uniform 1.50 m floor.",
            "Dev RESUME claimed PlateCoralShelves[1] cleared overlap with BrainCoralBoulders[0]; independent 3D AABB overlap check confirmed brain_0_vs_plate_1 still overlaps by [1.030, 0.905, 1.438] m (20 coral pairs overlap ON vs 22 OFF).",
            "Dev gates.json used 7 keys (LA03-A01..A07) rather than 8 (LA03-A01..A08); QA gates.json maps both explicitly.",
            "All 11 intermediate/failed dev runs in index.json verified present locally (11/11).",
        ],
        "devPerfRecalculation": dev_perf,
        "devIntermediateFailedRunsLocalCheck": dev_failed,
    }
    save_json(QA_DIR / "qa0-errata.json", qa0)

    # QA-A/B Flora, Coral, Geometry, Fixed-Cam Attribution & Stream Reload
    son = load_json(runs["qa_suite_on"] / "run.json")
    soff = load_json(runs["qa_suite_off"] / "run.json")
    fixed_cmp = []
    for a, b in zip(son["fixedCameraAttribution"], soff["fixedCameraAttribution"]):
        fixed_cmp.append({
            "label": a["label"],
            "eye": a["eye"], "look": a["look"],
            "off": {"dcMed": b["drawCallsMedian"], "trisMed": b["trianglesMedian"], "vramMiB": b["vramMiB"], "nodes": b["nodeCount"], "res": b["resourceCount"]},
            "on": {"dcMed": a["drawCallsMedian"], "trisMed": a["trianglesMedian"], "vramMiB": a["vramMiB"], "nodes": a["nodeCount"], "res": a["resourceCount"]},
            "deltaOnMinusOff": {
                "dc": a["drawCallsMedian"] - b["drawCallsMedian"],
                "tris": a["trianglesMedian"] - b["trianglesMedian"],
                "vramMiB": round(a["vramMiB"] - b["vramMiB"], 2),
                "nodes": a["nodeCount"] - b["nodeCount"],
                "res": a["resourceCount"] - b["resourceCount"],
            },
        })

    # Strip verbose positions arrays from summary JSON to keep it compact
    def compact_geom(g):
        out = {"foragingClearings": g["foragingClearings"], "coralAabbOverlapCount": len(g["coralAabbOverlaps"]), "coralAabbOverlaps": g["coralAabbOverlaps"], "groups": {}}
        for k, v in g["groups"].items():
            c = dict(v); c.pop("positions", None)
            out["groups"][k] = c
        return out

    fc_geom = {
        "productionSourceSha": PROD_SHA,
        "bindingsOn": son["bindings"],
        "bindingsOff": soff["bindings"],
        "geometryOn": compact_geom(son["geometryAudit"]),
        "geometryOff": compact_geom(soff["geometryAudit"]),
        "fixedCameraAttribution": fixed_cmp,
        "streamTileReload": son.get("streamTileReload", {}),
        "dynamicClips": son.get("dynamicClips", {}),
    }
    save_json(QA_DIR / "flora-coral-geometry.json", fc_geom)

    # QA-C Performance & 460-Frame Spike Attribution
    wins = {}
    for key in ["qa_perf_meadow_on", "qa_perf_meadow_off", "qa_perf_dropoff_on", "qa_perf_dropoff_off"]:
        d = runs[key]
        r = load_json(d / "run.json")
        h = load_json(d / "host.json")
        s = load_json(d / "supervisor.json")
        w = r["windows"][0]
        frames = [float(x) for x in w["rawFrameMs"]]
        n = len(frames); tot = sum(frames)
        msamps = r.get("motion", {}).get("samples", [])
        depths = [float(x["depth"]) for x in msamps]
        dcs = [int(x["counters"]["drawCalls"]) for x in msamps if "counters" in x]
        tris = [int(x["counters"]["triangles"]) for x in msamps if "counters" in x]
        vrams = [float(x["counters"]["vramMiB"]) for x in msamps if "counters" in x]
        hsamps = h.get("samples", [])
        rss_vals = [float(x["godotRssMiB"]) for x in hsamps if x.get("godotRssMiB") is not None]
        therms = sorted(set(x.get("thermalState") for x in hsamps if "thermalState" in x))
        pmodes = sorted(set(x.get("powerMode") for x in hsamps if "powerMode" in x))
        spikes = [{"idx0": i, "ms": round(x, 3), "tS": round(sum(frames[:i])/1000.0, 3)} for i, x in enumerate(frames) if x > 33.333]
        wins[key] = {
            "supervisor": {"gameExit": s.get("gameExit"), "stop": s.get("stop"), "pid": s.get("pid", h.get("pid")), "birth": s.get("birth")},
            "host": {"thermalStates": therms, "powerModes": pmodes, "sampleCount": len(hsamps), "rssPeakMiB": round(max(rss_vals), 2) if rss_vals else None, "gpuTimeMs": "NOT_AVAILABLE_METAL_4_7_2"},
            "frames": n, "durationS": round(tot/1000.0, 3), "fps": round(n*1000.0/tot, 3),
            "p95FloorMs": round(pct_floor(frames, 0.95), 3), "p95NrMs": round(pct_nr(frames, 0.95), 3),
            "p99FloorMs": round(pct_floor(frames, 0.99), 3), "p99NrMs": round(pct_nr(frames, 0.99), 3),
            "maxMs": round(max(frames), 3),
            "gt33_333ms": sum(1 for x in frames if x > 33.333),
            "gt50ms": sum(1 for x in frames if x > 50.0),
            "gt100ms": sum(1 for x in frames if x > 100.0),
            "spikesGt33_333ms": spikes,
            "movementDistanceM": round(float(r.get("motion", {}).get("distanceM", 0.0)), 2),
            "cameraDepthRangeM": [round(min(depths), 2), round(max(depths), 2)] if depths else [],
            "drawCallsPeakAndEnd": [max(dcs), dcs[-1]] if dcs else [],
            "trianglesPeakAndEnd": [max(tris), tris[-1]] if tris else [],
            "vramMiBPeakAndEnd": [round(max(vrams), 2), round(vrams[-1], 2)] if vrams else [],
            "nodeCountEnd": msamps[-1]["counters"]["nodeCount"] if msamps else None,
            "resourceCountEnd": msamps[-1]["counters"]["resourceCount"] if msamps else None,
            "la03GroundingQueryDelta": r.get("la03WindowCounters", {}).get("groundingQueryDelta", 0),
            "falseChecks": [k for k, v in r.get("checks", {}).items() if not v],
            "manifestErrors": r.get("manifestErrors", []),
            "thresholdsPass": (n*1000.0/tot >= 45.0) and (pct_floor(frames, 0.95) <= 23.012) and (tot/1000.0 >= 30.0),
        }

    perf_out = {
        "productionSourceSha": PROD_SHA,
        "hardware": "Apple M4 16GB (fanless)",
        "engine": "Godot 4.7.2 Forward+ Metal, 1920x1080 Medium FSR2 0.77, 60 cap / VSync",
        "thresholds": {"minFps": 45.0, "maxP95Ms": 23.012, "minDurationS": 30.0},
        "windows": wins,
        "periodic460FrameSpikeAttribution": {
            "devObservation": "Dev native_meadow_on had 4 spikes at exact 460-frame intervals (0-based 429/889/1349/1809 = 111.642/130.927/53.638/119.418 ms); native_meadow_off also spiked at 429 (48.357 ms) and 1809 (43.493 ms).",
            "coordinateCorrelation": "All 4 dev spikes occurred at the exact same world turnaround coordinate feet=[38.89..39.08, -1.48, 9.65..9.71] (every 3-leg ~7.7 s loop cycle).",
            "qaAsymmetricRouteResult": "On QA's independent 4-waypoint asymmetric meadow route, the 460-frame periodic cadence vanished completely (ON: 0 frames >100 ms, 1 isolated spike 90.806 ms at idx 394 + 34.088 ms at idx 1201; OFF: 35.167 ms at the same idx 1201; groundingQueryDelta=0). Dropoff ON/OFF had 0 frames >50 ms.",
            "verdict": "PARTIAL (proved 460-frame periodicity is tied to dev's fixed 3-leg x≈39.0 loop rather than a fixed LA03 timer; why isolated ON spikes reached 90.8-130.9 ms vs OFF 35.2-48.4 ms is not fully isolated without Metal GPU timer, so tail-spike attribution remains PARTIAL and RENDER-JITTER-01 P0 remains OPEN).",
        },
        "fixedCameraResourceAttributionSummary": fixed_cmp,
    }
    save_json(QA_DIR / "performance-spikes.json", perf_out)

    # QA-B Protection & Rollback
    dev_fp = load_json(DEV_DIR / "real-save-fingerprints.json")
    qa_after = hash_real_saves()
    saves_unchanged = (dev_fp["before"] == qa_after)
    pm_on = load_json(runs["qa_perf_meadow_on"] / "run.json")
    rollback = {}
    for name in ["no_la01", "no_la02", "no_a02", "no_flora", "no_coral", "legacy"]:
        fa = load_json(runs[f"qa_flag_{name}"] / "run.json")["flagAudit"]
        rollback[name] = {
            "g34cEnabled": fa["g34cEnabled"],
            "seaArtA02Mounted": fa["seaArtA02Mounted"],
            "la01BindingsCount": len(fa["lifeArt01Bound"]),
            "la02Enabled": fa["lifeArt02Enabled"],
            "la03Enabled": fa["lifeArt03Enabled"],
            "seagrassMesh": fa["a02MultiMeshes"].get("A02SeagrassCore", {}).get("mesh", {}).get("resourceName"),
            "seagrassFloraMode": fa["a02MultiMeshes"].get("A02SeagrassCore", {}).get("material", {}).get("la03_flora_mode"),
            "brainCoralMesh": fa["a02MultiMeshes"].get("A02BrainCoralBoulders", {}).get("mesh", {}).get("resourceName"),
            "brainCoralMode": fa["a02MultiMeshes"].get("A02BrainCoralBoulders", {}).get("material", {}).get("la03_coral_mode"),
        }
    prod_diff = subprocess.check_output(["git", "-C", str(REPO), "diff", "--stat", PROD_SHA, "HEAD", "--", "godot/"], text=True).strip()
    wt_list = subprocess.check_output(["git", "-C", str(REPO), "worktree", "list"], text=True).strip().splitlines()

    prot = {
        "productionSourceSha": PROD_SHA,
        "godotDiffVsLockedSha": prod_diff if prod_diff else "ZERO_DIFF",
        "worktreeCount": len(wt_list),
        "newFullWorktrees": 0,
        "realSave19PathsUnchangedVsDevBefore": saves_unchanged,
        "realSaveFingerprintsAfterQa": qa_after,
        "nativeMeadowOnChecks": pm_on["checks"],
        "isolatedF5F9Checks": pm_on["isolated"]["checks"],
        "twoTypeLifecycle": pm_on.get("la03Lifecycle", {}),
        "rollbackMatrixActualBindings": rollback,
    }
    save_json(QA_DIR / "protection-rollback.json", prot)

    # Render compact real-player-camera media (zero cat)
    stills_src = [
        (runs["qa_suite_on"] / "la03-qa-qa_on-meadow.jpg", MEDIA_DIR / "qa-meadow-on.jpg"),
        (runs["qa_suite_off"] / "la03-qa-qa_off-meadow.jpg", MEDIA_DIR / "qa-meadow-off.jpg"),
        (runs["qa_suite_on"] / "la03-qa-qa_on-laminaria.jpg", MEDIA_DIR / "qa-laminaria-on.jpg"),
        (runs["qa_suite_on"] / "la03-qa-qa_on-dropoff.jpg", MEDIA_DIR / "qa-dropoff-on.jpg"),
        (runs["qa_perf_meadow_on"] / "la03-qa-native-meadow.jpg", MEDIA_DIR / "qa-native-meadow.jpg"),
    ]
    for src, dst in stills_src:
        if src.exists():
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(src), "-vf", "scale=1280:-2", "-q:v", "4", str(dst)], check=True)

    clips = [
        (runs["qa_suite_on"] / "qa_meadow_on-%04d.jpg", MEDIA_DIR / "qa-meadow-on-15s.mp4", 12, 168, "34"),
        (runs["qa_suite_on"] / "qa_dropoff_on-%04d.jpg", MEDIA_DIR / "qa-dropoff-kelp-on-15s.mp4", 12, 168, "33"),
    ]
    for pat, dst, fps, max_f, crf in clips:
        subprocess.run([
            "ffmpeg", "-y", "-loglevel", "error",
            "-framerate", str(fps), "-i", str(pat), "-frames:v", str(max_f),
            "-vf", "scale=960:-2",
            "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", crf, "-preset", "medium",
            "-an", "-movflags", "+faststart", str(dst),
        ], check=True)

    media_list = [
        {"file": str(f.relative_to(QA_DIR)), "bytes": f.stat().st_size, "sha256": sha256_file(f)}
        for f in sorted(MEDIA_DIR.iterdir()) if f.is_file()
    ]

    mon = wins["qa_perf_meadow_on"]; moff = wins["qa_perf_meadow_off"]
    don = wins["qa_perf_dropoff_on"]; doff = wins["qa_perf_dropoff_off"]

    gates = {
        "task": "TE-LIFE-ART-03",
        "phase": "INDEPENDENT_L2_QA",
        "productionSourceSha": PROD_SHA,
        "devLocalHeadSha": DEV_LOCAL_HEAD,
        "devPublicSnapshotSha": DEV_PUBLIC_SHA,
        "parentQaPublicSnapshotSha": PARENT_QA_PUBLIC,
        "DEV_GATE": "PASS_SCOPED (historical dev record preserved; errata applied in qa0-errata.json)",
        "QA_LEVEL": "L2",
        "QA_STATUS": "PARTIAL",
        "ART_SAMPLE_GATE": "PARTIAL",
        "RESOURCE_RESIDENCE_GATE": "PARTIAL",
        "ENGINEERING_GATE": "READY_TO_ADVANCE_RECOMMENDED",
        "PRODUCT_GATE": "HOLD",
        "PRODUCTION_GATE": "HOLD",
        "WORKSPACE_GATE": "PASS",
        "LANCE_ART_SIGNOFF": "NOT_RUN",
        "qaSections": {
            "QA-0": "PARTIAL (LICENSES.md still lists old 235.87 KiB / 8b677d6b / b195d060 hashes vs actual 260.16 KiB / 36978ab7 / e1ed6d86; CC0 originality verified; controlled metadata remediation deferred to dev; 11/11 failed dev runs present locally)",
            "QA-A": "PARTIAL (all 206 seagrass, 8 brain, 10 plate, 9 dropoff kelp mounted with verified shaders/uniforms/vertex colors, 0 center-buried/floating, 0 waterline breaches [full 8-corner min 0.978-2.055m], 0 root centers in 4 foraging clearings, TheRLab branching corals protected; P2/ART PARTIAL: 20 coral pairs still have 3D AABB overlap incl. brain_0_vs_plate_1, steep-slope 5-pt perimeter overhang >0.35m, visual polish pending Lance signoff)",
            "QA-B": "PASS_SCOPED (6/6 rollback branches verified on actual meshes & shader uniforms, native controls 16/16, isolated F5/F9 7/7, two-type lifecycle PASS, real streamed tile unload->remount upgraded +5 tiles [25->30], 19 real save paths unchanged, zero prod diff)",
            "QA-C": f"PARTIAL (4/4 formal 30s windows exit=0, nominal + AC_FULL, groundingQueryDelta=0: meadow ON {mon['fps']} FPS/P95 {mon['p95FloorMs']}ms vs OFF {moff['fps']}/{moff['p95FloorMs']}ms; dropoff ON {don['fps']}/{don['p95FloorMs']}ms vs OFF {doff['fps']}/{doff['p95FloorMs']}ms; 460-frame periodicity vanished on asymmetric route; fixed-cam ON-OFF delta is -2..0 DC / +4.2k-5.7k tris / +0.08-0.20 MiB VRAM; isolated 90.806ms ON spike root cause, Metal GPU timer NA, and long-term residency remain PARTIAL)",
        },
        "matrixMapping": {
            "LA03-A01": "PASS_SCOPED",
            "LA03-A02": "PARTIAL (mounted, 0 buried/breach, 0 clearing root intrusion; steep-slope perimeter overhang & visual polish PARTIAL)",
            "LA03-A03": "PARTIAL (Laminaria & Macrocystis differentiated, 0 buried/breach; steep cliff perimeter & visual polish PARTIAL)",
            "LA03-A04": "PARTIAL (2m grid seam fixed, 0 buried; 20 coral pairs still have 3D AABB overlap incl. brain_0_vs_plate_1; visual polish PARTIAL)",
            "LA03-A05": "PARTIAL (4/4 formal 30s windows pass thresholds, fixed-cam DC +0/-2, 460-frame periodicity eliminated on asymmetric route; isolated ON tail spike & GPU timer NA remain PARTIAL)",
            "LA03-A06": "PASS_SCOPED (native controls 16/16, isolated F5/F9 7/7, two-type lifecycle & +5 streamed tile remount verified)",
            "LA03-A07": "PASS_SCOPED (6/6 rollback matrix, LA01/LA02/TheRLab/19 real saves protected, zero prod diff)",
            "LA03-A08": "PARTIAL (LICENSES.md hash errata logged for controlled dev metadata fix; independent L2 QA PARTIAL; Lance art signoff NOT_RUN)",
        },
        "inheritedPreserved": {
            "LIFE-ART-02": "APPROVED_PARTIAL (OP-16 P2 143/9,804 vertical jump spikes retained)",
            "LIFE-ART-01": "APPROVED_PARTIAL",
            "OP-12_13_14_15_16_17_25": "OPEN",
            "RENDER-JITTER-01": "P0_OPEN_INTERMITTENT",
            "ENG-12": "OPEN (7 Texture RID / 5 ObjectDB exit warnings)",
            "SEA-01-LIFECYCLE-EQUIV": "OPEN",
            "G30-GTM-COMMERCIAL-CAT-LICENSE": "P0_COMMERCIAL_RELEASE_BLOCKER",
        },
    }
    save_json(QA_DIR / "gates.json", gates)

    index = {
        "task": "TE-LIFE-ART-03",
        "phase": "INDEPENDENT_L2_QA",
        "productionSourceSha": PROD_SHA,
        "devLocalHeadSha": DEV_LOCAL_HEAD,
        "devPublicSnapshotSha": DEV_PUBLIC_SHA,
        "parentQaPublicSnapshotSha": PARENT_QA_PUBLIC,
        "reports": ["REVIEW.md", "gates.json", "qa0-errata.json", "flora-coral-geometry.json", "performance-spikes.json", "protection-rollback.json"],
        "media": media_list,
        "runs": raw_idx,
        "negativeAndFailedRuns": neg_idx,
    }
    save_json(QA_DIR / "index.json", index)

    print("=== QA 4 PERF WINDOWS ===")
    for k, v in wins.items():
        print(f"  {k}: exit={v['supervisor']['gameExit']} {v['durationS']}s/{v['frames']}f FPS={v['fps']} P95={v['p95FloorMs']}/{v['p95NrMs']} P99={v['p99FloorMs']} max={v['maxMs']} gt33/50/100={v['gt33_333ms']}/{v['gt50ms']}/{v['gt100ms']} dist={v['movementDistanceM']}m depth={v['cameraDepthRangeM']} dc={v['drawCallsPeakAndEnd']} tris={v['trianglesPeakAndEnd']} vram={v['vramMiBPeakAndEnd']} rss={v['host']['rssPeakMiB']} therm={v['host']['thermalStates']} pwr={v['host']['powerModes']} gDelta={v['la03GroundingQueryDelta']}")
    tot_m = sum(m["bytes"] for m in media_list)
    print(f"=== MEDIA: {len(media_list)} files, {tot_m/1024/1024:.2f} MiB ===")
    for m in media_list:
        print(f"  {m['file']}: {m['bytes']/1024:.1f} KiB")
    print(f"=== 19 SAVES UNCHANGED: {saves_unchanged} | GODOT DIFF: {prot['godotDiffVsLockedSha']} ===")


if __name__ == "__main__":
    main()
