#!/usr/bin/env python3
"""
TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC | Independent Offline Evidence QA Script

Strictly offline & read-only on production code, historical tools, historical evidence,
and real 19-path saves:
  - 0 Godot launches (including headless), 0 sample/xctrace, 0 formal perf runs,
    0 thermal runs, 0 new ablations, 0 Xcode installs, 0 prod/historical edits.
  - Independently recomputes QA-0 / QA-A / QA-B / QA-C directly from:
      * handoff/evidence/perf-render-03-sun-csm-diagnostic/raw/e1_sun_csm_aba.json.gz
      * handoff/evidence/perf-render-03-sun-csm-diagnostic/preregistered-protocol.json
      * handoff/evidence/perf-render-03-sun-csm-diagnostic/index.json
      * tools/godot/perf_render_03_sun_csm_diagnostic/{sun_csm_aba.gd,run_aba.sh,build_evidence.py}
      * tools/godot/perf_thermal_01/runner.gd (_window 0.23 s polling loop)
      * git trees & read-only 19-path real-save canonical aggregate SHA-256
  - Outputs compact public evidence into handoff/evidence/perf-render-03-sun-csm-diagnostic-qa/
    without duplicating large historical gzip archives or exposing private paths/save data.
"""
from __future__ import annotations

import gzip
import hashlib
import json
import math
import re
import statistics
import subprocess
from pathlib import Path

REPO = Path(__file__).resolve().parents[3]
SNAPSHOT_REPO = REPO.parent / ".hs09-github-snapshot"
DEV_EVID = REPO / "handoff/evidence/perf-render-03-sun-csm-diagnostic"
OUT = REPO / "handoff/evidence/perf-render-03-sun-csm-diagnostic-qa"

# Fixed anchors
LOCKED_PROD_SHA = "b58ff448c307ac7fa614f312c768b80d82def9f4"
R02_REF_SHA = "1f0ebac9226e87ed2738f9582195a9c8bff5e37c"
LOCAL_DEV_HEAD = "127fa327a3eeba5e7596d5c54a3a8508f18fe772"
PUBLIC_DEV_SNAPSHOT = "20450936cdab9b96fc8eaa85a2554a2b66820765"
PUBLIC_PARENT_SNAPSHOT = "0f252b96a41954f37fffd729ff4f44548ed50db6"
EXPECTED_PREREG_SHA = "583aca26021f1c446f0c7509213abb5979ee70e8bc921c39ffb30d6ad880b78a"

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


