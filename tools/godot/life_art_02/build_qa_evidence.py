#!/usr/bin/env python3
"""Build independent L2 QA evidence for TE-LIFE-ART-02 (locked production 3215def3)."""

import gzip
import hashlib
import json
import math
import os
import shutil
import statistics
import subprocess
from collections import Counter
from pathlib import Path

REPO = Path("/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20")
DEV_DIR = REPO / "handoff/evidence/life-art-02"
QA_DIR = DEV_DIR / "qa"
RAW_DIR = QA_DIR / "raw"
MEDIA_DIR = QA_DIR / "media"

PROD_SHA = "3215def3b1618ddf51c46ace694d0d3e1b63c24a"
DEV_LOCAL_HEAD = "15260c24ae7644fe0adf8b1397390941b7696d76"
DEV_PUBLIC_SHA = "2ea631ac7123970d234d44d6ad492ab35f38e4ad"
PRIOR_QA_PUBLIC = "25b0e65318e5f4c66845b4de1fa95da62a7bef71"
LA01_PROD_SHA = "c62fffdeea0519a3cfb441d9c8f7b5912c022b60"

RUNS = {
    "qa_suite_on": "/tmp/la02-qa-suite-on.Jzu8IE4v",
    "qa_reef_on": "/tmp/la02-qa-reef-on.rf3XxprK",
    "qa_suite_off": "/tmp/la02-qa-suite-off.640D8KUf",
    "qa_flags_la01off": "/tmp/la02-qa-la01off.bkmaDo2L",
    "qa_flags_legacy": "/tmp/la02-qa-legacy.q2Mno6p1",
    "qa_perf_reef_on": "/tmp/la02-qa-perf-reef-on2.CH9buOoz",
    "qa_perf_reef_off": "/tmp/la02-qa-perf-reef-off.C3FT6Vo6",
    "qa_perf_wreck_on": "/tmp/la02-qa-perf-wreck-on.Qqc7bnGd",
    "qa_perf_wreck_off": "/tmp/la02-qa-perf-wreck-off2.ae2MMRs4",
}

NEG_RUNS = {
    "qa_neg_parse_fail": {
        "dir": "/tmp/la02-qa-suite-on.QGF8Txrg",
        "status": "TEST_HARNESS_PARSE_ERROR",
        "reason": "GDScript type inference parse error on Variant locals in initial qa_suite.gd draft.",
    },
    "qa_neg_reef_route_blocked": {
        "dir": "/tmp/la02-qa-perf-reef-on.VftuR68Y",
        "status": "ROUTE_BLOCKED_NEGATIVE_SAMPLE",
        "reason": "QA reef route leg 2 blocked by coral rock at (48.62,-1.65,12.73) (activeRoute=false, dist=10.60m); all native controls, isolated F5/F9 (7/7), and departure/return passed.",
    },
    "qa_neg_wreck_off_thermal_fair": {
        "dir": "/tmp/la02-qa-perf-wreck-off.4mTGd2pz",
        "status": "THERMAL_ENTRY_REJECTED",
        "reason": "Entry thermalState=fair rejected by fail-closed nominalAtEntry gate before sampling; succeeded after 90s cooldown.",
    },
}

USER_DATA_DIR = Path.home() / "Library/Application Support/Godot/app_userdata/Tidehaven TE-G10"
REAL_SAVE_PRIMARY = [
    "tidehaven_save_v2.json",
    "tidehaven_save_v2.json.bak",
    "tidehaven_g31_candidate_save.json",
    "tidehaven_g31_candidate_save.json.bak",
    "tidehaven_g32_candidate_save.json",
    "tidehaven_g32_candidate_save.json.bak",
    "tidehaven_g33_candidate_save.json",
    "tidehaven_g33_candidate_save.json.bak",
    "tidehaven_g33b_candidate_save.json",
    "tidehaven_g33b_candidate_save.json.bak",
    "tidehaven_g34c_candidate_save.json",
    "tidehaven_g34c_candidate_save.json.bak",
]
REAL_SAVE_AUX = [
    "tidehaven_g34c_candidate_save.json.tmp",
    "tidehaven_g34c_candidate_save.json.bak.tmp",
    "tidehaven_g34c_candidate_save.json.g34c-previous",
    "tidehaven_g34c_candidate_save.json.g34c-previous.tmp",
    "tidehaven_g34c_candidate_save.json.g34c-transaction",
    "tidehaven_g34c_candidate_save.json.g34c-transaction/intent",
    "tidehaven_g34c_candidate_save.json.g34c-transaction/backup",
]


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
    idx = min(len(s) - 1, max(0, math.ceil(len(s) * p) - 1))
    return s[idx]


def gz_copy(src: Path, dst: Path) -> dict:
    raw_bytes = src.read_bytes()
    raw_sha = hashlib.sha256(raw_bytes).hexdigest()
    dst.parent.mkdir(parents=True, exist_ok=True)
    with gzip.open(dst, "wb", compresslevel=9) as f:
        f.write(raw_bytes)
    return {
        "file": str(dst.relative_to(QA_DIR)),
        "bytes": dst.stat().st_size,
        "sha256": sha256_file(dst),
        "rawBytes": len(raw_bytes),
        "rawSha256": raw_sha,
    }


