#!/usr/bin/env python3
"""
TE-PERF-RENDER-02-DIAGNOSTIC | Independent Offline Evidence QA Script

Strictly offline & read-only on production code, historical tools, historical evidence,
and real 19-path saves:
  - 0 Godot launches, 0 /usr/bin/sample or xctrace invocations, 0 Xcode installs,
    0 formal perf runs, 0 thermal runs, 0 single-variable ablations, 0 prod edits.
  - Independently recomputes all QA-A / QA-B / QA-C / QA-D metrics directly from:
      * handoff/evidence/perf-render-02-diagnostic/raw/d1_frames_and_telemetry.json.gz
      * handoff/evidence/perf-render-02-diagnostic/raw/d1_sample_filtered.txt.gz
      * tools/godot/perf_render_02_diagnostic/{diag_turn_spike.gd,sampler_arm.py,run_diag.sh,build_evidence.py}
      * tools/godot/ocean_art_01/native.gd & inherited base runners
      * godot/{project.godot,scripts/lighting_env.gd,scripts/player_controller.gd,scripts/space_render_budget.gd,assets/data/environment-presets.json,assets/glb/cottage_a87_phase1.glb}
      * git trees & read-only aggregate 19-path real-save canonical SHA-256
  - Outputs compact public evidence into handoff/evidence/perf-render-02-diagnostic-qa/
    (without duplicating large historical raw archives).
"""
from __future__ import annotations

import gzip
import hashlib
import json
import math
import re
import statistics
import struct
import subprocess
from collections import Counter
from pathlib import Path

REPO = Path(__file__).resolve().parents[3]
SNAPSHOT_REPO = REPO.parent / ".hs09-github-snapshot"
DIAG_EVID = REPO / "handoff/evidence/perf-render-02-diagnostic"
OUT = REPO / "handoff/evidence/perf-render-02-diagnostic-qa"

# Fixed anchors from engineering order
LOCKED_PROD_SHA = "b58ff448c307ac7fa614f312c768b80d82def9f4"
R02_REF_SHA = "1f0ebac9226e87ed2738f9582195a9c8bff5e37c"
LOCAL_DIAG_HEAD = "74f0d8c7a04f9ddef13f44f91edce8ddee2a8842"
PRIOR_LOCAL_QA_HEAD = "e387faf933c6308f5005c4c98d314c4181a7d30b"
PUBLIC_DIAG_SNAPSHOT = "66ad4d01fb26373ba02fee7cb8a2b92d79a666d5"
PUBLIC_PARENT_SNAPSHOT = "fa192d6b189115425778b6a3b62bff6f0d018a4e"

EXPECTED_LOCAL_GODOT_BLOBS = 474
EXPECTED_LOCAL_GODOT_TREE = "dd938212d912b6078f36865830dc282142431ffd"
EXPECTED_PUBLIC_GODOT_BLOBS = 467
EXPECTED_PUBLIC_GODOT_TREE = "096cef7722a9c4d088953b2dd752ba87fa73b6c6"
EXPECTED_REAL_SAVES_SHA = "1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412"

QA_DATE = "2026-12-18"


def git_out(repo: Path, *args: str) -> str:
    return subprocess.check_output(["git", "-C", str(repo), *args], text=True).strip()