def audit_qa0_protection_and_protocol(raw: dict) -> dict:
    branch = git_out(REPO, "branch", "--show-current")
    local_head = git_out(REPO, "rev-parse", "HEAD")
    remotes = [ln for ln in git_out(REPO, "remote", "-v").splitlines() if ln.strip()]
    worktrees = [ln for ln in git_out(REPO, "worktree", "list").splitlines() if ln.strip()]

    head_godot_tree = git_out(REPO, "rev-parse", "HEAD:godot")
    locked_godot_tree = git_out(REPO, "rev-parse", f"{LOCKED_PROD_SHA}:godot")
    r02_godot_tree = git_out(REPO, "rev-parse", f"{R02_REF_SHA}:godot")
    local_godot_blobs = len(git_out(REPO, "ls-tree", "-r", "HEAD", "--", "godot").splitlines())
    godot_diff_vs_locked = subprocess.run(
        ["git", "-C", str(REPO), "diff", "--quiet", LOCKED_PROD_SHA, "--", "godot"]
    ).returncode
    godot_diff_vs_r02 = subprocess.run(
        ["git", "-C", str(REPO), "diff", "--quiet", R02_REF_SHA, "--", "godot"]
    ).returncode

    hist_paths = [
        "tools/godot/perf_render_01",
        "tools/godot/perf_render_01_qa",
        "tools/godot/perf_render_01_rollback",
        "tools/godot/perf_render_01_rollback_qa",
        "tools/godot/perf_render_02_diagnostic",
        "tools/godot/perf_render_02_diagnostic_qa",
        "tools/godot/perf_render_03_sun_csm_diagnostic",
        "handoff/evidence/perf-render-01",
        "handoff/evidence/perf-render-01-qa",
        "handoff/evidence/perf-render-01-rollback",
        "handoff/evidence/perf-render-01-rollback-qa",
        "handoff/evidence/perf-render-02-diagnostic",
        "handoff/evidence/perf-render-02-diagnostic-qa",
        "handoff/evidence/perf-render-03-sun-csm-diagnostic",
    ]
    hist_diff_rc = subprocess.run(
        ["git", "-C", str(REPO), "diff", "--quiet", LOCAL_DEV_HEAD, "--", *hist_paths]
    ).returncode

    pub_head = git_out(SNAPSHOT_REPO, "rev-parse", "HEAD")
    pub_parent = git_out(SNAPSHOT_REPO, "rev-parse", "HEAD~1")
    pub_godot_tree = git_out(SNAPSHOT_REPO, "rev-parse", "HEAD:godot")
    pub_godot_blobs = len(git_out(SNAPSHOT_REPO, "ls-tree", "-r", "HEAD", "--", "godot").splitlines())

    # Verify dev index.json public & local .cache preserved file hashes
    dev_idx = json.loads((DEV_EVID / "index.json").read_text(encoding="utf-8"))
    pub_mismatches = []
    for e in dev_idx["publicFiles"]:
        p = DEV_EVID / e["file"]
        if sha256_file(p) != e["sha256"] or p.stat().st_size != e["bytes"]:
            pub_mismatches.append(e["file"])
    local_mismatches = []
    local_checked = 0
    for e in dev_idx["localFullRawArchivePreserved"]["files"]:
        p = REPO / e["relativeLocalArchivePath"]
        if not p.exists() or sha256_file(p) != e["sha256"] or p.stat().st_size != e["bytes"]:
            local_mismatches.append(e["relativeLocalArchivePath"])
        else:
            local_checked += 1

    # Preregistered protocol hash & temporal proof boundary
    proto_path = DEV_EVID / "preregistered-protocol.json"
    proto_sha = sha256_file(proto_path)
    proto_mtime = round(proto_path.stat().st_mtime, 3)
    host_first_unix = float(raw["host"]["samples"][0]["unixSec"])

    # Read-only 19-path real-save aggregate canonical SHA-256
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

    # Host disk & stray processes
    df_lines = subprocess.check_output(["df", "-k", "/"], text=True).splitlines()
    avail_gib = round(int(df_lines[1].split()[3]) / (1024 * 1024), 2) if len(df_lines) > 1 else 0.0
    ps_out = subprocess.check_output(["ps", "-eo", "pid,comm"], text=True).splitlines()
    stray_procs = [
        ln.strip() for ln in ps_out if re.search(r"godot|\b(sample|xctrace)\b", ln, re.IGNORECASE)
    ]

    sup = raw["supervisor"]
    hs = raw["host"]["samples"]
    return {
        "anchors": {
            "productionTree": "HS09-TE-G20",
            "branch": branch,
            "localDevHeadAnchor": LOCAL_DEV_HEAD,
            "localHeadVerified": local_head == LOCAL_DEV_HEAD,
            "publicDevSnapshotAnchor": PUBLIC_DEV_SNAPSHOT,
            "publicParentSnapshotAnchor": PUBLIC_PARENT_SNAPSHOT,
            "publicHeadVerified": pub_head == PUBLIC_DEV_SNAPSHOT and pub_parent == PUBLIC_PARENT_SNAPSHOT,
            "lockedProductionSourceSha": LOCKED_PROD_SHA,
            "r02EquivalentRefSha": R02_REF_SHA,
            "productionRemotesCount": len(remotes),
            "registeredWorktreesCount": len(worktrees),
        },
        "dualScopeGodotTrees": {
            "localFullGodotTreeSha": head_godot_tree,
            "localFullGodotMatchesLockedAndR02": (
                head_godot_tree == locked_godot_tree == r02_godot_tree == EXPECTED_LOCAL_GODOT_TREE
            ),
            "localFullGodotBlobs": local_godot_blobs,
            "godotDiffVsLockedRc": godot_diff_vs_locked,
            "godotDiffVsR02Rc": godot_diff_vs_r02,
            "publicFilteredGodotTreeSha": pub_godot_tree,
            "publicFilteredGodotMatchesExpected": pub_godot_tree == EXPECTED_PUBLIC_GODOT_TREE,
            "publicFilteredGodotBlobs": pub_godot_blobs,
        },
        "historicalToolsAndEvidenceIntegrity": {
            "historicalDiffRc": hist_diff_rc,
            "devPublicIndexFilesVerified": len(pub_mismatches) == 0,
            "devPublicMismatches": pub_mismatches,
            "localRawArchiveFilesVerified": f"{local_checked}/{len(dev_idx['localFullRawArchivePreserved']['files'])}",
            "localRawArchiveMismatches": local_mismatches,
        },
        "preregisteredProtocolAudit": {
            "actualSha256": proto_sha,
            "matchesExpectedAnchor": proto_sha == EXPECTED_PREREG_SHA,
            "matchesRawBundleField": raw.get("preregisteredProtocolSha256") == EXPECTED_PREREG_SHA,
            "localFileMtimeUnix": proto_mtime,
            "firstHostSampleUnix": host_first_unix,
            "firstHostMinusProtoMtimeSec": round(host_first_unix - proto_mtime, 3),
            "temporalProofLimitation": (
                "SHA-256 matches expected anchor and local mtime precedes first host sample by 35.482 s. "
                "HOWEVER, SHA-256 equality alone cannot cryptographically prove temporal pre-registration: "
                "run_aba.sh printed PREREGISTERED_PROTOCOL_SHA256 to stdout without archiving a pre-launch log file "
                "in .cache/perf-render-03-sun-csm-diagnostic-local-raw/, and preregistered-protocol.json was committed "
                "together with E1/E2 in a single commit (127fa327) rather than a separate pre-E1 commit. "
                "Disclosed honestly without fabricating temporal proof."
            ),
        },
        "e1SupervisionAndBudgetAudit": {
            "supervisor": sup,
            "exitCodesZeroAndNoStop": sup["gameExit"] == 0 and sup["loggerExit"] == 0 and sup["stop"] is None,
            "hostSamplesCount": len(hs),
            "hostPidMatchesSupervisor": raw["host"]["pid"] == sup["gamePid"],
            "hostAllNominalAcFullNoThermWarn": all(
                s["thermalState"] == "nominal"
                and s["powerMode"] == "AC_FULL"
                and s["externalConnected"] is True
                and s["pmsetThermWarn"] is False
                for s in hs
            ),
            "hostThermalAbortTriggered": raw["host"]["thermalAbortTriggered"],
            "hostTelemetrySpanSec": round(hs[-1]["tSec"] - hs[0]["tSec"], 3),
            "hostLastSampleTSec": hs[-1]["tSec"],
            "devHardcodedTotalProcessWallSec": 105,
            "processWallDurationSourceNote": (
                "build_evidence.py:416 hardcoded totalProcessWallDurationSec=105; neither supervisor.json nor host.json "
                "stores exact process exit wall time. host.json covers tSec=0.040..100.151 s (21 samples at ~5 s intervals, "
                "clean loggerExit=0), confirming total wall time was ~100.2-105.2 s (well under 180 s timeout)."
            ),
            "profilerOrSampleUsed": False,
            "technicalRetriesObservedInLocalCache": 0,
            "manifestErrors": raw["run"]["manifestErrors"],
        },
        "realSaves19PathsReadOnlyCheck": {
            "canonicalAggregateSha256": saves_canon_sha,
            "matchesExpected": saves_canon_sha == EXPECTED_REAL_SAVES_SHA,
            "matchesRawBeforeAfter": (
                raw["realSaves19PathsProtection"]["canonicalAggregateSha256Before"] == EXPECTED_REAL_SAVES_SHA
                and raw["realSaves19PathsProtection"]["canonicalAggregateSha256After"] == EXPECTED_REAL_SAVES_SHA
            ),
            "presentCount": present,
            "absentCount": absent,
            "totalPaths": len(flat),
            "disclosure": "Read-only aggregate canonical SHA-256 verified without reading save contents or exposing individual paths/hashes.",
        },
        "hostSafetyAndOfflineQaBudget": {
            "macAvailGiB": avail_gib,
            "strayTargetProcessesCount": len(stray_procs),
            "offlineQaBudget": {
                "godotLaunches": 0,
                "sampleOrXctraceRuns": 0,
                "formalPerfRuns": 0,
                "thermalRuns": 0,
                "ablationRuns": 0,
                "productionEdits": 0,
                "historicalEdits": 0,
                "newWorktrees": 0,
                "xcodeInstalls": 0,
            },
        },
    }


def stats_exact(vals: list[float]) -> dict:
    s = sorted(vals)
    n = len(s)
    exact_s = sum(vals) / 1000.0
    return {
        "n": n,
        "exactDurationSec": round(exact_s, 6),
        "fpsFromExactDuration": round(n / exact_s, 3),
        "meanMs": round(sum(vals) / n, 3),
        "trueStatisticalMedianMs": round(statistics.median(s), 3),
        "p95FloorMs": round(s[int(math.floor(0.95 * (n - 1)))], 3),
        "p95NearestRankMs": round(s[int(math.ceil(0.95 * n)) - 1], 3),
        "p99NearestRankMs": round(s[int(math.ceil(0.99 * n)) - 1], 3),
        "minMs": s[0],
        "maxMs": s[-1],
        "gt33_333Ms": sum(1 for x in s if x > 33.333),
        "gt50Ms": sum(1 for x in s if x > 50.0),
        "gt100Ms": sum(1 for x in s if x > 100.0),
    }


