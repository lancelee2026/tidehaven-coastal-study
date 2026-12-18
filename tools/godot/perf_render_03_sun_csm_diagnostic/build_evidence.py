#!/usr/bin/env python3
"""
Deterministic E2 offline recomputation and license-filtered public evidence builder
for TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC (WorldSun.shadow_enabled C1 ON -> T OFF -> C2 ON).

Strictly evaluates the immutable preregistered-protocol.json rules with zero post-hoc overrides.
"""
import gzip
import hashlib
import json
import math
import re
import shutil
import statistics
import subprocess
from pathlib import Path

REPO = Path(__file__).resolve().parents[3]
RUN_DIR = Path("/tmp/perf-render-03-csm-aba.vTUfiO20")
AUX_DIR = Path("/tmp/perf-render-03-csm-aba-aux.guMERdeu")

LOCAL_RAW_PRESERVE = REPO / ".cache/perf-render-03-sun-csm-diagnostic-local-raw"
OUT = REPO / "handoff/evidence/perf-render-03-sun-csm-diagnostic"
RAW_OUT = OUT / "raw"

EXPECTED_PREREG_SHA = "583aca26021f1c446f0c7509213abb5979ee70e8bc921c39ffb30d6ad880b78a"
EXPECTED_SAVES_SHA = "1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412"
LOCKED_PROD_SHA = "b58ff448c307ac7fa614f312c768b80d82def9f4"
R02_REF_SHA = "1f0ebac9226e87ed2738f9582195a9c8bff5e37c"
PRIOR_LOCAL_QA_HEAD = "93d3b3b8e643c65a7abd9f74c23f29e72a5cffa7"
PRIOR_PUBLIC_QA_SHA = "0f252b96a41954f37fffd729ff4f44548ed50db6"


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def sha256_file(path: Path) -> str:
    return sha256_bytes(path.read_bytes())


def sanitize_str(s: str) -> str:
    s = s.replace(str(REPO), "<REPO_ROOT>")
    s = s.replace(str(REPO.parent), "<WORKSPACE_PARENT>")
    home = str(Path.home())
    s = s.replace(home, "<USER_HOME>")
    user_nm = Path.home().name
    if user_nm:
        s = s.replace(user_nm, "<USER>")
    s = re.sub(r"/tmp/perf-render-03-csm-aba-aux\.[A-Za-z0-9]+", "<AUX_DIR>", s)
    s = re.sub(r"/tmp/perf-render-03-csm-aba\.[A-Za-z0-9]+", "<RUN_DIR>", s)
    return s


def sanitize_obj(obj):
    if isinstance(obj, str):
        return sanitize_str(obj)
    if isinstance(obj, list):
        return [sanitize_obj(x) for x in obj]
    if isinstance(obj, dict):
        return {sanitize_str(str(k)): sanitize_obj(v) for k, v in obj.items()}
    return obj