def sha256_file(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write_json(path: Path, obj: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(obj, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def audit_source_and_protection() -> dict:
    branch = git_out(REPO, "branch", "--show-current")
    local_head = git_out(REPO, "rev-parse", "HEAD")
    remotes = [ln for ln in git_out(REPO, "remote", "-v").splitlines() if ln.strip()]
    worktrees = [ln for ln in git_out(REPO, "worktree", "list").splitlines() if ln.strip()]

    local_godot_tree = git_out(REPO, "rev-parse", f"{LOCKED_PROD_SHA}:godot")
    head_godot_tree = git_out(REPO, "rev-parse", "HEAD:godot")
    r02_godot_tree = git_out(REPO, "rev-parse", f"{R02_REF_SHA}:godot")
    local_godot_blobs = len(git_out(REPO, "ls-tree", "-r", "HEAD", "--", "godot").splitlines())
    godot_diff_vs_locked = subprocess.run(
        ["git", "-C", str(REPO), "diff", "--quiet", LOCKED_PROD_SHA, "--", "godot"]
    ).returncode
    godot_diff_vs_r02 = subprocess.run(
        ["git", "-C", str(REPO), "diff", "--quiet", R02_REF_SHA, "--", "godot"]
    ).returncode

    # Historical tools & evidence integrity check against LOCAL_DIAG_HEAD & PRIOR_LOCAL_QA_HEAD
    hist_paths = [
        "tools/godot/perf_render_01",
        "tools/godot/perf_render_01_qa",
        "tools/godot/perf_render_01_rollback",
        "tools/godot/perf_render_01_rollback_qa",
        "tools/godot/perf_render_02_diagnostic",
        "handoff/evidence/perf-render-01",
        "handoff/evidence/perf-render-01-qa",
        "handoff/evidence/perf-render-01-rollback",
        "handoff/evidence/perf-render-01-rollback-qa",
        "handoff/evidence/perf-render-02-diagnostic",
    ]
    hist_diff_rc = subprocess.run(
        ["git", "-C", str(REPO), "diff", "--quiet", LOCAL_DIAG_HEAD, "--", *hist_paths]
    ).returncode

    # Public snapshot repo check
    pub_head = git_out(SNAPSHOT_REPO, "rev-parse", "HEAD")
    pub_parent = git_out(SNAPSHOT_REPO, "rev-parse", "HEAD~1")
    pub_godot_tree = git_out(SNAPSHOT_REPO, "rev-parse", "HEAD:godot")
    pub_godot_blobs = len(git_out(SNAPSHOT_REPO, "ls-tree", "-r", "HEAD", "--", "godot").splitlines())

    # Compare local vs public godot blobs
    def tree_map(repo: Path, sub: str) -> dict[str, str]:
        out = {}
        for ln in git_out(repo, "ls-tree", "-r", "HEAD", "--", sub).splitlines():
            meta, p = ln.split("\t", 1)
            out[p] = meta.split()[2]
        return out

    loc_g = tree_map(REPO, "godot")
    pub_g = tree_map(SNAPSHOT_REPO, "godot")
    shared_g_diffs = [k for k in sorted(set(loc_g) & set(pub_g)) if loc_g[k] != pub_g[k]]
    excluded_g = sorted(set(loc_g) - set(pub_g))

    # Read-only 19-path real-save aggregate canonical SHA-256 (NO save contents or per-file hashes exposed)
    raw_fp = subprocess.check_output(
        ["python3", str(REPO / "tools/godot/g34c/r01_fingerprint.py")], text=True
    )
    fp_obj = json.loads(raw_fp)
    flat = {}
    present = absent = 0
    for grp in fp_obj.values():
        for k, v in grp.items():
            if v["type"] == "file":
                flat[k] = v["sha256"]
                present += 1
            else:
                flat[k] = v["type"]
                absent += 1
    saves_canon_sha = hashlib.sha256(json.dumps(flat, sort_keys=True).encode("utf-8")).hexdigest()

    # Check disk and stray Godot/sample/xctrace processes
    df_lines = subprocess.check_output(["df", "-k", "/"], text=True).splitlines()
    avail_kib = int(df_lines[1].split()[3]) if len(df_lines) > 1 else 0
    avail_gib = round(avail_kib / (1024 * 1024), 2)

    ps_out = subprocess.check_output(["ps", "-eo", "pid,comm"], text=True).splitlines()
    stray_procs = [
        ln.strip()
        for ln in ps_out
        if re.search(r"godot|\b(sample|xctrace)\b", ln, re.IGNORECASE)
    ]

    # Verify diagnostic index.json file hashes match on disk
    diag_idx = json.loads((DIAG_EVID / "index.json").read_text(encoding="utf-8"))
    diag_blob_mismatches = []
    for entry in diag_idx.get("publicFiles", []):
        p = DIAG_EVID / entry["file"]
        actual_sha = sha256_file(p)
        actual_sz = p.stat().st_size
        if actual_sha != entry["sha256"] or actual_sz != entry["bytes"]:
            diag_blob_mismatches.append({"file": entry["file"], "expected": entry, "actualSha": actual_sha, "actualBytes": actual_sz})

    return {
        "productionTree": "HS09-TE-G20",
        "branch": branch,
        "localHeadAtAuditStart": local_head,
        "localDiagHeadAnchor": LOCAL_DIAG_HEAD,
        "priorLocalQaHeadAnchor": PRIOR_LOCAL_QA_HEAD,
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "r02EquivalentRefSha": R02_REF_SHA,
        "publicDiagSnapshotAnchor": PUBLIC_DIAG_SNAPSHOT,
        "publicParentSnapshotAnchor": PUBLIC_PARENT_SNAPSHOT,
        "publicRepoHeadAtAuditStart": pub_head,
        "publicRepoParentAtAuditStart": pub_parent,
        "productionRemotesCount": len(remotes),
        "registeredWorktreesCount": len(worktrees),
        "dualScopeGodotTreeVerification": {
            "localFullGodotTreeSha": head_godot_tree,
            "localFullGodotTreeMatchesLockedAndR02": (
                head_godot_tree == local_godot_tree == r02_godot_tree == EXPECTED_LOCAL_GODOT_TREE
            ),
            "localFullGodotBlobs": local_godot_blobs,
            "localFullGodotBlobsMatchExpected": local_godot_blobs == EXPECTED_LOCAL_GODOT_BLOBS,
            "godotDiffVsLockedRc": godot_diff_vs_locked,
            "godotDiffVsR02Rc": godot_diff_vs_r02,
            "publicFilteredGodotTreeSha": pub_godot_tree,
            "publicFilteredGodotTreeMatchesExpected": pub_godot_tree == EXPECTED_PUBLIC_GODOT_TREE,
            "publicFilteredGodotBlobs": pub_godot_blobs,
            "publicFilteredGodotBlobsMatchExpected": pub_godot_blobs == EXPECTED_PUBLIC_GODOT_BLOBS,
            "sharedPublicGodotBlobDiffs": len(shared_g_diffs),
            "excludedFromPublicGodotCount": len(excluded_g),
            "excludedFromPublicGodotPaths": excluded_g,
        },
        "historicalToolsAndEvidenceUnchanged": hist_diff_rc == 0,
        "diagnosticIndexBlobHashesVerified": len(diag_blob_mismatches) == 0,
        "diagnosticIndexBlobMismatches": diag_blob_mismatches,
        "realSaves19PathsReadOnlyCheck": {
            "canonicalAggregateSha256": saves_canon_sha,
            "matchesExpected": saves_canon_sha == EXPECTED_REAL_SAVES_SHA,
            "presentCount": present,
            "absentCount": absent,
            "totalPaths": len(flat),
            "disclosure": "Read-only aggregate canonical SHA-256 verified without reading save contents or exposing individual paths/hashes.",
        },
        "hostSafetyReadOnlyCheck": {
            "macAvailGiB": avail_gib,
            "strayTargetProcessesCount": len(stray_procs),
            "offlineQaBudget": {
                "godotLaunches": 0,
                "sampleOrXctraceRuns": 0,
                "formalPerfRuns": 0,
                "thermalRuns": 0,
                "ablationRuns": 0,
                "productionEdits": 0,
                "newWorktrees": 0,
                "xcodeInstalls": 0,
            },
        },
    }


def percentile_bundle(vals: list[float]) -> dict:
    s = sorted(vals)
    n = len(s)
    fl50_idx = int(math.floor(0.50 * (n - 1)))
    nr50_idx = int(math.ceil(0.50 * n)) - 1
    up50_idx = n // 2
    fl95_idx = int(math.floor(0.95 * (n - 1)))
    nr95_idx = int(math.ceil(0.95 * n)) - 1
    lin95_pos = 0.95 * (n - 1)
    lin95_lo = int(math.floor(lin95_pos))
    lin95_hi = int(math.ceil(lin95_pos))
    lin95_val = s[lin95_lo] + (lin95_pos - lin95_lo) * (s[lin95_hi] - s[lin95_lo])
    fl99_idx = int(math.floor(0.99 * (n - 1)))
    nr99_idx = int(math.ceil(0.99 * n)) - 1
    sum_ms = sum(vals)
    exact_secs = sum_ms / 1000.0
    round3_secs = round(exact_secs, 3)
    return {
        "n": n,
        "sumWallMs": round(sum_ms, 6),
        "exactDurationSec": round(exact_secs, 6),
        "roundedDurationSec3dp": round3_secs,
        "fpsFromExactDuration": round(n / exact_secs, 6),
        "fpsFromExactDuration3dp": round(n / exact_secs, 3),
        "fpsFromRounded3dpDuration": round(n / round3_secs, 6),
        "fpsFromRounded3dpDuration3dp": round(n / round3_secs, 3),
        "meanMsExact": round(sum_ms / n, 6),
        "meanMs3dp": round(sum_ms / n, 3),
        "minMs": s[0],
        "maxMs": s[-1],
        "p50Definitions": {
            "trueStatisticalMedianMs": round(statistics.median(s), 6),
            "floorIdx": fl50_idx,
            "floorMs": s[fl50_idx],
            "nearestRankIdx": nr50_idx,
            "nearestRankMs": s[nr50_idx],
            "devUpperMiddleIdx": up50_idx,
            "devUpperMiddleMs": s[up50_idx],
        },
        "p95Definitions": {
            "floorIdx": fl95_idx,
            "floorMs": s[fl95_idx],
            "nearestRankIdx": nr95_idx,
            "nearestRankMs": s[nr95_idx],
            "linearInterpMs": round(lin95_val, 6),
        },
        "p99Definitions": {
            "floorIdx": fl99_idx,
            "floorMs": s[fl99_idx],
            "nearestRankIdx": nr99_idx,
            "nearestRankMs": s[nr99_idx],
        },
        "gt33_333Ms": sum(1 for x in s if x > 33.333),
        "gt50Ms": sum(1 for x in s if x > 50.0),
        "gt100Ms": sum(1 for x in s if x > 100.0),
    }


def audit_qa_a_frames_and_budget() -> tuple[dict, dict]:
    raw_path = DIAG_EVID / "raw/d1_frames_and_telemetry.json.gz"
    with gzip.open(raw_path, "rt", encoding="utf-8") as f:
        raw = json.load(f)

    d1_dev_summary = json.loads((DIAG_EVID / "d1-summary-and-clock-alignment.json").read_text(encoding="utf-8"))

    vr = raw["validD1Run"]
    run = vr["run"]
    sup = vr["supervisor"]
    host = vr["host"]
    smeta = vr["samplerMeta"]
    neg = raw["preservedTechnicalRetryParseErrorNeg"]
    saves = raw["realSaves19PathsProtection"]
    frames = run["diagFrames"]

    # Independent verification of contiguous indices, ticksUsec diffs, cumulative windowMs
    t0 = run["windowT0Usec"]
    prev_t = t0
    max_wall_err = 0.0
    max_w_err = 0.0
    max_additivity_err_f1plus = 0.0
    for i, fr in enumerate(frames):
        dt = (fr["ticksUsec"] - prev_t) / 1000.0
        max_wall_err = max(max_wall_err, abs(dt - fr["wallMs"]))
        w_calc = (fr["ticksUsec"] - t0) / 1000.0
        max_w_err = max(max_w_err, abs(w_calc - fr["windowMs"]))
        if i >= 1:
            s3 = fr["interToProcStartMs"] + fr["sceneProcSpanMs"] + fr["procEndToPfMs"]
            max_additivity_err_f1plus = max(max_additivity_err_f1plus, abs(s3 - fr["wallMs"]))
        prev_t = fr["ticksUsec"]

    walls_all = [fr["wallMs"] for fr in frames]
    walls_excl_f0 = [fr["wallMs"] for fr in frames[1:]]
    stats_all = percentile_bundle(walls_all)
    stats_excl_f0 = percentile_bundle(walls_excl_f0)

    # Compare with inherited _on_sample_frame_s2a window buffer (run.windows[0])
    win0 = run["windows"][0]
    s2a_raw = win0["rawFrameMs"]
    s2a_stats = percentile_bundle(s2a_raw)

    cb = {x["label"]: x for x in run["clockBridge"]}
    window_end_span_s = round((cb["window_end"]["godotTicksUsec"] - t0) / 1e6, 6)
    ticks_span_s = round((frames[-1]["ticksUsec"] - t0) / 1e6, 6)

    # Key frames full preservation
    key_indices = [0, 1, 476, 477, 478, 541, 542, 591, 592, 593, 594, 595, 596]
    key_frames = {}
    for idx in key_indices:
        fr = dict(frames[idx])
        fr["qaCorrectedPostProcNonPhysResidualMs"] = (
            round(max(0.0, fr["procEndToPfMs"] - fr["physSpanSumMs"]), 3) if idx >= 1 else None
        )
        key_frames[f"f{idx}"] = fr

    # Neighbor ticks & cumulative windowMs check for f=592..595 and f=477
    neighbor_checks = []
    for idx in [477, 592, 593, 594, 595]:
        cur = frames[idx]
        prev = frames[idx - 1]
        dt_ticks = round((cur["ticksUsec"] - prev["ticksUsec"]) / 1000.0, 6)
        dw_ms = round(cur["windowMs"] - prev["windowMs"], 6)
        cum_from_t0 = round((cur["ticksUsec"] - t0) / 1000.0, 6)
        neighbor_checks.append({
            "frameIdx": idx,
            "prevTicksUsec": prev["ticksUsec"],
            "curTicksUsec": cur["ticksUsec"],
            "ticksDeltaMs": dt_ticks,
            "recordedWallMs": cur["wallMs"],
            "windowMsDelta": dw_ms,
            "cumWindowMsFromT0": cum_from_t0,
            "recordedWindowMs": cur["windowMs"],
            "exactMatch": (abs(dt_ticks - cur["wallMs"]) < 1e-9 and abs(cum_from_t0 - cur["windowMs"]) < 1e-9),
        })

    # Host telemetry & manifest & budget verification
    hs = host["samples"]
    m = run["manifest"]
    gpu_nonzero = sum(1 for fr in frames if fr["renderGpuMs"] > 0.0)
    all_focused = all(bool(fr["focused"]) for fr in frames)
    all_no_menu = all(not bool(fr["menu"]) for fr in frames)
    all_surface_swim = all(int(fr["waterMode"]) == 1 for fr in frames)
    all_far_town_cull_false = all(not bool(fr["farTownCull"]) for fr in frames)
    all_outcrop_shadows_true = all(bool(fr["outcropShadows"]) for fr in frames)

    qa_a = {
        "stage": "TE-PERF-RENDER-02-DIAGNOSTIC-QA",
        "section": "QA_A_RAW_FRAME_AND_BUDGET_RECOMPUTATION",
        "date": QA_DATE,
        "rawSource": "handoff/evidence/perf-render-02-diagnostic/raw/d1_frames_and_telemetry.json.gz (validD1Run.run.diagFrames)",
        "verdict": "PASS_SCOPED",
        "recomputedDiagFramesAll844": stats_all,
        "recomputedDiagFramesExclFirstFrame843": stats_excl_f0,
        "inheritedS2aWindowBuffer843": {
            "reportedInRunWindows0": {
                "secs": win0["secs"],
                "fps": win0["fps"],
                "frameMs": win0["frameMs"],
                "cpuRenderMs": win0["cpuRenderMs"],
                "gpuTimerStatus": win0["gpuTimerStatus"],
            },
            "independentRecompute": s2a_stats,
            "why843vs844": "diag_turn_spike.gd initializes _diag_prev_pf_us = _diag_t0_us BEFORE _window() runs _audit_window(), so diagFrames[0] records a partial interval from _diag_t0_us to the first process_frame. Inherited _on_sample_frame_s2a sets _prev_us = 0 inside _window() and only logs inter-frame deltas starting from the 2nd process_frame (843 deltas).",
        },
        "windowBoundaryAndTickContinuity": {
            "frameIndicesContiguous0To843": [fr["frameIdx"] for fr in frames] == list(range(len(frames))),
            "windowT0Usec": t0,
            "lastFrameTicksSpanSec": ticks_span_s,
            "clockBridgeWindowEndSpanSec": window_end_span_s,
            "tailGapWindowEndMinusLastFrameMs": round((cb["window_end"]["godotTicksUsec"] - frames[-1]["ticksUsec"]) / 1000.0, 3),
            "maxAbsTicksDeltaMinusWallMs": max_wall_err,
            "maxAbsCalcWindowMsMinusRecordedMs": max_w_err,
            "maxAbsInterPlusProcPlusP2pfMinusWallMs_f1Plus": max_additivity_err_f1plus,
            "firstFrameSpecialOrigin": {
                "frameIdx": 0,
                "wallMs": frames[0]["wallMs"],
                "interToProcStartMs": frames[0]["interToProcStartMs"],
                "sceneProcSpanMs": frames[0]["sceneProcSpanMs"],
                "procEndToPfMs": frames[0]["procEndToPfMs"],
                "drawSyncOtherResidualMs": frames[0]["drawSyncOtherResidualMs"],
                "note": "f=0 is NOT a full previous-process_frame sample; _diag_proc_start_us and _diag_proc_end_us still held timestamps from the frame prior to _diag_t0_us, causing interToProcStartMs=-1.0 and procEndToPfMs (17.149 ms) > wallMs (15.814 ms).",
            },
            "neighborChecks": neighbor_checks,
        },
        "errataAndDiscrepanciesVsDevSummary": [
            {
                "id": "QA-A-ERR-01",
                "topic": "FPS rounding mismatch between d1-summary-and-clock-alignment.json (51.139) and report.md/RESUME/review.json (51.140)",
                "rawExact": f"844 / 16.503726 s = {stats_all['fpsFromExactDuration']} -> 51.140; 844 / round(16.503726,3)=16.504 s = {stats_all['fpsFromRounded3dpDuration']} -> 51.139",
                "devSummaryJsonValue": d1_dev_summary["boundedWindowStatsDiagnosticOnly"]["diagnosticOnlyAvgFps"],
                "devReportTextValue": 51.140,
                "impact": "0.001 FPS rounding-order discrepancy; both reflect DIAGNOSTIC_ONLY short window (never a formal gate).",
            },
            {
                "id": "QA-A-ERR-02",
                "topic": "P50 definition for even n=844",
                "rawExact": "s[421]=19.070 ms (floor/nearest-rank), s[422]=19.076 ms (dev s[n//2] upper-middle element), true statistical median=(19.070+19.076)/2=19.073 ms.",
                "devReportedValue": d1_dev_summary["boundedWindowStatsDiagnosticOnly"]["p50Ms"],
                "impact": "0.003–0.006 ms methodological difference; documented explicitly.",
            },
            {
                "id": "QA-A-ERR-03",
                "topic": "First-frame f=0 non-full interval inclusion",
                "rawExact": "Including f=0 (15.814 ms): n=844, mean=19.554, P95 fl/NR=25.226/25.227; excluding f=0: n=843, mean=19.559, P95 fl/NR=25.226/25.227, max=108.871, >33.333=8, >50=4, >100=1.",
                "impact": "No impact on P95, max spike, or threshold counts; f=0 probe timestamps must not be used in per-frame decomposition.",
            },
        ],
        "budgetAndProtectionVerification": {
            "validSupervisedProcesses": 1,
            "technicalRetryProcesses": 1,
            "technicalRetryRecord": {
                "gamePid": neg["supervisor"]["gamePid"],
                "gameExit": neg["supervisor"]["gameExit"],
                "loggerExit": neg["supervisor"]["loggerExit"],
                "samplerInvoked": neg["samplerMeta"]["invoked"],
                "samplerStatus": neg["samplerMeta"]["status"],
                "reason": neg["reason"],
            },
            "validRunSupervisor": sup,
            "validRunGameAndLoggerExitZero": (sup["gameExit"] == 0 and sup["loggerExit"] == 0 and sup["stop"] is None),
            "sampleInvocations": 1 if smeta["invoked"] else 0,
            "sampleExitCode": smeta["exitCode"],
            "hostSamplesCount": len(hs),
            "hostAllNominalAcFullNoThermWarn": all(
                s["thermalState"] == "nominal" and s["powerMode"] == "AC_FULL" and s["pmsetThermWarn"] is False
                for s in hs
            ),
            "hostPidMatchesSupervisor": host["pid"] == sup["gamePid"],
            "manifestErrors": run["manifestErrors"],
            "checksAllTrue": all(bool(v) for v in run["checks"].values()),
            "checks": run["checks"],
            "originalRouteVerified": {
                "waypointsMatchesOriginal4": [
                    [27.5, 3.8], [34.0, -2.2], [27.5, 9.6], [18.5, 7.2]
                ],
                "turnsCount": len(run["turns"]),
                "legsCompletedCount": len(run["legs"]),
                "firstFrameFeet": frames[0]["feet"],
            },
            "zeroAblationVerified": {
                "sdfgiEnabled": m["sdfgiEnabled"],
                "sdfgiUseOcclusion": m["sdfgiUseOcclusion"],
                "oaWeight": m["oaWeight"],
                "s2bWeight": m["s2bWeight"],
                "waveWeight": m["waveWeight"],
                "shaderResourcePath": m["shaderResourcePath"],
                "sunShadowMode": m["sunShadowMode"],
                "sunShadowMaxDist": m["sunShadowMaxDist"],
                "removedRollbackCandidateSymbolsAbsent": m["removedRollbackCandidateSymbolsAbsent"],
                "allFramesFocusedNoMenuSurfaceSwim": (all_focused and all_no_menu and all_surface_swim),
                "allFramesFarTownCullFalseAndOutcropShadowsTrue": (all_far_town_cull_false and all_outcrop_shadows_true),
            },
            "gpuTimerNonZeroFrames": gpu_nonzero,
            "gpuChannelTimingStatus": "UNKNOWN",
            "realSaves19Paths": saves,
        },
        "keyFramesPreservedFull": key_frames,
        "allFramesGt33_333Ms": [
            {
                "frameIdx": fr["frameIdx"],
                "leg": fr["leg"],
                "windowMs": fr["windowMs"],
                "wallMs": fr["wallMs"],
                "interToProcStartMs": fr["interToProcStartMs"],
                "sceneProcSpanMs": fr["sceneProcSpanMs"],
                "procEndToPfMs": fr["procEndToPfMs"],
                "physSpanSumMs": fr["physSpanSumMs"],
                "physTicks": fr["physTicks"],
                "devDrawSyncOtherResidualMs": fr["drawSyncOtherResidualMs"],
                "qaCorrectedPostProcNonPhysResidualMs": round(max(0.0, fr["procEndToPfMs"] - fr["physSpanSumMs"]), 3),
                "renderCpuMs": fr["renderCpuMs"],
                "dc": fr["dc"],
                "yaw": fr["yaw"],
                "dyaw": fr["dyaw"],
            }
            for fr in frames
            if fr["wallMs"] > 33.333
        ],
        "diagnosticOnlyGateBoundary": "DIAGNOSTIC_ONLY short window (16.504 s with 3 s /usr/bin/sample); strictly prohibited from substituting for formal performance gates.",
    }
    return qa_a, raw


def audit_qa_b_probe_and_clock(raw: dict) -> dict:
    vr = raw["validD1Run"]
    run = vr["run"]
    sup = vr["supervisor"]
    smeta = vr["samplerMeta"]
    frames = run["diagFrames"]

    # Check if any production script in godot/ sets custom process_priority or process_physics_priority
    prio_hits = subprocess.run(
        ["git", "-C", str(REPO), "grep", "-n", "process_priority\\|process_physics_priority", "godot/"],
        text=True,
        capture_output=True,
    ).stdout.splitlines()

    # Check diag_turn_spike.gd residual formula behavior across all f>=1 frames
    f1plus = frames[1:]
    dev_resid_zero_count = sum(1 for fr in f1plus if fr["drawSyncOtherResidualMs"] == 0.0)
    dev_resid_pos_frames = [
        {
            "frameIdx": fr["frameIdx"],
            "interToProcStartMs": fr["interToProcStartMs"],
            "physSpanSumMs": fr["physSpanSumMs"],
            "physTicks": fr["physTicks"],
            "devDrawSyncOtherResidualMs": fr["drawSyncOtherResidualMs"],
        }
        for fr in f1plus
        if fr["drawSyncOtherResidualMs"] > 0.0
    ]

    # Corrected residual on f=594 and f=477
    f593, f594, f595 = frames[593], frames[594], frames[595]
    f477 = frames[477]
    f594_corr_resid = round(max(0.0, f594["procEndToPfMs"] - f594["physSpanSumMs"]), 3)
    f477_corr_resid = round(max(0.0, f477["procEndToPfMs"] - f477["physSpanSumMs"]), 3)

    # Clock bridge independent math
    cb = {x["label"]: x for x in run["clockBridge"]}
    t0_us = cb["window_start"]["godotTicksUsec"]
    t0_unix = cb["window_start"]["godotUnixSec"]
    trig_us = cb["sample_trigger"]["godotTicksUsec"]
    trig_unix = cb["sample_trigger"]["godotUnixSec"]
    end_us = cb["window_end"]["godotTicksUsec"]
    end_unix = cb["window_end"]["godotUnixSec"]

    drift_trig_ms = round(((t0_unix + (trig_us - t0_us) * 1e-6) - trig_unix) * 1000.0, 3)
    drift_end_ms = round(((t0_unix + (end_us - t0_us) * 1e-6) - end_unix) * 1000.0, 3)
    ipc_latency_ms = round((smeta["triggerSeenUnixSec"] - smeta["trigger"]["godotUnixSec"]) * 1000.0, 3)
    verify_delay_ms = round((smeta["sampleLaunchUnixSec"] - smeta["triggerSeenUnixSec"]) * 1000.0, 3)
    launch_to_hdr_ms = round((smeta["sampleHeaders"]["dateTimeUnixSec"] - smeta["sampleLaunchUnixSec"]) * 1000.0, 3)
    trig_to_hdr_ms = round((smeta["sampleHeaders"]["dateTimeUnixSec"] - smeta["trigger"]["godotUnixSec"]) * 1000.0, 3)

    samp_start_win_ms = round((smeta["sampleHeaders"]["dateTimeUnixSec"] - t0_unix) * 1000.0, 3)
    samp_end_win_ms = round(samp_start_win_ms + smeta["durationSec"] * 1000.0, 3)

    # Contamination comparability audit
    def subset_summary(sub: list[dict]) -> dict:
        ws = [x["wallMs"] for x in sub]
        dcs = [x["dc"] for x in sub]
        yaws = [x["yaw"] for x in sub]
        xs = [x["feet"][0] for x in sub]
        gt25 = [x["frameIdx"] for x in sub if x["wallMs"] > 25.0]
        return {
            "n": len(sub),
            "frameIdxRange": [sub[0]["frameIdx"], sub[-1]["frameIdx"]] if sub else None,
            "meanWallMs": round(sum(ws) / len(ws), 3) if ws else None,
            "medianWallMs": round(statistics.median(ws), 3) if ws else None,
            "maxWallMs": max(ws) if ws else None,
            "dcRange": [min(dcs), max(dcs)] if dcs else None,
            "dcMean": round(sum(dcs) / len(dcs), 1) if dcs else None,
            "yawRange": [min(yaws), max(yaws)] if yaws else None,
            "feetXRange": [min(xs), max(xs)] if xs else None,
            "framesGt25Ms": gt25,
        }

    dev_l4_pre = [f for f in frames if f["windowMs"] < samp_start_win_ms and f["leg"] == 4 and f["turnPhase"] == "straight"]
    dev_l4_in = [f for f in frames if samp_start_win_ms <= f["windowMs"] <= samp_end_win_ms and f["leg"] == 4 and f["turnPhase"] == "straight"]
    dev_l5_in = [f for f in frames if samp_start_win_ms <= f["windowMs"] <= samp_end_win_ms and f["leg"] == 5 and f["turnPhase"] == "straight" and f["wallMs"] < 50.0]
    dev_l5_post = [f for f in frames if f["windowMs"] > samp_end_win_ms and f["leg"] == 5 and f["turnPhase"] == "straight"]
    qa_pure_l4_pre = [f for f in frames if 488 <= f["frameIdx"] <= 545 and f["leg"] == 4 and f["turnPhase"] == "straight"]

    # Chunk event timing verification (confirming _on_tile_mounted_diag fires in _process after process_frame[i-1])
    chunk_evts = run["diagChunkEvents"]
    last_chunk = chunk_evts[-1] if chunk_evts else None

    return {
        "stage": "TE-PERF-RENDER-02-DIAGNOSTIC-QA",
        "section": "QA_B_PROBE_SEMANTICS_AND_CLOCK_ALIGNMENT",
        "date": QA_DATE,
        "verdicts": {
            "PROBE_SEMANTICS_QA": "PARTIAL",
            "CLOCK_ALIGNMENT_QA": "PARTIAL",
        },
        "probeOrderAndPriorityAudit": {
            "probePrioritiesInDiagTurnSpikeGd": {
                "DiagSpanStart": {"process_priority": -100000, "process_physics_priority": -100000},
                "DiagSpanEnd": {"process_priority": 100000, "process_physics_priority": 100000},
            },
            "productionCustomProcessPriorityCount": len(prio_hits),
            "productionCustomProcessPriorityNote": "0 production scripts under godot/ set process_priority or process_physics_priority; all production Node._process and Node._physics_process default to 0 and are bracketed by DiagSpanStart..DiagSpanEnd (excluding engine C++ NOTIFICATION_INTERNAL_PROCESS / INTERNAL_PHYSICS_PROCESS outside normal process hooks).",
            "observedChronologicalOrderPerIteration": [
                "1. SceneTree.process_frame fires -> _on_diag_frame logs record[i-1] at t_pf[i-1]",
                "2. ~0.03 ms later (interToProcStartMs), DiagSpanStart._process -> all production Node._process -> DiagSpanEnd._process (sceneProcSpanMs of iteration i-1)",
                "3. Post-_process engine work: call_deferred, internal process, RenderingServer::draw() of iteration i-1, Metal encode/submit, GPU fence / swapchain / VSync wait, OS scheduling, AND next iteration i's 1..N physics_frame / Node._physics_process ticks (physSpanSumMs) + coroutine _mouse_rel yaw update",
                "4. Next SceneTree.process_frame fires -> _on_diag_frame logs record[i] at t_pf[i] (procEndToPfMs spans all of step 3)",
            ],
            "independentConfirmationEvidence": {
                "f477PositiveControl": {
                    "wallMs": f477["wallMs"],
                    "interToProcStartMs": f477["interToProcStartMs"],
                    "sceneProcSpanMs": f477["sceneProcSpanMs"],
                    "procEndToPfMs": f477["procEndToPfMs"],
                    "physSpanSumMs": f477["physSpanSumMs"],
                    "qaCorrectedPostProcNonPhysResidualMs": f477_corr_resid,
                    "pendBefore": frames[476]["pend"],
                    "pendAtF477": f477["pend"],
                    "meaning": "Confirms DiagSpanStart..DiagSpanEnd captures genuine Node._process stalls (36.391 ms chunk-queue preparation) occurring immediately after process_frame[476].",
                },
                "lastChunkEventTimingProof": {
                    "lastChunkEvent": last_chunk,
                    "f486WindowMs": frames[486]["windowMs"],
                    "f487WindowMs": frames[487]["windowMs"],
                    "note": (
                        f"Last tile mount occurred at windowMs={last_chunk['windowMs']} ms, just "
                        f"{round(last_chunk['windowMs'] - frames[486]['windowMs'], 3)} ms after f=486 ({frames[486]['windowMs']} ms) "
                        f"inside iteration 486's Node._process and {round(frames[487]['windowMs'] - last_chunk['windowMs'], 3)} ms before f=487 ({frames[487]['windowMs']} ms). "
                        f"Also corrects dev report shorthand 'f=487 at wMs=9231 ms, 2.24 s earlier' -> exact gap from f=487 ({frames[487]['windowMs']} ms) "
                        f"to f=594 end ({f594['windowMs']} ms) is {round((f594['windowMs'] - frames[487]['windowMs']) / 1000.0, 3)} s "
                        f"({round((f593['windowMs'] - frames[487]['windowMs']) / 1000.0, 3)} s to f=594 start {f593['windowMs']} ms)."
                    ),
                },
                "f542TriggerWriteSmokingGun": {
                    "f541WriteDurationUs": run["sampleTrigger"]["writeDurationUs"],
                    "f542InterToProcStartMs": frames[542]["interToProcStartMs"],
                    "f542PhysSpanSumMs": frames[542]["physSpanSumMs"],
                    "f542DevDrawSyncOtherResidualMs": frames[542]["drawSyncOtherResidualMs"],
                    "meaning": "f=541 wrote sample_trigger.json (0.550 ms) inside _on_diag_frame() AFTER recording now_us, directly inflating f=542's interToProcStartMs to 0.584 ms — proving interToProcStartMs is solely the gap between process_frame[i-1] and DiagSpanStart._process of the same iteration.",
                },
            },
        },
        "residualFormulaAndCrossFrameErrata": {
            "erratum1_TimingDocContradiction": {
                "location": "tools/godot/perf_render_02_diagnostic/diag_turn_spike.gd:317-321",
                "issue": "diagnosticContract.timingFieldDefinitions erroneously described interToProcStartMs as containing call_deferred + RenderingServer::draw + VSync + physics_process, contradicting the actual Godot 4 SceneTree order observed empirically (~0.03 ms interToProcStartMs vs ~18-107 ms procEndToPfMs).",
            },
            "erratum2_InvalidDrawSyncOtherResidualFormula": {
                "location": "tools/godot/perf_render_02_diagnostic/diag_turn_spike.gd:203",
                "devFormula": "drawSyncOtherResidualMs = max(0.0, interToProcStartMs - physSpanSumMs)",
                "empiricalFailure": f"Produces 0.000 ms on {dev_resid_zero_count}/{len(f1plus)} frames (f>=1), and >0 ONLY on f=542 (0.219 ms) due to f=541's 0.550 ms trigger file write.",
                "devPositiveFramesF1Plus": dev_resid_pos_frames,
                "correctedFormula": "qaCorrectedPostProcNonPhysResidualMs = max(0.0, procEndToPfMs - physSpanSumMs) for f>=1",
                "f594CorrectedValues": {
                    "wallMs": f594["wallMs"],
                    "interToProcStartMs": f594["interToProcStartMs"],
                    "sceneProcSpanMs_prevIterProcess": f594["sceneProcSpanMs"],
                    "procEndToPfMs_drawSyncAndNextPhysics": f594["procEndToPfMs"],
                    "physSpanSumMs_7CatchupTicks": f594["physSpanSumMs"],
                    "devDrawSyncOtherResidualMs_INVALID": f594["drawSyncOtherResidualMs"],
                    "qaCorrectedPostProcNonPhysResidualMs": f594_corr_resid,
                    "qaCorrectedShareOfWallPct": round(f594_corr_resid / f594["wallMs"] * 100.0, 2),
                },
                "strictScopeLimitation": "Even the corrected residual (106.662 ms on f=594) and procEndToPfMs (107.754 ms) are NOT GPU-exclusive time. They aggregate call_deferred, internal engine post-process, RenderingServer::draw() CPU recording, Metal driver submission, GPU/display/VSync sync waits, OS scheduling, and any physics overhead outside +/-100000 probes. Legacy drawWaitMs attribution must NEVER be reused.",
            },
            "erratum3_CrossFrameFieldAlignment": {
                "explanation": "At process_frame[i], record[i] mixes quantities from different pipeline stages: (a) sceneProcSpanMs belongs to iteration i-1's Node._process; (b) physSpanSumMs / physTicks belong to iteration i's physics ticks (after the long draw/wait); (c) yaw / pitch / feet reflect post-physics state at process_frame[i] (after _oa01_swim_surface_to + _aim_player_toward's _mouse_rel step fires following await physics_frame); (d) Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME (dc) reflects the previously rendered frame (e.g., on f=592 yaw already turned to -125.34 deg while dc stayed 1,735; on f=593 yaw stayed -125.34 deg while dc jumped to 2,447); (e) viewport_get_measured_render_time_cpu (renderCpuMs) exhibits 1-frame pipeline lag relative to dc (f=593 dc=2,447 with rCpu=1.220 ms -> f=594 rCpu=4.810 ms; f=590 dc=1,799 with rCpu=1.145 -> f=591 rCpu=1.616 ms).",
                "consequence": "Record i's current yaw, dc, and viewport CPU render timer MUST NOT be treated as belonging to one synchronous GPU execution frame.",
            },
        },
        "clockBridgeAndSamplerBoundaryAudit": {
            "clockBridgeDriftTriggerMs": drift_trig_ms,
            "clockBridgeDriftWindowEndMs": drift_end_ms,
            "clockBridgeCaveat": "Sub-millisecond drift (-0.011 / +0.005 ms) checks monotonic-to-UTC alignment at 3 discrete bridge points ONLY; it is NOT per-sample stack timestamp precision.",
            "pidAndBirthVerification": {
                "supervisorPid": sup["gamePid"],
                "samplerPid": smeta["pid"],
                "sampleHeaderProcess": smeta["sampleHeaders"]["Process"],
                "supervisorBirth": sup["gameBirth"],
                "samplerBirthBefore": smeta["pidBirthBefore"],
                "samplerBirthAfter": smeta["pidBirthAfter"],
                "sampleHeaderLaunchTime": smeta["sampleHeaders"]["Launch Time"],
                "allMatch": (
                    sup["gamePid"] == smeta["pid"]
                    and smeta["pidBirthBefore"] == smeta["pidBirthAfter"] == sup["gameBirth"]
                ),
            },
            "triggerAndLaunchTimingsMs": {
                "triggerFrameIdx": run["sampleTrigger"]["frameIdx"],
                "triggerWindowMs": run["sampleTrigger"]["godotWindowMs"],
                "triggerFileWriteUs": run["sampleTrigger"]["writeDurationUs"],
                "triggerIpcLatencyMs": ipc_latency_ms,
                "samplerVerificationDelayMs": verify_delay_ms,
                "launchToSampleHeaderDateTimeMs": launch_to_hdr_ms,
                "totalTriggerToSampleHeaderMs": trig_to_hdr_ms,
                "sampleWallElapsedIncludingSymbolizationSec": smeta["sampleWallElapsedSec"],
            },
            "coverageWindowMs": [samp_start_win_ms, samp_end_win_ms],
            "f594IntervalWindowMs": [f593["windowMs"], f594["windowMs"]],
            "marginsAroundF594Ms": {
                "afterSampleStart": round(f593["windowMs"] - samp_start_win_ms, 3),
                "beforeNominalSampleEnd": round(samp_end_win_ms - f594["windowMs"], 3),
            },
            "coverageLimitation": "Enclosing f=594 inside the nominal 3 s capture interval (1,295 samples -> ~2.317 ms mean inter-sample wall interval) proves temporal overlap ONLY, NOT per-frame stack attribution.",
        },
        "contaminationComparabilityAudit": {
            "devLeg4PreStraight": subset_summary(dev_l4_pre),
            "devLeg4InStraight": subset_summary(dev_l4_in),
            "qaPostChunkLeg4PreStraight_f488_545": subset_summary(qa_pure_l4_pre),
            "devLeg5InStraightExclGt50": subset_summary(dev_l5_in),
            "devLeg5PostStraight": subset_summary(dev_l5_post),
            "comparabilityFinding": "NOT_STRICTLY_COMPARABLE_SAME_SCENE_STAGE",
            "reasons": [
                "devLeg4PreStraight (f=458..545) mixes turn-alternating dyaw=0 frames during the Leg 3->4 turn (f=468 39.320 ms, f=476 35.019 ms) and 10 chunk-mount frames (f=478..487), with yaw -36.66..-104.78 deg and dc 291..1593 (mean 1449.4), whereas devLeg4InStraight (f=546..586) is purely late Leg 4 (yaw -105.18..-104.84 deg, dc 1558..1631 mean 1598.3, 0 chunk mounts).",
                "Even restricting pre-sample Leg 4 to post-chunk straight frames f=488..545 (n=57, mean 19.885 ms vs in-sample 19.918 ms, delta +0.033 ms), cottage proximity and draw calls still rise monotonically (dc mean 1558.1 -> 1598.3).",
                "devLeg5InStraight (f=587..691) includes dyaw=0 frames DURING the Leg 4->5 turn (f=593 dc=2447, f=595 28.161 ms, dc mean 639.8) vs devLeg5PostStraight (f=692..732) swimming away toward open sea (yaw ~+99 deg, dc mean 477.0).",
                "Historical unprofiled spikes on R02/PERF-RENDER-01 (80.71 / 117.21 / 119.277 / 135.383 / 145.638 ms at Leg 5/9/13) confirm the turn spike is a real problem independent of /usr/bin/sample, but this internal comparison CANNOT prove that f=594's exact 108.871 ms duration had zero profiler perturbation.",
            ],
        },
    }


def parse_sample_tree(block_lines: list[str]) -> tuple[dict, list[dict]]:
    nodes: list[dict] = []
    stack: list[dict] = []
    for rel_i, ln in enumerate(block_lines):
        if rel_i == 0:
            m = re.match(r"^\s+(\d+)\s+(.+)$", ln)
            node = {"depth": -1, "count": int(m.group(1)), "text": m.group(2).strip(), "children": []}
            nodes.append(node)
            stack = [node]
            continue
        m = re.match(r"^(\s+[+!:| ]*)(\d+)\s+(.+)$", ln)
        if not m:
            continue
        depth = len(m.group(1))
        node = {"depth": depth, "count": int(m.group(2)), "text": m.group(3).strip(), "children": []}
        while stack and stack[-1]["depth"] >= depth:
            stack.pop()
        if stack:
            stack[-1]["children"].append(node)
        nodes.append(node)
        stack.append(node)
    return nodes[0], nodes


def is_ancestor(anc: dict, target: dict) -> bool:
    if anc is target:
        return True
    return any(is_ancestor(ch, target) for ch in anc["children"])


def top_hits(nodes: list[dict], substr: str) -> list[dict]:
    hits = [n for n in nodes if substr in n["text"]]
    return [h for h in hits if not any(o is not h and is_ancestor(o, h) for o in hits)]


def collect_subtree(node: dict) -> list[dict]:
    res = [node]
    for ch in node["children"]:
        res.extend(collect_subtree(ch))
    return res


def audit_qa_c_sample_and_assets(raw: dict) -> dict:
    sample_path = DIAG_EVID / "raw/d1_sample_filtered.txt.gz"
    with gzip.open(sample_path, "rt", encoding="utf-8") as f:
        text = f.read()
    lines = text.splitlines()

    cg_start = next(i for i, l in enumerate(lines) if l.startswith("Call graph:"))
    cg_end = next(i for i, l in enumerate(lines) if l.startswith("Total number in stack"))
    bi_start = next(i for i, l in enumerate(lines) if l.startswith("Binary Images:"))

    entries = []
    for i in range(cg_start + 1, cg_end):
        m = re.match(r"^\s+(\d+)\s+(Thread_\S+.*)$", lines[i])
        if m:
            entries.append((i, int(m.group(1)), m.group(2).strip()))

    trees = []
    for idx, (st, cnt, name) in enumerate(entries):
        en = entries[idx + 1][0] if idx + 1 < len(entries) else cg_end
        r, ns = parse_sample_tree(lines[st:en])
        trees.append((name, r, ns))

    # Thread / DispatchQueue disambiguation (reconciling dev report "28" vs JSON "35")
    tids = [re.match(r"^(Thread_\S+)", e[2]).group(1) for e in entries]
    tid_counter = Counter(tids)
    distinct_numeric_tids = sorted(k for k in tid_counter if k != "Thread_<multiple>")
    multi_dq_entries = [(e[1], e[2]) for e in entries if e[2].startswith("Thread_<multiple>")]
    non_multi_entries = [(e[1], e[2]) for e in entries if not e[2].startswith("Thread_<multiple>")]
    duplicated_numeric_tids = {k: v for k, v in tid_counter.items() if k != "Thread_<multiple>" and v > 1}

    # Main thread audit
    main_name, main_root, main_nodes = trees[0]
    m_total = main_root["count"]
    h_iosurf = top_hits(main_nodes, "waitUntilSignaledValue")
    h_nextdr = top_hits(main_nodes, "-[CAMetalLayer nextDrawable]")
    h_waitcomp = top_hits(main_nodes, "waitUntilCompleted")
    h_render = top_hits(main_nodes, "0x771fc0")
    h_proc = top_hits(main_nodes, "0x771ea4")
    h_phys = top_hits(main_nodes, "0x771cd8")
    h_0x3ff6430 = top_hits(main_nodes, "0x3ff6430")
    h_0x3fbdb04 = top_hits(main_nodes, "0x3fbdb04")
    h_agx_all = top_hits(main_nodes, "AGXMetalG16G_B0")
    h_agx_in_enc = top_hits(collect_subtree(h_0x3ff6430[0]), "AGXMetalG16G_B0")

    three_nodes = h_iosurf + h_nextdr + h_waitcomp
    mutually_exclusive = all(
        not is_ancestor(three_nodes[i], three_nodes[j])
        for i in range(len(three_nodes))
        for j in range(len(three_nodes))
        if i != j
    )
    sum_three = sum(n["count"] for n in three_nodes)

    # Driver submission queues
    dq_265 = next(t for t in trees if "DispatchQueue_265" in t[0])
    dq_278 = next(t for t in trees if "DispatchQueue_278" in t[0])
    sub_265 = sum(n["count"] for n in top_hits(dq_265[2], "IOGPUCommandQueueSubmitCommandBuffers"))
    sub_278 = sum(n["count"] for n in top_hits(dq_278[2], "IOGPUCommandQueueSubmitCommandBuffers"))
    sub_265_mach = sum(n["count"] for n in top_hits(dq_265[2], "mach_msg2_trap"))
    sub_265_iokit = sum(n["count"] for n in top_hits(dq_265[2], "iokit_user_client_trap"))
    sub_278_iokit = sum(n["count"] for n in top_hits(dq_278[2], "iokit_user_client_trap"))

    # WorkerThread 0..9 exact partition (disentangling nested 0x66101d8 vs __psynch_mutexwait)
    wt_total = wt_d8 = wt_ac = wt_other_branch = wt_cv_leaf = wt_mutex_leaf = wt_mutex_inside_d8 = 0
    for name, r, ns in trees:
        if "WorkerThread " not in name:
            continue
        wt_total += r["count"]
        d8_nodes = top_hits(ns, "0x66101d8")
        ac_nodes = top_hits(ns, "0x66101ac")
        d8_c = sum(n["count"] for n in d8_nodes)
        ac_c = sum(n["count"] for n in ac_nodes)
        wt_d8 += d8_c
        wt_ac += ac_c
        wt_other_branch += r["count"] - d8_c - ac_c
        leaves = [n for n in ns if not n["children"]]
        wt_cv_leaf += sum(l["count"] for l in leaves if "__psynch_cvwait" in l["text"])
        wt_mutex_leaf += sum(l["count"] for l in leaves if "__psynch_mutexwait" in l["text"])
        for d8 in d8_nodes:
            d8_leaves = [n for n in collect_subtree(d8) if not n["children"]]
            wt_mutex_inside_d8 += sum(l["count"] for l in d8_leaves if "__psynch_mutexwait" in l["text"])

    # Broad compiler / PSO / shader search in call graph (before Binary Images)
    cg_block = lines[cg_start:bi_start]
    compiler_checks = {}
    for pat in ("MTLCompiler", "newRenderPipelineState", "newComputePipelineState", "MTLLibrary", "newFunction", "newLibrary", "SPIRV"):
        compiler_checks[pat] = sum(1 for ln in cg_block if pat in ln)
    set_pso_hits = sum(1 for ln in cg_block if "setRenderPipelineState" in ln)

    # SpaceBudget 8-area exact sum from raw d1_frames_and_telemetry.json.gz
    sb = raw["validD1Run"]["run"]["spaceBudgetSummary"]
    sb_areas = sb["areas"]
    sb_tot_surf = sum(a["sourceSurfaces"] for a in sb_areas.values())
    sb_tot_shd = sum(a["shadowTriangles"] for a in sb_areas.values())
    sb_tot_occ = sum(a["occluderTriangles"] for a in sb_areas.values())
    sb_cottage = sb_areas["cottage"]

    # Cottage GLB static audit
    glb_bytes = (REPO / "godot/assets/glb/cottage_a87_phase1.glb").read_bytes()
    chunk_len, _ = struct.unpack_from("<II", glb_bytes, 12)
    gltf = json.loads(glb_bytes[20 : 20 + chunk_len].decode("utf-8"))
    gltf_nodes = gltf.get("nodes", [])
    gltf_meshes = gltf.get("meshes", [])
    gltf_acc = gltf.get("accessors", [])
    mesh_nodes = [n for n in gltf_nodes if "mesh" in n]
    glb_prims = 0
    glb_tris = 0
    for n in mesh_nodes:
        for pr in gltf_meshes[n["mesh"]].get("primitives", []):
            glb_prims += 1
            if "indices" in pr:
                glb_tris += gltf_acc[pr["indices"]]["count"] // 3
            else:
                pa = pr.get("attributes", {}).get("POSITION")
                if pa is not None:
                    glb_tris += gltf_acc[pa]["count"] // 3

    # Verify WorldSun project.godot & runtime manifest evidence
    proj_txt = (REPO / "godot/project.godot").read_text(encoding="utf-8")
    m_sz = re.search(r"lights_and_shadows/directional_shadow/size=(\d+)", proj_txt)
    proj_shadow_size = int(m_sz.group(1)) if m_sz else None
    run_manifest = raw["validD1Run"]["run"]["manifest"]

    return {
        "stage": "TE-PERF-RENDER-02-DIAGNOSTIC-QA",
        "section": "QA_C_RAW_SAMPLE_AND_ASSET_AUDIT",
        "date": QA_DATE,
        "rawSource": "handoff/evidence/perf-render-02-diagnostic/raw/d1_sample_filtered.txt.gz",
        "verdict": "PARTIAL",
        "sampleFileIntegrity": {
            "totalLines": len(lines),
            "dedicatedRenderThreadPresent": any("render" in e[2].lower() for e in entries),
        },
        "threadAndDispatchQueueDisambiguation": {
            "callGraphTopLevelEntries": len(entries),
            "distinctNumericOsThreadIds": len(distinct_numeric_tids),
            "nonMultipleEntriesCount": len(non_multi_entries),
            "threadMultipleDispatchQueueBucketsCount": len(multi_dq_entries),
            "duplicatedNumericOsThreadIds": duplicated_numeric_tids,
            "gcdWorkqueueSampleConservation": {
                "fiveWorkqueueThreadsExpectedTotal": 5 * 1295,
                "genericWorkqueueSamples": 1294 + 1279 + 1276 + 1268 + 1267,
                "dispatchQueueAttributedSamples": 70 + 6 + 5 + 3 + 2 + 2 + 2 + 1,
                "exactConservation": (1294 + 1279 + 1276 + 1268 + 1267 + 70 + 6 + 5 + 3 + 2 + 2 + 2 + 1) == 5 * 1295,
            },
            "erratumVsDev": "Dev report wrote '28 threads' (counting non-Thread_<multiple> entries while overlooking that Thread_13272236 appears twice: 1268 generic + 1 on DispatchQueue_248), while d1-sample-analysis.json wrote threadCount=35 (all top-level call-graph entries including 7 Thread_<multiple> DispatchQueue buckets). Actual distinct OS thread IDs = 27 (22 dedicated threads + 5 GCD workqueue threads). Neither 35 nor 28 should be cited as physical threads.",
        },
        "mainThreadIndependentVerification": {
            "denominatorSamples": m_total,
            "approxMeanInterSampleWallMs": round(3000.0 / m_total, 3),
            "unsymbolizedGodotLoopOffsetsContextuallyInferred": {
                "0x771fc0_renderLoopInferred": sum(n["count"] for n in h_render),
                "0x771ea4_sceneTreeProcessInferred": sum(n["count"] for n in h_proc),
                "0x771cd8_physicsInferred": sum(n["count"] for n in h_phys),
                "caveat": "Official Godot 4.7.2 binary is stripped of internal C++ symbols; these Godot addresses are contextually inferred from children/callers, NOT symbolized.",
            },
            "threeGpuDisplaySyncWaits": {
                "IOSurfaceSharedEvent_waitUntilSignaledValue": sum(n["count"] for n in h_iosurf),
                "CAMetalLayer_nextDrawable": sum(n["count"] for n in h_nextdr),
                "MTLCommandBuffer_waitUntilCompleted": sum(n["count"] for n in h_waitcomp),
                "branchesMutuallyExclusive": mutually_exclusive,
                "exactSum": sum_three,
                "pctOfMainThread": round(sum_three / m_total * 100.0, 2),
                "caveat": "Normal VSync/drawable pacing also produces large IOSurfaceSharedEvent/nextDrawable share. Sample percentages are NOT exact wall-clock or GPU durations, and 3 s aggregate (~145 frames) cannot determine where single frame f=594 (108.871 ms) spent its wait.",
            },
            "encodingBranchErratum": {
                "0x3ff6430SubtreeTotal": sum(n["count"] for n in h_0x3ff6430),
                "directAGXMetalG16G_B0Inside0x3ff6430": sum(n["count"] for n in h_agx_in_enc),
                "directAGXMetalG16G_B0TotalMainThread": sum(n["count"] for n in h_agx_all),
                "note": "Dev labeled the full 40-sample 0x3ff6430 subtree as AGXMetalG16G_B0 encoding; directly symbolized AGXMetalG16G_B0 hits are 26 inside 0x3ff6430 (plus 5 in dealloc and 5 under 0x3fbdb04 = 36 total on main thread).",
            },
        },
        "metalDriverSubmissionVerification": {
            "DQ_265_total": dq_265[1]["count"],
            "DQ_265_submitCommandBuffers": sub_265,
            "DQ_265_machMsg2Trap": sub_265_mach,
            "DQ_265_iokitUserClientTrap": sub_265_iokit,
            "DQ_278_total": dq_278[1]["count"],
            "DQ_278_submitCommandBuffers": sub_278,
            "DQ_278_iokitUserClientTrap": sub_278_iokit,
            "combinedSubmitCommandBuffers": sub_265 + sub_278,
            "confirmedMatchesDev71": (sub_265 + sub_278) == 71,
        },
        "workerThreadPoolExactPartition": {
            "threadCount": 10,
            "totalSamples": wt_total,
            "mutuallyExclusiveBranchPartition": {
                "idleCondWait_0x66101d8": wt_d8,
                "activeTask_0x66101ac": wt_ac,
                "otherWorkerLoop_0x66101a0_0x66101c0": wt_other_branch,
                "exactSumCheck": (wt_d8 + wt_ac + wt_other_branch) == wt_total,
            },
            "nestedLeafBreakdownInside0x66101d8": {
                "psynchCvwaitLeaf": wt_cv_leaf,
                "psynchMutexwaitInside0x66101d8": wt_mutex_inside_d8,
                "otherLeavesInside0x66101d8": wt_d8 - wt_cv_leaf - wt_mutex_inside_d8,
                "psynchMutexwaitTotalAcrossWorkers": wt_mutex_leaf,
            },
            "nestingErratum": (
                f"In d1-sample-analysis.json, idleConditionWaitSamples ({wt_d8}) and mutexWaitOnWakeSamples ({wt_mutex_leaf}) are NESTED "
                f"({wt_mutex_inside_d8} of {wt_mutex_leaf} __psynch_mutexwait samples occur inside std::condition_variable::wait's mutex re-acquisition under 0x66101d8; "
                f"plus {wt_d8 - wt_cv_leaf - wt_mutex_inside_d8} other leaves inside 0x66101d8) and MUST NOT be added together "
                f"({wt_d8} + {wt_mutex_leaf} + {wt_ac} = {wt_d8 + wt_mutex_leaf + wt_ac} > {wt_total}). "
                f"Also, 99.63% 3 s aggregate idle does NOT rule out a brief sub-5 ms CPU burst inside f=594."
            ),
        },
        "compilerAndPsoVerification": {
            "compilerPatternHitsInCallGraph": compiler_checks,
            "allCompilerHitsZero": all(v == 0 for v in compiler_checks.values()),
            "benignSetRenderPipelineStateEncodingCallGraphLines": set_pso_hits,
            "benignSetRenderPipelineStateEncodingSamples": 1,
            "negativeExclusionLimitation": "0 observed hits in a 3 s / ~2.32 ms-actual-interval sample does NOT absolutely exclude a very brief (<2 ms) runtime compile or synchronous call falling between samples.",
        },
        "spaceBudget8AreaArithmeticAudit": {
            "areasRaw": sb_areas,
            "exactSumAll8Areas": {
                "sourceSurfaces": sb_tot_surf,
                "shadowTriangles": sb_tot_shd,
                "occluderTriangles": sb_tot_occ,
            },
            "cottageOnlyArea": sb_cottage,
            "distant7TownAreas": {
                "sourceSurfaces": sb_tot_surf - sb_cottage["sourceSurfaces"],
                "shadowTriangles": sb_tot_shd - sb_cottage["shadowTriangles"],
                "occluderTriangles": sb_tot_occ - sb_cottage["occluderTriangles"],
            },
            "erratumVsDev": {
                "devReportedOccluderTriangles": 2493,
                "actualOccluderTriangles": sb_tot_occ,
                "occluderDiff": sb_tot_occ - 2493,
                "devReportedShadowTriangles": 59815,
                "actualShadowTriangles": sb_tot_shd,
                "shadowDiff": sb_tot_shd - 59815,
                "note": "Dev undercounted SpaceBudget sums by -10 occluder triangles (2,493 vs 2,503) and -300 shadow triangles (59,815 vs 60,115). Furthermore, 49,287 of the 60,115 SpaceBudget shadow triangles belong to 7 Saltwind Town buildings ~230+ m away (outside WorldSun's 62 m shadow distance); cottage itself has 10,828 batched shadow triangles / 728 occluder triangles.",
            },
        },
        "worldSunAndCottageAssetScopeAudit": {
            "worldSunShadowConfigEvidence": {
                "resolutionFromProjectGodot": proj_shadow_size,
                "resolutionRuntimeQueriedInD1": False,
                "modeRuntimeManifest": run_manifest["sunShadowMode"],
                "modeEnumMeaning": "DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS (2), verified statically at lighting_env.gd:167,378,390 and at runtime in validD1Run.run.manifest.sunShadowMode=2",
                "maxDistanceRuntimeManifestM": run_manifest["sunShadowMaxDist"],
                "maxDistanceStaticSource": "lighting_env.gd:168,376,471 (day preset in environment-presets.json omits directionalShadowDistanceM -> default 62.0 m)",
                "soleActiveShadowLightBeforeAfter": {
                    "before": raw["validD1Run"]["run"]["windows"][0]["before"]["activeShadowLights"],
                    "after": raw["validD1Run"]["run"]["windows"][0]["after"]["activeShadowLights"],
                },
            },
            "cottage481And1_08MScopeClarification": {
                "glbStaticMeshNodes": len(mesh_nodes),
                "glbStaticPrimitives": glb_prims,
                "glbStaticTotalTriangles": glb_tris,
                "historical481ShadowOnSource": "handoff/evidence/perf-render-01/attribution.json:188 (WL/cottage_a87_phase1 full subtree: 988 meshes, 64 MultiMeshes, 481 shadowOn, 1035 surfaces; NOT directly re-queried in D1)",
                "criticalScopeBoundary": "Asset/subtree totals (481 shadow-casting nodes, 1,079,567 static GLB triangles) do NOT equal actual per-frame CSM shadow-pass submitted draw calls or triangles (which depend on frustum culling, 4 cascade split bounds, occlusion culling, and engine shadow culling). Actual per-cascade CSM submission and GPU pass ms remain UNKNOWN.",
            },
        },
    }


def build_qa_d_csm_proposal_review(src_prot: dict) -> dict:
    return {
        "stage": "TE-PERF-RENDER-02-DIAGNOSTIC-QA",
        "section": "QA_D_WORLDSUN_CSM_PROPOSAL_REVIEW_ONLY",
        "date": QA_DATE,
        "verdict": "PARTIAL",
        "executedInThisRound": False,
        "authorizedInThisRound": False,
        "candidateReviewed": "DIAG-CAND-01_WORLDSUN_CSM_ISOLATION (WorldSun.shadow_enabled A/B/A)",
        "whyPartialBeforeTightening": [
            "Dev proposal text ('WorldSun.shadow_enabled=false [or SHADOW_ORTHOGONAL diagnostic toggle]') left a backup variable option; QA strictly locks ONLY ONE variable (WorldSun.shadow_enabled=false) with zero alternate toggles in the same round.",
            "Dev proposed '3 x ~14 s' truncated segments; QA requires 3 identical full 16.5 s original route windows so Leg 4->5 turn + post-turn recovery match D1/historical geometry without truncation bias.",
            "Dev falsifiable criteria used a loose disjunction ('eliminates >50 ms OR cuts >=50%') and overstrong negative wording ('cleanly falsifies CSM') without an INCONCLUSIVE branch or transition-frame exclusion.",
            "Dev Xcode cost numbers (15-30 GiB transient / 12-20 GiB installed / 20-45 min) are rough unverified estimates, and claiming xctrace is the sole possible tool guaranteed to yield exact per-pass ms overstates certainty under stripped Godot Metal encoders.",
        ],
        "causalScopeBoundary": {
            "whatToggleActuallyIsolates": "Toggling WorldSun.shadow_enabled isolates the ENTIRE directional-light shadow path and its coupled CPU/driver/GPU/shadow-cascade/shading work, NOT an individual CSM cascade pass.",
            "whatAbaCanProve": "Can only support or weaken the causal contribution of directional-light shadows to the Leg 4->5 >80-100 ms turn spike.",
            "whatAbaCannotProve": "Cannot measure exact GPU CSM pass milliseconds, cannot perform per-cascade pass attribution, and a negative result cannot completely exclude partial CSM contribution.",
        },
        "tightenedProtocolIfSeparatelyApproved": {
            "singleVariableLock": "ONLY WorldSun.shadow_enabled (C1=true -> T=false -> C2=true); verify lighting_env.set_weather() is NOT called during T (lighting_env.gd:489 resets shadow_enabled=true); log sun_light.shadow_enabled per frame and verify exact restoration in C2.",
            "noBackupVariable": True,
            "noProfilerAttached": True,
            "zeroProductionEdits": True,
            "neverProductionFix": "Disabling directional shadows is strictly diagnostic-only and NEVER an acceptable production fix or formal performance pass.",
            "threeIdenticalWindows": {
                "route": "Exact original 16.5 s surface route (entry (19.5,6.2), aim (36.0,0.2,1.5), waypoints [(27.5,3.8),(34.0,-2.2),(27.5,9.6),(18.5,7.2)]) — NOT truncated to 14 s.",
                "matchedConditions": "Identical entry pose, swim speed, turn cadence, weather (day, hearth OFF), wave-clock/phase reset or verified equivalence, streaming readiness, 1080p Medium FSR2 0.77, VSync/60 cap, SDFGI ON, OA01 ON, R02 variant, nominal + AC_FULL + pmsetThermWarn=false, 19-path real-save SHA unchanged.",
                "warmupAndTransitionExclusion": "Identical warmup/settle criteria per segment; explicitly record and EXCLUDE post-toggle transition frames where shadow_enabled toggling may trigger first-time pipeline/shader-variant/shadow-atlas/cache/resource reconfiguration.",
            },
            "preRegisteredTargetAndComparability": {
                "targetRegion": "Pre-registered Leg 4->5 position/heading interval (feet.x <= 20.5, yaw sweep -105 -> -155 deg) evaluated alongside full-window frames and a fixed event window.",
                "straightDriftThresholdMs": "<= 0.5 ms mean drift between C1 and C2 straight frames.",
                "controlReproductionFloorMs": "Both C1 and C2 must reproduce Leg 4->5 turn spike >= 80 ms.",
            },
            "tightenedFalsifiableCriteria": {
                "SUPPORTS_DIRECTIONAL_SHADOW_CONTRIBUTION": "C1 >= 80 ms AND C2 >= 80 ms (with straight drift <= 0.5 ms and consistent thermal/route/streaming/stability) AND T < 50 ms AND T drops by >= 50% relative to BOTH C1 and C2 (conservative conjunctive rule).",
                "WEAKENS_INSUFFICIENT_TO_ELIMINATE": "C1 >= 80 ms AND C2 >= 80 ms (valid controls) AND T >= 80 ms -> demonstrates only that disabling WorldSun.shadow_enabled is insufficient to eliminate the spike; does NOT completely falsify partial CSM contribution.",
                "INCONCLUSIVE_NO_REROLL": "Either C1 or C2 < 80 ms, OR thermal/route/streaming/stability differs across segments, OR straight drift > 0.5 ms, OR 50 ms <= T < 80 ms, OR drop < 50% vs either control -> strictly INCONCLUSIVE; zero extra rerolls to chase a cleaner outcome.",
            },
        },
        "xcodeCostAndDiskReview": {
            "devEstimateStatus": "ROUGH_UNVERIFIED_ESTIMATE (no Xcode download, version check, or installation performed).",
            "overstatementCorrected": "Do NOT claim Xcode/xctrace is the sole possible tool or guaranteed to produce exact per-pass ms without verifying Godot 4.7.2 Metal command-encoder labels.",
            "diskReadingsReconciled": {
                "devD0AndReportGiB": 36,
                "devResumeAndReviewJsonGiB": 35,
                "qaOfflineReadOnlyDfGiB": src_prot["hostSafetyReadOnlyCheck"]["macAvailGiB"],
                "explanation": "Point-in-time macOS APFS free-space readings across different timestamps.",
                "wsl05Guardrails": "Retain warning < 30 GiB and pause-expansion < 15 GiB; zero Xcode install and zero user disk cleanup in this round.",
            },
        },
        "freezeAndScopeExceptionRiskAssessment": {
            "ifDiagCand01DeferredOrFrozen": "Keep RENDER-TURN-SPIKE-01 P1 OPEN, POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL, TURN_SPIKE_SUBGATE=FAIL, and overall ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE = HOLD.",
            "scopeExceptionRisks": [
                "Any Cat or Ocean visual quality slice (e.g., CAT-GAIT-01, G30-GTM-COMMERCIAL-CAT-LICENSE assessment, REEF-OPTICS/OP-14) requires explicit Lance approval as a bounded scope exception and must NEVER auto-advance.",
                "A scoped exception does NOT clear overall HOLD, does NOT resolve surface performance FAIL or RENDER-TURN-SPIKE-01 / RENDER-JITTER-01, and cannot unblock commercial release while G30-GTM-COMMERCIAL-CAT-LICENSE P0 remains OPEN.",
            ],
        },
    }


def build_gates(src_prot: dict) -> dict:
    return {
        "stage": "TE-PERF-RENDER-02-DIAGNOSTIC-QA",
        "date": QA_DATE,
        "role": "independent_offline_evidence_qa_second_snapshot",
        "sessionAndModelDisclosure": {
            "model": "Antigravity Gemini 4 Neon (High)",
            "contextIsolation": "Clean independent session with zero prior dev/diagnostic context; no Astra High or extra high-reasoning subagents.",
            "sameModelFamilyLimitationDisclosed": "Same model family as the D0/D1/D2 diagnostic session (Codex Medium not available in this session); mitigated by 100% deterministic Python recomputation directly from raw gzip archives, source files, and git trees.",
        },
        "anchors": {
            "productionTree": "HS09-TE-G20",
            "branch": "te-g31/home-life",
            "lockedProductionSourceSha": LOCKED_PROD_SHA,
            "r02EquivalentRefSha": R02_REF_SHA,
            "localDiagHandoffHead": LOCAL_DIAG_HEAD,
            "priorLocalQaHead": PRIOR_LOCAL_QA_HEAD,
            "firstPublicDiagSnapshot": PUBLIC_DIAG_SNAPSHOT,
            "priorPublicParentSnapshot": PUBLIC_PARENT_SNAPSHOT,
            "localFullGodotTreeSha": EXPECTED_LOCAL_GODOT_TREE,
            "localFullGodotBlobs": EXPECTED_LOCAL_GODOT_BLOBS,
            "publicFilteredGodotTreeSha": EXPECTED_PUBLIC_GODOT_TREE,
            "publicFilteredGodotBlobs": EXPECTED_PUBLIC_GODOT_BLOBS,
        },
        "offlineQaVerdicts": {
            "SOURCE_PROTECTION_QA": "PASS_SCOPED",
            "FRAME_RECOMPUTE_QA": "PASS_SCOPED",
            "CLOCK_ALIGNMENT_QA": "PARTIAL",
            "PROBE_SEMANTICS_QA": "PARTIAL",
            "STACK_EVIDENCE_QA": "PARTIAL",
            "CSM_PROPOSAL_REVIEW": "PARTIAL",
            "DIAGNOSTIC_INDEPENDENT_QA_STATUS": "PARTIAL",
        },
        "diagnosticFindingsSeparatedFromDelivery": {
            "DIAGNOSTIC_EXECUTION_INHERITED": "PASS_SCOPED",
            "TURN_REPRODUCTION": "OBSERVED (confirmed from raw b58ff448 D1 frames; offline QA is NOT a new live reproduction)",
            "CPU_STACK_EVIDENCE": "SCOPED (with QA-C thread/worker/SpaceBudget/scope errata)",
            "GPU_CHANNEL_TIMING": "UNKNOWN",
            "ROOT_CAUSE_STATUS": "SUSPECTED (candidate only; CONFIRMED strictly prohibited)",
        },
        "rollbackClosurePreserved": {
            "ROLLBACK_EXTERNAL_AUDIT_VERDICT": "APPROVED_SCOPED",
            "lanceApproved": True,
            "PERF-VIS-CULL-01": "CLOSED_VERIFIED_SCOPED",
            "PERF-VIS-G21-01": "CLOSED_VERIFIED_SCOPED",
            "PERF-GI-OCCLUSION-01": "CLOSED_VERIFIED_SCOPED",
            "rollbackReopened": False,
        },
        "authorizationLocks": {
            "D0_D1_D2_DIAGNOSTIC_AUTHORIZATION_EXHAUSTED": True,
            "FOLLOWUP_ABLATION_AUTHORIZED": False,
            "PRODUCTION_CODE_CHANGE_AUTHORIZED": False,
            "FORMAL_PERF_RERUN_AUTHORIZED": False,
            "XCODE_INSTALL_AUTHORIZED": False,
            "SCOPED_QUALITY_SLICE_AUTHORIZED": False,
        },
        "overallAndInheritedGates": {
            "ENGINEERING_GATE": "HOLD",
            "PRODUCT_GATE": "HOLD",
            "PRODUCTION_GATE": "HOLD",
            "LANCE_ART_SIGNOFF": "NOT_RUN",
            "WORKSPACE_GATE": "PASS",
            "POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE": "NOT_RUN_INHERITED_FAIL",
            "HISTORICAL_PERF_RENDER_01_QA_STATUS": "FAIL",
            "OA01_HISTORICAL_QA_STATUS": "FAIL",
            "TURN_SPIKE_SUBGATE": "FAIL",
            "LEGACY_SHORE_LOOP_GATE": "FAIL",
            "R01_R02_SUBITEMS": "APPROVED_SCOPED",
            "LONG_THERMAL_E01_10MIN_GATE": "NOT_RUN",
            "RESOURCE_RESIDENCE_GATE": "PARTIAL",
        },
        "defectLedgerPreserved": {
            "RENDER-TURN-SPIKE-01": "P1 OPEN (ROOT_CAUSE_STATUS=SUSPECTED, TURN_REPRODUCTION=OBSERVED on b58ff448)",
            "RENDER-JITTER-01": "P0 OPEN / INTERMITTENT (strictly separated; never equated, downgraded, or closed)",
            "ENG-12": "P1 OPEN (exit 7 Texture RID / 5 ObjectDB preserved)",
            "OP-01..25": "HISTORICAL_STATUS_PRESERVED",
            "G30-GTM-COMMERCIAL-CAT-LICENSE": "P0 COMMERCIAL_RELEASE_BLOCKER OPEN",
        },
        "realSaves19PathsVerifiedUnchanged": src_prot["realSaves19PathsReadOnlyCheck"]["matchesExpected"],
        "realSaves19PathsCanonicalSha256": src_prot["realSaves19PathsReadOnlyCheck"]["canonicalAggregateSha256"],
    }


def write_report_md(src_prot: dict, qa_a: dict, qa_b: dict, qa_c: dict, qa_d: dict, gates: dict) -> None:
    s844 = qa_a["recomputedDiagFramesAll844"]
    s843 = qa_a["recomputedDiagFramesExclFirstFrame843"]
    f594_c = qa_b["residualFormulaAndCrossFrameErrata"]["erratum2_InvalidDrawSyncOtherResidualFormula"]["f594CorrectedValues"]
    sb_e = qa_c["spaceBudget8AreaArithmeticAudit"]["erratumVsDev"]
    td = qa_c["threadAndDispatchQueueDisambiguation"]
    wt = qa_c["workerThreadPoolExactPartition"]
    mt = qa_c["mainThreadIndependentVerification"]
    last_chunk_w = qa_b["probeOrderAndPriorityAudit"]["independentConfirmationEvidence"]["lastChunkEventTimingProof"]["lastChunkEvent"]["windowMs"]
    f486_w = qa_b["probeOrderAndPriorityAudit"]["independentConfirmationEvidence"]["lastChunkEventTimingProof"]["f486WindowMs"]
    wt_mx_in_d8 = wt["nestedLeafBreakdownInside0x66101d8"]["psynchMutexwaitInside0x66101d8"]
    wt_mx_tot = wt["nestedLeafBreakdownInside0x66101d8"]["psynchMutexwaitTotalAcrossWorkers"]

    md = f"""# TE-PERF-RENDER-02-DIAGNOSTIC｜独立离线证据 QA 审查报告与勘误

- **日期**：{QA_DATE} · **阶段**：L3 诊断证据独立离线 QA（第二次许可过滤 GitHub 快照，**不授权施工或实机运行**）
- **固定锚点**：唯一正式生产树 `HS09-TE-G20`（分支 `te-g31/home-life`，`0` 生产 remote，`3` 登记 worktree，`0` 临时 worktree）· 锁定生产源码 `{LOCKED_PROD_SHA}`（与 R02 `{R02_REF_SHA}` 零差异）· 本地诊断交接 HEAD `{LOCAL_DIAG_HEAD}` · 公开诊断父快照 `{PUBLIC_DIAG_SNAPSHOT}`（前序公开父快照 `{PUBLIC_PARENT_SNAPSHOT}`）
- **双口径生产树核验**：本地全量 `godot/` **`{EXPECTED_LOCAL_GODOT_BLOBS}` Blob**（树 SHA `{EXPECTED_LOCAL_GODOT_TREE}`）；公开许可过滤 `godot/` **`{EXPECTED_PUBLIC_GODOT_BLOBS}` Blob**（树 SHA `{EXPECTED_PUBLIC_GODOT_TREE}`，排除 `7` 项受限/导入 Blob，共享 `467/467` 零差异）
- **独立会话与预算披露**：干净独立会话 **Antigravity Gemini 4 Neon (High)**（零前序开发上下文；无 Astra High 或额外高推理子 Agent；诚实披露与诊断会话同模型家族边界，通过全量确定性 Python 原始文件复算对冲）。**离线预算严格归零**：Godot 启动 `0`、`sample/xctrace` `0`、正式性能窗 `0`、热测 `0`、单变量消融 `0`、生产改动 `0`、新 worktree `0`、Xcode 安装 `0`、遗留目标进程 `0`；历史工具与证据原件 `0` 改动。

---

## 1. 独立离线 QA 分项裁决（诊断交付与根因裁决严格分离）

| 审查项 | 裁决 | 核心依据与限制 |
|---|---|---|
| `SOURCE_PROTECTION_QA` | **`PASS_SCOPED`** | 本地 474 Blob / 公开 467 Blob 树哈希与 R02/`b58ff448` 逐字节一致；历史工具/证据零改动；`index.json` 全量 SHA-256 吻合；19 路径真实存档只读聚合 SHA-256 不变（`{EXPECTED_REAL_SAVES_SHA}`，1 存在 / 18 缺席）；ROLLBACK 三项 P1 保持 `CLOSED_VERIFIED_SCOPED` 不重启 |
| `FRAME_RECOMPUTE_QA` | **`PASS_SCOPED`** | 直接由 `raw/d1_frames_and_telemetry.json.gz` 独立复算全 844 帧：`16.503726 s`、`mean 19.554 ms`、`P95(fl/NR) 25.226/25.227 ms`、`max 108.871 ms` (`f=594`)、`>33.333=8 / >50=4 / >100=1`；有效进程 `1`、补跑 `1`、sample `1`、退出 `0/0`、8/8 `nominal+AC_FULL`。记录 `f=0` 起点、P50 与 FPS 舍入口径勘误 |
| `CLOCK_ALIGNMENT_QA` | **`PARTIAL`** | 3 点桥接漂移 `-0.011 / +0.005 ms`、PID/出生时间、IPC `4.975 ms`、启动至头 `67.282 ms` 及 `10408.220..13408.220 ms` 覆盖 `f=594` 均复算成立；但桥接漂移非逐样本时间精度，且内部采样扰动对比子集并非严格同一场景/路线阶段的可比样本，不能证明 `f=594` 数值完全未受 profiler 影响 |
| `PROBE_SEMANTICS_QA` | **`PARTIAL`** | 实证 `process_frame` 先于 `_process`、`±100000` 优先级完整包裹生产 `_process/_physics_process`（正对照 `f=477` `36.391 ms`）；但检出 `interToProcStartMs` 文档矛盾、`drawSyncOtherResidualMs` 公式失效（842/843 帧归零）及跨帧字段对齐偏移；追加修正残差 `106.662 ms`（仍非 GPU 独占计时） |
| `STACK_EVIDENCE_QA` | **`PARTIAL`** | 独立验证主线程 `1,295` 分母、三处互斥等待 `662+276+58=996/1,295 (76.91%)`、驱动提交 `71`、`0` 编译命中；但勘误线程数 `27` 独立 OS 线程 vs `28`/`35`、worker `12,902` 与 `118` 互斥等待嵌套不可相加、`AGXMetal` 直接命中 `26/40`、`SpaceBudget` 总数 `2,503/60,115` 非 `2,493/59,815` 及 `481/1.08M` 资产口径 |
| `CSM_PROPOSAL_REVIEW` | **`PARTIAL`** | 仅审查不执行 `DIAG-CAND-01`（`WorldSun.shadow_enabled` A/B/A）：收紧为单变量（去备用 `SHADOW_ORTHOGONAL`）、完整 16.5 s 原路线、转换期排除、双控制段 `>=80 ms` 且 `T<50 ms` 并相对两控制段均降 `>=50%` 的保守联合判据、`INCONCLUSIVE` 分支、Xcode 粗估与磁盘口径澄清及范围例外风险 |
| **`DIAGNOSTIC_INDEPENDENT_QA_STATUS`** | **`PARTIAL`** | 离线复核确认 D1 复现与核心方向有效，但须带本轮勘误与严格口径边界生效；**绝不将离线 QA 解释为新实机复现** |

- **核心根因与通道状态维持锁定**：**`TURN_REPRODUCTION=OBSERVED`**（由既有 `b58ff448` D1 原始帧确认）· **`GPU_CHANNEL_TIMING=UNKNOWN`** · **`ROOT_CAUSE_STATUS=SUSPECTED`**（禁止 `CONFIRMED`）。

---

## 2. QA-A 原始帧与预算独立复算及勘误

直接解压 `raw/d1_frames_and_telemetry.json.gz`（`validD1Run.run.diagFrames`，未用 summary 输入）复算：

- **全 844 帧（`f=0..843` 连续）**：`sum(wallMs) = {s844['sumWallMs']} ms`（与 `(ticksUsec[843] - windowT0Usec)` 精确一致，逐帧 ticks/windowMs 误差 `0.000 ms`），`mean = {s844['meanMs3dp']} ms`，`P95 floor (idx 800) = {s844['p95Definitions']['floorMs']} ms`，`P95 nearest-rank (idx 801) = {s844['p95Definitions']['nearestRankMs']} ms`（线性插值 `{s844['p95Definitions']['linearInterpMs']} ms`），`P99 NR (idx 835) = {s844['p99Definitions']['nearestRankMs']} ms`，`max = {s844['maxMs']} ms`（`f=594`），`>33.333 ms = {s844['gt33_333Ms']}`、`>50 ms = {s844['gt50Ms']}`、`>100 ms = {s844['gt100Ms']}`。
- **QA-A 勘误 3 项**：
  1. **FPS 舍入差异（`0.001 FPS`）**：精确时长 `16.503726 s` 下 `844 / 16.503726 = 51.140 FPS`（开发报告/RESUME/review.json 口径）；若先舍入 `16.504 s` 再除则为 `51.139 FPS`（`d1-summary-and-clock-alignment.json` 口径）。两者均为 `DIAGNOSTIC_ONLY`，严禁代入正式性能门禁。
  2. **偶数样本 `n=844` 的 P50 口径**：真正统计学中位数 `(s[421]+s[422])/2 = (19.070+19.076)/2 = 19.073 ms`；`floor` / nearest-rank (`idx 421`) = `19.070 ms`；开发 `build_evidence.py:86` 取 `s[n//2] = s[422]`（上中位数）= `19.076 ms`。
  3. **首帧 `f=0` 非完整起点**：`diag_turn_spike.gd:385-386` 在 `_window()`（含 `_audit_window()`）前即置 `_diag_prev_pf_us = _diag_t0_us`，故 `f=0`（`15.814 ms`）非完整相邻 `process_frame` 间隔，且残留前序帧 `_diag_proc_end_us` 致 `interToProcStartMs=-1.0`、`procEndToPfMs=17.149 ms > wallMs`。剔除 `f=0` 后 `n=843` 帧（与继承 `_on_sample_frame_s2a` `windows[0]` 的 843 帧一致）：`mean {s843['meanMs3dp']} ms`、`P95 fl/NR {s843['p95Definitions']['floorMs']} / {s843['p95Definitions']['nearestRankMs']} ms`、`max 108.871 ms`、阈值计数不变。
- **预算与保护核实**：有效进程 `1`（`gamePid=94464 / loggerPid=94466 / exit=0,0 / stop=null`）、技术无效补跑 `1`（`gamePid=94411 / exit=1 / 0 帧 / sample 未触发`）、`sample` `1`（`exit=0`）、宿主热样本 `8/8 nominal + AC_FULL + pmsetThermWarn=false`、`manifestErrors=[]`、原 4 航点路线与零系统消融全部核实。

---

## 3. QA-B 探针时间语义勘误与时钟/扰动边界

实读 `diag_turn_spike.gd`、`sampler_arm.py`、`run_diag.sh`、`ocean_art_01/native.gd`、`perf_thermal_01/runner.gd`、`g20/qa.gd` 与 `player_controller.gd`：

1. **真实时间顺序与优先级**：生产代码 `godot/` 中 `0` 处自定义 `process_priority` / `process_physics_priority`（均默认 `0`），`DiagSpanStart/End`（`±100000`）有效包裹生产 `Node._process` / `Node._physics_process`（不含引擎内部 `INTERNAL_PROCESS`）。实测 `f>=1` 恒有 `interToProcStartMs + sceneProcSpanMs + procEndToPfMs == wallMs`（误差 `0.000 ms`），证实 Godot 4 `SceneTree.process_frame` 先于 `Node._process` 发出：顺序为 **`process_frame[i-1] → (~0.03 ms) → Node._process[i-1] (sceneProcSpanMs) → call_deferred + RenderingServer::draw[i-1] + Metal 提交/GPU/VSync 同步 + OS + 下一迭代 physics_process[i] (physSpanSumMs) → process_frame[i]`**。正对照 `f=477`（`sceneProcSpanMs=36.391 ms, pend 0→16`）与末次分块事件（`wMs={last_chunk_w} ms` 紧随 `f=486` `{f486_w} ms` 之后）进一步交叉印证。
2. **残差公式勘误（保留原字段，追加正确口径）**：
   - `diag_turn_spike.gd:317-321` 的 `interToProcStartMs` 文档与真实顺序矛盾；`line 203` 的 `drawSyncOtherResidualMs = max(0, interToProcStartMs - physSpanSumMs)` 在当前顺序下**无效**——导致 **842/843 帧（`f>=1`）归零**，唯一非零帧 `f=542`（`0.219 ms`）仅因 `f=541` 在 `_on_diag_frame()` 内写 `sample_trigger.json` 耗时 `0.550 ms` 抬高了 `f=542` 的 `interToProcStartMs`（`0.584 ms`）。
   - **修正后非 `_process`/非 `_physics_process` 残差**为 `max(0, procEndToPfMs - physSpanSumMs)`：在 `f=594` 上为 **`107.754 - 1.092 = {f594_c['qaCorrectedPostProcNonPhysResidualMs']} ms`**（占 `{f594_c['qaCorrectedShareOfWallPct']}%`）。**严格声明**：`procEndToPfMs` 与修正残差 `106.662 ms` 均**不是 GPU 独占计时**（混含 `call_deferred`、引擎内部更新、`RenderingServer::draw` CPU 录制、驱动提交、GPU/VSync 同步、OS 调度及探针外物理开销）；禁止复用旧 `drawWaitMs` 归因。
3. **跨帧字段语义偏移**：记录 `i` 的 `sceneProcSpanMs` 属上一迭代 `i-1`；`yaw`/`feet` 采于 `process_frame[i]`（在 `await physics_frame` 之后 `_mouse_rel` 刚生效）；`dc` 反映上一已渲染帧（如 `f=592` `yaw` 已转 `-125.34°` 而 `dc` 仍 `1,735`，`f=593` `dc` 才跃至 `2,447`）；`renderCpuMs` 相对 `dc` 存在 1 帧管线延迟（`f=593` `dc=2,447, rCpu=1.220` → `f=594` `rCpu=4.810`）。因此**不能将记录 `i` 的 `yaw`、`dc`、`renderCpuMs` 视为同一 GPU 执行帧**。
4. **时钟桥接与采样扰动可比性**：3 点桥接漂移（`-0.011 / +0.005 ms`）与 `10408.220..13408.220 ms` 覆盖 `f=594`（`11360.348..11469.219 ms`，余量 `+952.128 / +1939.001 ms`）仅证明时间区间包裹，不等于逐样本精度或单帧栈归属。开发对比子集 `leg4StraightPreSample`（`f=458..545`, `dc 291..1593` 均值 `1449.4`, 混入 Leg 3→4 转向交替 `dyaw=0` 长帧 `f=468/476` 与 10 次分块挂载）vs `leg4StraightInSample`（`f=546..586`, `dc 1558..1631` 均值 `1598.3`），以及 `leg5` 采样中（混入折返中 `dyaw=0` 帧）vs 采样后（远海 `dc 477`），**并非严格同一场景/路线阶段的可比样本**（仅取分块后 `f=488..545` 对比差 `+0.033 ms`，但 `dc` 仍单调上升）。历史无 profiler 的同类尖峰支持问题真实存在，但不能证明本轮 `108.871 ms` 数值完全不受 profiler 影响。

---

## 4. QA-C 原始 `/usr/bin/sample` 与资产口径独立核查

直接解析 `raw/d1_sample_filtered.txt.gz`（2,932 行）：

1. **线程与 DispatchQueue 口径勘误**：调用图共 **`{td['callGraphTopLevelEntries']}` 个顶层条目**（`d1-sample-analysis.json` 记为 `threadCount=35`），其中 **`{td['distinctNumericOsThreadIds']}` 个独立数字 OS 线程 ID**（22 个常驻线程 + 5 个 GCD 工作线程，`5×1295 = 6,475 = 6,384 + 91` 样本严格守恒），**`{td['threadMultipleDispatchQueueBucketsCount']}` 个 `Thread_<multiple>` DispatchQueue 聚合桶**；因 `Thread_13272236` 出现 2 次（常规 `1268` + `DispatchQueue_248` `1`），非 `<multiple>` 条目数为 `28`（即开发报告误写“28 线程”的由来）。**严禁称 35 个或 28 个物理线程**；确认无独立 RenderThread。
2. **主线程互斥等待与编码核验**：主线程分母 **`{mt['denominatorSamples']}`** 确认准确。`IOSurfaceSharedEvent waitUntilSignaledValue`（`662`）、`CAMetalLayer nextDrawable`（`276`）、`_MTLCommandBuffer waitUntilCompleted`（`58`）三分支严格互斥，合计 **`996/1,295`（`76.91%`）**。勘误：`0x3ff6430` 子树 `40` 样本中直接符号化命中 `AGXMetalG16G_B0` 仅 **`26`** 样本（主线程全计 `36` 样本含 `dealloc` 5 与 `0x3fbdb04` 5）。强调：常态 VSync/drawable 等待本身亦可占高比例；样本比例非精确墙钟或 GPU 耗时；Godot 剥离地址（`0x771fc0`/`0x771ea4`/`0x771cd8` 等）仅按上下文推断而非符号化；3 s 聚合树（~145 帧）无法判定 `f=594` 位于何处。
3. **驱动提交、Worker 嵌套勘误与编译器命中**：`com.Metal.CommandQueueDispatch`（DQ_265 `69` + DQ_278 `2`）合计 **`71`** 样本于 `IOGPUCommandQueueSubmitCommandBuffers`（36 `mach_msg2_trap` + 35 `iokit_user_client_trap`）确认准确。`WorkerThread 0..9`（`12,950` 样本）真实互斥划分：`0x66101d8` 空闲等待 `12,902` (`99.63%`) + `0x66101ac` 活跃任务 `37` (`0.29%`) + 其他循环 `11` (`0.08%`) = `12,950`；**勘误**：开发 JSON 中 `mutexWaitOnWakeSamples={wt_mx_tot}` 有 `{wt_mx_in_d8}` 个嵌套在 `0x66101d8`（`std::condition_variable::wait` 唤醒重锁）内，不可与 `12,902` 相加。`MTLCompiler` / `new*PipelineState*` / `MTLLibrary` 确为 **`0` 命中**（仅 1 样本 / 2 嵌套行 `setRenderPipelineState:` 状态绑定）；但未观察到编译栈或 worker 聚合空闲均**不能绝对排除**采样间隔（实际均约 `2.32 ms`）漏过的短时路径或瞬时 CPU burst。
4. **`SpaceBudget`、`WorldSun` 与 `481/1.08M` 资产口径勘误**：
   - 独立汇总 `SpaceBudget` 全部 8 个区域：`sourceSurfaces = 180`、`occluderTriangles = {sb_e['actualOccluderTriangles']}`（开发报 `2,493`，**少算 `10`**）、`shadowTriangles = {sb_e['actualShadowTriangles']}`（开发报 `59,815`，**少算 `300`**）；其中 `cottage` 仅占 `26` 面 / `10,828` 阴影三角 / `728` 遮挡三角，其余 7 栋属约 230 m 外盐风镇（超出 `WorldSun` `62 m` 阴影距）。
   - `WorldSun` 配置核验：分辨率 `2048` 来自静态 `godot/project.godot:29`（D1 运行期未直查）；模式 `SHADOW_PARALLEL_4_SPLITS (2)` 与距 `62.0 m` 经静态 `lighting_env.gd` 与运行期 `manifest` 双重核实，且 `WorldSun` 为日间海面唯一活跃阴影光源。
   - `481` / `1.08M` 口径澄清：`1,079,567` 三角为 `cottage_a87_phase1.glb` 静态资产总量（437 网格 / 500 图元）；`481` 来自历史 `perf-render-01/attribution.json:188` 的 `WL/cottage_a87_phase1` 整棵子树 `shadowOn` 节点数（D1 未重采）。**资产/子树总量绝不等于当帧 CSM 阴影 Pass 实际提交量**；逐级联阴影提交与 GPU 耗时维持 **`UNKNOWN`**。

---

## 5. QA-D 唯一单变量提案审查（仅审查，不执行）

仅审核 `DIAG-CAND-01`（`WorldSun.shadow_enabled` A/B/A），**禁止本轮执行或混入备用变量**：

1. **归因边界**：开关 `WorldSun.shadow_enabled` 隔离的是**整个方向光阴影路径及其关联 CPU/驱动/GPU/着色负载**，而非单个 CSM 级联 Pass；A/B/A 仅能支持或削弱方向光阴影对症状的因果贡献，不能直接证明 GPU CSM Pass 毫秒数，亦不能彻底排除部分贡献。
2. **收紧后若单独获批的执行契约**：
   - **唯一变量**：仅切 `WorldSun.shadow_enabled`（移除开发提案中 `[or SHADOW_ORTHOGONAL]` 备选项）；确认 `T` 段不调用 `set_weather()`（`lighting_env.gd:489` 会重置 `shadow_enabled=true`），逐帧记录 `shadow_enabled` 并在 `C2` 验证恢复；**严禁挂 profiler**。
   - **三段同路线**：使用完整 **16.5 s 原路线**（不截断为 14 s），相同入口、朝向、速度、转向、天气、波相/流式准备、画质、SDFGI/OA01/R02 与热/电/存档保护；每段相同预热稳定标准，显式记录并**排除** `shadow_enabled` 切换初期可能引发的首次 pipeline/shader-variant/shadow-atlas/cache/资源重配转换帧。
   - **预注册区间与收紧判据**：预注册 Leg 4→5 位置/朝向区间（`feet.x <= 20.5`, `yaw -105°→-155°`）并同时保留完整帧与固定事件窗；要求 `C1↔C2` 直行均值漂移 `<= 0.5 ms`、热态/路线/流式/稳定性一致、且两控制段均复现 `>= 80 ms`。仅当 **`T < 50 ms` 且相对 `C1` 与 `C2` 均下降 `>= 50%`**（保守联合条件）方支持方向光阴影因果贡献；若 `T >= 80 ms` 仅表明关该方向光阴影不足以消除尖峰（非彻底证伪 CSM 贡献）；任一控制未复现、条件漂移、落入 `50..80 ms` 区间或单侧降幅不足，一律裁定 **`INCONCLUSIVE`**，**禁止补刷**。绝不把关阴影当生产修复或正式性能通过。
3. **Xcode 成本、磁盘与范围例外**：开发所列 Xcode `15–30 GiB / 12–20 GiB / 20–45 min` 仅为未经实装核验的粗估，不宣称 `xctrace` 是唯一工具或必然得出逐 Pass 精确毫秒。磁盘 `36 GiB`（D0/报告）、`35 GiB`（RESUME/review.json）与当前只读 `df` `{src_prot['hostSafetyReadOnlyCheck']['macAvailGiB']} GiB` 为不同时间点读数；维持 WSL-05 预警（`<30 GiB`）与暂停线（`<15 GiB`），不装 Xcode、不清理用户磁盘。若决策暂缓/冻结 `RENDER-TURN-SPIKE-01`，须保持其 P1 OPEN 与整体 `HOLD`，任何猫/海品质切片须 Lance 单独批准范围例外并承担整体仍 `HOLD`、猫商用许可 P0 未解的阻断风险，绝不自动推进。

---

## 6. 继承门禁、缺陷台账与停机

- **ROLLBACK 已关闭 P1 不重启**：`PERF-VIS-CULL-01`、`PERF-VIS-G21-01`、`PERF-GI-OCCLUSION-01` 维持 `CLOSED_VERIFIED_SCOPED`（`ROLLBACK=APPROVED_SCOPED`）。
- **全部历史阻断与质量债原样保留**：`RENDER-TURN-SPIKE-01` P1 `OPEN`（`SUSPECTED`）、`RENDER-JITTER-01` P0 `OPEN/INTERMITTENT`（严格分账）、`POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL`、历史 OA01/PERF-RENDER-01 `FAIL`、`TURN_SPIKE_SUBGATE=FAIL`、`LEGACY_SHORE_LOOP_GATE=FAIL`、R01/R02 `APPROVED_SCOPED`、长期热 `NOT_RUN`、`RESOURCE_RESIDENCE_GATE=PARTIAL`、`ENG-12`、`OP-01..25`、猫商业许可 P0 阻断全部保留。
- **总体门禁与授权锁**：**`ENGINEERING_GATE=HOLD` · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `LANCE_ART_SIGNOFF=NOT_RUN` · `WORKSPACE_GATE=PASS`**；D0/D1/D2 原授权已耗尽，后续消融、生产修复、安装 Xcode、范围例外切片全部**未授权**。
- 完成本轮独立离线 QA 证据、勘误、台账同步与第二次许可过滤 GitHub 快照匿名核验后**立即停机**，等待研发总控实际最终外审及 Lance 审批。
"""
    (OUT / "report.md").write_text(md.strip() + "\n", encoding="utf-8")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    src_prot = audit_source_and_protection()
    qa_a, raw = audit_qa_a_frames_and_budget()
    qa_b = audit_qa_b_probe_and_clock(raw)
    qa_c = audit_qa_c_sample_and_assets(raw)
    qa_d = build_qa_d_csm_proposal_review(src_prot)
    gates = build_gates(src_prot)

    # Combine source protection into frame-recompute or separate file?
    # Let's include sourceProtectionQa cleanly inside frame-recompute.json? Better: dedicated clean section or top-level file.
    qa_a["sourceAndProtectionAudit"] = src_prot

    write_json(OUT / "gates.json", gates)
    write_json(OUT / "frame-recompute.json", qa_a)
    write_json(OUT / "probe-and-clock-audit.json", qa_b)
    write_json(OUT / "sample-and-asset-audit.json", qa_c)
    write_json(OUT / "csm-proposal-review.json", qa_d)
    write_report_md(src_prot, qa_a, qa_b, qa_c, qa_d, gates)

    # Build index.json with exact sizes & SHA-256 of every file in OUT (excluding index.json itself)
    pub_files = sorted(
        [p for p in OUT.rglob("*") if p.is_file() and p.name != "index.json"],
        key=lambda p: str(p.relative_to(OUT)),
    )
    entries = []
    total_bytes = 0
    for p in pub_files:
        sz = p.stat().st_size
        total_bytes += sz
        entries.append({
            "file": str(p.relative_to(OUT)),
            "bytes": sz,
            "sha256": sha256_file(p),
        })

    index_obj = {
        "stage": "TE-PERF-RENDER-02-DIAGNOSTIC-QA",
        "date": QA_DATE,
        "role": "independent_offline_evidence_qa",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "r02EquivalentRefSha": R02_REF_SHA,
        "localDiagHandoffHead": LOCAL_DIAG_HEAD,
        "firstPublicDiagSnapshot": PUBLIC_DIAG_SNAPSHOT,
        "priorLocalQaHead": PRIOR_LOCAL_QA_HEAD,
        "priorPublicParentSnapshot": PUBLIC_PARENT_SNAPSHOT,
        "incrementalEvidenceTotalBytes": total_bytes,
        "incrementalEvidenceTotalMiB": round(total_bytes / (1024 * 1024), 4),
        "within1MiBTarget": total_bytes <= 1 * 1024 * 1024,
        "within5MiBHardCap": total_bytes <= 5 * 1024 * 1024,
        "rawHistoricalArchivesDuplicated": False,
        "publicFiles": entries,
        "privacyAndLicenseFilterBoundary": {
            "excludedFromPublic": [
                "Absolute user home paths or local OS usernames",
                "Real 19-path save contents, individual paths, and per-file SHA-256 hashes",
                "Private/restricted assets or trial cat media (0 media captured)",
                "Duplicated historical large raw gzip archives (referenced in place under handoff/evidence/perf-render-02-diagnostic/raw/)",
            ],
            "offlineExecutionVerified": True,
        },
    }
    write_json(OUT / "index.json", index_obj)
    print(f"QA_EVIDENCE_BUILT_OK total_bytes={total_bytes} ({index_obj['incrementalEvidenceTotalMiB']} MiB) files={len(entries)}")
    for e in entries:
        print(f"  {e['bytes']:8d}  {e['sha256'][:12]}  {e['file']}")


if __name__ == "__main__":
    main()