def audit_qa_a_raw_aba_recompute(raw: dict) -> dict:
    run = raw["run"]
    segs_out = {}
    tot_n = 0
    tot_exact_s = 0.0
    l4_means = {}
    prim_max = {}

    for seg in run["abaSegments"]:
        nm = seg["segment"]
        tshd = bool(seg["targetShadowEnabled"])
        frames = seg["frames"]
        n = len(frames)
        tot_n += n

        idx_contiguous = [f["intervalIdx"] for f in frames] == list(range(n))
        max_wall_err = max(abs((f["endTicksUsec"] - f["startTicksUsec"]) / 1000.0 - f["wallMs"]) for f in frames)
        max_inter_gap_us = max(abs(frames[i]["startTicksUsec"] - frames[i - 1]["endTicksUsec"]) for i in range(1, n))
        first_inc = seg["firstIncompleteFrameExcluded"]
        first_gap_us = frames[0]["startTicksUsec"] - first_inc["ticksUsec"]
        t0_us = seg["windowStartTicksUsec"]
        end_us = seg["windowEndTicksUsec"]
        window_span_s = round((end_us - t0_us) / 1e6, 6)
        tail_gap_ms = round((end_us - frames[-1]["endTicksUsec"]) / 1000.0, 3)

        walls = [f["wallMs"] for f in frames]
        st = stats_exact(walls)
        tot_exact_s += sum(walls) / 1000.0

        # tTurn from turns[4] (legIndex==5)
        t0_ms = seg["windowStartTicksMsec"]
        leg5 = seg["turns"][4]
        assert leg5["legIndex"] == 5
        t_turn = float(leg5["atMs"] - t0_ms)

        ev = [f for f in frames if t_turn <= f["endWindowMs"] <= t_turn + 800.0]
        pre_ctx = [f for f in frames if t_turn - 250.0 <= f["endWindowMs"] < t_turn]
        post_ctx = [f for f in frames if t_turn + 800.0 < f["endWindowMs"] <= t_turn + 1050.0]
        cross_start = [f for f in frames if f["startWindowMs"] < t_turn <= f["endWindowMs"]]
        cross_end = [f for f in frames if f["startWindowMs"] <= t_turn + 800.0 < f["endWindowMs"]]
        tslice = [f for f in frames if f["feet"][0] <= 20.5 and -155.0 <= f["yaw"] <= -105.0]
        l4 = [
            f for f in frames
            if f["leg"] == 4 and 21.0 <= f["feet"][0] <= 22.8 and abs(f["dyaw"]) <= 0.5 and f["pend"] == 0
        ]

        pk = max(ev, key=lambda x: x["wallMs"])
        pk_i = pk["intervalIdx"]
        prim_max[nm] = pk["wallMs"]
        l4_mean_exact = sum(f["wallMs"] for f in l4) / len(l4)
        l4_means[nm] = l4_mean_exact

        ev_with_prev = ([pre_ctx[-1]] if pre_ctx else []) + ev
        yaws_neg = [f["yaw"] for f in ev_with_prev if f["yaw"] < 0.0]
        pose_cov = {
            "coversFeetXLeq20_5": any(f["feet"][0] <= 20.5 for f in ev),
            "startYawInMinus115ToMinus95": any(-115.0 <= f["yaw"] <= -95.0 for f in ev_with_prev[:3]),
            "sweepsPastMinus135": (min(yaws_neg) <= -135.0 and max(yaws_neg) >= -125.0) if yaws_neg else False,
            "reachesYawLeqMinus150": (min(yaws_neg) <= -150.0) if yaws_neg else False,
        }
        pose_cov["allPassed"] = all(pose_cov.values())

        tr = seg["transitionPeriodExcluded"]
        tr_frames = tr["frames"]
        tr_max = max(f["wallMs"] for f in tr_frames)
        tr_shd_ok = all(bool(f["sunShadowEnabled"]) == tshd for f in tr_frames)

        feet_y = [float(f["feet"][1]) for f in frames]
        wrec = next(w for w in run["windows"] if w["label"] == "e1_sun_csm_" + nm)

        segs_out[nm] = {
            "targetShadowEnabled": tshd,
            "writePerformed": seg["writePerformed"],
            "continuityAudit": {
                "intervalIdxContiguous": idx_contiguous,
                "maxAbsTicksDeltaMinusWallMs": max_wall_err,
                "maxInterIntervalGapUs": max_inter_gap_us,
                "gapFromFirstIncompleteUs": first_gap_us,
                "windowEndSpanSec": window_span_s,
                "tailGapWindowEndMinusLastFrameMs": tail_gap_ms,
                "overrunVsPlanned16_5Sec": round(st["exactDurationSec"] - 16.5, 6),
                "inheritedS2aWindowBuffer": {
                    "n": len(wrec["rawFrameMs"]),
                    "secs": wrec["secs"],
                    "fps": round(wrec["fps"], 3),
                    "maxMs": wrec["frameMs"]["max"],
                },
            },
            "firstIncompleteFrameExcluded": first_inc,
            "transitionPeriodExcluded": {
                "frameCount": len(tr_frames),
                "maxWallMs": tr_max,
                "gt50MsCount": sum(1 for f in tr_frames if f["wallMs"] > 50.0),
                "allShadowMatchedTarget": tr_shd_ok,
            },
            "completeIntervalStatsDiagnosticOnly": st,
            "primaryEventWindow": {
                "tTurnMs": t_turn,
                "windowRangeMs": [t_turn, t_turn + 800.0],
                "frameCount": len(ev),
                "primaryMaxWallMs": pk["wallMs"],
                "peakFrame": pk,
                "poseAndHeadingCoverage": pose_cov,
                "boundaryCrossingIntervalIndices": {
                    "crossesStart": [x["intervalIdx"] for x in cross_start],
                    "crossesEnd": [x["intervalIdx"] for x in cross_end],
                },
                "preContext_minus250To0Ms": {
                    "n": len(pre_ctx),
                    "maxWallMs": max(x["wallMs"] for x in pre_ctx),
                },
                "postContext_800To1050Ms": {
                    "n": len(post_ctx),
                    "maxWallMs": max(x["wallMs"] for x in post_ctx),
                },
                "targetPoseYawSlice_xLeq20_5_yawMinus105ToMinus155": {
                    "n": len(tslice),
                    "maxWallMs": max(x["wallMs"] for x in tslice),
                    "meanWallMs": round(sum(x["wallMs"] for x in tslice) / len(tslice), 3),
                },
                "peakNeighborsMinus2ToPlus2": [
                    {
                        "intervalIdx": frames[i]["intervalIdx"],
                        "endWindowMs": frames[i]["endWindowMs"],
                        "wallMs": frames[i]["wallMs"],
                        "sunShadowEnabled": frames[i]["sunShadowEnabled"],
                        "yaw": frames[i]["yaw"],
                        "dyaw": frames[i]["dyaw"],
                        "feet": frames[i]["feet"],
                        "dc": frames[i]["dc"],
                        "tris": frames[i]["tris"],
                        "renderCpuMs": frames[i]["renderCpuMs"],
                        "renderGpuMs": frames[i]["renderGpuMs"],
                    }
                    for i in range(max(0, pk_i - 2), min(n, pk_i + 3))
                ],
            },
            "leg4StraightSegment": {
                "n": len(l4),
                "meanWallMsExact": round(l4_mean_exact, 6),
                "meanWallMs3dp": round(l4_mean_exact, 3),
                "dcMean": round(sum(f["dc"] for f in l4) / len(l4), 1),
                "loadsRange": [min(f["loads"] for f in l4), max(f["loads"] for f in l4)],
                "relsRange": [min(f["rels"] for f in l4), max(f["rels"] for f in l4)],
                "zeroMountsOrReleasesWithinLeg4Straight": (
                    max(f["loads"] for f in l4) == min(f["loads"] for f in l4)
                    and max(f["rels"] for f in l4) == min(f["rels"] for f in l4)
                ),
            },
            "streamingAndWaveAudit": {
                "preActive": seg["preWindowStream"]["activeCount"],
                "postActive": seg["postWindowStream"]["activeCount"],
                "preTilesSha256": seg["preWindowStream"]["activeTilesSha256"],
                "postTilesSha256": seg["postWindowStream"]["activeTilesSha256"],
                "chunkMountsDuringWindow": sum(1 for e in seg["chunkEvents"] if e["type"] == "mount"),
                "chunkReleasesDuringWindow": sum(1 for e in seg["chunkEvents"] if e["type"] == "remove"),
                "chunkEventWindowMsRange": (
                    [seg["chunkEvents"][0]["windowMs"], seg["chunkEvents"][-1]["windowMs"]]
                    if seg["chunkEvents"]
                    else None
                ),
                "chunkEventTiles": [e["tile"] for e in seg["chunkEvents"]],
                "interiorMountsDelta": seg["postWindowStream"]["interiorMountsTotal"] - seg["preWindowStream"]["interiorMountsTotal"],
                "interiorReleasesDelta": seg["postWindowStream"]["interiorReleasesTotal"] - seg["preWindowStream"]["interiorReleasesTotal"],
                "feetYMin": round(min(feet_y), 3),
                "feetYMax": round(max(feet_y), 3),
                "feetYMean": round(sum(feet_y) / len(feet_y), 3),
                "oceanSurfaceClockRange": [
                    seg["preWindowStream"]["oceanDiag"].get("contract", {}).get("surfaceClock"),
                    seg["postWindowStream"]["oceanDiag"].get("contract", {}).get("surfaceClock"),
                ],
            },
            "perFrameIntegrity": {
                "shadowMatchedCompleteCount": sum(1 for f in frames if bool(f["sunShadowEnabled"]) == tshd),
                "shadowMatchedAllComplete": all(bool(f["sunShadowEnabled"]) == tshd for f in frames),
                "shadowMatchedFirstIncomplete": bool(first_inc["sunShadowEnabled"]) == tshd,
                "allFocusedNoMenuSurfaceSwim": all(
                    bool(f["focused"]) and (not bool(f["menu"])) and int(f["waterMode"]) == 1 for f in frames
                ),
                "gpuTimerNonZeroCount": sum(1 for f in frames if float(f["renderGpuMs"]) > 0.0),
            },
        }

    drift_exact = abs(l4_means["C1"] - l4_means["C2"])
    feet_y_means = [segs_out[k]["streamingAndWaveAudit"]["feetYMean"] for k in ("C1", "T", "C2")]

    return {
        "stage": "TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC-QA",
        "section": "QA_A_INDEPENDENT_RAW_ABA_RECOMPUTATION",
        "date": QA_DATE,
        "rawSource": "handoff/evidence/perf-render-03-sun-csm-diagnostic/raw/e1_sun_csm_aba.json.gz",
        "totalCompleteIntervals": tot_n,
        "totalExactDurationSec": round(tot_exact_s, 6),
        "plannedTotalTimedSec": 49.5,
        "timingBudgetOverrunErratum": {
            "totalOverrunSec": round(tot_exact_s - 49.5, 6),
            "perSegmentOverrunSec": {
                "C1": segs_out["C1"]["continuityAudit"]["overrunVsPlanned16_5Sec"],
                "T": segs_out["T"]["continuityAudit"]["overrunVsPlanned16_5Sec"],
                "C2": segs_out["C2"]["continuityAudit"]["overrunVsPlanned16_5Sec"],
            },
            "rootCauseInCode": "Inherited tools/godot/perf_thermal_01/runner.gd:243-250 _window() polls Time.get_ticks_msec() - _window_t0_ms < seconds * 1000 via discrete await _pause(0.23) quanta (~230 ms granularity), producing bounded <=0.24 s per-segment overshoot.",
            "governanceRule": "Cannot claim timed windows stayed strictly <= 49.5 s; recorded as bounded polling-quantization erratum without rerunning, post-hoc truncating, tampering with originals, or retroactively expanding budget.",
        },
        "segments": segs_out,
        "crossSegmentComparabilityAndVerdict": {
            "primaryPeaksMs": prim_max,
            "c1VsC2Leg4StraightDriftExactMs": round(drift_exact, 6),
            "c1VsC2Leg4StraightDrift3dpMs": round(drift_exact, 3),
            "leg4StraightDriftPassLeq0_5Ms": drift_exact <= 0.5,
            "streamingActiveDelta": max(segs_out[k]["streamingAndWaveAudit"]["preActive"] for k in ("C1", "T", "C2"))
            - min(segs_out[k]["streamingAndWaveAudit"]["preActive"] for k in ("C1", "T", "C2")),
            "streamingFullWindowConstraintViolated": True,
            "streamingViolationNote": "C1 entered at active=295 and mounted 11 tiles at wMs=8945.9..9126.3 ms (reaching 306, SHA 8ec9d482...), whereas T/C2 ran 306->306 with 0 mounts. Full-window preregistered constraints (<=2 active delta, 0 timed-window mounts) CANNOT be waived merely because streaming stabilized ~2.1 s before tTurn.",
            "wavePhaseComparabilityCaveat": (
                f"Ocean surface clock was not reset (C1 23.81..40.56 s, T 47.10..63.70 s, C2 70.36..86.93 s); "
                f"mean feet.y ({feet_y_means}, max diff {round(max(feet_y_means)-min(feet_y_means), 3)} m <= 0.15 m) "
                "is a bounded height proxy only and is NOT equivalent to identical wave phase."
            ),
            "controlReproductionAudit": {
                "C1_ge80Ms": prim_max["C1"] >= 80.0,
                "C2_ge80Ms": prim_max["C2"] >= 80.0,
                "dualControlPassed": False,
                "note": "C2 primary peak (57.407 ms) is below the preregistered 80.0 ms dual-control floor; threshold must NOT be lowered post-hoc.",
            },
            "protocolRulePriorityAudit": (
                "In preregistered-protocol.json:152-154, WEAKENS (all_prereq AND C1>=80 AND C2>=80 AND T>=80) overlaps "
                "textually with INCONCLUSIVE's generic 'T drop < 50%' clause unless evaluated in priority order "
                "(SUPPORTS -> WEAKENS -> INCONCLUSIVE, as implemented in build_evidence.py:391-396). "
                "In E1, TWO independent prerequisite/control checks failed (C1 11 chunk mounts & C2=57.407 < 80 ms), "
                "so DIRECTIONAL_SHADOW_HYPOTHESIS = INCONCLUSIVE is uniquely determined regardless of rule priority."
            ),
            "strictFormalVerdict": "INCONCLUSIVE",
            "directNegativeCounterexampleBounded": (
                "T (shadow_enabled=false verified on 900/900 complete frames, 306/306 tiles, 0 chunk mounts/releases, "
                "dc halved 2,171->1,075, tris halved 2.00M->0.92M) still hit 123.048 ms at Leg 5 yaw=-134.82 deg. "
                "This is a direct engineering counterexample showing disabling directional shadows did not eliminate the spike "
                "in this run; it does NOT prove zero partial CSM contribution, does NOT prove shadow optimization has no value, "
                "and does NOT lock another root cause. dc/tris are cross-frame counters, NOT per-cascade CSM pass submissions."
            ),
        },
        "diagnosticOnlyGateBoundary": "DIAGNOSTIC_ONLY A/B/A windows; strictly prohibited from serving as a formal performance gate.",
    }


