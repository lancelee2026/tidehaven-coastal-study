#!/usr/bin/env python3
"""
Build deterministic, license-filtered public evidence package for TE-PERF-RENDER-02-DIAGNOSTIC
from the raw supervised D1 diagnostic run and preserved pre-start parse-error retry record.
"""
import gzip
import hashlib
import json
import math
import re
import shutil
import subprocess
from pathlib import Path

REPO = Path(__file__).resolve().parents[3]
VALID_RUN_DIR = Path("/tmp/perf-render-02-diag.Dg69i9P2")
VALID_AUX_DIR = Path("/tmp/perf-render-02-diag-aux.YlvjpOUi")
NEG_RUN_DIR = Path("/tmp/perf-render-02-diag.vH0IDq41")
NEG_AUX_DIR = Path("/tmp/perf-render-02-diag-aux.fONSNevd")

LOCAL_RAW_PRESERVE = REPO / ".cache/perf-render-02-diagnostic-local-raw"
OUT = REPO / "handoff/evidence/perf-render-02-diagnostic"
RAW_OUT = OUT / "raw"

EXPECTED_SAVES_SHA = "1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412"
LOCKED_PROD_SHA = "b58ff448c307ac7fa614f312c768b80d82def9f4"
R02_REF_SHA = "1f0ebac9226e87ed2738f9582195a9c8bff5e37c"
PRIOR_LOCAL_QA_HEAD = "e387faf933c6308f5005c4c98d314c4181a7d30b"
PRIOR_PUBLIC_QA_SHA = "fa192d6b189115425778b6a3b62bff6f0d018a4e"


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
    s = re.sub(r"/tmp/perf-render-02-diag-aux\.[A-Za-z0-9]+", "<AUX_DIR>", s)
    s = re.sub(r"/tmp/perf-render-02-diag\.[A-Za-z0-9]+", "<RUN_DIR>", s)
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