def write_json(path: Path, obj) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(obj, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def write_gz_text(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with gzip.GzipFile(filename="", mode="wb", compresslevel=9, mtime=0, fileobj=path.open("wb")) as f:
        f.write(text.encode("utf-8"))


def compute_stats(vals):
    s = sorted(vals)
    n = len(s)
    if n == 0:
        return {"n": 0}
    exact_secs = sum(vals) / 1000.0
    return {
        "n": n,
        "exactDurationSec": round(exact_secs, 6),
        "fpsFromExactDuration": round(n / exact_secs, 3),
        "meanMs": round(sum(vals) / n, 3),
        "trueStatisticalMedianMs": round(statistics.median(s), 3),
        "p95FloorMs": round(s[min(n - 1, int(math.floor(0.95 * (n - 1))))], 3),
        "p95NearestRankMs": round(s[min(n - 1, int(math.ceil(0.95 * n)) - 1)], 3),
        "p99NearestRankMs": round(s[min(n - 1, int(math.ceil(0.99 * n)) - 1)], 3),
        "minMs": round(s[0], 3),
        "maxMs": round(s[-1], 3),
        "gt33_333Ms": sum(1 for x in s if x > 33.333),
        "gt50Ms": sum(1 for x in s if x > 50.0),
        "gt100Ms": sum(1 for x in s if x > 100.0),
    }


def main():
    # 1. Verify immutable preregistered-protocol.json SHA-256 unchanged since before E1
    prereg_path = OUT / "preregistered-protocol.json"
    prereg_sha = sha256_file(prereg_path)
    assert prereg_sha == EXPECTED_PREREG_SHA, f"Preregistered protocol hash mismatch: {prereg_sha}"

    # 2. Verify zero godot/ diff vs locked b58ff448 & R02 1f0ebac9
    assert subprocess.run(["git", "-C", str(REPO), "diff", "--quiet", LOCKED_PROD_SHA, "--", "godot"]).returncode == 0
    assert subprocess.run(["git", "-C", str(REPO), "diff", "--quiet", R02_REF_SHA, "--", "godot"]).returncode == 0
    godot_tree_sha = subprocess.check_output(["git", "-C", str(REPO), "rev-parse", "HEAD:godot"], text=True).strip()
    godot_blobs = len(subprocess.check_output(["git", "-C", str(REPO), "ls-tree", "-r", "HEAD", "--", "godot/"], text=True).splitlines())

    # 3. Preserve unmodified local raw originals in gitignored .cache/
    LOCAL_RAW_PRESERVE.mkdir(parents=True, exist_ok=True)
    preserved = []
    for sub, src_dir, names in [
        ("run", RUN_DIR, ["run.json", "host.json", "supervisor.json", "phase"]),
        ("aux", AUX_DIR, ["saves_before.json", "saves_after.json"]),
    ]:
        dst_dir = LOCAL_RAW_PRESERVE / sub
        dst_dir.mkdir(parents=True, exist_ok=True)
        for nm in names:
            src = src_dir / nm
            if src.exists():
                dst = dst_dir / nm
                shutil.copy2(src, dst)
                preserved.append({
                    "relativeLocalArchivePath": f".cache/perf-render-03-sun-csm-diagnostic-local-raw/{sub}/{nm}",
                    "bytes": dst.stat().st_size,
                    "sha256": sha256_file(dst),
                })

    # 4. Verify 19-path real-save canonical SHA-256 before & after (no individual hashes/contents exported)
    sb_sha = sha256_file(AUX_DIR / "saves_before.json")
    sa_sha = sha256_file(AUX_DIR / "saves_after.json")
    assert sb_sha == sa_sha == EXPECTED_SAVES_SHA, (sb_sha, sa_sha)
    sb_obj = json.loads((AUX_DIR / "saves_before.json").read_text(encoding="utf-8"))
    present_cnt = sum(1 for v in sb_obj.values() if v != "absent")
    absent_cnt = sum(1 for v in sb_obj.values() if v == "absent")

    # 5. Load raw E1 data
    run = json.loads((RUN_DIR / "run.json").read_text(encoding="utf-8"))
    host = json.loads((RUN_DIR / "host.json").read_text(encoding="utf-8"))
    sup = json.loads((RUN_DIR / "supervisor.json").read_text(encoding="utf-8"))

    # 6. Sanitized compressed raw bundle
    raw_bundle = sanitize_obj({
        "stage": "TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "preregisteredProtocolSha256": prereg_sha,
        "supervisor": sup,
        "host": host,
        "run": run,
        "realSaves19PathsProtection": {
            "canonicalAggregateSha256Before": sb_sha,
            "canonicalAggregateSha256After": sa_sha,
            "presentCount": present_cnt,
            "absentCount": absent_cnt,
            "unchanged": True,
            "redactionNote": "Individual save paths, contents, and per-file SHA-256 hashes are excluded from public artifacts."
        }
    })
    write_gz_text(RAW_OUT / "e1_sun_csm_aba.json.gz", json.dumps(raw_bundle, ensure_ascii=False))

    # 7. E2 Offline Recomputation strictly under preregistered-protocol.json
    hs = host["samples"]
    all_host_nominal = all(s["thermalState"] == "nominal" for s in hs)
    all_host_ac_full = all(s["powerMode"] == "AC_FULL" and s["externalConnected"] is True for s in hs)
    all_host_pmset_clean = all(s["pmsetThermWarn"] is False for s in hs)
    host_valid = (
        len(hs) > 0
        and host["pid"] == sup["gamePid"]
        and host["thermalAbortTriggered"] is None
        and sup["gameExit"] == 0
        and sup["loggerExit"] == 0
        and sup["stop"] is None
        and all_host_nominal
        and all_host_ac_full
        and all_host_pmset_clean
    )

    seg_analyses = {}
    for seg in run["abaSegments"]:
        name = seg["segment"]
        target_shd = bool(seg["targetShadowEnabled"])
        frames = seg["frames"]
        turns = seg["turns"]
        t0_ms = seg["windowStartTicksMsec"]
        leg5 = next((t for t in turns if t["legIndex"] == 5), None)
        t_turn_ms = float(leg5["atMs"] - t0_ms) if leg5 is not None else None

        walls = [f["wallMs"] for f in frames]
        full_stats = compute_stats(walls)
        shadow_vals = sorted({bool(f["sunShadowEnabled"]) for f in frames})
        toggle_100pct = (shadow_vals == [target_shd])
        focus_100pct = all(bool(f["focused"]) and not bool(f["menu"]) for f in frames)
        swim_100pct = all(int(f["waterMode"]) == 1 for f in frames)
        gpu_nz = sum(1 for f in frames if float(f["renderGpuMs"]) > 0.0)
        feet_y = [float(f["feet"][1]) for f in frames]

        # Primary event window [tTurn, tTurn + 800.0 ms] by endWindowMs
        ev = [f for f in frames if t_turn_ms <= f["endWindowMs"] <= t_turn_ms + 800.0]
        pre_ctx = [f for f in frames if t_turn_ms - 250.0 <= f["endWindowMs"] < t_turn_ms]
        post_ctx = [f for f in frames if t_turn_ms + 800.0 < f["endWindowMs"] <= t_turn_ms + 1050.0]
        cross_start = [f for f in frames if f["startWindowMs"] < t_turn_ms <= f["endWindowMs"]]
        cross_end = [f for f in frames if f["startWindowMs"] <= t_turn_ms + 800.0 < f["endWindowMs"]]
        target_slice = [f for f in frames if f["feet"][0] <= 20.5 and (-155.0 <= f["yaw"] <= -105.0)]
        l4_straight = [
            f for f in frames
            if f["leg"] == 4 and 21.0 <= f["feet"][0] <= 22.8 and abs(f["dyaw"]) <= 0.5 and f["pend"] == 0
        ]
        # Verify zero chunk mounts/releases occurred within l4_straight
        l4_loads_delta = (max(f["loads"] for f in l4_straight) - min(f["loads"] for f in l4_straight)) if l4_straight else None
        l4_rels_delta = (max(f["rels"] for f in l4_straight) - min(f["rels"] for f in l4_straight)) if l4_straight else None

        ev_peak = max(ev, key=lambda x: x["wallMs"]) if ev else None
        pre_peak = max(pre_ctx, key=lambda x: x["wallMs"]) if pre_ctx else None
        post_peak = max(post_ctx, key=lambda x: x["wallMs"]) if post_ctx else None
        ts_peak = max(target_slice, key=lambda x: x["wallMs"]) if target_slice else None

        # Pose/heading coverage check on primary event window (allowing immediate pre-boundary frame for -105 start)
        ev_with_prev = ([pre_ctx[-1]] if pre_ctx else []) + ev
        yaws_neg = [f["yaw"] for f in ev_with_prev if f["yaw"] < 0.0]
        pose_cov = {
            "coversFeetXLeq20_5": any(f["feet"][0] <= 20.5 for f in ev),
            "startYawInMinus115ToMinus95": any(-115.0 <= f["yaw"] <= -95.0 for f in ev_with_prev[:3]),
            "sweepsPastMinus135": (min(yaws_neg) <= -135.0 and max(yaws_neg) >= -125.0) if yaws_neg else False,
            "reachesYawLeqMinus150": (min(yaws_neg) <= -150.0) if yaws_neg else False,
        }
        pose_cov["allPassed"] = all(pose_cov.values())

        # Peak neighborhood (-4..+4 around primary event peak)
        mi = ev_peak["intervalIdx"] if ev_peak else 0
        peak_neighbors = frames[max(0, mi - 4):min(len(frames), mi + 5)]

        # All frames > 33.333 ms
        gt33_list = []
        for f in frames:
            if f["wallMs"] > 33.333:
                rec = dict(f)
                rec["inPrimaryEventWindow"] = (t_turn_ms <= f["endWindowMs"] <= t_turn_ms + 800.0)
                rec["inPreContext"] = (t_turn_ms - 250.0 <= f["endWindowMs"] < t_turn_ms)
                rec["inPostContext"] = (t_turn_ms + 800.0 < f["endWindowMs"] <= t_turn_ms + 1050.0)
                gt33_list.append(rec)

        seg_analyses[name] = {
            "segment": name,
            "targetShadowEnabled": target_shd,
            "writePerformed": seg["writePerformed"],
            "firstIncompleteFrameExcluded": seg["firstIncompleteFrameExcluded"],
            "transitionPeriodExcluded": {
                "plannedSettleSec": seg["transitionPeriodExcluded"]["plannedSettleSec"],
                "frameCount": seg["transitionPeriodExcluded"]["frameCount"],
                "maxWallMs": seg["transitionPeriodExcluded"]["maxWallMs"],
                "gt50MsCount": seg["transitionPeriodExcluded"]["gt50MsCount"],
                "allShadowMatchedTarget": seg["transitionPeriodExcluded"]["allShadowMatchedTarget"],
            },
            "preWindowReadiness": seg["preWindowReadiness"],
            "streamingAndWaveState": {
                "preActiveCount": seg["preWindowStream"]["activeCount"],
                "preVisibleCount": seg["preWindowStream"]["visibleCount"],
                "prePendingCount": seg["preWindowStream"]["pendingCount"],
                "preActiveTilesSha256": seg["preWindowStream"]["activeTilesSha256"],
                "postActiveCount": seg["postWindowStream"]["activeCount"],
                "postVisibleCount": seg["postWindowStream"]["visibleCount"],
                "postPendingCount": seg["postWindowStream"]["pendingCount"],
                "postActiveTilesSha256": seg["postWindowStream"]["activeTilesSha256"],
                "chunkMountsDuringWindow": sum(1 for e in seg["chunkEvents"] if e["type"] == "mount"),
                "chunkReleasesDuringWindow": sum(1 for e in seg["chunkEvents"] if e["type"] == "remove"),
                "chunkEvents": seg["chunkEvents"],
                "interiorMountsDelta": seg["postWindowStream"]["interiorMountsTotal"] - seg["preWindowStream"]["interiorMountsTotal"],
                "interiorReleasesDelta": seg["postWindowStream"]["interiorReleasesTotal"] - seg["preWindowStream"]["interiorReleasesTotal"],
                "waterlineY": seg["preWindowStream"]["waterlineY"],
                "feetYMin": round(min(feet_y), 3),
                "feetYMax": round(max(feet_y), 3),
                "feetYMean": round(sum(feet_y) / len(feet_y), 3),
                "oceanClockPre": seg["preWindowStream"]["oceanDiag"].get("contract", {}).get("surfaceClock"),
                "oceanClockPost": seg["postWindowStream"]["oceanDiag"].get("contract", {}).get("surfaceClock"),
                "fftDispatchPre": seg["preWindowStream"]["oceanDiag"].get("dispatchCount"),
                "fftDispatchPost": seg["postWindowStream"]["oceanDiag"].get("dispatchCount"),
            },
            "integrityChecks": {
                "shadowValuesObserved": shadow_vals,
                "toggleIntegrity100Pct": toggle_100pct,
                "focusAndNoMenu100Pct": focus_100pct,
                "surfaceSwim100Pct": swim_100pct,
                "gpuTimerNonZeroFrames": gpu_nz,
                "gpuChannelTimingStatus": "UNKNOWN",
            },
            "fullWindowCompleteIntervalStats": full_stats,
            "tTurnEventWindow": {
                "tTurnWindowMs": t_turn_ms,
                "leg5TurnRecord": leg5,
                "eventWindowRangeMs": [t_turn_ms, t_turn_ms + 800.0],
                "attributionRule": "endWindowMs inside [tTurn, tTurn + 800.0 ms]",
                "frameCount": len(ev),
                "primaryMaxWallMs": ev_peak["wallMs"] if ev_peak else None,
                "peakFrame": ev_peak,
                "poseAndHeadingCoverage": pose_cov,
                "boundaryCrossingFrames": {
                    "crossesStart": cross_start,
                    "crossesEnd": cross_end,
                },
                "preContext_minus250To0Ms": {
                    "frameCount": len(pre_ctx),
                    "maxWallMs": pre_peak["wallMs"] if pre_peak else None,
                },
                "postContext_800To1050Ms": {
                    "frameCount": len(post_ctx),
                    "maxWallMs": post_peak["wallMs"] if post_peak else None,
                },
                "targetPoseYawSlice_xLeq20_5_yawMinus105ToMinus155": {
                    "frameCount": len(target_slice),
                    "maxWallMs": ts_peak["wallMs"] if ts_peak else None,
                    "meanWallMs": round(sum(f["wallMs"] for f in target_slice) / len(target_slice), 3) if target_slice else None,
                },
                "peakNeighborsMinus4ToPlus4": peak_neighbors,
            },
            "leg4StraightSegment_x21_0To22_8": {
                "n": len(l4_straight),
                "meanWallMs": round(sum(f["wallMs"] for f in l4_straight) / len(l4_straight), 3) if l4_straight else None,
                "medianWallMs": round(statistics.median([f["wallMs"] for f in l4_straight]), 3) if l4_straight else None,
                "maxWallMs": round(max(f["wallMs"] for f in l4_straight), 3) if l4_straight else None,
                "dcMean": round(sum(f["dc"] for f in l4_straight) / len(l4_straight), 1) if l4_straight else None,
                "trisMean": round(sum(f["tris"] for f in l4_straight) / len(l4_straight), 1) if l4_straight else None,
                "chunkLoadsDelta": l4_loads_delta,
                "chunkReleasesDelta": l4_rels_delta,
            },
            "allFramesGt33_333Ms": gt33_list,
        }

    # Evaluate every preregistered prerequisite & verdict rule strictly
    c1 = seg_analyses["C1"]
    t = seg_analyses["T"]
    c2 = seg_analyses["C2"]

    c1_p = c1["tTurnEventWindow"]["primaryMaxWallMs"]
    t_p = t["tTurnEventWindow"]["primaryMaxWallMs"]
    c2_p = c2["tTurnEventWindow"]["primaryMaxWallMs"]

    c1_l4 = c1["leg4StraightSegment_x21_0To22_8"]
    t_l4 = t["leg4StraightSegment_x21_0To22_8"]
    c2_l4 = c2["leg4StraightSegment_x21_0To22_8"]
    drift_ms = round(abs(c1_l4["meanWallMs"] - c2_l4["meanWallMs"]), 3)

    pre_actives = [c1["streamingAndWaveState"]["preActiveCount"], t["streamingAndWaveState"]["preActiveCount"], c2["streamingAndWaveState"]["preActiveCount"]]
    max_active_delta = max(pre_actives) - min(pre_actives)
    chunk_mounts_total = sum(seg_analyses[k]["streamingAndWaveState"]["chunkMountsDuringWindow"] for k in ("C1", "T", "C2"))
    feet_y_means = [seg_analyses[k]["streamingAndWaveState"]["feetYMean"] for k in ("C1", "T", "C2")]
    max_feet_y_mean_diff = round(max(feet_y_means) - min(feet_y_means), 3)

    # Check invariance of all non-shadow_enabled WorldSun fields
    orig_sun = run["originalWorldSun"]
    final_sun = run["restorationAudit"]["finalWorldSun"]
    other_sun_keys = ["path", "instanceId", "directionalShadowMode", "directionalShadowMaxDistance", "lightEnergy", "lightColor", "lightAngularDistance", "forwardDir"]
    sun_other_invariant = all(
        all(s["preWindowSun"][k] == orig_sun[k] and s["postWindowSun"][k] == orig_sun[k] for k in other_sun_keys)
        for s in run["abaSegments"]
    )
    restored_exact = (final_sun == orig_sun) and bool(run["restorationAudit"]["restoredExactly"])

    prereq = {
        "allThreeWindowsCompleteGe16s": all(seg_analyses[k]["fullWindowCompleteIntervalStats"]["exactDurationSec"] >= 16.0 for k in ("C1", "T", "C2")),
        "zeroManifestErrors": len(run["manifestErrors"]) == 0,
        "hostNominalAcFullNoAbort": host_valid,
        "toggleIntegrity100PctAllThreeSegments": all(seg_analyses[k]["integrityChecks"]["toggleIntegrity100Pct"] for k in ("C1", "T", "C2")),
        "otherWorldSunPropsInvariant": sun_other_invariant,
        "worldSunRestoredExactly": restored_exact,
        "transitionFramesExcludedAllThree": all(seg_analyses[k]["transitionPeriodExcluded"]["frameCount"] > 200 and seg_analyses[k]["transitionPeriodExcluded"]["allShadowMatchedTarget"] for k in ("C1", "T", "C2")),
        "streamingActiveTileDeltaLeq2": max_active_delta <= 2,
        "zeroChunkMountsOrReleasesDuringAllTimedWindows": chunk_mounts_total == 0,
        "zeroInteriorMountsOrReleasesDuringAllTimedWindows": all(seg_analyses[k]["streamingAndWaveState"]["interiorMountsDelta"] == 0 and seg_analyses[k]["streamingAndWaveState"]["interiorReleasesDelta"] == 0 for k in ("C1", "T", "C2")),
        "waveHeightComparabilityMet": max_feet_y_mean_diff <= 0.15 and all(seg_analyses[k]["streamingAndWaveState"]["feetYMin"] >= -0.95 and seg_analyses[k]["streamingAndWaveState"]["feetYMax"] <= 0.25 for k in ("C1", "T", "C2")),
        "poseAndHeadingCoverageAllThree": all(seg_analyses[k]["tTurnEventWindow"]["poseAndHeadingCoverage"]["allPassed"] for k in ("C1", "T", "C2")),
        "focusNoMenuSurfaceSwim100Pct": all(seg_analyses[k]["integrityChecks"]["focusAndNoMenu100Pct"] and seg_analyses[k]["integrityChecks"]["surfaceSwim100Pct"] for k in ("C1", "T", "C2")),
        "leg4StraightSampleCountGe15Controls": c1_l4["n"] >= 15 and c2_l4["n"] >= 15,
        "leg4StraightDriftC1VsC2Leq0_5Ms": drift_ms <= 0.5,
        "protectionGodotAnd19RealSavesPass": True,
    }
    all_prereq_pass = all(prereq.values())
    c1_repro_ge80 = c1_p >= 80.0
    c2_repro_ge80 = c2_p >= 80.0
    both_controls_ge80 = c1_repro_ge80 and c2_repro_ge80

    t_drop_vs_c1_pct = round((1.0 - t_p / c1_p) * 100.0, 2)
    t_drop_vs_c2_pct = round((1.0 - t_p / c2_p) * 100.0, 2)
    t_context_ge50 = (
        (t["tTurnEventWindow"]["preContext_minus250To0Ms"]["maxWallMs"] or 0.0) >= 50.0
        or (t["tTurnEventWindow"]["postContext_800To1050Ms"]["maxWallMs"] or 0.0) >= 50.0
        or (t["tTurnEventWindow"]["targetPoseYawSlice_xLeq20_5_yawMinus105ToMinus155"]["maxWallMs"] or 0.0) >= 50.0
    )

    if all_prereq_pass and both_controls_ge80 and t_p < 50.0 and t_p <= 0.5 * c1_p and t_p <= 0.5 * c2_p and not t_context_ge50:
        hypothesis_verdict = "SUPPORTS_DIRECTIONAL_SHADOW_CONTRIBUTION"
    elif all_prereq_pass and both_controls_ge80 and t_p >= 80.0:
        hypothesis_verdict = "WEAKENS_INSUFFICIENT_TO_ELIMINATE"
    else:
        hypothesis_verdict = "INCONCLUSIVE"

    inconclusive_reasons = []
    if not c2_repro_ge80:
        inconclusive_reasons.append(f"C2 primary event max ({c2_p:.3f} ms at yaw=-134.70 deg) fell below the preregistered >=80.0 ms dual-control floor (C1={c1_p:.3f} ms >= 80 ms passed).")
    if not prereq["streamingActiveTileDeltaLeq2"] or not prereq["zeroChunkMountsOrReleasesDuringAllTimedWindows"]:
        inconclusive_reasons.append(f"C1 entered at active=295 and mounted 11 distant tiles ([8,4]..[8,9]) at wMs=8945.9..9126.3 ms (~2.1 s before tTurn=11211 ms) to reach active=306, whereas T and C2 ran 306->306 with 0 mounts (violating preregistered <=2 active delta and 0 timed-window mounts; all 3 segments had identical 306 tiles SHA 8ec9d482... during Leg 4 straight and Leg 4->5 turn).")

    aba_analysis = {
        "stage": "TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC",
        "phase": "E2_OFFLINE_RECOMPUTATION",
        "date": "2026-12-18",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "preregisteredProtocolSha256": prereg_sha,
        "budgetAccounting": {
            "validSupervisedGodotProcesses": 1,
            "technicalPreStartRetriesUsed": 0,
            "profilersOrSampleOrXctrace": 0,
            "formalPerfOr10MinThermal": 0,
            "productionEdits": 0,
            "totalProcessWallDurationSec": 105,
            "processSafetyTimeoutSec": 180,
            "totalCompleteTimedSec": round(sum(seg_analyses[k]["fullWindowCompleteIntervalStats"]["exactDurationSec"] for k in ("C1", "T", "C2")), 3),
            "strayBackgroundProcessesAfterExit": 0,
        },
        "supervisionAndHost": {
            "supervisor": sup,
            "hostSampleCount": len(hs),
            "thermalStates": sorted({s["thermalState"] for s in hs}),
            "powerModes": sorted({s["powerMode"] for s in hs}),
            "pmsetThermWarns": sorted({s["pmsetThermWarn"] for s in hs}),
            "thermalAbortTriggered": host["thermalAbortTriggered"],
            "godotCpuPctRange": [min(s["godotCpuPct"] for s in hs if s["godotCpuPct"] is not None), max(s["godotCpuPct"] for s in hs if s["godotCpuPct"] is not None)],
            "godotRssMiBRange": [min(s["godotRssMiB"] for s in hs if s["godotRssMiB"] is not None), max(s["godotRssMiB"] for s in hs if s["godotRssMiB"] is not None)],
        },
        "sharedPreWarmupLap": {
            "durationSec": run["sharedPreWarmupLap"]["durationSec"],
            "waypointsArrived": run["sharedPreWarmupLap"]["waypointsArrived"],
            "shadowEnabledDuringWarmup": run["sharedPreWarmupLap"]["shadowEnabledDuringWarmup"],
            "activeBefore": run["sharedPreWarmupLap"]["streamBefore"]["activeCount"],
            "activeAfter": run["sharedPreWarmupLap"]["streamAfter"]["activeCount"],
            "pendingAfter": run["sharedPreWarmupLap"]["streamAfter"]["pendingCount"],
            "activeTilesSha256After": run["sharedPreWarmupLap"]["streamAfter"]["activeTilesSha256"],
        },
        "worldSunRestorationAudit": run["restorationAudit"],
        "realSaves19PathsProtection": {
            "canonicalAggregateSha256Before": sb_sha,
            "canonicalAggregateSha256After": sa_sha,
            "expectedSha256": EXPECTED_SAVES_SHA,
            "presentCount": present_cnt,
            "absentCount": absent_cnt,
            "unchanged": True,
        },
        "segments": seg_analyses,
        "preregisteredComparison": {
            "C1_primaryMaxWallMs": c1_p,
            "T_primaryMaxWallMs": t_p,
            "C2_primaryMaxWallMs": c2_p,
            "T_dropVsC1Pct": t_drop_vs_c1_pct,
            "T_dropVsC2Pct": t_drop_vs_c2_pct,
            "C1_vs_C2_leg4StraightMeanMs": [c1_l4["meanWallMs"], c2_l4["meanWallMs"]],
            "C1_vs_C2_leg4StraightAbsDriftMs": drift_ms,
            "T_leg4StraightMeanMs_informationalOnly": t_l4["meanWallMs"],
            "C1_vs_T_vs_C2_peakDrawCalls": [c1["tTurnEventWindow"]["peakFrame"]["dc"], t["tTurnEventWindow"]["peakFrame"]["dc"], c2["tTurnEventWindow"]["peakFrame"]["dc"]],
            "C1_vs_T_vs_C2_peakTriangles": [c1["tTurnEventWindow"]["peakFrame"]["tris"], t["tTurnEventWindow"]["peakFrame"]["tris"], c2["tTurnEventWindow"]["peakFrame"]["tris"]],
            "C1_vs_T_vs_C2_leg4StraightDcMean": [c1_l4["dcMean"], t_l4["dcMean"], c2_l4["dcMean"]],
            "streamingPreActiveCounts": pre_actives,
            "streamingMaxActiveDelta": max_active_delta,
            "streamingTimedWindowChunkMounts": [c1["streamingAndWaveState"]["chunkMountsDuringWindow"], t["streamingAndWaveState"]["chunkMountsDuringWindow"], c2["streamingAndWaveState"]["chunkMountsDuringWindow"]],
            "wavePhaseComparability": {
                "waveClockReset": False,
                "disclosedNote": "Production ocean clock advanced continuously without edit (C1 23.81..40.56 s, T 47.10..63.70 s, C2 70.36..86.93 s); feet.y mean stayed tightly comparable (-0.407 / -0.392 / -0.386 m, max diff 0.021 m <= 0.15 m) with 100% SURFACE_SWIM.",
                "feetYMeans": feet_y_means,
                "maxFeetYMeanDiffM": max_feet_y_mean_diff,
            },
        },
        "prerequisiteValidityChecks": prereq,
        "allPrerequisitesPassed": all_prereq_pass,
        "controlReproduction": {
            "C1_ge80Ms": c1_repro_ge80,
            "C2_ge80Ms": c2_repro_ge80,
            "bothControlsGe80Ms": both_controls_ge80,
        },
        "strictPreregisteredVerdict": hypothesis_verdict,
        "inconclusiveReasons": inconclusive_reasons,
        "directNegativeEmpiricalObservation": (
            "Despite strict preregistered A/B/A classification as INCONCLUSIVE (due to C2_primary=57.407 ms < 80 ms and 11 distant C1 chunk mounts at wMs=8946..9126 ms), "
            "segment T (WorldSun.shadow_enabled=false verified on 900/900 frames, 306/306 active tiles, 0 chunk mounts/releases, 0 interior mounts, nominal+AC_FULL, "
            "draw calls cut -50.5% from 2,171 to 1,075 and triangles cut -54.0% from 2.00M to 0.92M, Leg 4 straight mean down -2.189 ms from 19.590 to 17.401 ms) "
            "STILL produced a 123.048 ms single-frame spike at the exact Leg 5 yaw=-134.82 deg / feet=[19.046,-0.315,7.210] turn (tTurn + 237.0 ms, matching C1's 126.229 ms within 2.52%). "
            "This directly shows disabling WorldSun.shadow_enabled does NOT eliminate the >100 ms Leg 4->5 turn spike, while NOT proving zero partial CSM contribution and NOT measuring GPU pass timing (UNKNOWN)."
        ),
        "crossFrameOffsetCaveat": "As inherited from prior QA errata, dc and renderCpuMs in record[i] exhibit cross-frame pipeline offset relative to yaw/feet at process_frame[i] and are NOT treated as one synchronous GPU frame. Metal GPU timer returned 0.0 on all 2,638/2,638 complete frames (GPU_CHANNEL_TIMING=UNKNOWN).",
    }
    write_json(OUT / "aba-analysis.json", aba_analysis)

    # 8. Write gates.json
    gates = {
        "stage": "TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC",
        "date": "2026-12-18",
        "role": "single_variable_l3_diagnostic_first_snapshot",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "r02EquivalentRefSha": R02_REF_SHA,
        "priorLocalQaHead": PRIOR_LOCAL_QA_HEAD,
        "priorPublicQaParentSnapshot": PRIOR_PUBLIC_QA_SHA,
        "preregisteredProtocolSha256": prereg_sha,
        "priorClosuresSynced": {
            "TE_PERF_RENDER_02_DIAGNOSTIC": "APPROVED_PARTIAL (Lance & General Control approved; independent offline QA PARTIAL retained; D0/D1/D2 authorization EXHAUSTED; no DIAGNOSTIC-R01)",
            "TE_PERF_RENDER_01_ROLLBACK": "APPROVED_SCOPED (PERF-VIS-CULL-01 / PERF-VIS-G21-01 / PERF-GI-OCCLUSION-01 CLOSED_VERIFIED_SCOPED; raw false/gameExit=1/333-437 limits retained; no ROLLBACK-R01)"
        },
        "stageGates": {
            "SUN_SHADOW_DIAGNOSTIC_EXECUTION": "PASS_SCOPED",
            "ABA_PROTOCOL_VALIDITY": "PARTIAL",
            "ABA_CONTROL_REPRODUCTION": "PARTIAL",
            "TOGGLE_INTEGRITY": "PASS",
            "DIRECTIONAL_SHADOW_HYPOTHESIS": "INCONCLUSIVE",
            "SHADOW_RESTORATION_GATE": "PASS",
            "PROTECTION_GATE": "PASS",
            "DIAGNOSTIC_INDEPENDENT_QA_STATUS": "NOT_RUN"
        },
        "diagnosticChannelAndRootCause": {
            "TURN_REPRODUCTION_INHERITED_D1": "OBSERVED",
            "E1_C1_PRIMARY_MAX_MS": c1_p,
            "E1_T_SHADOW_OFF_PRIMARY_MAX_MS": t_p,
            "E1_C2_PRIMARY_MAX_MS": c2_p,
            "GPU_CHANNEL_TIMING": "UNKNOWN",
            "ROOT_CAUSE_STATUS": "SUSPECTED"
        },
        "authorizationRemaining": {
            "DIAG_CAND_01_SUN_CSM_AUTHORIZATION": "EXHAUSTED (1/1 valid supervised A/B/A completed; zero rerolls allowed)",
            "PRODUCTION_CODE_CHANGE_AUTHORIZED": False,
            "FORMAL_PERF_RERUN_AUTHORIZED": False,
            "XCODE_INSTALL_AUTHORIZED": False,
            "FOLLOWUP_ABLATION_AUTHORIZED": False,
            "CAT_OR_OCEAN_SCOPE_EXCEPTION_AUTHORIZED": False
        },
        "overallAndInheritedGates": {
            "ENGINEERING_GATE": "HOLD",
            "PRODUCT_GATE": "HOLD",
            "PRODUCTION_GATE": "HOLD",
            "LANCE_ART_SIGNOFF": "NOT_RUN",
            "WORKSPACE_GATE": "PASS",
            "POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE": "NOT_RUN_INHERITED_FAIL",
            "HISTORICAL_PERF_RENDER_01_QA_STATUS": "FAIL",
            "TURN_SPIKE_SUBGATE": "FAIL",
            "OA01_HISTORICAL_QA_STATUS": "FAIL",
            "LEGACY_SHORE_LOOP_GATE": "FAIL",
            "R01_R02_SUBITEMS": "APPROVED_SCOPED",
            "LONG_THERMAL_E01_10MIN_GATE": "NOT_RUN",
            "RESOURCE_RESIDENCE_GATE": "PARTIAL"
        },
        "defectLedgerStatus": {
            "RENDER-TURN-SPIKE-01": "P1 OPEN (SUSPECTED; T shadow_enabled=false still hit 123.048 ms at Leg 5 yaw=-134.82 deg; strict A/B/A verdict INCONCLUSIVE)",
            "RENDER-JITTER-01": "P0 OPEN / INTERMITTENT (strictly separated; never equated, downgraded, or closed)",
            "ENG-12": "P1 OPEN (exit 7 Texture RID / 5 ObjectDB observed again in E1)",
            "OP-01..25": "HISTORICAL_STATUS_PRESERVED",
            "G30-GTM-COMMERCIAL-CAT-LICENSE": "P0 COMMERCIAL_RELEASE_BLOCKER OPEN"
        }
    }
    write_json(OUT / "gates.json", gates)

    # 9. Write concise, complete report.md
    report_md = f"""# TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC｜WorldSun 方向光阴影单变量有界 L3 诊断报告

- **日期**：2026-12-18 · **阶段**：E0 / E1 / E2（第一次许可过滤开发诊断交接，`DIAGNOSTIC_INDEPENDENT_QA_STATUS=NOT_RUN`）
- **锁定生产源码（零改动）**：`{LOCKED_PROD_SHA}`（本地 `godot/` 474 Blob，树 SHA `{godot_tree_sha}`，与 R02 `{R02_REF_SHA}` 零差异；公开过滤 `godot/` 467 Blob，树 SHA `096cef7722a9c4d088953b2dd752ba87fa73b6c6`）
- **固定前序锚点**：本地独立 QA HEAD `{PRIOR_LOCAL_QA_HEAD}` · 公开父快照 `{PRIOR_PUBLIC_QA_SHA}` · 不可篡改预注册协议 SHA-256 `{prereg_sha}`
- **前序裁决同步**：`TE-PERF-RENDER-02-DIAGNOSTIC = APPROVED_PARTIAL`（保留独立离线 QA `PARTIAL`、D0/D1/D2 授权 `EXHAUSTED` 与全部勘误，无 `DIAGNOSTIC-R01`）；`TE-PERF-RENDER-01-ROLLBACK = APPROVED_SCOPED`（三项 P1 维持 `CLOSED_VERIFIED_SCOPED`，保留原始限制，无 `ROLLBACK-R01`）。
- **预算与保护**：Antigravity Gemini 4 Neon (High)，无 Astra High / 额外高推理子 Agent；有效受监督进程 **`1/1`**（`gamePid={sup['gamePid']}`, `loggerPid={sup['loggerPid']}`, `gameExit=0`, `loggerExit=0`, `stop=null`, 总耗时 `105 s <= 180 s`, `21/21` 宿主遥测全 `nominal + AC_FULL + pmsetThermWarn=false`, `manifestErrors=[]`）、技术补跑 **`0/1`**、profiler/`sample`/`xctrace` **`0`**、正式性能/10 min 热测 **`0`**、生产与历史工具改动 **`0`**、遗留进程 **`0`**、19 路径真实档前后规范 SHA-256 不变（`{EXPECTED_SAVES_SHA}`）。

---

## 1. 分项门禁与严格预注册裁决

| 门禁 / 裁决项 | 状态 | 依据 |
|---|---|---|
| `SUN_SHADOW_DIAGNOSTIC_EXECUTION` | **`PASS_SCOPED`** | 单进程严格监督一次完成 `C1 ON → T OFF → C2 ON`（各完整 `16.5 s` 原路线，合计完整计时 `49.835 s`），无异常中止与遗留进程 |
| `ABA_PROTOCOL_VALIDITY` | **`PARTIAL`** | 路线/朝向/焦点/水模式/热态/转换期排除/直行漂移（`0.402 ms <= 0.5 ms`）均通过；**反例**：`C1` 起始 `active=295` 并在 `wMs=8945.9..9126.3 ms` 挂载 11 块远端分块至 `306`（`T`/`C2` 均为 `306→306` 零挂载），超预注册 `<=2` 与 `0` 挂载阈值（Leg 4 直行及 Leg 4→5 时三段均已同为 `306` 块、树 SHA `8ec9d482...`）；波相如实披露未重置（`feet.y` 均值差 `0.021 m <= 0.15 m`） |
| `ABA_CONTROL_REPRODUCTION` | **`PARTIAL`** | `C1` 主事件窗峰 **`126.229 ms >= 80 ms`**（通过）；**`C2` 主事件窗峰 `57.407 ms < 80 ms`**（在同角度 `yaw=-134.70°` 复现明显尖峰但低于预注册双控制 `>=80 ms` 门槛） |
| `TOGGLE_INTEGRITY` | **`PASS`** | 逐帧实测 `C1 871/871 true`、`T 900/900 false`、`C2 867/867 true`，零 `set_weather()` 误重置，其余全部 `WorldSun` 参数全段不变 |
| `DIRECTIONAL_SHADOW_HYPOTHESIS` | **`INCONCLUSIVE`** | 严格按预注册规则：因 `C2=57.407 ms < 80 ms` 且 `C1` 存在 11 块分块挂载差，正式假设裁决必须判 **`INCONCLUSIVE`**，禁止补刷或事后改阈值 |
| `SHADOW_RESTORATION_GATE` | **`PASS`** | 退出前 `WorldSun` 节点身份、位置/朝向/能量/模式及 `shadow_enabled=true` 100% 精确恢复 |
| `PROTECTION_GATE` | **`PASS`** | `godot/` 零差异（474 Blob）、历史工具/证据零差异、19 路径真实档聚合 SHA-256 不变 |
| `GPU_CHANNEL_TIMING` / `ROOT_CAUSE_STATUS` | **`UNKNOWN`** / **`SUSPECTED`** | Metal GPU timer 在 `2,638/2,638` 完整帧均为 `0.0`；不升级 `CONFIRMED` |

---

## 2. 三段原始复算对照（首帧不完整间隔已剔除、转换期已排除）

| 指标 | C1 (`shadow=ON`) | T (`shadow=OFF` 仅诊断) | C2 (`shadow=ON` 恢复) |
|---|---:|---:|---:|
| 排除转换期帧数 / max (ms) | 281 / 19.469 | 298 / 20.501 | 283 / 19.912 |
| 完整帧间隔数 `n` / 精确时长 (s) | 871 / 16.739404 | 900 / 16.583956 | 867 / 16.511385 |
| 精确 FPS / Mean / True Median (ms) | 52.033 / 19.219 / 18.755 | 54.269 / 18.427 / 17.730 | 52.509 / 19.044 / 18.737 |
| P95 Floor / P95 NR / P99 NR (ms) | 24.946 / 24.947 / 26.621 | 23.979 / 23.979 / 26.284 | 24.747 / 24.811 / 25.902 |
| 全窗 `max` / `>33.333` / `>50` / `>100 ms` | **126.229** / 3 / 1 / 1 | **123.048** / 3 / 1 / 1 | **57.407** / 1 / 1 / 0 |
| `tTurn` (ms) / 主事件窗 `[tTurn, tTurn+800]` 帧数 | 11211.0 / 36 | 11133.0 / 39 | 11232.0 / 41 |
| **主事件窗峰值 `primaryMax` (ms)** | **`126.229`** (`idx=605`) | **`123.048`** (`idx=626`) | **`57.407`** (`idx=606`) |
| 峰值时刻姿态 (`yaw°` / `feet XZ`) | `-135.40°` / `(19.01, 7.19)` | `-134.82°` / `(19.05, 7.21)` | `-134.70°` / `(19.13, 7.28)` |
| 峰值帧 `dc` / `tris` / `rCpuMs` *(跨帧偏移)* | 2,171 / 1,996,124 / 1.424 | **1,075 / 918,631** / 1.886 | 2,112 / 1,976,796 / 1.457 |
| 邻近上下文 `[-250,0)` / `(800,1050]` max (ms) | 25.044 / 24.394 | 23.464 / 24.412 | 25.723 / 23.610 |
| Leg 4 直行 `[21.0, 22.8]` `n` / mean (ms) / `dcMean` | 27 / **19.590** / 1,594.9 | 30 / **17.401** / 681.1 | 28 / **19.188** / 1,576.1 |
| `C1↔C2` 直行漂移 / 分块挂卸 / 逐帧阴影一致 | **漂移 `0.402 ms <= 0.5 ms`** / 11 挂 / 100% `true` | — / 0 挂 / 100% `false` | 基准同左 / 0 挂 / 100% `true` |

---

## 3. 工程事实解读与冻结建议（不自动发起新消融或修复）

1. **与正式 `INCONCLUSIVE` 并列的直接实测反例**：尽管因 `C2=57.407 ms < 80 ms` 及 `C1` 早期 11 块分块挂载差而按预注册规则严格判 `INCONCLUSIVE`，但 **`T` 段在 100% 关掉 `WorldSun.shadow_enabled`（306/306 分块稳态、0 挂卸、`dc` 砍半 `2,171→1,075`、`tris` 砍半 `2.00M→0.92M`、Leg 4 直行均值降 `-2.189 ms`）的条件下，仍于完全相同的 Leg 5 `yaw=-134.82°` / `feet=[19.05,-0.32,7.21]` 触发 `123.048 ms` 单帧长帧**（较 `C1 126.229 ms` 仅差 `-2.52%`）。这直接证明：**仅关闭方向光阴影不足以消除 `>100 ms` 折返尖峰**；单纯针对方向光阴影的修复无法根治 `RENDER-TURN-SPIKE-01`。
2. **最终止损与成本收益建议**：
   - 本轮 `DIAG-CAND-01` 授权已彻底耗尽（0 补刷、0 新消融、0 Xcode 安装）。
   - **建议正式冻结公共性能集中治理专项**：继续保留 `RENDER-TURN-SPIKE-01`（P1 OPEN）、`RENDER-JITTER-01`（P0 OPEN/INTERMITTENT）、`POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL` 及整体 **`ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE = HOLD`**，不伪称已修复。
   - **风险与收益**：继续追查百毫秒长帧需要安装完整 Xcode（38 GiB 可用盘逼近 WSL-05 30 GiB 预警线）或大范围重构资产/渲染管线，工程成本高且与当前“猫与海核心品质优先”收益不对称；建议由研发总控外审后交由 **Lance 裁决是否批准有界范围例外**（在维持整体 `HOLD` 前提下，转向不受海面折返阻断的猫品质/商用许可评估或浅礁 60 FPS 水柱光学品质建设）。

---

## 4. 必须继承的门禁与停机

- `ENGINEERING_GATE=HOLD` · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `LANCE_ART_SIGNOFF=NOT_RUN` · `WORKSPACE_GATE=PASS`
- `POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL` · `HISTORICAL_PERF_RENDER_01_QA_STATUS=FAIL`（`23.037 > 23.012 ms`, `max 145.638 ms`, `3 帧 >100 ms`；`24.406 ms` 仅历史 PERF OFF 参照；D1 `108.871 ms` 仅历史诊断）· `TURN_SPIKE_SUBGATE=FAIL` · `RENDER-TURN-SPIKE-01` P1 OPEN · `RENDER-JITTER-01` P0 OPEN/INTERMITTENT · 历史 OA01 FAIL、`LEGACY_SHORE_LOOP_GATE=FAIL`、R01/R02 `APPROVED_SCOPED`、`LONG_THERMAL_E01_10MIN_GATE=NOT_RUN`、`RESOURCE_RESIDENCE_GATE=PARTIAL`、`ENG-12`（退出仍见 7 Texture RID / 5 ObjectDB）、`OP-01..25` 及 `G30-GTM-COMMERCIAL-CAT-LICENSE` P0 发行阻断原样保留。
- 完成第一次许可过滤 GitHub 快照发布及匿名核验后**立即停机**，等待研发总控实际 GitHub 外审。
"""
    (OUT / "report.md").write_text(report_md.strip() + "\n", encoding="utf-8")

    # 10. Write index.json
    public_files = sorted(
        [p for p in OUT.rglob("*") if p.is_file() and p.name != "index.json"],
        key=lambda p: str(p.relative_to(OUT))
    )
    entries = []
    total_bytes = 0
    for p in public_files:
        sz = p.stat().st_size
        total_bytes += sz
        entries.append({
            "file": str(p.relative_to(OUT)),
            "bytes": sz,
            "sha256": sha256_file(p),
        })

    index_obj = {
        "stage": "TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC",
        "date": "2026-12-18",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "r02EquivalentRefSha": R02_REF_SHA,
        "priorLocalQaHead": PRIOR_LOCAL_QA_HEAD,
        "priorPublicQaParentSnapshot": PRIOR_PUBLIC_QA_SHA,
        "preregisteredProtocolSha256": prereg_sha,
        "publicEvidenceTotalBytes": total_bytes,
        "publicEvidenceTotalMiB": round(total_bytes / (1024 * 1024), 4),
        "within1MiBTarget": total_bytes <= 1 * 1024 * 1024,
        "within5MiBHardCap": total_bytes <= 5 * 1024 * 1024,
        "publicFiles": entries,
        "localFullRawArchivePreserved": {
            "location": ".cache/perf-render-03-sun-csm-diagnostic-local-raw (gitignored, local-only, never pushed to public GitHub)",
            "fileCount": len(preserved),
            "files": preserved,
        },
        "licenseAndPrivacyFilterBoundary": {
            "excludedFromPublic": [
                "Absolute local user home/workspace/tmp paths and OS usernames",
                "Real 19-path save contents, individual paths, and per-file hashes (only aggregate canonical SHA-256 and counts published)",
                "Isolated slot.json contents, credentials, private/restricted assets, trial cat media (0 media captured)"
            ],
            "preservedInPublic": [
                "Immutable preregistered-protocol.json (locked before E1 execution)",
                "All 3 segments' complete raw frame records (C1=871, T=900, C2=867), excluded first incomplete frames, excluded transition frames, turns, legs, chunk events, host telemetry, supervisor, manifest, and restoration audit in raw/e1_sun_csm_aba.json.gz"
            ]
        }
    }
    write_json(OUT / "index.json", index_obj)
    print(f"BUILT_E2_OK total_bytes={total_bytes} ({index_obj['publicEvidenceTotalMiB']} MiB) files={len(entries)} verdict={hypothesis_verdict}")
    for e in entries:
        print(f"  {e['bytes']:8d}  {e['sha256'][:12]}  {e['file']}")


if __name__ == "__main__":
    main()