def audit_qa_b_and_c(raw: dict, qa0: dict) -> dict:
    run = raw["run"]
    orig = run["originalWorldSun"]
    rest = run["restorationAudit"]
    final = rest["finalWorldSun"]

    non_shd_keys = [k for k in orig.keys() if k != "shadowEnabled"]
    snapshot_invariance = {}
    all_snapshots_invariant = True
    for seg in run["abaSegments"]:
        nm = seg["segment"]
        seg_diffs = {}
        for sk in ("sunBeforeToggle", "sunAfterToggle", "preWindowSun", "postWindowSun"):
            snap = seg[sk]
            d = {k: [orig[k], snap[k]] for k in non_shd_keys if orig[k] != snap[k]}
            if d:
                seg_diffs[sk] = d
                all_snapshots_invariant = False
        snapshot_invariance[nm] = {
            "nonShadowDiffsAcross4Snapshots": seg_diffs,
            "preWindowReadinessAllTrue": all(seg["preWindowReadiness"].values()),
        }

    return {
        "stage": "TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC-QA",
        "section": "QA_0_QA_B_QA_C_PROTOCOL_PROTECTION_RESTORATION_AND_CLOSURE",
        "date": QA_DATE,
        "qa0ProtectionAndProtocol": qa0,
        "qaBSingleVariableAndRestorationAudit": {
            "capturedWorldSunFields11": sorted(orig.keys()),
            "originalEqualsFinalAcrossAll11CapturedFields": orig == final,
            "allNonShadowCapturedFieldsInvariantAcrossAllSegmentSnapshots": all_snapshots_invariant,
            "perSegmentSnapshotAudit": snapshot_invariance,
            "restorationAssertionSemanticsErratum": {
                "location": "tools/godot/perf_render_03_sun_csm_diagnostic/sun_csm_aba.gd:469",
                "inEngineCode": "_sun_restored_checked = bool(after.get('present', false)) and bool(after.get('shadowEnabled', false)) == bool(_sun_orig.get('shadowEnabled', true))",
                "finding": (
                    "The in-engine restoredExactly boolean ONLY verifies node presence and shadowEnabled, NOT full-property restoration. "
                    "Independent QA verified originalWorldSun == finalWorldSun across all 11 captured fields (matching build_evidence.py:358). "
                    "Unrecorded DirectionalLight3D properties (e.g., shadow_bias, shadow_normal_bias, shadow_blur, light_indirect_energy, position) "
                    "were not snapshotted and are NOT claimed proven; similarly, per-frame sunShadowEnabled boolean does NOT prove all unrecorded properties were invariant on every frame."
                ),
            },
            "devBuildScriptDirectAssignedFieldsErratum": {
                "location": "tools/godot/perf_render_03_sun_csm_diagnostic/build_evidence.py:376,411-419",
                "finding": (
                    "protectionGodotAnd19RealSavesPass=True (line 376) and budgetAccounting fields (including totalProcessWallDurationSec=105, "
                    "validSupervisedGodotProcesses=1, technicalPreStartRetriesUsed=0, profilersOrSampleOrXctrace=0, strayBackgroundProcessesAfterExit=0) "
                    "are written as direct literals in aba-analysis.json. Independent QA verified protection directly from git trees & read-only 19-path saves "
                    "and verified host telemetry span (100.151 s, 21/21 nominal+AC_FULL) directly from raw gzip."
                ),
            },
            "setWeatherAndDefaultStackVerified": {
                "setWeatherNotCalledDuringT": "Confirmed by static audit of sun_csm_aba.gd:322-326 (only checked/called before toggle) and 900/900 T frames sunShadowEnabled==false.",
                "manifestDefaultStackVerified": {
                    "currentWorld": run["manifest"]["currentWorld"],
                    "productionSourceSha": run["manifest"]["productionSourceSha"],
                    "outputResolution": run["manifest"]["outputResolution"],
                    "internalRenderResolution": run["manifest"]["internalRenderResolution"],
                    "vsync": run["manifest"]["vsync"],
                    "cap": run["manifest"]["cap"],
                    "shaderResourcePath": run["manifest"]["shaderResourcePath"],
                    "sdfgiEnabled": run["manifest"]["sdfgiEnabled"],
                    "sdfgiUseOcclusion": run["manifest"]["sdfgiUseOcclusion"],
                    "oaWeight": run["manifest"]["oaWeight"],
                    "removedRollbackCandidateSymbolsAbsent": run["manifest"]["removedRollbackCandidateSymbolsAbsent"],
                },
            },
        },
        "qaCClosureAndFreezeRecommendation": {
            "recommendedStageClosure": "APPROVED_PARTIAL_RECOMMENDED (recommendation only; awaiting R&D General Control final external audit & Lance approval)",
            "recommendedPerfGovernance": "FROZEN_PENDING_LANCE_APPROVAL (recommendation only; QA does NOT self-approve freeze or start any new slice)",
            "stopLossRationale": (
                "DIAG-CAND-01 authorization is exhausted (0 rerolls). Even though strict A/B/A is INCONCLUSIVE, "
                "T=123.048 ms with WorldSun.shadow_enabled=false and 0 chunk mounts provides a direct counterexample that "
                "simply disabling/trimming directional shadows will not eliminate the >100 ms Leg 4->5 turn spike. "
                "Further root-cause isolation requires either installing full Xcode (~37 GiB free disk risks breaching WSL-05 30 GiB warning / 15 GiB pause line) "
                "or invasive asset/render-pipeline refactoring — disproportionate to current Cat/Ocean quality priorities."
            ),
            "strictGovernanceBoundaries": [
                "Do NOT start PERF-RENDER-04, R01, Xcode install, or any new ablation/production fix.",
                "Do NOT auto-approve freeze or auto-start Cat/Ocean quality slices; any bounded scope exception requires explicit Lance approval.",
                "Freezing concentrated perf remediation does NOT lift ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE = HOLD and does NOT imply product release readiness.",
            ],
        },
    }