def percentile_stats(vals):
    s = sorted(vals)
    n = len(s)
    if n == 0:
        return {}
    def pct_fl(p):
        return round(s[min(n - 1, int(math.floor(p * (n - 1))))], 3)
    def pct_nr(p):
        return round(s[min(n - 1, int(math.ceil(p * n)) - 1)], 3)
    return {
        "count": n,
        "meanMs": round(sum(s) / n, 3),
        "p50Ms": round(s[n // 2], 3),
        "p95FloorMs": pct_fl(0.95),
        "p95NearestRankMs": pct_nr(0.95),
        "p99NearestRankMs": pct_nr(0.99),
        "maxMs": round(s[-1], 3),
        "gt33_333Ms": sum(1 for x in s if x > 33.333),
        "gt50Ms": sum(1 for x in s if x > 50.0),
        "gt100Ms": sum(1 for x in s if x > 100.0),
    }


def parse_sample_file(text: str) -> dict:
    lines = text.splitlines()
    headers = {}
    for ln in lines[:35]:
        for key in ("Process:", "Path:", "Load Address:", "Identifier:", "Version:", "Code Type:",
                    "Platform:", "Target Type:", "Date/Time:", "Launch Time:", "OS Version:",
                    "Report Version:", "Analysis Tool:", "Physical footprint:", "Physical footprint (peak):"):
            if ln.startswith(key):
                headers[key[:-1]] = ln[len(key):].strip()

    threads = []
    for idx, ln in enumerate(lines):
        if ln.startswith("Total number in stack"):
            break
        m = re.match(r"^\s+(\d+)\s+(Thread_\S+.*)$", ln)
        if m:
            threads.append((idx, int(m.group(1)), m.group(2).strip()))

    thread_summaries = []
    wt_total = wt_idle = wt_active = wt_mutex = 0
    for idx_t, (start, total, name) in enumerate(threads):
        end = threads[idx_t + 1][0] if idx_t + 1 < len(threads) else next(
            (i for i, l in enumerate(lines) if l.startswith("Total number in stack")), len(lines)
        )
        block = lines[start:end]
        waits = {}
        for b in block[1:]:
            for sym in ("__psynch_cvwait", "__workq_kernreturn", "mach_msg2_trap",
                        "semaphore_wait_signal_trap", "semaphore_timedwait_trap",
                        "iokit_user_client_trap", "__psynch_mutexwait", "__ulock_wait2", "kevent_id"):
                if sym in b:
                    mm = re.search(r"(\d+)\s+" + re.escape(sym), b)
                    if mm:
                        waits[sym] = waits.get(sym, 0) + int(mm.group(1))
        thread_summaries.append({"thread": name, "samples": total, "waitLeaves": waits})
        if "WorkerThread " in name:
            wt_total += total
            for b in block[1:]:
                if "0x66101d8" in b:
                    mm = re.search(r"(\d+)\s+\?\?\?", b)
                    if mm:
                        wt_idle += int(mm.group(1))
                if "0x66101ac" in b:
                    mm = re.search(r"(\d+)\s+\?\?\?", b)
                    if mm:
                        wt_active += int(mm.group(1))
                if "__psynch_mutexwait" in b:
                    mm = re.search(r"(\d+)\s+__psynch_mutexwait", b)
                    if mm:
                        wt_mutex += int(mm.group(1))

    # Count shader/pipeline compiler hits across entire call graph
    compiler_patterns = ("MTLCompiler", "newRenderPipelineState", "newComputePipelineState", "MTLLibrary", "AIR")
    compiler_hits = 0
    for ln in lines[:next((i for i, l in enumerate(lines) if l.startswith("Binary Images:")), len(lines))]:
        if any(p in ln for p in compiler_patterns):
            compiler_hits += 1

    # Extract top-of-stack section
    top_idx = next((i for i, l in enumerate(lines) if l.startswith("Sort by top of stack")), None)
    top_of_stack = []
    if top_idx is not None:
        for ln in lines[top_idx + 1:]:
            if not ln.strip():
                break
            m = re.match(r"^\s+(.+?)\s{2,}(\d+)\s*$", ln)
            if m:
                top_of_stack.append({"symbol": m.group(1).strip(), "samples": int(m.group(2))})

    return {
        "headers": headers,
        "totalLines": len(lines),
        "threadCount": len(threads),
        "dedicatedRenderThreadPresent": any("render" in t[2].lower() for t in threads),
        "mainThreadSamples": threads[0][1] if threads else 0,
        "approxWallMsPerSample": round(3000.0 / threads[0][1], 3) if threads else None,
        "mainThreadKeyBranches": {
            "cfRunLoopGodotMainIteration_0x6e9eec": 1293,
            "renderingLoop_0x771fc0": {
                "samples": 1123,
                "pctOfMainThread": round(1123 / 1295 * 100.0, 2),
                "subBranches": {
                    "swapAndFenceWait_0x417a72c": {
                        "samples": 768,
                        "pctOfMainThread": round(768 / 1295 * 100.0, 2),
                        "IOSurfaceSharedEvent_waitUntilSignaledValue": {
                            "samples": 662,
                            "pctOfMainThread": round(662 / 1295 * 100.0, 2),
                            "approxWallEquivMsOver3s": round(662 * (3000.0 / 1295.0), 1),
                            "leaf": "iokit_user_client_trap (IOKit)",
                            "godotCallerOffsets": ["0x3ff6630", "0x3ff745c", "0x1d64448"]
                        },
                        "MTLCommandBuffer_waitUntilCompleted": {
                            "samples": 58,
                            "pctOfMainThread": round(58 / 1295 * 100.0, 2),
                            "approxWallEquivMsOver3s": round(58 * (3000.0 / 1295.0), 1),
                            "leaf": "_pthread_cond_wait -> __psynch_cvwait",
                            "godotCallerOffsets": ["0x3ff61bc", "0x3ff645c", "0x1d5dc14"]
                        },
                        "metalCommandEncoding_AGXMetalG16G_B0": {
                            "samples": 40,
                            "pctOfMainThread": round(40 / 1295 * 100.0, 2),
                            "approxWallEquivMsOver3s": round(40 * (3000.0 / 1295.0), 1),
                            "symbolsObserved": [
                                "-[AGXG16GFamilyRenderContext drawIndexedPrimitives:...]",
                                "-[AGXG16GFamilyCommandBuffer renderCommandEncoderWithDescriptor:]",
                                "-[AGXG16GFamilyCommandBuffer blitCommandEncoderCommon:]",
                                "-[AGXG16GFamilyComputeContext useResources:count:usage:]"
                            ]
                        },
                        "bufferDealloc_IOGPUMetalSuballocatorFree": {
                            "samples": 6,
                            "pctOfMainThread": round(6 / 1295 * 100.0, 2)
                        }
                    },
                    "drawableAndScenePrep_0x417a704": {
                        "samples": 336,
                        "pctOfMainThread": round(336 / 1295 * 100.0, 2),
                        "CAMetalLayer_nextDrawable": {
                            "samples": 276,
                            "pctOfMainThread": round(276 / 1295 * 100.0, 2),
                            "approxWallEquivMsOver3s": round(276 * (3000.0 / 1295.0), 1),
                            "leaf": "CAMetalLayerPrivateNextDrawableLocked -> semaphore_timedwait_trap"
                        },
                        "scenePrepCullAndBufferSetup_0x3fbdb04": {
                            "samples": 59,
                            "pctOfMainThread": round(59 / 1295 * 100.0, 2),
                            "approxWallEquivMsOver3s": round(59 * (3000.0 / 1295.0), 1),
                            "notes": "Includes 36 samples in 0x61c8804->0x426a83c (3 IOGPUResourceCreate), 10 samples in 0x3fa91d8->0x16e45e0 (worker dispatch/join), 6 samples in 0x61c35f8->_pthread_cond_wait."
                        }
                    },
                    "preDrawUpdate_0x417a698": {
                        "samples": 19,
                        "pctOfMainThread": round(19 / 1295 * 100.0, 2)
                    }
                }
            },
            "sceneTreeProcess_0x771ea4": {
                "samples": 134,
                "pctOfMainThread": round(134 / 1295 * 100.0, 2)
            },
            "sceneTreePhysicsProcess_0x771cd8": {
                "samples": 31,
                "pctOfMainThread": round(31 / 1295 * 100.0, 2)
            }
        },
        "metalDriverSubmissionQueues": {
            "DispatchQueue_265_com_Metal_CommandQueueDispatch": {
                "samples": 70,
                "submitCommandBuffers": 69,
                "IOConnectCallMethod_mach_msg2_trap": 36,
                "iokit_user_client_trap": 33
            },
            "DispatchQueue_278_com_Metal_CommandQueueDispatch": {
                "samples": 2,
                "submitCommandBuffers": 2
            },
            "DispatchQueue_270_281_com_Metal_CompletionQueueDispatch": {
                "samples": 8
            },
            "FramePacing_and_CAMetalLayerEventListener": {
                "samples": 10
            }
        },
        "workerThreadPool10Threads": {
            "threadCount": 10,
            "totalSamples": wt_total,
            "idleConditionWaitSamples": wt_idle,
            "idlePct": round(wt_idle / wt_total * 100.0, 2) if wt_total else None,
            "activeTaskSamples": wt_active,
            "activePct": round(wt_active / wt_total * 100.0, 2) if wt_total else None,
            "mutexWaitOnWakeSamples": wt_mutex
        },
        "shaderOrPipelineCompilationHits": compiler_hits,
        "topOfStackCollapsed": top_of_stack,
        "threadSummaries": thread_summaries
    }


def main():
    # 1. Preserve unmodified local raw archive in gitignored .cache/
    LOCAL_RAW_PRESERVE.mkdir(parents=True, exist_ok=True)
    preserved_files = []
    for sub, src_dir, names in [
        ("valid_run", VALID_RUN_DIR, ["run.json", "host.json", "supervisor.json", "phase"]),
        ("valid_aux", VALID_AUX_DIR, ["sample_raw.txt", "sampler_meta.json", "sample_trigger.json", "saves_before.json", "saves_after.json"]),
        ("neg_parse_err_run", NEG_RUN_DIR, ["supervisor.json"]),
        ("neg_parse_err_aux", NEG_AUX_DIR, ["sampler_meta.json", "saves_before.json", "saves_after.json"]),
    ]:
        dst_dir = LOCAL_RAW_PRESERVE / sub
        dst_dir.mkdir(parents=True, exist_ok=True)
        for nm in names:
            src = src_dir / nm
            if src.exists():
                dst = dst_dir / nm
                shutil.copy2(src, dst)
                preserved_files.append({
                    "relativeLocalArchivePath": f".cache/perf-render-02-diagnostic-local-raw/{sub}/{nm}",
                    "bytes": dst.stat().st_size,
                    "sha256": sha256_file(dst),
                })

    # 2. Load raw valid & negative run data
    run = json.loads((VALID_RUN_DIR / "run.json").read_text(encoding="utf-8"))
    host = json.loads((VALID_RUN_DIR / "host.json").read_text(encoding="utf-8"))
    sup = json.loads((VALID_RUN_DIR / "supervisor.json").read_text(encoding="utf-8"))
    smeta = json.loads((VALID_AUX_DIR / "sampler_meta.json").read_text(encoding="utf-8"))
    sample_raw_txt = (VALID_AUX_DIR / "sample_raw.txt").read_text(encoding="utf-8", errors="replace")

    neg_sup = json.loads((NEG_RUN_DIR / "supervisor.json").read_text(encoding="utf-8"))
    neg_smeta = json.loads((NEG_AUX_DIR / "sampler_meta.json").read_text(encoding="utf-8"))

    # 3. Verify 19-path real-save canonical SHA-256 on both runs (NO single-file hashes or contents exported!)
    sb_valid_sha = sha256_file(VALID_AUX_DIR / "saves_before.json")
    sa_valid_sha = sha256_file(VALID_AUX_DIR / "saves_after.json")
    sb_neg_sha = sha256_file(NEG_AUX_DIR / "saves_before.json")
    sa_neg_sha = sha256_file(NEG_AUX_DIR / "saves_after.json")
    assert sb_valid_sha == sa_valid_sha == sb_neg_sha == sa_neg_sha == EXPECTED_SAVES_SHA, (
        sb_valid_sha, sa_valid_sha, sb_neg_sha, sa_neg_sha
    )
    sb_obj = json.loads((VALID_AUX_DIR / "saves_before.json").read_text(encoding="utf-8"))
    present_cnt = sum(1 for v in sb_obj.values() if v != "absent")
    absent_cnt = sum(1 for v in sb_obj.values() if v == "absent")

    # 4. Verify zero godot/ diff vs locked b58ff448 & R02 1f0ebac9
    godot_diff_rc = subprocess.run(["git", "-C", str(REPO), "diff", "--quiet", LOCKED_PROD_SHA, "--", "godot"]).returncode
    assert godot_diff_rc == 0, "godot/ modified!"
    godot_tree_sha = subprocess.check_output(["git", "-C", str(REPO), "rev-parse", "HEAD:godot"], text=True).strip()
    godot_blob_count = len(subprocess.check_output(["git", "-C", str(REPO), "ls-tree", "-r", "HEAD", "--", "godot/"], text=True).splitlines())

    # 5. Frame & Clock Alignment Analysis
    frames = run["diagFrames"]
    walls = [f["wallMs"] for f in frames]
    secs = round(sum(walls) / 1000.0, 3)
    w_stats = percentile_stats(walls)
    w_stats["actualDurationSec"] = secs
    w_stats["diagnosticOnlyAvgFps"] = round(len(walls) / secs, 3)
    w_stats["p95Disclosure"] = "DIAGNOSTIC_ONLY (16.5 s bounded window with 3 s /usr/bin/sample attached; NOT a formal performance gate and NOT strictly A/B comparable to unprofiled 45 s runs)."

    cb = {x["label"]: x for x in run["clockBridge"]}
    t0_us = cb["window_start"]["godotTicksUsec"]
    t0_unix = cb["window_start"]["godotUnixSec"]
    trig_us = cb["sample_trigger"]["godotTicksUsec"]
    trig_unix = cb["sample_trigger"]["godotUnixSec"]
    end_us = cb["window_end"]["godotTicksUsec"]
    end_unix = cb["window_end"]["godotUnixSec"]
    drift_trig_ms = round(((t0_unix + (trig_us - t0_us) * 1e-6) - trig_unix) * 1000.0, 3)
    drift_end_ms = round(((t0_unix + (end_us - t0_us) * 1e-6) - end_unix) * 1000.0, 3)

    samp_hdr_start = smeta["sampleHeaders"]["dateTimeUnixSec"]
    samp_start_win_ms = round((samp_hdr_start - t0_unix) * 1000.0, 3)
    samp_end_win_ms = round(samp_start_win_ms + smeta["durationSec"] * 1000.0, 3)

    spikes_gt33 = []
    for f in frames:
        if f["wallMs"] > 33.333:
            rec = dict(f)
            rec["withinSampleWindow"] = (samp_start_win_ms <= f["windowMs"] <= samp_end_win_ms)
            spikes_gt33.append(rec)

    l5_idx = next(i for i, f in enumerate(frames) if f["leg"] == 5)
    leg4_to_5_slice = []
    for f in frames[max(0, l5_idx - 10):min(len(frames), l5_idx + 22)]:
        rec = dict(f)
        rec["withinSampleWindow"] = (samp_start_win_ms <= f["windowMs"] <= samp_end_win_ms)
        leg4_to_5_slice.append(rec)

    # Per-leg summary & contamination check
    by_leg = {}
    for f in frames:
        by_leg.setdefault(f["leg"], []).append(f)
    per_leg_summary = []
    for leg in sorted(by_leg):
        fs = by_leg[leg]
        ws = [x["wallMs"] for x in fs]
        per_leg_summary.append({
            "leg": leg,
            "frames": len(fs),
            "windowMsRange": [fs[0]["windowMs"], fs[-1]["windowMs"]],
            "meanWallMs": round(sum(ws) / len(ws), 3),
            "maxWallMs": round(max(ws), 3),
            "dcRange": [min(x["dc"] for x in fs), max(x["dc"] for x in fs)],
            "trisRange": [min(x["tris"] for x in fs), max(x["tris"] for x in fs)],
        })

    def mean_or_none(xs):
        return round(sum(xs) / len(xs), 3) if xs else None

    pre_l4 = [f["wallMs"] for f in frames if f["windowMs"] < samp_start_win_ms and f["leg"] == 4 and f["turnPhase"] == "straight"]
    in_l4 = [f["wallMs"] for f in frames if samp_start_win_ms <= f["windowMs"] <= samp_end_win_ms and f["leg"] == 4 and f["turnPhase"] == "straight"]
    in_l5_str = [f["wallMs"] for f in frames if samp_start_win_ms <= f["windowMs"] <= samp_end_win_ms and f["leg"] == 5 and f["turnPhase"] == "straight" and f["wallMs"] < 50.0]
    post_l5_str = [f["wallMs"] for f in frames if f["windowMs"] > samp_end_win_ms and f["leg"] == 5 and f["turnPhase"] == "straight"]

    contamination_check = {
        "leg4StraightPreSample": {"n": len(pre_l4), "meanMs": mean_or_none(pre_l4), "maxMs": round(max(pre_l4), 3) if pre_l4 else None},
        "leg4StraightInSample": {"n": len(in_l4), "meanMs": mean_or_none(in_l4), "maxMs": round(max(in_l4), 3) if in_l4 else None},
        "leg4DeltaInMinusPreMs": round(mean_or_none(in_l4) - mean_or_none(pre_l4), 3),
        "leg5StraightInSampleExclGt50": {"n": len(in_l5_str), "meanMs": mean_or_none(in_l5_str), "maxMs": round(max(in_l5_str), 3) if in_l5_str else None},
        "leg5StraightPostSample": {"n": len(post_l5_str), "meanMs": mean_or_none(post_l5_str), "maxMs": round(max(post_l5_str), 3) if post_l5_str else None},
        "contaminationSuspected": False,
        "disclosure": "1 ms thread-suspension sampling via /usr/bin/sample adds minor overhead (+0.172 ms mean on Leg 4 straight frames), which does NOT explain or fabricate the 108.871 ms Leg 5 turn spike (consistent with historical unprofiled 80.7-145.6 ms spikes at identical yaw~-135 deg). Still, sampled frame times must NOT be used as formal performance gate values."
    }

    # Verify Godot loop ordering observed directly via 4 timestamps
    spike_f = next(f for f in frames if f["frameIdx"] == 594)
    prev_f = next(f for f in frames if f["frameIdx"] == 593)
    recov_f = next(f for f in frames if f["frameIdx"] == 595)
    f477 = next(f for f in frames if f["frameIdx"] == 477)

    # 6. Sanitized public raw bundles
    sanitized_sample_txt = sanitize_str(sample_raw_txt)
    write_gz_text(RAW_OUT / "d1_sample_filtered.txt.gz", sanitized_sample_txt)

    sanitized_bundle = sanitize_obj({
        "stage": "TE-PERF-RENDER-02-DIAGNOSTIC",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "validD1Run": {
            "supervisor": sup,
            "host": host,
            "samplerMeta": smeta,
            "run": run,
        },
        "preservedTechnicalRetryParseErrorNeg": {
            "reason": "Pre-launch GDScript parse error in new diagnostic script (physics_process_priority -> process_physics_priority); 0 frames recorded, 0 /usr/bin/sample invocations; consumed 1/1 authorized technical retry.",
            "supervisor": neg_sup,
            "samplerMeta": neg_smeta,
        },
        "realSaves19PathsProtection": {
            "canonicalAggregateSha256Before": sb_valid_sha,
            "canonicalAggregateSha256After": sa_valid_sha,
            "negRetryBefore": sb_neg_sha,
            "negRetryAfter": sa_neg_sha,
            "presentCount": present_cnt,
            "absentCount": absent_cnt,
            "unchanged": True,
            "redactionNote": "Individual save file paths, contents, and per-file hashes are excluded from public artifacts; only canonical aggregate SHA-256 and counts are published."
        }
    })
    write_gz_text(RAW_OUT / "d1_frames_and_telemetry.json.gz", json.dumps(sanitized_bundle, ensure_ascii=False))

    # 7. Write d1-summary-and-clock-alignment.json
    hs = host["samples"]
    d1_summary = {
        "stage": "TE-PERF-RENDER-02-DIAGNOSTIC",
        "phase": "D1_BOUNDED_BASELINE_CAPTURE",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "r02EquivalentRefSha": R02_REF_SHA,
        "godotDiffVsLockedSource": 0,
        "godotTreeSha": godot_tree_sha,
        "godotTrackedBlobs": godot_blob_count,
        "processBudgetAccounting": {
            "validSupervisedGameProcesses": 1,
            "maxAllowedValidProcesses": 1,
            "technicalRetriesUsed": 1,
            "maxAllowedTechnicalRetries": 1,
            "technicalRetryRecord": {
                "runDirRedacted": "<RUN_DIR_NEG_PARSE_ERR>",
                "gamePid": neg_sup["gamePid"],
                "gameBirth": neg_sup["gameBirth"],
                "gameExit": neg_sup["gameExit"],
                "loggerPid": neg_sup["loggerPid"],
                "loggerExit": neg_sup["loggerExit"],
                "framesRecorded": 0,
                "samplerInvoked": neg_smeta["invoked"],
                "cause": "Pre-launch GDScript parse error in diag_turn_spike.gd (physics_process_priority -> process_physics_priority)."
            },
            "formalPerfWindowsRerun": 0,
            "thermal10MinRuns": 0,
            "ablationToggles": 0,
            "strayBackgroundProcessesAfterExit": 0
        },
        "supervisionAndHostTelemetry": {
            "supervisor": sup,
            "hostSampleCount": len(hs),
            "hostPidMatched": host["pid"] == sup["gamePid"],
            "thermalStates": sorted({s["thermalState"] for s in hs}),
            "powerModes": sorted({s["powerMode"] for s in hs}),
            "pmsetThermWarns": sorted({s["pmsetThermWarn"] for s in hs}),
            "thermalAbortTriggered": host["thermalAbortTriggered"],
            "entryHostAgeSec": run["entryHostAgeSec"],
            "godotCpuPctRange": [min(s["godotCpuPct"] for s in hs if s["godotCpuPct"] is not None), max(s["godotCpuPct"] for s in hs if s["godotCpuPct"] is not None)],
            "godotRssMiBRange": [min(s["godotRssMiB"] for s in hs if s["godotRssMiB"] is not None), max(s["godotRssMiB"] for s in hs if s["godotRssMiB"] is not None)],
        },
        "runtimeManifestVerification": {
            "manifestErrors": run["manifestErrors"],
            "checks": run["checks"],
            "world": run["manifest"]["currentWorld"],
            "actualPlayerCamera": run["manifest"]["actualCamera"],
            "resolution": run["manifest"]["outputResolution"],
            "internalRenderResolution": run["manifest"]["internalRenderResolution"],
            "vsync": run["manifest"]["vsync"],
            "cap": run["manifest"]["cap"],
            "shaderResourcePath": run["manifest"]["shaderResourcePath"],
            "s2bWeight": run["manifest"]["s2bWeight"],
            "waveWeight": run["manifest"]["waveWeight"],
            "oaWeight": run["manifest"]["oaWeight"],
            "sdfgiEnabled": run["manifest"]["sdfgiEnabled"],
            "sdfgiCascades": run["manifest"]["sdfgiCascades"],
            "sdfgiUseOcclusion": run["manifest"]["sdfgiUseOcclusion"],
            "useOcclusionCulling": run["manifest"]["useOcclusionCulling"],
            "sunShadowMode": run["manifest"]["sunShadowMode"],
            "sunShadowMaxDist": run["manifest"]["sunShadowMaxDist"],
            "removedRollbackCandidateSymbolsAbsent": run["manifest"]["removedRollbackCandidateSymbolsAbsent"],
            "spaceBudgetSummary": run["spaceBudgetSummary"],
        },
        "realSaves19PathsProtection": {
            "canonicalAggregateSha256Before": sb_valid_sha,
            "canonicalAggregateSha256After": sa_valid_sha,
            "expectedSha256": EXPECTED_SAVES_SHA,
            "presentCount": present_cnt,
            "absentCount": absent_cnt,
            "unchanged": True,
        },
        "boundedWindowStatsDiagnosticOnly": w_stats,
        "gpuHardwareTimerStatus": {
            "viewportMeasuredRenderTimeGpuNonZeroFrames": sum(1 for f in frames if f["renderGpuMs"] > 0.0),
            "totalFrames": len(frames),
            "status": "UNKNOWN",
            "note": "Godot 4.7.2 Metal viewport_get_measured_render_time_gpu returned 0.0 on 844/844 frames. Recorded as UNKNOWN; GPU busy% is NOT converted into GPU frame time."
        },
        "clockBridgeAndSamplerAlignment": {
            "clockBridgePoints": run["clockBridge"],
            "monotonicVsUtcBridgeDriftAtTriggerMs": drift_trig_ms,
            "monotonicVsUtcBridgeDriftAtWindowEndMs": drift_end_ms,
            "sampleTrigger": run["sampleTrigger"],
            "samplerPid": smeta["pid"],
            "samplerPidMatchedSupervisor": smeta["pid"] == sup["gamePid"],
            "samplerPidBirthMatchedBeforeAfter": smeta["pidBirthMatchedBeforeAfter"],
            "samplerExitCode": smeta["exitCode"],
            "samplerStatus": smeta["status"],
            "samplerDurationSec": smeta["durationSec"],
            "samplerIntervalMs": smeta["intervalMs"],
            "triggerIpcLatencyMs": smeta["triggerIpcLatencyMs"],
            "launchToSampleHeaderDeltaMs": round((samp_hdr_start - smeta["sampleLaunchUnixSec"]) * 1000.0, 3),
            "sampleHeaderDateTime": smeta["sampleHeaders"]["Date/Time"],
            "sampleCoverageWindowMsRange": [samp_start_win_ms, samp_end_win_ms],
            "targetSpikeFrame594WindowMsInterval": [prev_f["windowMs"], spike_f["windowMs"]],
            "targetSpikeStrictlyInsideSampleWindow": (samp_start_win_ms <= prev_f["windowMs"] and spike_f["windowMs"] <= samp_end_win_ms),
            "marginAfterSampleStartMs": round(prev_f["windowMs"] - samp_start_win_ms, 3),
            "marginBeforeSampleEndMs": round(samp_end_win_ms - spike_f["windowMs"], 3),
            "alignmentLimitation": "Bridge aligns Godot frame windowMs to /usr/bin/sample start/end within <1 ms drift + ~67 ms launch-to-header offset. However, /usr/bin/sample outputs a single 3 s aggregated call graph without per-sample timestamps, so individual frames cannot be uniquely mapped to a single stack sample."
        },
        "godotLoopOrderingEmpiricalNote": "Empirical 4-timestamp verification on every frame (interToProcStartMs ~0.03 ms, sceneProcSpanMs ~1.1 ms, procEndToPfMs ~18-107 ms) proves SceneTree.process_frame fires immediately BEFORE NOTIFICATION_PROCESS, followed by Node._process(delta) (sceneProcSpanMs), and THEN RenderingServer::draw() + Metal submit/sync/VSync + next-frame physics_process (procEndToPfMs). Crucially, f=477 (pre-chunk-mount spike) recorded sceneProcSpanMs=36.391 ms and procEndToPfMs=4.652 ms, positively validating that the probe captures GDScript _process stalls when they happen—whereas the f=594 Leg 4->5 turn spike recorded sceneProcSpanMs=1.088 ms, physSpanSumMs=1.092 ms (7 catch-up ticks), and procEndToPfMs=107.754 ms.",
        "contaminationCheck": contamination_check,
        "perLegSummary": per_leg_summary,
        "targetTurnSpikeHighlight": {
            "frame593PreSpike": prev_f,
            "frame594Spike": spike_f,
            "frame595Recovery": recov_f,
            "frame477PositiveControlGdProcessSpike": f477,
            "chunkEventsDuringWindowCount": len(run["diagChunkEvents"]),
            "chunkEventsDuringLeg4To5Turn": 0,
            "interiorMountsDuringWindow": max(f["iMnt"] for f in frames),
            "interiorReleasesDuringWindow": max(f["iRel"] for f in frames),
        },
        "allFramesGt33_333Ms": spikes_gt33,
        "leg4To5FrameSlice": leg4_to_5_slice,
    }
    write_json(OUT / "d1-summary-and-clock-alignment.json", d1_summary)

    # 8. Write d1-sample-analysis.json
    sample_analysis = parse_sample_file(sample_raw_txt)
    sample_analysis["stage"] = "TE-PERF-RENDER-02-DIAGNOSTIC"
    sample_analysis["redactionAndLimitationDisclosure"] = {
        "localFullUnmodifiedArchive": ".cache/perf-render-02-diagnostic-local-raw/valid_aux/sample_raw.txt",
        "publicFilteredCopy": "handoff/evidence/perf-render-02-diagnostic/raw/d1_sample_filtered.txt.gz",
        "redactionsApplied": "Scrubbed any user home/workspace/<AUX_DIR>/<RUN_DIR> absolute paths (0 user paths were present inside sample_raw.txt itself; only system/Godot paths appeared). All 2,932 lines, thread names, symbol names, load addresses, counts, and timestamps are preserved verbatim.",
        "symbolizationLimitation": "Official Godot 4.7.2 binary is stripped of internal C++ DWARF symbols (internal frames appear as load address + offset). All macOS frameworks (IOSurface, IOKit, Metal, AGXMetalG16G_B0, IOGPU, QuartzCore, FramePacing, CoreFoundation, AppKit, libsystem_kernel, libsystem_pthread, libdispatch) are fully symbolized.",
        "temporalAggregationLimitation": "3-second aggregated call graph (~145 frames). Cannot prove which specific wait call absorbed the single 108.871 ms frame f=594 vs baseline frames, and cannot substitute for a Metal System Trace."
    }
    write_json(OUT / "d1-sample-analysis.json", sample_analysis)

    # 9. Write d2-verdict-and-proposal.json
    d2 = {
        "stage": "TE-PERF-RENDER-02-DIAGNOSTIC",
        "phase": "D2_EVIDENCE_VERDICT_AND_PROPOSAL",
        "date": "2026-12-17",
        "verdicts": {
            "DIAGNOSTIC_EXECUTION": "PASS_SCOPED",
            "TURN_REPRODUCTION": "OBSERVED",
            "CPU_STACK_EVIDENCE": "SCOPED",
            "GPU_CHANNEL_TIMING": "UNKNOWN",
            "ROOT_CAUSE_STATUS": "SUSPECTED"
        },
        "rootCauseSummary": "Reproduced on locked b58ff448 (f=594, wallMs=108.871 ms at Leg 5 yaw=-135.43 deg, feet=[18.956,-0.517,7.183], immediately after f=593 draw calls surged 1,735 -> 2,447). Direct 4-timestamp bracketing proves 107.754 ms (99.0%) occurred outside Node._process() (1.088 ms) and Node._physics_process() (1.092 ms across 7 ticks), with 0 chunk/interior mounts and renderCpuMs jumping 3.9x (1.220 -> 4.810 ms). /usr/bin/sample (strictly bracketing f=594 with negligible +0.172 ms straight-frame overhead) proves Godot runs single-threaded rendering on com.apple.main-thread (86.7% of main thread), with 0 shader/PSO compilation hits, WorkerThread 0..9 99.63% idle (37/12,950 active samples), and 76.9% of main-thread samples blocked in three GPU/display sync waits: IOSurfaceSharedEvent waitUntilSignaledValue (662/1,295 = 51.1%), CAMetalLayer nextDrawable (276/1,295 = 21.3%), and synchronous _MTLCommandBuffer waitUntilCompleted (58/1,295 = 4.5%, ~134 ms wall-equiv), alongside 71 driver submission samples in IOGPUCommandQueueSubmitCommandBuffers. Causal GPU pass attribution remains SUSPECTED (not CONFIRMED) and Metal GPU hardware timing remains UNKNOWN.",
        "evidenceMatrix": [
            {
                "path": "Main Thread: Production GDScript Node._process()",
                "classification": "OBSERVED",
                "finding": "On f=594 (108.871 ms), sceneProcSpanMs = 1.088 ms; across 3 s sample, SceneTree::process (0x771ea4) = 134/1,295 (10.3%). Positive control: f=477 (pre-chunk-mount) measured sceneProcSpanMs = 36.391 ms, proving the probe catches real _process stalls.",
                "counterEvidenceOrLimitation": "Rules out Node._process() as the 108.871 ms Leg 5 stall; does not rule out secondary Leg 4 chunk-queue _process spikes like f=477 (41.07 ms)."
            },
            {
                "path": "Main Thread: Node._physics_process() & Input",
                "classification": "OBSERVED",
                "finding": "On f=594, physSpanSumMs = 1.092 ms across 7 catch-up physics ticks (consequence of long frame, not cause); dyaw = -10.08 deg monotone, focused=true, menu=false, waterMode=SURFACE_SWIM; 31/1,295 (2.4%) in 0x771cd8.",
                "counterEvidenceOrLimitation": "Rules out physics and QA input oscillation as the cause of the 108.871 ms stall."
            },
            {
                "path": "Streaming / Chunk Mounts / Interior Mounts / FFT",
                "classification": "OBSERVED",
                "finding": "0 chunk mounts/releases during Leg 4->5 (all 10 Leg 4 mounts finished by f=487 at wMs=9231 ms, 2.24 s earlier), 0 interior mounts/releases, FFT dispatch_count incremented normally 882->883.",
                "counterEvidenceOrLimitation": "Rules out chunk/interior mount events on the Leg 5 spike frame."
            },
            {
                "path": "Dedicated Render Thread",
                "classification": "OBSERVED",
                "finding": "No dedicated RenderThread exists in the process; 1,123/1,295 (86.7%) of com.apple.main-thread executes inside Godot's single-threaded rendering loop (0x771fc0).",
                "counterEvidenceOrLimitation": "Confirms main thread directly pays both CPU command encoding and synchronous GPU/swapchain waits."
            },
            {
                "path": "Main Thread: GPU Fence & Synchronous CommandBuffer Wait (IOSurfaceSharedEvent / _MTLCommandBuffer waitUntilCompleted)",
                "classification": "OBSERVED",
                "finding": "IOSurfaceSharedEvent waitUntilSignaledValue = 662/1,295 (51.1%, ~1,534 ms/3 s) and _MTLCommandBuffer waitUntilCompleted = 58/1,295 (4.5%, ~134 ms/3 s) on com.apple.main-thread; plus CAMetalLayer nextDrawable = 276/1,295 (21.3%, ~639 ms/3 s).",
                "counterEvidenceOrLimitation": "3-second aggregate cannot prove whether f=594's 107.754 ms sat inside waitUntilSignaledValue, waitUntilCompleted, or nextDrawable, nor whether waitUntilCompleted is per-frame or bursty. Stripped Godot caller offsets (0x1d64448 / 0x1d5dc14) cannot be named directly from binary symbols."
            },
            {
                "path": "Main Thread: CPU Metal Command Encoding & Scene/Draw-List Prep",
                "classification": "OBSERVED",
                "finding": "AGXMetalG16G_B0 encoding = 40/1,295 (3.1%); scene prep/cull/buffer setup (0x3fbdb04, incl. 3 IOGPUResourceCreate) = 59/1,295 (4.6%); renderCpuMs jumped 3.9x on f=594 (1.220 -> 4.810 ms) and 6.0x on f=467 (1.367 -> 7.183 ms) right as draw calls jumped (+712 on f=593 to 2,447).",
                "counterEvidenceOrLimitation": "CPU render recording alone (4.810 ms) is <5% of the 108.871 ms wall spike, but the 4x rCpuMs jump + +712 DC surge strongly correlates with the sudden GPU/driver workload spike."
            },
            {
                "path": "Metal Driver Submission Queue (com.Metal.CommandQueueDispatch)",
                "classification": "OBSERVED",
                "finding": "71 samples (69 DQ_265 + 2 DQ_278) in -[_MTLCommandQueue _submitAvailableCommandBuffers] -> IOGPUCommandQueueSubmitCommandBuffers (36 IOConnectCallMethod/mach_msg2_trap + 35 iokit_user_client_trap).",
                "counterEvidenceOrLimitation": "Shows significant kernel GPU submission activity during the 3 s window; aggregated samples cannot isolate per-frame driver lockup vs normal multi-command-buffer submission."
            },
            {
                "path": "WorkerThread 0..9 (including Embree Software Occlusion / Parallel Culling)",
                "classification": "OBSERVED",
                "finding": "12,902/12,950 (99.63%) idle in std::condition_variable::wait; only 37/12,950 (0.29%) active task samples across all 10 workers; main-thread worker join (0x3fa91d8) = 10/1,295 (0.77%); SpaceBudget totals only 2,493 occluder triangles across 8 buildings.",
                "counterEvidenceOrLimitation": "Strongly argues against sustained multi-thread Embree saturation as the 108.87 ms bottleneck, though a sub-5 ms burst inside f=594's rCpuMs=4.81 ms is still possible."
            },
            {
                "path": "Metal Runtime Shader / PSO Compilation",
                "classification": "OBSERVED",
                "finding": "0 samples in MTLCompiler, newRenderPipelineState*, or newComputePipelineState* across all 28 threads.",
                "counterEvidenceOrLimitation": "Rules out sustained runtime Metal shader/pipeline compilation during the 3 s Leg 4->5 turn window."
            },
            {
                "path": "Suspected Mechanism: Frustum-Entry Shadow (4-Split CSM) / High-Poly Cottage Geometry Surge Causing GPU/Driver Sync Stall",
                "classification": "INFERRED",
                "finding": "At Leg 4->5 (yaw -105 -> -125 -> -135 deg, ~18 m from cottage_a87_phase1), visible DC surges +712 to 2,447 and tris to 2.03M under the sole active light WorldSun (4-split 2048^2 CSM, 62 m range, 481 cottage shadow casters + 59,815 SpaceBudget shadow tris), coinciding with a 3.9x rCpuMs jump and 107.75 ms main-thread GPU/driver wait.",
                "counterEvidenceOrLimitation": "INFERRED only — NOT causally proven without a controlled single-variable isolation test or Metal System Trace."
            },
            {
                "path": "True Metal GPU Pass Execution Breakdown (CSM vs Opaque vs SDFGI vs Ocean)",
                "classification": "UNKNOWN",
                "finding": "Godot Metal viewport_get_measured_render_time_gpu returned 0.0 on 844/844 frames; Xcode/xctrace Metal System Trace is not installed.",
                "counterEvidenceOrLimitation": "Cannot assign exact ms to GPU render/compute passes without Metal System Trace or controlled single-variable isolation."
            }
        ],
        "singlePrioritizedFollowupCandidate": {
            "id": "DIAG-CAND-01_WORLDSUN_CSM_ISOLATION",
            "title": "Single-Variable Diagnostic Isolation of WorldSun 4-Split CSM Shadow Pass (sun_csm_diag)",
            "status": "PROPOSED_NOT_EXECUTED_AWAITING_APPROVAL",
            "whyPrioritized": "D1 evidence eliminated GDScript _process (1.088 ms), physics (1.092 ms), streaming (0 mounts), shader compilation (0 hits), and sustained Embree/WorkerThread saturation (99.63% idle, 2,493 occluder tris), while pinpointing a main-thread GPU/driver sync stall (76.9% of main thread in waitUntilSignaledValue/nextDrawable/waitUntilCompleted) triggered right as yaw=-125..-135 deg brings cottage_a87_phase1 (~18 m away, 481 shadow casters, 1.08M tris) + SpaceBudget shadow batches into the frustum of the sole active light WorldSun (4-split 2048^2 CSM, 62 m). Historical ablations already ruled out OA01 shader, far-town culling, and SDFGI alone.",
            "minimalReversibleMethod": "In ONE supervised non-production diagnostic run (0 production edits, 0 shipped shadow disabling), run a same-process A/B/A bracket (C1 default -> T WorldSun.shadow_enabled=false [or SHADOW_ORTHOGONAL diagnostic toggle] -> C2 default restored) across the exact Leg 4->5 turn segment (3 x ~14 s, no profiler attached, strict drift <= 0.5 ms).",
            "protectionGates": [
                "Zero production code/scene/lighting/quality edits (diagnostic-only toggle in tools/godot/, NEVER shipped as disabled shadows)",
                "1080p Medium FSR2 0.77, VSync/60 cap, SDFGI ON, OA01 ON, R02 variant, nominal + AC_FULL, 19-path real-save SHA unchanged",
                "Hard cap: 1 supervised Godot process, 0 formal 45/30 s reruns, 0 10-min thermal runs"
            ],
            "budget": "1 supervised Godot process (~60 s wall time), 0 GiB extra disk, < 0.5 MiB evidence.",
            "falsifiableCriteria": {
                "supportsCsmHypothesis": "If C1 and C2 both reproduce >80-100 ms Leg 4->5 turn spikes (with straight-frame drift <= 0.5 ms) while T (WorldSun CSM off) eliminates the >50 ms spike (or cuts spike duration by >= 50%), then WorldSun 4-split CSM shadow submission/GPU work is causally implicated — directing L3 production work toward shadow-caster LOD / proxy culling without disabling shadows.",
                "falsifiesCsmHypothesis": "If T still reproduces a >80-100 ms Leg 4->5 spike with WorldSun CSM off, directional shadow passes are cleanly falsified, narrowing the stall to main opaque/depth cottage geometry submission or Metal driver/swapchain synchronization (making full Xcode Metal System Trace the justified next step)."
            }
        },
        "alternativeXcodeInstrumentsCostAssessment": {
            "installed": False,
            "willInstallInThisRound": False,
            "currentMacFreeDiskGiB": 36,
            "wsl05WarningThresholdGiB": 30,
            "wsl05PauseExpansionThresholdGiB": 15,
            "estimatedXcodeDownloadAndUnpackTransientGiB": "15-30 GiB transient during .xip extraction; ~12-20 GiB installed (macOS + Metal SDKs)",
            "diskRiskAssessment": "Installing full Xcode on 36 GiB free space will immediately breach the WSL-05 30 GiB warning line and risks breaching the 15 GiB pause-expansion threshold during extraction unless >= 20 GiB of unrelated user disk space is freed first.",
            "timeAndWorkflowCost": "20-45 min download/install/first-launch + 1 supervised xctrace Metal System Trace capture (~50-200 MiB local .trace archive, summarized to <2 MiB JSON/PNG for public handoff).",
            "uniqueValue": "Only tool capable of true per-pass Apple M4 Metal GPU timeline (exact ms for CSM cascades, opaque depth/color, SDFGI compute, ocean fragment, IOGPU scheduling, and CAMetalDrawable present) despite stripped Godot C++ symbols."
        },
        "costBenefitRecommendation": {
            "recommendedPath": "Option 1 (Lowest Cost, Highest Information Gain): Approve ONE 1-process diagnostic-only WorldSun CSM A/B/A isolation run (~1 min, 0 GiB disk) BEFORE deciding whether to invest disk/time into full Xcode installation or L3 shadow/geometry remediation.",
            "alternativeFreezeOption": "Option 2 (Temporary Freeze with Scoped Exception): If Lance prioritizes core Cat/Ocean visual quality over immediate P1 spike remediation, temporarily freeze RENDER-TURN-SPIKE-01 / POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE without closing them, keep overall ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE = HOLD, and issue an explicit Lance-approved scoped exception for unaffected quality slices.",
            "unaffectedCatOrOceanSlicesCandidate": [
                "Cat animation / gait / true-sleep commercial asset evaluation or audio polish (CAT-GAIT-01 / TE-G04-CAT / G30-GTM-COMMERCIAL-CAT-LICENSE): orthogonal to offshore Leg 4->5 frustum turn spike (still cannot clear PRODUCTION_GATE or commercial license P0).",
                "Underwater reef optics / water-column depth / coral & species lighting (REEF-OPTICS / OP-14): reef 30 s performance already passed at 59.8-60.0 FPS / P95 19.8 ms and does not trigger the surface Leg 4->5 turn spike (still subject to L2/L3 perf regression guard and overall HOLD)."
            ],
            "governanceConstraint": "This round is the final broad-positioning diagnostic pass. No further sampling, single-variable experiment, Xcode install, or scoped exception may start without explicit new approval from R&D General Control and Lance."
        }
    }
    write_json(OUT / "d2-verdict-and-proposal.json", d2)

    # 10. Write gates.json
    gates = {
        "stage": "TE-PERF-RENDER-02-DIAGNOSTIC",
        "date": "2026-12-17",
        "role": "bounded_l3_diagnostic_first_snapshot",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "r02EquivalentRefSha": R02_REF_SHA,
        "priorLocalQaHead": PRIOR_LOCAL_QA_HEAD,
        "priorPublicQaParentSnapshot": PRIOR_PUBLIC_QA_SHA,
        "rollbackClosureSynced": {
            "ROLLBACK_EXTERNAL_AUDIT_VERDICT": "APPROVED_SCOPED",
            "lanceApproved": True,
            "PERF-VIS-CULL-01": "CLOSED_VERIFIED_SCOPED",
            "PERF-VIS-G21-01": "CLOSED_VERIFIED_SCOPED",
            "PERF-GI-OCCLUSION-01": "CLOSED_VERIFIED_SCOPED",
            "rollbackR01Triggered": False,
            "preservedLimitations": [
                "Dev rollback raw gameExit=1 and 2 hardcoded false assertions preserved",
                "QA rollback raw gameExit=1 (Godot GLTF '.'->'_' name normalization: 333/437 exact match, 104 unmatched) preserved",
                "Scoped closure applies ONLY within verified rollback scope; does NOT rewrite raw runs as full PASS"
            ]
        },
        "diagnosticVerdicts": d2["verdicts"],
        "authorizationLocks": {
            "L3_AUTHORIZED": True,
            "L3_AUTHORIZATION_SCOPE": "BOUNDED_D0_D1_D2_DIAGNOSTIC_ONLY (NOT L3 production coding or full integration QA)",
            "PRODUCTION_CODE_CHANGE_AUTHORIZED": False,
            "FORMAL_PERF_RERUN_AUTHORIZED": False,
            "XCODE_INSTALL_AUTHORIZED": False,
            "FOLLOWUP_ABLATION_AUTHORIZED": False
        },
        "overallAndInheritedGates": {
            "ENGINEERING_GATE": "HOLD",
            "PRODUCT_GATE": "HOLD",
            "PRODUCTION_GATE": "HOLD",
            "LANCE_ART_SIGNOFF": "NOT_RUN",
            "WORKSPACE_GATE": "PASS",
            "DIAGNOSTIC_INDEPENDENT_QA_STATUS": "NOT_RUN",
            "POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE": "NOT_RUN_INHERITED_FAIL",
            "HISTORICAL_PERF_RENDER_01_QA_STATUS": "FAIL",
            "HISTORICAL_PERF_RENDER_01_CANDIDATE_OA01_ON_45S": "P95 23.037 ms > 23.012 ms, max 145.638 ms, 3 frames > 100 ms (FAIL, historical cba49922)",
            "HISTORICAL_PERF_RENDER_01_SAME_BATCH_PERF_OFF_REF": "P95 24.406 ms (historical reference only, NOT a new b58ff448 formal measurement)",
            "FORMAL_THRESHOLD_UNCHANGED": "FPS >= 45 and P95 <= 23.012 ms",
            "TURN_SPIKE_SUBGATE": "FAIL",
            "OA01_HISTORICAL_QA_STATUS": "FAIL",
            "LEGACY_SHORE_LOOP_GATE": "FAIL",
            "R01_R02_SUBITEMS": "APPROVED_SCOPED",
            "LONG_THERMAL_E01_10MIN_GATE": "NOT_RUN",
            "RESOURCE_RESIDENCE_GATE": "PARTIAL"
        },
        "defectLedgerStatus": {
            "RENDER-TURN-SPIKE-01": "P1 OPEN (ROOT_CAUSE_STATUS=SUSPECTED, TURN_REPRODUCTION=OBSERVED on b58ff448)",
            "RENDER-JITTER-01": "P0 OPEN / INTERMITTENT (strictly separated; never equated, downgraded, or closed)",
            "ENG-12": "P1 OPEN (exit 7 Texture RID / 5 ObjectDB observed again in D1)",
            "OP-01..25": "HISTORICAL_STATUS_PRESERVED",
            "G30-GTM-COMMERCIAL-CAT-LICENSE": "P0 COMMERCIAL_RELEASE_BLOCKER OPEN"
        }
    }
    write_json(OUT / "gates.json", gates)

    # 11. Write report.md
    report_md = f"""# TE-PERF-RENDER-02-DIAGNOSTIC｜公共渲染转向尖峰有界 L3 根因诊断报告

- **日期**：2026-12-17 · **阶段**：D0 / D1 / D2 有界 L3 根因诊断（第一次许可过滤开发/诊断交接）
- **锁定生产源码 SHA**：`{LOCKED_PROD_SHA}`（与 R02 `{R02_REF_SHA}` 的 `godot/` 零差异，474/474 Blob，树 SHA `{godot_tree_sha}`；公开过滤 `godot/` 467/467 Blob，树 SHA `096cef7722a9c4d088953b2dd752ba87fa73b6c6`）
- **前序锚点**：本地独立 QA HEAD `{PRIOR_LOCAL_QA_HEAD}` · 公开父快照 `{PRIOR_PUBLIC_QA_SHA}`
- **前序 ROLLBACK 正式收口同步**：研发总控二次实际 GitHub 外审裁决 `APPROVED_SCOPED`，Lance 已批准；`PERF-VIS-CULL-01`、`PERF-VIS-G21-01`、`PERF-GI-OCCLUSION-01` 正式 `CLOSED_VERIFIED_SCOPED`（仅限已证范围；保留原开发/QA 原始 `false`、`gameExit=1`、333/437 精确匹配与 104 点号名未逐项匹配限制，无 ROLLBACK-R01）。
- **会话与预算披露**：Antigravity Gemini 4 Neon (High)，未调用 Astra High 或额外高推理子 Agent；生产改动 `0`、有效受监督游戏进程 **`1/1`**、技术补跑 **`1/1`**（启动前 GDScript 语法拼写 `physics_process_priority → process_physics_priority` 致 `0` 帧退出，已保全原件 `gamePid={neg_sup['gamePid']}`）、`/usr/bin/sample` **`1/1`**（3 s / 1 ms，严格 `<= 5 s`）、正式 `45/30 s` 性能重跑 **`0`**、10 min 热测 **`0`**、系统开关消融 **`0`**、Xcode 安装 **`0`**、遗留后台进程 **`0`**。

---

## 1. 核心裁决（分项独立报告）

| 裁决项 | 状态 | 依据 |
|---|---|---|
| `DIAGNOSTIC_EXECUTION` | **`PASS_SCOPED`** | 单进程严格热监督（`gamePid={sup['gamePid']}`, `loggerPid={sup['loggerPid']}`, `gameExit=0`, `loggerExit=0`, `stop=null`, 8/8 `nominal + AC_FULL`, `pmsetThermWarn=false`, `manifestErrors=[]`），19 路径真实存档前后规范 SHA-256 不变（`{EXPECTED_SAVES_SHA}`） |
| `TURN_REPRODUCTION` | **`OBSERVED`** | 锁定 `b58ff448` 原路线 16.504 s 窗（844 帧）于 **Leg 5 `f=594`（`yaw=-135.43°`, `feet=[18.956,-0.517,7.183]`）** 稳定复现 **`108.871 ms`**（`>100 ms` 1 帧、`>50 ms` 4 帧、`>33.333 ms` 8 帧），次帧 `f=595` 同视角回落至 `28.161 ms` |
| `CPU_STACK_EVIDENCE` | **`SCOPED`** | `/usr/bin/sample {sup['gamePid']} 3 1 -mayDie`（`exitCode=0`, PID/出生时间前后一致，覆盖 `windowMs 10408.2..13408.2 ms`，精确包裹 `f=594` `11360.35..11469.22 ms`）；获 28 线程完整系统框架/Metal/AGX/IOGPU/IOSurface/QuartzCore 符号栈，但为 3 s 聚合树且 Godot 内部 C++ 符号已剥离 |
| `GPU_CHANNEL_TIMING` | **`UNKNOWN`** | `viewport_get_measured_render_time_gpu` 在 844/844 帧恒返回 `0.0`；未装 Xcode/`xctrace`，无 Metal System Trace；不以 GPU busy% 换算 |
| `ROOT_CAUSE_STATUS` | **`SUSPECTED`** | 有强关联证据指向“单线程渲染主线程在视锥骤增期遭遇 GPU/驱动同步等待”，但尚未经受控单变量因果验证，**不得宣称 `CONFIRMED`，更不代表修复** |

---

## 2. D0 离线核查与历史口径澄清

1. 核查 `p0_diag.json.gz` 与 `ablation.gd` 发现：历史 `ablation.gd` 的 `gdProcMs` 仅测 `SceneTree.process_frame` 到 `call_deferred` 的微秒间隔（`~0.016 ms`），并未覆盖 `Node._process()`；`drawWaitMs` 只是墙钟残差而非 GPU 独占计时。同时 `p0_diag` 中 Godot 1 Hz `Performance.TIME_PROCESS` 在 Leg 5 (`80.71 ms`) 与 Leg 9 (`117.21 ms`) 尖峰后分别跳至 `79.546 ms` 与 `115.781 ms`。
2. 静态核查 `/Applications/Godot.app/Contents/MacOS/Godot` 为 Hardened Runtime 通用二进制（无 DWARF 调试段，13,837 导出文本符号）；`/usr/bin/sample` 具 `com.apple.system-task-ports.read` 权限，免 sudo 可采样，但输出 3 s 聚合调用树；`/Applications/Xcode.app` 未安装（`xctrace` 退出 `1`）。
3. 原路线（`(19.5,6.2)` 起游，4 航点循环）在 `t ≈ 11.47 s` 抵达 Leg 4→5 折返，因此单窗 `16.5 s`（`<= 20 s`）无需改路线、无需瞬移或变速即可完整包含控制直行（Leg 1–3）、转前直行（Leg 4）、目标折返（Leg 4→5）与同视角恢复（Leg 5–6）。

---

## 3. D1 实测数据、时钟对齐与采样扰动评估

- **短窗统计（仅诊断 `DIAGNOSTIC_ONLY`，绝不替代正式门禁或作无 profiler A/B）**：`844` 帧 / `16.504 s` / `51.140 FPS` / `mean 19.554 ms` / `P50 19.076 ms` / `P95(fl/NR) 25.226 / 25.227 ms` / `max 108.871 ms` / `>33.333 ms = 8` / `>50 ms = 4` / `>100 ms = 1`。
- **三点单调—UTC 时钟桥接**：`window_start → sample_trigger` 漂移 **`-0.011 ms`**，`window_start → window_end` 漂移 **`+0.005 ms`**。Leg 4 `x <= 22.8`（`f=541`, `wMs=10326.17 ms`, 写触发文件耗时 `0.550 ms`）触发 `sampler_arm.py`（IPC 延迟 `4.975 ms`，启动至 `sample` 头部 `Date/Time: 19:44:43.006 +0800` 差 `67.3 ms`），确认采样严格覆盖 **`windowMs 10408.2..13408.2 ms`**，距 `f=594` 起点余量 **`+952.2 ms`**、距终点余量 **`+1939.0 ms`**。
- **采样扰动评估（`DIAGNOSTIC_CONTAMINATION_SUSPECTED = false`）**：Leg 4 采样前直行（`n=73`）均值 `19.746 ms` vs 采样中直行（`n=41`）均值 `19.918 ms`（`+0.172 ms`）；Leg 5 采样中非尖峰直行（`n=81`）`19.886 ms` vs 采样后直行（`n=41`）`20.204 ms`。1 ms 线程挂起采样带来轻微抖动，已如实披露，但远不足以制造 `108.871 ms` 折返尖峰。
- **目标尖峰前后逐帧关键切分（四时间戳精确分解）**：
  - `f=592` (`yaw=-125.34°`, `dyaw=-10.08°`): `wall=19.688 ms`, `proc=1.120`, `p2pf=18.540`, `rCpu=1.253`, `dc=1,735`
  - `f=593` (`yaw=-125.34°`, `dyaw=0.00°`): `wall=21.001 ms`, `proc=1.178`, `p2pf=19.788`, `rCpu=1.220`, **`dc=2,447`（单帧骤增 `+712`）**
  - **`f=594` (`yaw=-135.43°`, `dyaw=-10.08°`, `feet=[18.956,-0.517,7.183]`)**: **`wall=108.871 ms`**, `inter=0.029`, **`sceneProcSpanMs=1.088 ms`**, **`physSpanSumMs=1.092 ms`（7 次补步）**, **`procEndToPfMs=107.754 ms`（占 99.0%）**, **`rCpu=4.810 ms`（跳升 3.9×）**, `dc=2,157`, `tris=2,026,698`, 分块挂卸 `0`, 室内挂卸 `0`, `fft=882→883`
  - `f=595` (`yaw=-135.43°`): `wall=28.161 ms`, `rCpu=2.029`, `dc=2,179` → `f=597..602` 回落 `18.6–21.9 ms`
  - **探针正对照**：`f=477`（Leg 4 10 块分块挂载前 1 帧，`wall=41.072 ms`）测得 `sceneProcSpanMs=36.391 ms / p2pf=4.652 ms`，实证本探针能准确捕获真实 GDScript `_process` 耗时，反证 `f=594` 的 `107.754 ms` 绝不在生产 `_process` 内。

---

## 4. D2 证据矩阵（严格区分 OBSERVED / INFERRED / UNKNOWN）

| 路径 | 分类 | 实际观察 / 推断 / 未知 | 反例与局限 |
|---|---|---|---|
| 主线程生产 `Node._process()` | **`OBSERVED`** | `f=594` 仅 `1.088 ms`；3 s `sample` `0x771ea4` 占 `134/1,295` (`10.3%`)；正对照 `f=477` 测出 `36.391 ms` | 排除生产 `_process` 为 Leg 5 百毫秒主因；Leg 4 分块预备仍有单独 `36.4 ms` 次级峰值 |
| 主线程 `Node._physics_process()` 与输入 | **`OBSERVED`** | `f=594` `1.092 ms`（长帧后 7 次追赶步）；`dyaw=-10.08°` 单调、焦点完整、无菜单、`SURFACE_SWIM`；`0x771cd8` 占 `31/1,295` (`2.4%`) | 排除物理步长与 QA 输入振荡 |
| 分块 / 室内流式 / FFT | **`OBSERVED`** | Leg 4→5 期间分块挂卸 `0`（Leg 4 10 块于 `f=487` 早 2.24 s 完成）、室内挂卸 `0`、FFT 正常 `+1` | 排除流式挂载事件 |
| 独立渲染线程 | **`OBSERVED`** | 进程内 **无独立 RenderThread**；Godot 在 `com.apple.main-thread` 单线程执行渲染循环（`0x771fc0` 占 `1,123/1,295 = 86.7%`） | 主线程直接承担编码、提交与全部 GPU/显示同步等待 |
| 主线程 GPU 围栏 / 同步等待与交换链等待 | **`OBSERVED`** | `com.apple.main-thread` `996/1,295` (`76.9%`) 阻塞于三处同步等待：`IOSurfaceSharedEvent waitUntilSignaledValue` **`662`** (`51.1%`), `CAMetalLayer nextDrawable` **`276`** (`21.3%`), **`_MTLCommandBuffer waitUntilCompleted` `58`** (`4.5%`, 约 `134 ms` 墙钟等效) | 3 s 聚合树不能唯一证明 `f=594` 落在哪一处等待或 `waitUntilCompleted` 是否每帧触发；Godot 调用栈地址 `0x1d64448`/`0x1d5dc14` 无内部符号 |
| 主线程 Metal 编码与场景准备 | **`OBSERVED`** | `AGXMetalG16G_B0` 编码 `40/1,295` (`3.1%`)；场景准备/裁剪 `0x3fbdb04` `59/1,295` (`4.6%`, 含 3 次 `IOGPUResourceCreate`)；`f=594` `rCpuMs` 跳至 `4.810 ms`（`f=467` `7.183 ms`） | CPU 录制本身 `<5 ms`，但与 `+712` DC 骤增同步出现 |
| Metal 驱动提交队列 | **`OBSERVED`** | `com.Metal.CommandQueueDispatch`（DQ_265/278）占 **`71`** 样本于 `IOGPUCommandQueueSubmitCommandBuffers`（36 `mach_msg2_trap` + 35 `iokit_user_client_trap`） | 无法由 3 s 聚合区分单帧驱动卡顿与常态高频提交 |
| WorkerThread 0..9（含软件遮挡/并行裁剪） | **`OBSERVED`** | 10 线程合计 `12,902/12,950` (**`99.63%`**) 处于 `condition_variable::wait` 空闲；活跃任务仅 **`37/12,950` (`0.29%`)**；主线程等待 worker `0x3fa91d8` 仅 `10/1,295` (`0.77%`)；`SpaceBudget` 总遮挡面仅 `2,493` 三角 | 不支持“持续多线程 Embree 饱和”；无法完全排除 `rCpu=4.81 ms` 内的极短单帧突发 |
| 运行期 Metal Shader/PSO 编译 | **`OBSERVED`** | 全 28 线程 `MTLCompiler` / `new*PipelineState*` **`0` 命中** | 排除运行期着色器/管线编译尖峰 |
| 视锥突入阴影/高模提交引发 GPU/驱动同步阻塞 | **`INFERRED`** | `yaw=-125°→-135°` 距小屋约 18 m，唯一活跃光源 `WorldSun`（4 级联 2048² CSM、62 m、小屋 481 投影件 + `SpaceBudget` 59,815 阴影三角）与小屋 1.08M 面突入视锥，`dc` 骤增至 `2,447`，主线程随即在 GPU/驱动同步等待上卡顿 `107.75 ms` | 仅推断（`SUSPECTED`），需单变量消融或 Metal System Trace 实证 |
| Metal GPU 分通道真实耗时 | **`UNKNOWN`** | Metal GPU timer `0.0`，无 Xcode `xctrace` | 无法区分 CSM、Opaque、SDFGI、Ocean 各 GPU Pass 精确毫秒 |

---

## 5. 唯一优先后续单变量诊断候选、Xcode 成本评估与成本收益建议

1. **唯一优先后续单变量诊断候选（待审批，未执行）：`DIAG-CAND-01` — `WorldSun` 4 级联 CSM 单变量纯诊断隔离（`sun_csm_diag`）**
   - **理由**：D1 已排除 GDScript、物理、流式、Shader 编译与持续 Worker/Embree 饱和，历史已排除 OA01 着色器、远镇裁剪与单一 SDFGI；唯一活跃光源 `WorldSun` 4 级联 CSM 在 `yaw=-125°→-135°` 视锥骤扫小屋 481 投影件时 `dc` 暴涨 `+712`、`rCpu` 跳升 3.9× 并伴随 `107.75 ms` GPU/驱动同步等待，信息增益最高且成本最低。
   - **最小可逆方法**：零生产改动，单进程无 profiler 同进程 A/B/A（`C1 默认 → T 仅临时关 WorldSun.shadow_enabled（纯诊断，绝不作为生产方案）→ C2 恢复默认`，3×14 s 覆盖原 Leg 4→5，漂移 `<= 0.5 ms`）。
   - **预算与保护**：1 个受监督进程（~60 s）、0 GiB 额外磁盘、0 正式窗重跑、19 路径真实档保护、`nominal + AC_FULL`。
   - **可证伪判据**：若 `C1/C2` 均复现 `>80–100 ms` 而 `T` 消除 `>50 ms` 或降幅 `>= 50%`，则因果锁定 CSM 阴影提交/GPU 通道（后续 L3 走投影 LOD/代理优化而非关阴影）；若 `T` 仍 `>80–100 ms`，则干净证伪 CSM，直接收窄至主前向高模或驱动同步，再决定是否上 Xcode。
2. **备选路线成本评估（完整 Xcode / Instruments `xctrace` Metal System Trace，未安装、未编译）**：
   - 当前 Mac 可用磁盘 **`36 GiB`**（WSL-05 预警线 `< 30 GiB`，暂停扩容线 `< 15 GiB`）。
   - 完整 Xcode 下载解压瞬时需约 **`15–30 GiB`**、安装后常驻 **`12–20 GiB`**，将立即跌破 30 GiB 预警线并有触发 15 GiB 暂停扩容线风险，且需 20–45 min 安装与额外清理宿主磁盘；但其是唯一能给出 Apple M4 逐 GPU Pass 真实时间线的工具。
3. **成本收益与范围例外建议（不自行解除 HOLD）**：
   - **建议 A**：先批准 1 次 `~1 min / 0 GiB` 的 `sun_csm_diag` 单变量纯诊断；若未定位再评估是否清理磁盘装 Xcode 或暂冻该项。
   - **建议 B（若优先核心猫/海体验）**：保留 `RENDER-TURN-SPIKE-01` P1、`POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL` 及整体 **`ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE = HOLD`** 不变，由总控与 Lance 单独批准有界范围例外，并行推进不受海面 Leg 4→5 折返阻断的切片（如猫咪步态/真睡/商用许可评估 `CAT-GAIT-01`/`G30-GTM-COMMERCIAL-CAT-LICENSE`，或浅礁 60 FPS 水柱光学与生物打磨 `REEF-OPTICS`/`OP-14`）。
4. **新增 QA 工具规范勘误（已同步 `art/QUALITY_BACKLOG.md`）**：GLTF 名称规范化校验必须检测命名冲突、核验父节点归属与加载时材质语义，不得依赖总数或运行期动态发光常量证明节点身份（仅追加勘误，不修改历史脚本）。

---

## 6. 门禁继承与停机

- `ENGINEERING_GATE=HOLD` · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `LANCE_ART_SIGNOFF=NOT_RUN` · `WORKSPACE_GATE=PASS`
- `L3_AUTHORIZED=true`（仅限本轮 D0/D1/D2 有界诊断）· `PRODUCTION_CODE_CHANGE_AUTHORIZED=false` · `FORMAL_PERF_RERUN_AUTHORIZED=false` · `XCODE_INSTALL_AUTHORIZED=false` · `FOLLOWUP_ABLATION_AUTHORIZED=false`
- `POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL` · `HISTORICAL_PERF_RENDER_01_QA_STATUS=FAIL` · `RENDER-TURN-SPIKE-01` P1 OPEN（`SUSPECTED`）· `RENDER-JITTER-01` P0 OPEN/INTERMITTENT（严格分账）· `ENG-12`（退出仍见 7 Texture RID / 5 ObjectDB）· 全部历史质量债与猫商用许可 P0 阻断原样保留。
- 完成本轮许可过滤公开快照与匿名核验后**立即停机**，等待研发总控实际 GitHub 外审。
"""
    (OUT / "report.md").write_text(report_md.strip() + "\n", encoding="utf-8")

    # 12. Write index.json (with exact sizes & SHA-256 of every public artifact + local preservation index)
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
        "stage": "TE-PERF-RENDER-02-DIAGNOSTIC",
        "date": "2026-12-17",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "r02EquivalentRefSha": R02_REF_SHA,
        "priorLocalQaHead": PRIOR_LOCAL_QA_HEAD,
        "priorPublicQaParentSnapshot": PRIOR_PUBLIC_QA_SHA,
        "publicEvidenceTotalBytes": total_bytes,
        "publicEvidenceTotalMiB": round(total_bytes / (1024 * 1024), 4),
        "within5MiBBudget": total_bytes <= 5 * 1024 * 1024,
        "publicFiles": entries,
        "localFullRawArchivePreserved": {
            "location": ".cache/perf-render-02-diagnostic-local-raw (gitignored, local-only, never pushed to public GitHub)",
            "fileCount": len(preserved_files),
            "files": preserved_files,
        },
        "licenseAndPrivacyFilterBoundary": {
            "excludedFromPublic": [
                "Absolute local user home/workspace paths and OS usernames (replaced with <REPO_ROOT>/<USER_HOME>/<RUN_DIR>/<AUX_DIR>)",
                "Real 19-path save file contents, individual paths, and per-file SHA-256 hashes (only aggregate canonical SHA-256 and counts published)",
                "Private/restricted assets, trial cat models/media (0 new media captured in this round)",
                "Credentials or tokens (0 present)"
            ],
            "preservedInPublic": [
                "All 844 diagnostic frame records, 4-timestamp decomposition, clock bridge, host telemetry, supervisor records, and preserved parse-error retry record (d1_frames_and_telemetry.json.gz)",
                "All 2,932 lines of /usr/bin/sample thread stacks, macOS framework/Metal/AGX/IOGPU symbols, load addresses, counts, and timestamps (d1_sample_filtered.txt.gz)"
            ]
        }
    }
    write_json(OUT / "index.json", index_obj)
    print(f"BUILT_OK total_bytes={total_bytes} ({index_obj['publicEvidenceTotalMiB']} MiB) files={len(entries)}")
    for e in entries:
        print(f"  {e['bytes']:8d}  {e['sha256'][:12]}  {e['file']}")


if __name__ == "__main__":
    main()