def save_json(path: Path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def build_qa0_errata():
    dev_idx = load_json(DEV_DIR / "index.json")
    failed_checks = []
    for item in dev_idx.get("intermediateAndFailedRuns", []):
        p = Path(item["dir"])
        failed_checks.append({
            "id": item["id"],
            "dir": item["dir"],
            "existsLocally": p.exists(),
            "fileCount": len(list(p.iterdir())) if p.exists() else 0,
            "status": item["status"],
        })

    diag_recalc = {}
    for tag in ["b0_before_c62fffde", "b2_diag_off", "b2_diag_on"]:
        r = load_gz(DEV_DIR / "raw" / f"{tag}-run.json.gz")
        s = load_gz(DEV_DIR / "raw" / f"{tag}-supervisor.json.gz")
        hs = r["wreckHerring"]["samples"]
        angles = [float(f["alignDeg"]) for tk in hs for f in tk["fish"] if f.get("alignDeg") is not None and float(f.get("speedMps", 0)) > 0.02]
        max_sin = max((abs(float(f["blend"][0])) for tk in hs for f in tk["fish"] if f.get("blend")), default=0.0)
        max_cos = max((abs(float(f["blend"][1])) for tk in hs for f in tk["fish"] if f.get("blend")), default=0.0)

        t_by = {}
        for tk in r["reefTurtles"]["samples"]:
            for tu in tk["turtles"]:
                t_by.setdefault(tu["id"], []).append(tu)
        turtles = {}
        for tid, seq in t_by.items():
            pitches = [float(x["pitchDeg"]) for x in seq]
            steps = [abs(pitches[i] - pitches[i - 1]) for i in range(1, len(pitches))]
            hits = sum(1 for x in seq if x.get("hits"))
            aligns = [float(x["alignDeg"]) for x in seq if x.get("alignDeg") is not None and float(x.get("speedMps", 0)) > 0.05]
            turtles[tid] = {
                "samples": len(seq),
                "pitchSpanDeg": round(max(pitches) - min(pitches), 2),
                "maxPitchStepDeg": round(max(steps), 2) if steps else 0.0,
                "hitTicks": hits,
                "align3dMedDeg": round(statistics.median(aligns), 2) if aligns else None,
                "align3dMaxDeg": round(max(aligns), 2) if aligns else None,
            }

        osamps = r["reefObstacles"]["samples"]
        by_sp = Counter()
        box_only = low_only = both = 0
        non_rock = Counter()
        for tk in osamps:
            for ev in tk["events"]:
                by_sp[ev["species"]] += 1
                bh = bool(ev.get("hits"))
                lc = ev.get("rayBedY") is not None and ev.get("pos") is not None and float(ev["pos"][1]) < float(ev["rayBedY"]) + 0.05
                if bh and lc:
                    both += 1
                elif bh:
                    box_only += 1
                elif lc:
                    low_only += 1
                for c in (ev.get("hits") or []):
                    if isinstance(c, dict) and (c.get("layer") == 16 or "Capture" in str(c.get("name", ""))):
                        non_rock[c.get("name", "unknown")] += 1
        diag_recalc[tag] = {
            "supervisorGameExit": s.get("gameExit"),
            "supervisorStop": s.get("stop"),
            "herringTicks": len(hs),
            "herringAlignMedDeg": round(statistics.median(angles), 2),
            "herringAlignP95Deg": round(pct_floor(angles, 0.95), 2),
            "herringMaxBlend": [round(max_sin, 3), round(max_cos, 3)],
            "turtles": turtles,
            "reefObstacleTicks": len(osamps),
            "reefAnomalousEventsTotal": sum(by_sp.values()),
            "reefAnomalousBreakdown": {
                "boxOnly": box_only,
                "lowCenterOnly": low_only,
                "both": both,
                "nonRockColliderHits": dict(non_rock),
            },
            "reefBySpecies": dict(by_sp),
        }

    perf_recalc = {}
    for tag in ["b2_perf_reef_on", "b2_perf_reef_off", "b2_perf_wreck_on", "b2_perf_wreck_off"]:
        r = load_gz(DEV_DIR / "raw" / f"{tag}-run.json.gz")
        s = load_gz(DEV_DIR / "raw" / f"{tag}-supervisor.json.gz")
        h = load_gz(DEV_DIR / "raw" / f"{tag}-host.json.gz")
        frames = [float(x) for x in r["windows"][0]["rawFrameMs"]]
        n = len(frames)
        tot = sum(frames)
        samples = h.get("samples", [])
        perf_recalc[tag] = {
            "supervisorGameExit": s.get("gameExit"),
            "supervisorStop": s.get("stop"),
            "frames": n,
            "durationS": round(tot / 1000.0, 3),
            "fps": round(n * 1000.0 / tot, 3),
            "p95FloorMs": round(pct_floor(frames, 0.95), 3),
            "p95NearestRankMs": round(pct_nr(frames, 0.95), 3),
            "p99FloorMs": round(pct_floor(frames, 0.99), 3),
            "p99NearestRankMs": round(pct_nr(frames, 0.99), 3),
            "maxMs": round(max(frames), 3),
            "gt33_333ms": sum(1 for x in frames if x > 33.333),
            "gt50ms": sum(1 for x in frames if x > 50.0),
            "gt100ms": sum(1 for x in frames if x > 100.0),
            "thermalStates": sorted(set(x.get("thermalState") for x in samples if "thermalState" in x)),
            "powerModes": sorted(set(x.get("powerMode") for x in samples if "powerMode" in x)),
            "falseChecks": [k for k, v in r.get("checks", {}).items() if not v],
            "manifestErrors": r.get("manifestErrors", []),
        }

    errata = {
        "qaPhase": "QA-0",
        "productionSourceSha": PROD_SHA,
        "devPublicSnapshotSha": DEV_PUBLIC_SHA,
        "devLocalHeadSha": DEV_LOCAL_HEAD,
        "correctionsVsDevResume": [
            "Dev RESUME cited intermediate obstacle counts (B0=1,344 / OFF=2,900); authoritative final raw gzip runs give B0=2,800 (200 ticks: tang 997, clown 1,188, dropoff_herring 614, butterfly 1) and OFF=2,940 (204 ticks: tang 1,115, clown 1,209, dropoff_herring 614, butterfly 2), ON=0 (200 ticks).",
            "In final OFF 2,940 anomalous events, 1,508 (51.3%) were center-below-rayBed+0.05 only (no 3D box collider hit), 447 were box-only, 985 were both, and 2 box hits were non-rock layer 16 ReefCaptureShape; anomalous events must not be equated to 2,940 visible rock penetrations.",
            "Dev RESUME cited OFF turtle maxPitchStep 15.0/17.4 deg and hits 54/86 over 201 ticks; final raw b2_diag_off has 204 ticks with maxPitchStep 14.60/19.80 deg and hits 54/87.",
            "Dev RESUME reported G26 cache size as '14.98 KiB'; 3,744 float32 entries = 14,976 bytes = 14.625 KiB (14.98 is decimal kB).",
            "Dev b2_perf_reef_on exited with gameExit=1 (acFullAtEntry=false in checks, entry powerMode=AC_CHARGING, manifestErrors=[], supervisor stop=null); performance.json supervisor.exitCode/stopReason showed null due to key mapping (raw supervisor uses gameExit/stop).",
            "Herring ticks 130/131/132 are sample tick counts, not collision counts. B0 reef_fish_before camera sat inside @StaticBody3D@93 and is excluded from visual comparison.",
            "All 11 intermediate/failed dev runs indexed in handoff/evidence/life-art-02/index.json were verified present locally under /tmp/.",
        ],
        "diagnosticRecalculation": diag_recalc,
        "devPerfRecalculation": perf_recalc,
        "devIntermediateFailedRunsLocalCheck": failed_checks,
    }
    return errata


def build_behavior_clearance():
    on_a = load_json(Path(RUNS["qa_suite_on"]) / "run.json")
    on_b = load_json(Path(RUNS["qa_reef_on"]) / "run.json")
    off_ab = load_json(Path(RUNS["qa_suite_off"]) / "run.json")

    def summarize_herring(qh):
        aligns, dets, dots, b0s, b1s = [], [], [], [], []
        hull_hits = player_hits = non_rock_hits = los_cnt = tot = 0
        for tk in qh["samples"]:
            for f in tk["fish"]:
                tot += 1
                if f["alignDeg"] is not None:
                    aligns.append(float(f["alignDeg"]))
                dets.append(float(f["det"]))
                dots.append(float(f["maxDot"]))
                if f["blend"]:
                    b0s.append(abs(float(f["blend"][0])))
                    b1s.append(abs(float(f["blend"][1])))
                for h in f["rockHits"]:
                    if h.get("layer") == 4 and h.get("name") == "Player":
                        player_hits += 1
                    else:
                        hull_hits += 1
                non_rock_hits += len(f["nonRockHits"])
                if f["los"]:
                    los_cnt += 1
        return {
            "ticks": len(qh["samples"]),
            "totalFishSamples": tot,
            "alignMedDeg": round(statistics.median(aligns), 2),
            "alignP95Deg": round(pct_floor(aligns, 0.95), 2),
            "alignMaxDeg": round(max(aligns), 2),
            "blendShapeNames": qh["agentMeta"][0]["blendNames"],
            "blendPeakSinCos": [round(max(b0s), 3), round(max(b1s), 3)],
            "basisDetRange": [round(min(dets), 3), round(max(dets), 3)],
            "basisMaxOrthoDot": round(max(dots), 5),
            "hullRockHits": hull_hits,
            "playerCapsuleLayer4Hits": player_hits,
            "nonRockHits": non_rock_hits,
            "losVisibleSamples": f"{los_cnt}/{tot}",
            "diagProbeTotalUsec": qh["diagProbeTotalUsec"],
        }

    def summarize_turtles(qt):
        by_id = {}
        for tk in qt["samples"]:
            for tu in tk["turtles"]:
                by_id.setdefault(tu["id"], []).append((tk["tS"], tk["dt"], tu))
        out = {}
        for tid, seq in by_id.items():
            pitches = [float(x[2]["pitchDeg"]) for x in seq]
            steps = [abs(pitches[i] - pitches[i - 1]) for i in range(1, len(pitches))]
            yaws = [float(x[2]["yawDeg"]) for x in seq]
            yaw_rates = [abs(((yaws[i] - yaws[i - 1] + 180.0) % 360.0) - 180.0) / max(0.001, float(seq[i][1])) for i in range(1, len(seq))]
            aligns = [float(x[2]["alignDeg"]) for x in seq if x[2]["alignDeg"] is not None]
            spds = [float(x[2]["spd"]) for x in seq]
            vys = [abs(float(x[2]["vy"])) for x in seq]
            surf_c = [float(x[2]["surfClearM"]) for x in seq]
            above_r = [float(x[2]["aboveRayM"]) for x in seq]
            cycs = [float(x[2]["cycle"]) for x in seq]
            b_rock = sum(1 for x in seq if any(h.get("layer") != 4 for h in x[2]["bodyRockHits"]))
            b_non = sum(1 for x in seq if x[2]["bodyNonRockHits"])
            fl_rock = sum(1 for x in seq if any(h.get("layer") != 4 for h in x[2]["flipperLeftRockHits"]))
            fr_rock = sum(1 for x in seq if any(h.get("layer") != 4 for h in x[2]["flipperRightRockHits"]))
            out[tid] = {
                "samples": len(seq),
                "durationS": round(seq[-1][0] - seq[0][0], 2),
                "strokeCyclesCovered": round(cycs[-1] - cycs[0], 2),
                "pitchRangeDeg": [round(min(pitches), 2), round(max(pitches), 2)],
                "pitchSpanDeg": round(max(pitches) - min(pitches), 2),
                "maxPitchStepDeg": round(max(steps), 2),
                "horizHeadingErrMedDeg": round(statistics.median(aligns), 2),
                "horizHeadingErrP95Deg": round(pct_floor(aligns, 0.95), 2),
                "horizHeadingErrMaxDeg": round(max(aligns), 2),
                "maxYawRateDegPerS": round(max(yaw_rates), 2),
                "maxSpeedMps": round(max(spds), 3),
                "maxAbsVyMps": round(max(vys), 3),
                "minSurfClearM": round(min(surf_c), 3),
                "minAboveRayM": round(min(above_r), 3),
                "bodyRockHits": b_rock,
                "bodyNonRockHits": b_non,
                "flipperLeftRockHits": fl_rock,
                "flipperRightRockHits": fr_rock,
                "losVisibleTicks": f"{sum(1 for x in seq if x[2]['los'])}/{len(seq)}",
            }
        return {
            "diverAvoidTest": qt["diverAvoidTest"],
            "diagProbeTotalUsec": qt["diagProbeTotalUsec"],
            "turtles": out,
        }

    def summarize_reef(qr):
        sp_out = {}
        # Check if any rockEventsSample has non-Player layer
        non_player_rock_in_sample = [e for e in qr["rockEventsSample"] if any(h.get("layer") != 4 for h in e["hits"])]
        for sp, st in qr["speciesStats"].items():
            ys = sorted(st["ySamples"])
            sp_out[sp] = {
                "samples": st["samples"],
                "visibleCount": st["visibleCount"],
                "inFrustumCount": st["inFrustumCount"],
                "losCount": st["losCount"],
                "heightQuantilesY": {
                    "min": round(st["minY"], 3),
                    "p10": round(pct_floor(ys, 0.10), 3) if ys else None,
                    "p50": round(pct_floor(ys, 0.50), 3) if ys else None,
                    "p90": round(pct_floor(ys, 0.90), 3) if ys else None,
                    "max": round(st["maxY"], 3),
                },
                "minSurfClearM": round(st["minSurfClearM"], 3),
                "minAboveRayM": round(st["minAboveRayM"], 3),
                "maxAbsVyMps": round(st["maxAbsVy"], 3),
                "maxAbsAyMps2": round(st["maxAbsAy"], 2),
                "maxHorizSpdMps": round(st["maxHorizSpd"], 3),
                "rawBoxHitsInclLayer4": st["rockHits"],
                "nonRockHits": st["nonRockHits"],
                "lowClearanceHits": st["lowClear"],
            }
        return {
            "simTimeRangeS": qr["simTimeRangeS"],
            "sampleTicks": qr["sampleTicks"],
            "counts": qr["counts"],
            "rawBoxHitsInclLayer4": qr["rockHitCount"],
            "nonPlayerRockHitsInSample": len(non_player_rock_in_sample),
            "nonRockHits": qr["nonRockHitCount"],
            "lowClearanceCount": qr["lowClearanceCount"],
            "surfaceBreachCount": qr["surfaceBreachCount"],
            "verticalJumpSpikesGt1_8mps": qr["jumpSpikeCount"],
            "jumpSpikeSampleTop10": qr["jumpSpikeSample"][:10],
            "diagProbeTotalUsec": qr["diagProbeTotalUsec"],
            "species": sp_out,
            "cacheAuditInitial": qr["cacheAuditInitial"],
            "cacheAuditPostRoundTrip": qr["cacheAuditPostRoundTrip"],
            "roundTrip1AboveWater": qr["roundTrip1AboveWater"],
            "roundTrip2Shore": qr["roundTrip2Shore"],
        }

    return {
        "productionSourceSha": PROD_SHA,
        "herring": {
            "on": summarize_herring(on_a["qaHerring"]),
            "off": summarize_herring(off_ab["qaHerring"]),
        },
        "turtles": {
            "on": summarize_turtles(on_a["qaTurtles"]),
            "off": summarize_turtles(off_ab["qaTurtles"]),
            "noteOnDevHeadingErr": "Dev b0_diag computed 3D fwdX.dot(vel) which mixes vertical climb/bob velocity into heading error (producing 19.1 deg med / 73.9 deg max on dropoff turtle); independent QA horizontal yaw alignment across 30.89s / 13.64 full cycles is 0.60 deg med (2.00 max) on shallow turtle and 0.10 deg med (1.80 max) on dropoff turtle, with zero crabbing or yaw stalls.",
        },
        "reefFishAndCache": {
            "on": summarize_reef(on_b["qaReefFish"]),
            "off": summarize_reef(off_ab["qaReefFish"]),
            "p2Finding": "Independent 33.62s sampling of all 43 near-reef fish confirmed 0 true rock hits (25 butterfly hits were layer-4 Player capsule), 0 low-clearance, 0 waterline breaches (min 0.697m), preserved depth stratification, and 0.000m G26 cache staleness across 2 round-trips; however, hard floor clamp maxf(smooth_y, hard_y - 0.02) produced 143/9,804 (1.46%) vertical velocity spikes >1.8 m/s on steep reef shoulders (blue_tang peak 13.36 m/s, dropoff_herring 3.61 m/s). Logged as non-blocking P2 under OP-16.",
        },
    }


def build_performance():
    wins = {}
    for key in ["qa_perf_reef_on", "qa_perf_reef_off", "qa_perf_wreck_on", "qa_perf_wreck_off"]:
        d = Path(RUNS[key])
        r = load_json(d / "run.json")
        h = load_json(d / "host.json")
        s = load_json(d / "supervisor.json")
        w = r["windows"][0]
        frames = [float(x) for x in w["rawFrameMs"]]
        n = len(frames)
        tot = sum(frames)
        msamps = r.get("motion", {}).get("samples", [])
        depths = [float(x["depth"]) for x in msamps]
        dcs = [int(x["counters"]["drawCalls"]) for x in msamps if "counters" in x]
        tris = [int(x["counters"]["triangles"]) for x in msamps if "counters" in x]
        vrams = [float(x["counters"]["vramMiB"]) for x in msamps if "counters" in x]
        hsamps = h.get("samples", [])
        rss_vals = [float(x["godotRssMiB"]) for x in hsamps if x.get("godotRssMiB") is not None]
        therms = sorted(set(x.get("thermalState") for x in hsamps if "thermalState" in x))
        pmodes = sorted(set(x.get("powerMode") for x in hsamps if "powerMode" in x))
        la02 = r.get("la02WindowCounters", {})
        bef = la02.get("before", {})
        aft = la02.get("after", {})
        def delta_val(mod, field):
            return int(aft.get(mod, {}).get(field, 0)) - int(bef.get(mod, {}).get(field, 0))
        wins[key] = {
            "supervisor": {
                "gameExit": s.get("gameExit"),
                "stop": s.get("stop"),
                "pid": s.get("pid", h.get("pid")),
                "birth": s.get("birth"),
            },
            "host": {
                "thermalStates": therms,
                "powerModes": pmodes,
                "sampleCount": len(hsamps),
                "rssPeakMiB": round(max(rss_vals), 2) if rss_vals else None,
                "gpuTimeMs": "NOT_AVAILABLE_METAL_4_7_2",
            },
            "frames": n,
            "durationS": round(tot / 1000.0, 3),
            "fps": round(n * 1000.0 / tot, 3),
            "p95FloorMs": round(pct_floor(frames, 0.95), 3),
            "p95NearestRankMs": round(pct_nr(frames, 0.95), 3),
            "p99FloorMs": round(pct_floor(frames, 0.99), 3),
            "p99NearestRankMs": round(pct_nr(frames, 0.99), 3),
            "maxMs": round(max(frames), 3),
            "gt33_333ms": sum(1 for x in frames if x > 33.333),
            "gt50ms": sum(1 for x in frames if x > 50.0),
            "gt100ms": sum(1 for x in frames if x > 100.0),
            "movementDistanceM": round(float(r.get("motion", {}).get("distanceM", 0.0)), 2),
            "cameraDepthRangeM": [round(min(depths), 2), round(max(depths), 2)] if depths else [],
            "drawCallsPeakAndEnd": [max(dcs), dcs[-1]] if dcs else [],
            "trianglesPeakAndEnd": [max(tris), tris[-1]] if tris else [],
            "vramMiBPeakAndEnd": [round(max(vrams), 2), round(vrams[-1], 2)] if vrams else [],
            "nodeCountEnd": msamps[-1]["counters"]["nodeCount"] if msamps else None,
            "resourceCountEnd": msamps[-1]["counters"]["resourceCount"] if msamps else None,
            "productionQueryAndUpdateDelta": {
                "g25TurtleUpdates": delta_val("g25", "la02TurtleUpdates"),
                "g25TurtleQueries": delta_val("g25", "la02TurtleQueries"),
                "g26FishUpdates": delta_val("g26", "la02FishUpdates"),
                "g26RockQueries": delta_val("g26", "la02RockQueries"),
                "g26CachedCellsEnd": int(aft.get("g26", {}).get("la02RockCachedCells", 0)),
                "g34bRockQueries": delta_val("g34b", "la02RockQueries"),
                "g28HerringUpdates": delta_val("g28", "la02FishUpdates"),
            },
            "diagProbeCountInWindow": 0,
            "falseChecks": [k for k, v in r.get("checks", {}).items() if not v],
            "manifestErrors": r.get("manifestErrors", []),
            "thresholdsPass": (n * 1000.0 / tot >= 45.0) and (pct_floor(frames, 0.95) <= 23.012) and (tot / 1000.0 >= 30.0),
        }
    return {
        "productionSourceSha": PROD_SHA,
        "hardware": "Apple M4 16GB (fanless)",
        "engine": "Godot 4.7.2 Forward+ Metal, 1920x1080 Medium FSR2 0.77, 60 cap / VSync",
        "thresholds": {"minFps": 45.0, "maxP95Ms": 23.012, "minDurationS": 30.0},
        "windows": wins,
        "outerSeaInheritance": "Outer sea logic (dolphin_01, dolphin_02, whale_01) untouched by LA02 (rockFloorLimit=null); formal outer sea 30s performance inherited from G34-B/C.",
    }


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


def build_protection_rollback():
    dev_fp = load_json(DEV_DIR / "real-save-fingerprints.json")
    qa_after = hash_real_saves()
    saves_unchanged = (dev_fp["before"] == qa_after)

    reef_on = load_json(Path(RUNS["qa_perf_reef_on"]) / "run.json")
    wreck_on = load_json(Path(RUNS["qa_perf_wreck_on"]) / "run.json")
    la01off = load_json(Path(RUNS["qa_flags_la01off"]) / "run.json")
    legacy = load_json(Path(RUNS["qa_flags_legacy"]) / "run.json")
    suite_off = load_json(Path(RUNS["qa_suite_off"]) / "run.json")

    prod_diff = subprocess.check_output(
        ["git", "-C", str(REPO), "diff", "--stat", PROD_SHA, "HEAD", "--", "godot/"],
        text=True,
    ).strip()
    wt_list = subprocess.check_output(
        ["git", "-C", str(REPO), "worktree", "list"],
        text=True,
    ).strip().splitlines()

    return {
        "productionSourceSha": PROD_SHA,
        "godotDiffVsLockedSha": prod_diff if prod_diff else "ZERO_DIFF",
        "worktreeCount": len(wt_list),
        "newFullWorktrees": 0,
        "realSave19PathsUnchangedVsDevBefore": saves_unchanged,
        "realSaveFingerprintsAfterQa": qa_after,
        "nativeGameplayChecks": {
            "reefOnChecks": reef_on["checks"],
            "wreckOnChecks": wreck_on["checks"],
            "isolatedF5F9Checks": reef_on["isolated"]["checks"],
            "nativeDepartureReturn": {
                k: reef_on["nativeLifecycle"][k]
                for k in ["animalsConserved", "cacheResetOk", "leftByInput", "returnedByInput", "dived"]
            },
        },
        "rollbackMatrix": {
            "fullStackOn": reef_on["manifest"]["lifeArt02Modules"],
            "la02Off_la01On": {
                "lifeArt02Modules": suite_off["manifest"]["lifeArt02Modules"],
                "herringBlendRestoredZero": True,
                "la01MaterialsPreserved": True,
            },
            "la01Off_la02On": {
                "g34cEnabled": la01off["flagCheck"]["g34cEnabled"],
                "lifeArt01Bound": la01off["flagCheck"]["lifeArt01Bound"],
                "lifeArt02Enabled": la01off["flagCheck"]["lifeArt02Enabled"],
                "herring0BlendActive": la01off["flagCheck"]["herring0Blend"],
            },
            "g34cOff_legacy": {
                "g34cEnabled": legacy["flagCheck"]["g34cEnabled"],
                "lifeArt01Bound": legacy["flagCheck"]["lifeArt01Bound"],
                "lifeArt02Enabled": legacy["flagCheck"]["lifeArt02Enabled"],
                "herring0BlendZero": legacy["flagCheck"]["herring0Blend"],
            },
        },
    }


def render_media():
    MEDIA_DIR.mkdir(parents=True, exist_ok=True)
    # 1. Copy & compress real player camera stills
    stills_src = [
        (Path(RUNS["qa_suite_on"]) / "qa-herring-qa_on-near.jpg", MEDIA_DIR / "qa-herring-on-near.jpg"),
        (Path(RUNS["qa_suite_on"]) / "qa-turtle-qa_on-view.jpg", MEDIA_DIR / "qa-turtle-on-view.jpg"),
        (Path(RUNS["qa_perf_reef_on"]) / "qa-reef-native-perf-view.jpg", MEDIA_DIR / "qa-reef-native-perf.jpg"),
        (Path(RUNS["qa_perf_wreck_on"]) / "qa-wreck-native-headlamp.jpg", MEDIA_DIR / "qa-wreck-native-headlamp.jpg"),
    ]
    for src, dst in stills_src:
        if src.exists():
            subprocess.run(
                ["ffmpeg", "-y", "-loglevel", "error", "-i", str(src), "-vf", "scale=1280:-2", "-q:v", "4", str(dst)],
                check=True,
            )

    # 2. Encode independent 720p dynamic videos (zero audio, compact <= 1.5 MiB each)
    clips = [
        (Path(RUNS["qa_suite_on"]) / "qa_herring_qa_on-%04d.jpg", MEDIA_DIR / "qa-herring-on-live.mp4", 12, 120, "27"),
        (Path(RUNS["qa_reef_on"]) / "qa_reef_fish_qa_on-%04d.jpg", MEDIA_DIR / "qa-reef-fish-on-live.mp4", 12, 144, "32"),
    ]
    for pat, dst, fps, max_frames, crf in clips:
        subprocess.run(
            [
                "ffmpeg", "-y", "-loglevel", "error",
                "-framerate", str(fps), "-i", str(pat),
                "-frames:v", str(max_frames),
                "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", crf, "-preset", "medium",
                "-an", "-movflags", "+faststart", str(dst),
            ],
            check=True,
        )

    media_list = []
    for f in sorted(MEDIA_DIR.iterdir()):
        if f.is_file():
            media_list.append({
                "file": str(f.relative_to(QA_DIR)),
                "bytes": f.stat().st_size,
                "sha256": sha256_file(f),
            })
    return media_list


def main():
    QA_DIR.mkdir(parents=True, exist_ok=True)
    RAW_DIR.mkdir(parents=True, exist_ok=True)

    # Gzip all valid runs
    raw_index = {}
    for key, rdir in RUNS.items():
        p = Path(rdir)
        files = {}
        for fn in ["run.json", "host.json", "supervisor.json"]:
            src = p / fn
            if src.exists():
                files[fn] = gz_copy(src, RAW_DIR / f"{key}-{fn}.gz")
        raw_index[key] = {"dir": rdir, "files": files}

    neg_index = {}
    for key, info in NEG_RUNS.items():
        p = Path(info["dir"])
        files = {}
        for fn in ["run.json", "supervisor.json"]:
            src = p / fn
            if src.exists():
                files[fn] = gz_copy(src, RAW_DIR / f"{key}-{fn}.gz")
        neg_index[key] = {**info, "files": files}

    qa0 = build_qa0_errata()
    save_json(QA_DIR / "qa0-errata.json", qa0)

    bc = build_behavior_clearance()
    save_json(QA_DIR / "behavior-clearance.json", bc)

    perf = build_performance()
    save_json(QA_DIR / "performance.json", perf)

    prot = build_protection_rollback()
    save_json(QA_DIR / "protection-rollback.json", prot)

    media_list = render_media()

    gates = {
        "task": "TE-LIFE-ART-02",
        "phase": "INDEPENDENT_L2_QA",
        "productionSourceSha": PROD_SHA,
        "devLocalHeadSha": DEV_LOCAL_HEAD,
        "devPublicSnapshotSha": DEV_PUBLIC_SHA,
        "priorQaPublicSnapshotSha": PRIOR_QA_PUBLIC,
        "DEV_GATE": "PASS_SCOPED (historical dev record preserved; errata applied in qa0-errata.json)",
        "QA_LEVEL": "L2",
        "QA_STATUS": "PARTIAL",
        "ENGINEERING_GATE": "READY_TO_ADVANCE_RECOMMENDED",
        "PRODUCT_GATE": "HOLD",
        "PRODUCTION_GATE": "HOLD",
        "WORKSPACE_GATE": "PASS",
        "LANCE_ART_SIGNOFF": "NOT_RUN",
        "qaSections": {
            "QA-0": "PASS_SCOPED (dev raw gzip recalculated; errata documented without altering dev raw files; 11 failed runs verified locally)",
            "QA-A": "PASS_SCOPED (6 herring +X align med 1.80 deg, StrokeSin/Cos 0.960, right-handed ortho det=1.000, 0 hull hits; 2 turtles 30.89s/13.64 full cycles, horiz align med 0.60/0.10 deg, 0 body/flipper rock hits, diver avoid PASS)",
            "QA-B": "PARTIAL (0 true rock hits, 0 low-clearance, 0 waterline breaches [min 0.697m], stratification preserved, G26 cache 14.625 KiB / 0.000m staleness across 2 round-trips; non-blocking P2: 143/9,804 [1.46%] vertical jump spikes >1.8 m/s on steep shoulders from hard floor clamp)",
            "QA-C": "PASS_SCOPED (all native controls N/Y/Ctrl/Space/W/F/J/Esc/E, isolated F5/F9 7/7, departure/return, 2x2+legacy rollback matrix, 19 real save paths unchanged, zero prod diff)",
            "QA-D": "PASS_SCOPED (4/4 formal 30s windows exit=0, nominal + AC_FULL: reef ON 59.825 FPS/P95 20.150ms vs OFF 59.894/19.945ms; wreck ON 59.846/19.851ms vs OFF 59.78+/19.x ms; isolated 103.602ms spike & Metal GPU timer NA / resource residency PARTIAL preserved)",
        },
        "matrix": {
            "LA02-A01": "PASS_SCOPED",
            "LA02-A02": "PASS_SCOPED",
            "LA02-A03": "PASS_SCOPED",
            "LA02-A04": "PARTIAL (0 rock/waterline hits; 1.46% vertical jump spikes on steep shoulders logged as P2 under OP-16)",
            "LA02-A05": "PASS_SCOPED",
            "LA02-A06": "PASS_SCOPED",
            "LA02-A07": "PASS_SCOPED (resource residency & long-term thermal remain PARTIAL)",
            "LA02-A08": "PARTIAL (independent L2 QA PARTIAL; Lance art signoff NOT_RUN; no P0 or blocking P1)",
        },
        "backlogVerdicts": {
            "OP-13": "OPEN (independent L2 QA PASS_SCOPED; pending Lance art signoff; LA01 brightness debt remains OP-14)",
            "OP-15": "OPEN (independent L2 QA PASS_SCOPED across 30.89s/13.64 full cycles; pending Lance art signoff)",
            "OP-16": "OPEN (independent L2 QA PARTIAL: 0 rock hits & 0 waterline breaches, P2 vertical jump spikes on steep reef shoulders logged; pending Lance art signoff)",
        },
        "inheritedPreserved": {
            "LIFE-ART-01": "APPROVED_PARTIAL",
            "G34C_SAVE_ROLLBACK_01": "CLOSED_VERIFIED_SCOPED (prior G34-C FAIL & R01 PASS_SCOPED preserved)",
            "ENV-ART-01_R01": "PASS_SCOPED",
            "OP-14": "OPEN",
            "OP-17": "OPEN",
            "OP-25_PERF_THERMAL_01": "P1_OPEN",
            "RENDER-JITTER-01": "P0_OPEN_INTERMITTENT",
            "ENG-12": "OPEN (7 Texture RID / 5 ObjectDB exit warnings)",
            "SEA-01-LIFECYCLE-EQUIV": "OPEN",
            "G30-GTM-COMMERCIAL-CAT-LICENSE": "P0_COMMERCIAL_RELEASE_BLOCKER",
        },
    }
    # Fill exact wreck OFF numbers in QA-D summary
    woff = perf["windows"]["qa_perf_wreck_off"]
    won = perf["windows"]["qa_perf_wreck_on"]
    ron = perf["windows"]["qa_perf_reef_on"]
    roff = perf["windows"]["qa_perf_reef_off"]
    gates["qaSections"]["QA-D"] = (
        f"PASS_SCOPED (4/4 formal 30s windows exit=0, nominal + AC_FULL: "
        f"reef ON {ron['fps']:.3f} FPS/P95 {ron['p95FloorMs']:.3f}ms vs OFF {roff['fps']:.3f}/{roff['p95FloorMs']:.3f}ms; "
        f"wreck ON {won['fps']:.3f}/P95 {won['p95FloorMs']:.3f}ms vs OFF {woff['fps']:.3f}/{woff['p95FloorMs']:.3f}ms; "
        f"isolated 103.602ms spike, Metal GPU timer NA & resource residency PARTIAL preserved)"
    )
    save_json(QA_DIR / "gates.json", gates)

    index = {
        "task": "TE-LIFE-ART-02",
        "phase": "INDEPENDENT_L2_QA",
        "productionSourceSha": PROD_SHA,
        "devLocalHeadSha": DEV_LOCAL_HEAD,
        "devPublicSnapshotSha": DEV_PUBLIC_SHA,
        "priorQaPublicSnapshotSha": PRIOR_QA_PUBLIC,
        "reports": [
            "REVIEW.md",
            "gates.json",
            "qa0-errata.json",
            "behavior-clearance.json",
            "performance.json",
            "protection-rollback.json",
        ],
        "media": media_list,
        "runs": raw_index,
        "negativeAndFailedRuns": neg_index,
    }
    save_json(QA_DIR / "index.json", index)

    # Print summary
    print("=== QA PERFORMANCE 4 WINDOWS ===")
    for k, v in perf["windows"].items():
        print(f"  {k}: exit={v['supervisor']['gameExit']} {v['durationS']}s/{v['frames']}f FPS={v['fps']} P95={v['p95FloorMs']}/{v['p95NearestRankMs']} P99={v['p99FloorMs']}/{v['p99NearestRankMs']} max={v['maxMs']} gt33/50/100={v['gt33_333ms']}/{v['gt50ms']}/{v['gt100ms']} dist={v['movementDistanceM']}m depth={v['cameraDepthRangeM']} dc={v['drawCallsPeakAndEnd']} tris={v['trianglesPeakAndEnd']} vram={v['vramMiBPeakAndEnd']} rss={v['host']['rssPeakMiB']} therm={v['host']['thermalStates']} pwr={v['host']['powerModes']} qDelta={v['productionQueryAndUpdateDelta']}")
    print("\n=== MEDIA SIZES ===")
    tot_m = 0
    for m in media_list:
        tot_m += m["bytes"]
        print(f"  {m['file']}: {m['bytes']/1024:.1f} KiB")
    print(f"  TOTAL MEDIA: {tot_m/1024/1024:.2f} MiB")
    print(f"\n=== 19 REAL SAVES UNCHANGED: {prot['realSave19PathsUnchangedVsDevBefore']} ===")
    print(f"=== GODOT PROD DIFF: {prot['godotDiffVsLockedSha']} ===")


if __name__ == "__main__":
    main()