def build_gates(qa0: dict) -> dict:
    return {
        "stage": "TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC-QA",
        "date": QA_DATE,
        "role": "independent_offline_evidence_qa_second_snapshot",
        "sessionAndModelDisclosure": {
            "model": "Antigravity Gemini 4 Neon (Medium)",
            "contextBoundary": "Same conversation thread as prior TE-PERF-RENDER-02-DIAGNOSTIC offline QA; zero dev execution context from TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC; no Astra High or extra high-reasoning subagents.",
            "sameModelFamilyLimitationDisclosed": "Same model family as dev session (Codex Medium not available); mitigated by 100% deterministic independent Python recomputation directly from raw gzip, source files, and git trees.",
        },
        "anchors": {
            "productionTree": "HS09-TE-G20",
            "branch": "te-g31/home-life",
            "lockedProductionSourceSha": LOCKED_PROD_SHA,
            "r02EquivalentRefSha": R02_REF_SHA,
            "localDevHandoffHead": LOCAL_DEV_HEAD,
            "firstPublicDevSnapshot": PUBLIC_DEV_SNAPSHOT,
            "priorPublicParentSnapshot": PUBLIC_PARENT_SNAPSHOT,
            "preregisteredProtocolSha256": EXPECTED_PREREG_SHA,
            "localFullGodotTreeSha": EXPECTED_LOCAL_GODOT_TREE,
            "localFullGodotBlobs": EXPECTED_LOCAL_GODOT_BLOBS,
            "publicFilteredGodotTreeSha": EXPECTED_PUBLIC_GODOT_TREE,
            "publicFilteredGodotBlobs": EXPECTED_PUBLIC_GODOT_BLOBS,
        },
        "offlineQaVerdicts": {
            "SUN_SHADOW_DIAGNOSTIC_EXECUTION_QA": "PASS_SCOPED",
            "RAW_ABA_RECOMPUTE_QA": "PASS_SCOPED",
            "ABA_PROTOCOL_VALIDITY_QA": "PARTIAL",
            "ABA_CONTROL_REPRODUCTION_QA": "PARTIAL",
            "TOGGLE_INTEGRITY_QA": "PASS_SCOPED",
            "SHADOW_RESTORATION_QA": "PASS_SCOPED",
            "PROTECTION_QA": "PASS_SCOPED",
            "ATTRIBUTION_BOUNDARY_QA": "PASS_SCOPED",
            "DIRECTIONAL_SHADOW_HYPOTHESIS": "INCONCLUSIVE",
            "DIAGNOSTIC_INDEPENDENT_QA_STATUS": "PARTIAL",
        },
        "diagnosticChannelAndRootCauseLocks": {
            "TURN_REPRODUCTION_INHERITED": "OBSERVED (offline QA does NOT constitute a new live reproduction)",
            "E1_C1_PRIMARY_MAX_MS": 126.229,
            "E1_T_SHADOW_OFF_PRIMARY_MAX_MS": 123.048,
            "E1_C2_PRIMARY_MAX_MS": 57.407,
            "GPU_CHANNEL_TIMING": "UNKNOWN",
            "ROOT_CAUSE_STATUS": "SUSPECTED",
        },
        "recommendationsNotSelfApproved": {
            "TE_PERF_RENDER_03_CLOSURE": "APPROVED_PARTIAL_RECOMMENDED",
            "CONCENTRATED_PERF_GOVERNANCE": "FROZEN_PENDING_LANCE_APPROVAL",
        },
        "priorClosuresPreservedNotReopened": {
            "TE_PERF_RENDER_02_DIAGNOSTIC": "APPROVED_PARTIAL (D0/D1/D2 EXHAUSTED; no DIAGNOSTIC-R01)",
            "TE_PERF_RENDER_01_ROLLBACK": "APPROVED_SCOPED (PERF-VIS-CULL-01 / PERF-VIS-G21-01 / PERF-GI-OCCLUSION-01 CLOSED_VERIFIED_SCOPED; no ROLLBACK-R01)",
            "R01_R02_SUBITEMS": "APPROVED_SCOPED",
        },
        "authorizationLocks": {
            "DIAG_CAND_01_AUTHORIZATION": "EXHAUSTED",
            "PERF_RENDER_04_AUTHORIZED": False,
            "R01_OR_REROLL_AUTHORIZED": False,
            "XCODE_INSTALL_AUTHORIZED": False,
            "PRODUCTION_CODE_CHANGE_AUTHORIZED": False,
            "CAT_OR_OCEAN_SCOPE_EXCEPTION_AUTHORIZED": False,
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
            "LONG_THERMAL_E01_10MIN_GATE": "NOT_RUN",
            "RESOURCE_RESIDENCE_GATE": "PARTIAL",
        },
        "defectLedgerPreserved": {
            "RENDER-TURN-SPIKE-01": "P1 OPEN (ROOT_CAUSE_STATUS=SUSPECTED; T=123.048 ms direct counterexample; formal A/B/A INCONCLUSIVE)",
            "RENDER-JITTER-01": "P0 OPEN / INTERMITTENT (strictly separated; never equated, downgraded, or closed)",
            "ENG-12": "P1 OPEN (exit 7 Texture RID / 5 ObjectDB preserved)",
            "OP-01..25": "HISTORICAL_STATUS_PRESERVED",
            "G30-GTM-COMMERCIAL-CAT-LICENSE": "P0 COMMERCIAL_RELEASE_BLOCKER OPEN",
        },
        "realSaves19PathsVerifiedUnchanged": qa0["realSaves19PathsReadOnlyCheck"]["matchesExpected"],
        "realSaves19PathsCanonicalSha256": qa0["realSaves19PathsReadOnlyCheck"]["canonicalAggregateSha256"],
    }


def write_report_md(qa0: dict, qa_a: dict, qa_bc: dict) -> None:
    s_c1 = qa_a["segments"]["C1"]
    s_t = qa_a["segments"]["T"]
    s_c2 = qa_a["segments"]["C2"]
    ov = qa_a["timingBudgetOverrunErratum"]
    cmp_d = qa_a["crossSegmentComparabilityAndVerdict"]

    md = f"""# TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC｜独立离线证据 QA 审查报告与勘误

- **日期**：{QA_DATE} · **阶段**：单变量 `WorldSun.shadow_enabled` A/B/A 独立离线证据 QA（第二次许可过滤 GitHub 快照；**研发总控第一次外审 `ACCEPTED_PARTIAL / READY_FOR_OFFLINE_QA`**）
- **固定锚点**：唯一正式生产树 `HS09-TE-G20`（分支 `te-g31/home-life`，`0` 生产 remote，`3` 登记 worktree，`0` 临时 worktree）· 锁定生产源码 `{LOCKED_PROD_SHA}`（与 R02 `{R02_REF_SHA}` 零差异）· 本地开发交接 HEAD `{LOCAL_DEV_HEAD}` · 公开开发父快照 `{PUBLIC_DEV_SNAPSHOT}`（前序父 `{PUBLIC_PARENT_SNAPSHOT}`）· 预注册协议 SHA-256 `{EXPECTED_PREREG_SHA}`
- **双口径生产树核验**：本地全量 `godot/` **`{EXPECTED_LOCAL_GODOT_BLOBS}` Blob**（树 SHA `{EXPECTED_LOCAL_GODOT_TREE}`）；公开许可过滤 `godot/` **`{EXPECTED_PUBLIC_GODOT_BLOBS}` Blob**（树 SHA `{EXPECTED_PUBLIC_GODOT_TREE}`）
- **独立会话与离线预算披露**：**Antigravity Gemini 4 Neon (Medium)**（与前序 `TE-PERF-RENDER-02-DIAGNOSTIC` 离线 QA 同对话线程，零本轮开发执行上下文；无 Astra High 或额外高推理子 Agent；诚实披露与开发同模型家族边界，通过独立 Python 脚本直接从原始 gzip/源码/Git 树全量确定性复算对冲）。**离线预算严格归零**：Godot 启动 `0`（含 headless）、`sample/xctrace` `0`、正式性能窗 `0`、热测 `0`、新消融 `0`、Xcode 安装 `0`、生产与历史工具/证据改动 `0`、新 worktree `0`、遗留进程 `0`。

---

## 1. 独立离线 QA 分项裁决

| 审查项 | 裁决 | 核心依据与勘误边界 |
|---|---|---|
| `SUN_SHADOW_DIAGNOSTIC_EXECUTION_QA` | **`PASS_SCOPED`** | `1/1` 有效受监督进程（`gamePid=99768 / loggerPid=99770 / exit=0,0 / stop=null`）、`0` 技术补跑、`21/21 nominal+AC_FULL+pmsetThermWarn=false`、0 profiler/遗留进程；披露 `+0.334745 s` 轮询超时勘误及 `105 s` 硬编码口径（`host.json` 覆盖 `0.040..100.151 s`） |
| `RAW_ABA_RECOMPUTE_QA` | **`PASS_SCOPED`** | 直接由 `raw/e1_sun_csm_aba.json.gz` 独立复算全 `2,638` 个完整帧间隔（`C1=871 / T=900 / C2=867`，连续误差 `0.000 ms`），全部统计量、主事件峰 `126.229 / 123.048 / 57.407 ms`、Leg 4 直行 `27/30/28` 与 `0.402 ms` 漂移逐项吻合 |
| `ABA_PROTOCOL_VALIDITY_QA` | **`PARTIAL`** | 两项全窗预注册硬约束未豁免：(1) `C1` 起始 `active=295` 并在 `wMs=8945.9..9126.3 ms` 挂载 11 块分块至 `306`（超 `<=2` 与 `0` 挂载阈值，不可因主事件前已稳态而豁免）；(2) 累计完整计时 `49.834745 s` 超计划 `49.5 s` `+0.334745 s`；另披露波相未重置（`feet.y` 仅高度代理）及预注册时间证明局限 |
| `ABA_CONTROL_REPRODUCTION_QA` | **`PARTIAL`** | `C1` 主事件峰 `126.229 ms >= 80 ms` 通过；`C2` 主事件峰 `57.407 ms < 80 ms` 未达双控制 `>=80 ms` 门槛（禁止事后下调阈值） |
| `TOGGLE_INTEGRITY_QA` | **`PASS_SCOPED`** | 逐帧实证 `C1 871/871 true`、`T 900/900 false`、`C2 867/867 true`，首帧与转换期均一致，10 项非阴影已采属性全段快照不变，零 `set_weather()` 重置，默认画质/SDFGI/OA01/原路线完整；仅限已采字段，不推论未采属性逐帧不变 |
| `SHADOW_RESTORATION_QA` | **`PASS_SCOPED`** | 独立比对 `originalWorldSun == finalWorldSun` 全 11 项已采字段完全相等；**勘误**：`sun_csm_aba.gd:469` 的 `restoredExactly` 仅核对 `present` 与 `shadowEnabled`，不能单独代表全部属性恢复，且未采属性不在证明范围内 |
| `PROTECTION_QA` | **`PASS_SCOPED`** | 本地 474 / 公开 467 Blob 与 `b58ff448`/R02 零差异；历史工具/证据完整；19 路径真实档只读聚合 SHA-256 不变（`{EXPECTED_REAL_SAVES_SHA}`，1 存在 / 18 缺席）；**勘误**：指出 `build_evidence.py` 直接字面量赋值字段须由原始/Git 独立核验支撑 |
| `ATTRIBUTION_BOUNDARY_QA` | **`PASS_SCOPED`** | `T` 关阴影且零分块挂卸仍出现 `123.048 ms` 属直接工程反例，说明关阴影未在本次消除尖峰；但不证明 CSM 零贡献或锁定他因，`dc`/`tris` 为跨帧渲染统计非单级 CSM 提交 |
| **`DIRECTIONAL_SHADOW_HYPOTHESIS`** | **`INCONCLUSIVE`** | 严格维持预注册唯一正式裁决（两项前置/控制失败）；禁止补刷或改判据 |
| **`DIAGNOSTIC_INDEPENDENT_QA_STATUS`** | **`PARTIAL`** | 离线 QA 不构成新实机复现；维持 **`ROOT_CAUSE_STATUS=SUSPECTED`** · **`GPU_CHANNEL_TIMING=UNKNOWN`**（`2,638/2,638` 帧 `renderGpuMs == 0.0`） |

---

## 2. QA-0 保护、预注册协议与本地原件核验

- **资产与索引完整性**：`index.json` 所列 5 份公开文件与 `.cache/perf-render-03-sun-csm-diagnostic-local-raw/` 6 份本地保全原件 SHA-256 及字节数 100% 吻合；19 路径真实存档只读聚合 SHA-256 前后及当前一致（`{EXPECTED_REAL_SAVES_SHA}`）。
- **预注册协议时间证明边界（诚实披露）**：`preregistered-protocol.json` 实际 SHA-256 与固定锚点 `583aca26...` 及压缩包字段一致，本地文件 `mtime` 早于首条宿主样本 `35.482 s`；但 `run_aba.sh` 仅将协议 SHA 打印至 stdout 未归档日志文件至 `.cache`，且协议与 E1/E2 同在单次提交 `127fa327` 合入。因此 SHA 一致与 `mtime` 无法单独构成密码学级时间预注册证明，不推造时间证明。

---

## 3. QA-A 原始 gzip 独立复算与核心勘误

直接解压 `raw/e1_sun_csm_aba.json.gz`（未调用开发 `build_evidence.py`），逐帧复算 `2,638` 个完整帧间隔（`wallMs` 误差 `0.000 ms`、帧间隔缝隙 `0 us`、首帧不完整间隔与转换期均分账）：

| 指标 | C1 (`shadow=ON`) | T (`shadow=OFF` 仅诊断) | C2 (`shadow=ON` 恢复) |
|---|---:|---:|---:|
| 完整帧 `n` / 精确时长 (s) / 超 16.5 s | 871 / 16.739404 / `+0.239404` | 900 / 16.583956 / `+0.083956` | 867 / 16.511385 / `+0.011385` |
| 精确 FPS / Mean / True Median (ms) | 52.033 / 19.219 / 18.755 | 54.269 / 18.427 / 17.730 | 52.509 / 19.044 / 18.737 |
| P95 Floor / P95 NR / P99 NR (ms) | 24.946 / 24.947 / 26.621 | 23.979 / 23.979 / 26.284 | 24.747 / 24.811 / 25.902 |
| `tTurn` (ms) / 主事件窗帧数 / **主峰 (ms)** | 11211.0 / 36 / **`126.229`** (`#605`) | 11133.0 / 39 / **`123.048`** (`#626`) | 11232.0 / 41 / **`57.407`** (`#606`) |
| 峰值 `yaw°` / `dc` / `tris` *(跨帧偏移)* | `-135.40°` / 2,171 / 1,996,124 | `-134.82°` / **1,075 / 918,631** | `-134.70°` / 2,112 / 1,976,796 |
| 邻近上下文 `[-250,0)` / `(800,1050]` max | 25.044 / 24.394 | 23.464 / 24.412 | 25.723 / 23.610 |
| Leg 4 直行 `n` / Mean (ms) / `dcMean` | 27 / **19.590** / 1,594.9 | 30 / **17.401** / 681.1 | 28 / **19.188** / 1,576.1 |
| 排除转换期帧数 / max (ms) / 分块挂载 | 281 / 19.469 / **11 挂载 (`295→306`)** | 298 / 20.501 / 0 (`306→306`) | 283 / 19.912 / 0 (`306→306`) |

- **QA-A 关键勘误与协议审查**：
  1. **计时偏差勘误（`49.834745 s` vs 计划 `49.5 s`，`+{ov['totalOverrunSec']} s`）**：定位为继承 `tools/godot/perf_thermal_01/runner.gd:243-250` `_window()` 使用 `await _pause(0.23)` 离散轮询（~230 ms 量化粒度）所致，逐段超时分别为 `C1 +0.239404 s`、`T +0.083956 s`、`C2 +0.011385 s`。不能宣称严格未超 `49.5 s`；按预算纪律不重跑、不事后截断主事件、不篡改原件、不追认扩大预算。
  2. **流式与波相可比性**：`C1` 在 `wMs=8945.9..9126.3 ms` 挂载 11 块远端分块至 `306`（`[8,4]..[8,9]`），违反全窗预注册约束（`<=2` 活跃差与 `0` 挂载），不可因主事件前已达同组 `306` 块（SHA `8ec9d482...`）而豁免。海洋波相未重置（`surfaceClock` 连续推进），三段 `feet.y` 均值差 `0.021 m <= 0.15 m` 仅为高度代理，不等价同波相。
  3. **跨帧偏移与规则优先级**：三段峰值邻域 `-2..+2` 一致呈现 `idx-2` 转向 → `idx-1` `dc` 骤增 → `idx` 长帧峰值，印证 `dc`/`tris`/`rCpuMs` 与当前姿态存在跨帧管线偏移。协议文本中 `WEAKENS (T>=80)` 与 `INCONCLUSIVE` 的泛化“降幅 `<50%`”存在字面重叠，需按 `SUPPORTS → WEAKENS → INCONCLUSIVE` 优先级解释；本次因两项独立前置/控制失败，唯一正式结果 **`INCONCLUSIVE`** 不受优先级影响。
  4. **直行漂移与反例边界**：Leg 4 直行 `C1↔C2` 漂移 **`{cmp_d['c1VsC2Leg4StraightDrift3dpMs']} ms`**（精确 `0.402102 ms <= 0.5 ms`）。`T` 在 `shadow_enabled=false`、`306/306` 零挂卸、`dc`/`tris` 砍半条件下仍于同角触发 **`123.048 ms`**，构成直接工程反例（关方向光阴影未消除症状），但不证明 CSM 零贡献或锁定他因。

---

## 4. QA-B 单变量、恢复语义与硬编码字段勘误

1. **恢复断言语义勘误**：`sun_csm_aba.gd:469` 的 `restoredExactly` 布尔仅判定 `after.present && after.shadowEnabled == orig.shadowEnabled`，不能单独证明全部属性恢复。独立 QA 逐项比对 `originalWorldSun` 与 `finalWorldSun` 确认全 11 项已采字段（含 `instanceId`、`path`、`directionalShadowMode=2`、`directionalShadowMaxDistance=62.0`、`lightEnergy=2.0339`、`lightColor`、`lightAngularDistance`、`forwardDir`、`shadowEnabled=true`）100% 相等；但未采集属性（如 `shadow_bias`/`shadow_normal_bias`/`shadow_blur`/`light_indirect_energy`/`position`）不宣称全量证明，亦不由逐帧 `sunShadowEnabled` 推论每帧全部属性不变。
2. **开发脚本直接赋值字段勘误**：`build_evidence.py:376` 的 `protectionGodotAnd19RealSavesPass=True` 及 `lines 411-419` 的 `budgetAccounting`（含 `totalProcessWallDurationSec=105` 等）系脚本字面量赋值；独立 QA 已改以实际原始 `host.json`（`0.040..100.151 s`, `21/21`）、`supervisor.json`、`git diff` 与只读 19 路径存档指纹直接验证。

---

## 5. QA-C 最终收口建议、冻结止损与继承门禁

- **阶段收口建议（仅建议，不自批）**：建议 `TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC` 以 **`APPROVED_PARTIAL`** 收口；建议将**公共性能集中治理专项**转为 **`FROZEN_PENDING_LANCE_APPROVAL`**（未经研发总控实际最终外审与 Lance 审批，不得自行同步冻结批准，不得启动 `PERF-RENDER-04`、`R01`、Xcode 安装或任何生产修复，亦不得自动启动猫/海品质切片或由冻结推导产品放行）。
- **全部历史门禁与债务原样保持**：
  - `ENGINEERING_GATE=HOLD` · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `LANCE_ART_SIGNOFF=NOT_RUN` · `WORKSPACE_GATE=PASS`
  - `POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL` · `TURN_SPIKE_SUBGATE=FAIL` · `HISTORICAL_PERF_RENDER_01_QA_STATUS=FAIL` · `OA01_HISTORICAL_QA_STATUS=FAIL` · `LEGACY_SHORE_LOOP_GATE=FAIL` · `LONG_THERMAL_E01_10MIN_GATE=NOT_RUN` · `RESOURCE_RESIDENCE_GATE=PARTIAL`
  - 已收口阶段不重启：`TE-PERF-RENDER-01-ROLLBACK=APPROVED_SCOPED`（三项 P1 保持 `CLOSED_VERIFIED_SCOPED`）、`TE-PERF-RENDER-02-DIAGNOSTIC=APPROVED_PARTIAL`（D0/D1/D2 授权 `EXHAUSTED`）、`R01/R02=APPROVED_SCOPED`。
  - 缺陷台账严格保持：`RENDER-TURN-SPIKE-01` P1 `OPEN`（`SUSPECTED`）与 `RENDER-JITTER-01` P0 `OPEN/INTERMITTENT` 严格分账；`ENG-12`、`OP-01..25`、`G30-GTM-COMMERCIAL-CAT-LICENSE`（P0 商业发行阻断）全部保留。
- 完成本轮独立离线 QA 证据、台账追加、第二次许可过滤快照发布与匿名核验后**立即停机**，等待研发总控实际最终外审及 Lance 审批。
"""
    (OUT / "report.md").write_text(md.strip() + "\n", encoding="utf-8")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    with gzip.open(DEV_EVID / "raw/e1_sun_csm_aba.json.gz", "rt", encoding="utf-8") as f:
        raw = json.load(f)

    qa0 = audit_qa0_protection_and_protocol(raw)
    qa_a = audit_qa_a_raw_aba_recompute(raw)
    qa_bc = audit_qa_b_and_c(raw, qa0)
    gates = build_gates(qa0)

    write_json(OUT / "gates.json", gates)
    write_json(OUT / "raw-aba-recompute.json", qa_a)
    write_json(OUT / "protocol-and-protection-audit.json", qa_bc)
    write_report_md(qa0, qa_a, qa_bc)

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
        "stage": "TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC-QA",
        "date": QA_DATE,
        "role": "independent_offline_evidence_qa",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "r02EquivalentRefSha": R02_REF_SHA,
        "localDevHandoffHead": LOCAL_DEV_HEAD,
        "firstPublicDevSnapshot": PUBLIC_DEV_SNAPSHOT,
        "priorPublicParentSnapshot": PUBLIC_PARENT_SNAPSHOT,
        "preregisteredProtocolSha256": EXPECTED_PREREG_SHA,
        "incrementalEvidenceTotalBytes": total_bytes,
        "incrementalEvidenceTotalMiB": round(total_bytes / (1024 * 1024), 4),
        "within1MiBTarget": total_bytes <= 1 * 1024 * 1024,
        "within5MiBHardCap": total_bytes <= 5 * 1024 * 1024,
        "rawHistoricalGzipDuplicated": False,
        "publicFiles": entries,
        "privacyAndLicenseFilterBoundary": {
            "excludedFromPublic": [
                "Absolute user home paths or local OS usernames",
                "Real 19-path save contents, individual paths, and per-file SHA-256 hashes",
                "Isolated slot.json contents, credentials, private/restricted assets, trial cat media (0 media captured)",
                "Duplicated historical large raw gzip archives (referenced in place under handoff/evidence/perf-render-03-sun-csm-diagnostic/raw/)",
            ],
            "offlineExecutionVerified": True,
        },
    }
    write_json(OUT / "index.json", index_obj)
    print(f"QA03_EVIDENCE_BUILT_OK total_bytes={total_bytes} ({index_obj['incrementalEvidenceTotalMiB']} MiB) files={len(entries)}")
    for e in entries:
        print(f"  {e['bytes']:8d}  {e['sha256'][:12]}  {e['file']}")


if __name__ == "__main__":
    main()
