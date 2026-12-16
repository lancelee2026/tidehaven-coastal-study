"""Build minimal raw evidence and recomputed summaries for TE-OCEAN-ART-01-R01 HOLD independent L2 QA."""
from __future__ import annotations

import gzip
import hashlib
import json
import math
import subprocess
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[3]
OUT_DIR = ROOT / "handoff/evidence/ocean-art-01-r01-qa"
RAW_DIR = OUT_DIR / "raw"

LOCKED_PROD_SHA = "26b08b63a9db1f0c3e27241d77d334912c94aa9d"
DEV_LOCAL_HEAD = "71edf1caf6203631daafca365a1f0e81bf6418e1"
DEV_PUBLIC_SNAPSHOT = "e511ba49f6cc4c8d7ce8ab1e62de42f486aa7fbc"
PARENT_PUBLIC_SNAPSHOT = "2280303277ab9939915e20ce63b50418ee947ebd"
OA01_PROD_SHA = "11f9ac060c4beb33ad23804d4b56cabf2d2fdda9"
HIST_PUBLIC_SHA = "0296d6c20f1ddc6149a0e090f701776409ab3262"
HIST_LOCAL_SHA = "8848c1f22a7bd1fa1d2f4b584a629fd587a4a5cf"

RUNS = {
    "g34c-off": Path("/tmp/oa01-r01-qa-g34c-off.aqtSOPjH"),
    "shore-on": Path("/tmp/oa01-r01-qa-shore-on.uwtOH7ft"),
    "shore-off": Path("/tmp/oa01-r01-qa-shore-off.yo2TdhWy"),
    "aba": Path("/tmp/oa01-r01-qa-aba.gK1SZX6T"),
}

SAVES_BEFORE = Path("/tmp/oa01-r01-qa-saves-before.6865To")
SAVES_AFTER = Path("/tmp/oa01-r01-qa-saves-after.mIKGgw")
GLSL_CHECK_TMP = Path("/tmp/r01_qa_glsl_check.json")


def sha256_bytes(b: bytes) -> str:
    return hashlib.sha256(b).hexdigest()


def pct_floor(arr: list[float], p: float) -> float:
    a = sorted(arr)
    idx = max(0, min(len(a) - 1, int(math.floor(len(a) * p / 100.0))))
    return round(a[idx], 3)


def pct_nr(arr: list[float], p: float) -> float:
    a = sorted(arr)
    idx = max(0, min(len(a) - 1, int(math.ceil(len(a) * p / 100.0)) - 1))
    return round(a[idx], 3)


def write_json(path: Path, data: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")


def gzip_copy(src: Path, dst: Path) -> tuple[str, int]:
    raw = src.read_bytes()
    orig_sha = sha256_bytes(raw)
    dst.parent.mkdir(parents=True, exist_ok=True)
    gz = gzip.compress(raw, compresslevel=9, mtime=0)
    dst.write_bytes(gz)
    return orig_sha, len(gz)


def verify_protected_trees() -> dict[str, Any]:
    godot_diff = subprocess.check_output(
        ["git", "-C", str(ROOT), "diff", "--name-status", LOCKED_PROD_SHA, "--", "godot/"]
    ).decode().strip()
    hist_paths = [
        "handoff/evidence/ocean-art-01-r01",
        "handoff/evidence/ocean-art-01-qa",
        "handoff/evidence/ocean-art-01",
        "tools/godot/ocean_art_01",
        "tools/godot/ocean_art_01_qa",
        "tools/godot/ocean_art_01_r01",
        "tools/godot/ocean_energy_s1",
    ]
    hist_diff = subprocess.check_output(
        ["git", "-C", str(ROOT), "diff", "--name-status", DEV_LOCAL_HEAD, "--", *hist_paths]
    ).decode().strip()
    godot_blob_count = len(
        subprocess.check_output(["git", "-C", str(ROOT), "ls-tree", "-r", "--name-only", LOCKED_PROD_SHA, "godot/"]).decode().splitlines()
    )
    return {
        "godotDiffVsLockedProdSha": [] if not godot_diff else godot_diff.splitlines(),
        "godotBlobsVerifiedUnchanged": godot_blob_count,
        "historicalEvidenceAndToolsDiffVs71edf1ca": [] if not hist_diff else hist_diff.splitlines(),
        "protectedPathsChecked": hist_paths,
        "allProtectedUnchanged": (not godot_diff and not hist_diff),
    }


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    RAW_DIR.mkdir(parents=True, exist_ok=True)

    # 1. Copy GLSL equivalence output
    glsl_data = json.loads(GLSL_CHECK_TMP.read_text())
    write_json(OUT_DIR / "glsl-equivalence.json", glsl_data)

    # 2. Archive raw run files
    run_index: dict[str, Any] = {}
    loaded: dict[str, dict[str, Any]] = {}
    for name, rdir in RUNS.items():
        orig_shas = {}
        gz_bytes = {}
        for kind in ("host", "supervisor", "run"):
            s, n = gzip_copy(rdir / f"{kind}.json", RAW_DIR / f"{name}.{kind}.json.gz")
            orig_shas[kind] = s
            gz_bytes[kind] = n
        rd = json.loads((rdir / "run.json").read_text())
        sd = json.loads((rdir / "supervisor.json").read_text())
        hd = json.loads((rdir / "host.json").read_text())
        loaded[name] = {"run": rd, "supervisor": sd, "host": hd}
        run_index[name] = {
            "tmpDir": str(rdir),
            "productionSourceSha": rd.get("manifest", {}).get("productionSourceSha"),
            "manifestErrors": rd.get("manifestErrors", []),
            "checks": rd.get("checks", {}),
            "supervisor": sd,
            "originalSHA256": orig_shas,
            "gzBytes": gz_bytes,
        }

    # 3. Build A/B/A attribution summary
    aba_r = loaded["aba"]["run"]
    aba_h = loaded["aba"]["host"]
    aba_s = loaded["aba"]["supervisor"]
    samples = aba_h.get("samples", [])
    seg_summaries = []
    for w, seg in zip(aba_r["windows"], aba_r["abaSegments"]):
        raw = w["rawFrameMs"]
        secs = sum(raw) * 0.001
        fps = len(raw) / secs
        mean_ms = sum(raw) / len(raw)
        t0, t1 = w["startUnix"], w["endUnix"]
        win_host = [x for x in samples if t0 <= x["unixSec"] <= t1]
        cpu = seg["timerCpuMs"]
        gpu = seg["timerGpuMs"]
        gpu_nz = sum(1 for x in gpu if x > 0.0)
        seg_summaries.append({
            "label": w["label"],
            "mode": seg["mode"],
            "n": len(raw),
            "seconds": round(secs, 6),
            "wallSeconds": round(t1 - t0, 6),
            "fps": round(fps, 5),
            "meanMs": round(mean_ms, 5),
            "quantiles": {
                "floor": {"50": pct_floor(raw, 50), "95": pct_floor(raw, 95), "99": pct_floor(raw, 99)},
                "nr": {"50": pct_nr(raw, 50), "95": pct_nr(raw, 95), "99": pct_nr(raw, 99)},
            },
            "maxMs": round(max(raw), 3),
            "over23_012Count": sum(1 for x in raw if x > 23.012),
            "over33_333Count": sum(1 for x in raw if x > 33.333),
            "warmupIsolated": seg["warmup"],
            "binding": seg["binding"],
            "fftDelta": seg["fftDelta"],
            "surfaceClockBeforeAfter": [seg["before"]["surfaceClock"], seg["after"]["surfaceClock"]],
            "chunksBeforeAfter": {
                "active": [seg["before"]["chunkActive"], seg["after"]["chunkActive"]],
                "visible": [seg["before"]["chunkVisible"], seg["after"]["chunkVisible"]],
                "loads": [seg["before"]["chunkLoads"], seg["after"]["chunkLoads"]],
                "releases": [seg["before"]["chunkReleases"], seg["after"]["chunkReleases"]],
            },
            "countersBeforeAfter": {
                "drawCalls": [seg["before"]["counters"]["drawCalls"], seg["after"]["counters"]["drawCalls"]],
                "triangles": [seg["before"]["counters"]["triangles"], seg["after"]["counters"]["triangles"]],
                "nodeCount": [seg["before"]["counters"]["nodeCount"], seg["after"]["counters"]["nodeCount"]],
                "resourceCount": [seg["before"]["counters"]["resourceCount"], seg["after"]["counters"]["resourceCount"]],
                "vramMiB": [seg["before"]["counters"]["vramMiB"], seg["after"]["counters"]["vramMiB"]],
            },
            "catBeforeAfter": [seg["before"]["catState"], seg["after"]["catState"]],
            "cpuRenderMs": {
                "n": len(cpu),
                "p50": pct_nr(cpu, 50),
                "p95": pct_nr(cpu, 95),
                "max": round(max(cpu), 3),
            },
            "gpuRenderPassTiming": "UNKNOWN (Godot 4.7.2 Metal viewport_get_measured_render_time_gpu returned 0.0 for all frames)",
            "gpuNonzeroSamples": gpu_nz,
            "hostSamplesInWindow": [
                {
                    "offsetSec": round(x["unixSec"] - t0, 3),
                    "thermalState": x.get("thermalState"),
                    "powerMode": x.get("powerMode"),
                    "systemLoadApiW": x.get("systemLoadApiW"),
                    "deviceGpuBusy": x.get("deviceGpuBusy"),
                    "godotCpuPct": x.get("godotCpuPct"),
                    "godotRssMiB": x.get("godotRssMiB"),
                }
                for x in win_host
            ],
        })

    a1, b, a2 = seg_summaries
    aba_out = {
        "task": "TE-OCEAN-ART-01-R01-HOLD-INDEPENDENT-QA",
        "classification": "SINGLE_PROCESS_FIXED_VANTAGE_SHORT_DIAGNOSTIC_ATTRIBUTION",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "vantage": aba_r.get("vantage"),
        "supervisor": aba_s,
        "manifestErrors": aba_r.get("manifestErrors", []),
        "checks": aba_r.get("checks", {}),
        "segments": seg_summaries,
        "deltas": {
            "B_minus_A1": {
                "fps": round(b["fps"] - a1["fps"], 4),
                "meanMs": round(b["meanMs"] - a1["meanMs"], 4),
                "p50NrMs": round(b["quantiles"]["nr"]["50"] - a1["quantiles"]["nr"]["50"], 3),
                "p95NrMs": round(b["quantiles"]["nr"]["95"] - a1["quantiles"]["nr"]["95"], 3),
                "p99NrMs": round(b["quantiles"]["nr"]["99"] - a1["quantiles"]["nr"]["99"], 3),
            },
            "A2_minus_B": {
                "fps": round(a2["fps"] - b["fps"], 4),
                "meanMs": round(a2["meanMs"] - b["meanMs"], 4),
                "p50NrMs": round(a2["quantiles"]["nr"]["50"] - b["quantiles"]["nr"]["50"], 3),
                "p95NrMs": round(a2["quantiles"]["nr"]["95"] - b["quantiles"]["nr"]["95"], 3),
                "p99NrMs": round(a2["quantiles"]["nr"]["99"] - b["quantiles"]["nr"]["99"], 3),
            },
            "A2_minus_A1_drift": {
                "fps": round(a2["fps"] - a1["fps"], 4),
                "meanMs": round(a2["meanMs"] - a1["meanMs"], 4),
                "p95NrMs": round(a2["quantiles"]["nr"]["95"] - a1["quantiles"]["nr"]["95"], 3),
            },
            "B_minus_A_mean": {
                "fps": round(b["fps"] - 0.5 * (a1["fps"] + a2["fps"]), 4),
                "meanMs": round(b["meanMs"] - 0.5 * (a1["meanMs"] + a2["meanMs"]), 4),
                "p95NrMs": round(b["quantiles"]["nr"]["95"] - 0.5 * (a1["quantiles"]["nr"]["95"] + a2["quantiles"]["nr"]["95"]), 3),
            },
        },
        "caveats": [
            "Short fixed-vantage A/B/A diagnostic ONLY; does NOT replace 45s formal moving surface windows and does NOT lift SURFACE_PERFORMANCE_GATE=FAIL or ENGINEERING_GATE=HOLD.",
            "Confirms the ~+2.0 ms mean / +2.3 ms P95 runtime cost of the compiled combined shader (26b08b63, oa01_w=0.0) vs standalone historical 8848c1f2 is cleanly reproducible and reversible within 0.033 ms P95 inside one process under identical visible set, chunks (289), nodes (4045), VRAM (2955.9 MiB), and nominal AC_FULL state.",
            "Does NOT prove a specific Metal hardware micro-bottleneck because Godot 4.7.2 Metal GPU per-pass timer returns 0.0 (UNKNOWN) and no Metal ISA/occupancy profiler was installed.",
            "Host SMC power readout stayed cached at 5.671 W through A1/B and refreshed to 23.641 W during A2 warmup; wattage delta across short windows is NOT used for attribution.",
        ],
    }
    write_json(OUT_DIR / "aba-attribution.json", aba_out)

    # 4. Build shore-triage + real-save protection summary
    sb = SAVES_BEFORE.read_bytes()
    sa = SAVES_AFTER.read_bytes()
    assert sb == sa, "Real saves changed!"
    sb_dict = json.loads(sb)
    present_cnt = sum(1 for v in sb_dict.values() if v != "absent")
    absent_cnt = sum(1 for v in sb_dict.values() if v == "absent")

    def summarize_shore(tag: str) -> dict[str, Any]:
        rd = loaded[tag]["run"]
        sd = loaded[tag]["supervisor"]
        st = rd["shoreTriage"]
        return {
            "supervisor": sd,
            "manifestErrors": rd.get("manifestErrors", []),
            "oa01Enabled": rd.get("oa01Enabled"),
            "oaWeight": rd.get("manifest", {}).get("oaWeight"),
            "s2bWeight": rd.get("manifest", {}).get("s2bWeight"),
            "checks": rd.get("checks", {}),
            "shoreLoopDiag": rd.get("shoreLoopDiag", {}),
            "stages": st.get("stages", {}),
            "rayProbes": st.get("rayProbes", {}),
            "phaseCollisionSummary": {
                phase: {k: {"count": v["count"], "firstPoint": v["first"]["point"], "firstNormal": v["first"]["normal"]} for k, v in cols.items()}
                for phase, cols in st.get("phaseCollisions", {}).items()
            },
        }

    shore_out = {
        "task": "TE-OCEAN-ART-01-R01-HOLD-INDEPENDENT-QA",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "shoreLoopGate": "FAIL",
        "triageConclusion": {
            "downReachedFalseCause": "DIAGNOSTIC_ROUTE_DEPTH_MISMATCH: After 5.0s W walk from settled beach position (4.839, 2.956), player reaches x~21.1, z~2.96 where seabed CoastalTerrainCollider sits at y=-0.915/-0.911m (water depth ~0.92m). Hardcoded dive target y=-1.35m lies ~0.44-0.46m below solid terrain; player correctly enters SUBMERGED (mode=2) and rests on seabed without clipping.",
            "backReachedFalseCause": "DIAGNOSTIC_ROUTE_TARGET_INSIDE_STATIC_ROCK: Hardcoded shore target (4.5, 2.2) is occupied vertically (y=1.956m) by SeaArtA02 static berm rock /root/Main/WorldLoader/SeaArtA02/A02PrivateCoastEntities/A02RockCollider_berm_anchor_n1. During 0.65s initial settle, physics pushes player 0.8287m away to (4.839, 0.543, 2.956) (already >0.65m). On return, player cleanly transitions SURFACE_SWIM->LAND and stops against the rock east face (normal [0.913, 0, -0.408]) at (5.415, 0.388, 2.003), dist=0.936m > 0.65m.",
            "onOffParity": "Identical failure mode and colliders in both OA01 ON (0.9362m, bed -0.915m) and OA01 OFF (0.9359m, bed -0.911m). Not an OA01/R01 shader or water-mode/collision regression; SHORE_LOOP remains FAIL under unmodified original route criteria.",
        },
        "runs": {
            "shore-on": summarize_shore("shore-on"),
            "shore-off": summarize_shore("shore-off"),
        },
        "g34cOffCleanProbe": {
            "supervisor": loaded["g34c-off"]["supervisor"],
            "manifestErrors": loaded["g34c-off"]["run"].get("manifestErrors", []),
            "hasConflictingG34cFlags": loaded["g34c-off"]["run"]["manifest"].get("hasConflictingG34cFlags"),
            "g34cFlagOn": loaded["g34c-off"]["run"]["manifest"].get("g34cFlagOn"),
            "g34cFlagOff": loaded["g34c-off"]["run"]["manifest"].get("g34cFlagOff"),
            "g34cEnabled": loaded["g34c-off"]["run"]["manifest"].get("g34cEnabled"),
            "g34cGear": loaded["g34c-off"]["run"]["manifest"].get("g34cGear"),
            "g34cCatalog": loaded["g34c-off"]["run"]["manifest"].get("g34cCatalog"),
            "oceanS2bEnabled": loaded["g34c-off"]["run"]["manifest"].get("oceanS2bEnabled"),
            "oceanArt01Enabled": loaded["g34c-off"]["run"]["manifest"].get("oceanArt01Enabled"),
            "lifeArt02Enabled": loaded["g34c-off"]["run"]["manifest"].get("lifeArt02Enabled"),
            "lifeArt03Enabled": loaded["g34c-off"]["run"]["manifest"].get("lifeArt03Enabled"),
            "s2bWeight": loaded["g34c-off"]["run"]["manifest"].get("s2bWeight"),
            "waveWeight": loaded["g34c-off"]["run"]["manifest"].get("waveWeight"),
            "oaWeight": loaded["g34c-off"]["run"]["manifest"].get("oaWeight"),
            "shaderResourcePath": loaded["g34c-off"]["run"]["manifest"].get("shaderResourcePath"),
            "exit2RootCause": "Zero conflicting CLI flags; gameExit=2 came strictly from inherited tools/godot/g34c/independent_performance.gd:5 checking `_arg('--g34c-case','outer') != 'outer-off'` while probe passed `--g34c-case off` (and o0_audit.gd:28 does not strip G34C_CANDIDATE_MISMATCH). Live cascade bindings verified; 0 retries per 1-probe budget cap.",
        },
        "realSaveProtection": {
            "pathsChecked": len(sb_dict),
            "presentCount": present_cnt,
            "absentCount": absent_cnt,
            "allIdenticalBeforeAfter": (sb == sa),
            "beforeAggregateSha256": sha256_bytes(sb),
            "afterAggregateSha256": sha256_bytes(sa),
            "matchesR01BeforeAfterAggregate": sha256_bytes(sb) == "1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412",
            "privacyNote": "Save contents and per-file hashes omitted from public snapshot.",
        },
        "inheritedProtectionNotRerun": {
            "v06WaterlineCrossings": "Inherited PASS_SCOPED from R01 protect-on on 26b08b63 (3/3 cycles).",
            "v08BoatLifecycle": "Inherited PASS_SCOPED from R01 protect-on on 26b08b63 (13.86m sail, dryHullActive=true, reboardedSameHull=true).",
            "fftPauseResume": "Inherited PASS_SCOPED from R01 protect-on on 26b08b63 (away delta=0, sea resume delta=62).",
        },
    }
    write_json(OUT_DIR / "shore-triage.json", shore_out)

    # 5. Gates JSON
    gates = {
        "task": "TE-OCEAN-ART-01-R01",
        "phase": "HOLD_INDEPENDENT_TARGETED_QA_L2",
        "date": "2026-12-17",
        "independenceDisclosure": {
            "sessionType": "Clean independent Antigravity Gemini 4 Neon (High) session with zero prior development context; no Astra High or extra high-reasoning subagents invoked.",
            "modelIndependenceBoundary": "Codex Medium window was not used; same-vendor model family boundary explicitly disclosed per Section 1.",
            "productionCodeDiffLines": 0,
            "retriesUsed": 0,
        },
        "anchors": {
            "lockedProductionSourceSha": LOCKED_PROD_SHA,
            "r01FirstPublicDevSnapshot": DEV_PUBLIC_SNAPSHOT,
            "parentPublicSnapshot": PARENT_PUBLIC_SNAPSHOT,
            "devLocalHead": DEV_LOCAL_HEAD,
            "priorOa01ProdSha": OA01_PROD_SHA,
            "historicalPreOa01PublicBaseline": HIST_PUBLIC_SHA,
            "historicalLocalMetadataBaseline": HIST_LOCAL_SHA,
        },
        "gates": {
            "ROLLBACK_EQUIVALENCE": "PASS_SCOPED",
            "G34C_OFF_PROBE_EXIT": "PARTIAL",
            "SURFACE_PERFORMANCE_GATE": "FAIL",
            "ABA_SHORT_ATTRIBUTION": "PASS_SCOPED_DIAGNOSTIC_ONLY",
            "V06_V08_PROTECTION": "PASS_SCOPED",
            "SHORE_LOOP": "FAIL",
            "RESOURCE_RESIDENCE_GATE": "PARTIAL",
            "SUPERVISION_EXIT_STATUS": "PASS_QA_RUNS_LOGGER_ZERO",
            "WORKSPACE_GATE": "PASS",
            "QA_LEVEL": "L2",
            "QA_STATUS": "FAIL",
            "PRIOR_OA01_QA_STATUS": "FAIL",
            "ENGINEERING_GATE": "HOLD",
            "PRODUCT_GATE": "HOLD",
            "PRODUCTION_GATE": "HOLD",
            "LANCE_ART_SIGNOFF": "NOT_RUN",
        },
        "retainedDebtAndBlockers": [
            "PRIOR_OA01_QA_STATUS=FAIL (retained verbatim)",
            "SURFACE_PERFORMANCE_GATE=FAIL (A 23.300 / B 25.061 / C 25.258 ms > 23.012 ms; Leg-5 >100ms turn spike in all three)",
            "SHORE_LOOP=FAIL under unmodified (4.5,2.2)<=0.65m & -1.35m criteria (triaged to diagnostic route vs A02RockCollider_berm_anchor_n1 & -0.91m seabed)",
            "RENDER-JITTER-01 (P0, OPEN)",
            "ENG-12 (Texture RID / ObjectDB exit warnings, OPEN)",
            "OP-25 / PERF-THERMAL-01 (GPU pass timing UNKNOWN, long-term thermal/release equivalence OPEN)",
            "SEA-01-LIFECYCLE-EQUIV (OPEN)",
            "G30-GTM-COMMERCIAL-CAT-LICENSE (P0 commercial release blocker, OPEN)",
            "REEF-OPTICS / OUT-05 / OP-11 / OP-14 / OP-16 / OP-17 (OPEN)",
        ],
        "authorizedNextStage": False,
    }
    write_json(OUT_DIR / "gates.json", gates)

    # 6. Index JSON
    protected = verify_protected_trees()
    assert protected["allProtectedUnchanged"], f"Protected tree mutated: {protected}"
    index = {
        "task": "TE-OCEAN-ART-01-R01-HOLD-INDEPENDENT-QA",
        "date": "2026-12-17",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "retriesUsed": 0,
        "protectedVerification": protected,
        "files": {
            "report": "report.md",
            "gates": "gates.json",
            "glslEquivalence": "glsl-equivalence.json",
            "abaAttribution": "aba-attribution.json",
            "shoreTriage": "shore-triage.json",
        },
        "abortedInvocations": [
            {
                "tmpDir": "/tmp/oa01-r01-qa-shore-on.kAYjGAvS",
                "reason": "GDScript parse error before world load (member name _trace collided with parent life_runner.gd + untyped := inference); fixed in QA private script before executing the single ON/OFF shore-triage pair.",
            }
        ],
        "runs": run_index,
        "failuresAndNonZeroExits": [
            {
                "run": "g34c-off",
                "type": "INHERITED_GUARD_CASE_TAG_EXIT",
                "detail": "gameExit=2, loggerExit=0, hasConflictingG34cFlags=false; inherited g34c/independent_performance.gd:5 requires --g34c-case outer-off; live cascade bindings verified; 0 retries.",
            },
            {
                "run": "shore-on",
                "type": "SHORE_LOOP_FAIL",
                "detail": "gameExit=1, loggerExit=0, shoreLoop=false (downReached=false at CoastalTerrainCollider y=-0.915m; backReached=false at A02RockCollider_berm_anchor_n1 dist=0.9362m > 0.65m, finalMode=LAND).",
            },
            {
                "run": "shore-off",
                "type": "SHORE_LOOP_FAIL",
                "detail": "gameExit=1, loggerExit=0, shoreLoop=false (downReached=false at CoastalTerrainCollider y=-0.911m; backReached=false at A02RockCollider_berm_anchor_n1 dist=0.9359m > 0.65m, finalMode=LAND).",
            },
        ],
    }
    write_json(OUT_DIR / "index.json", index)
    print("Built QA evidence pack in", OUT_DIR)
    print("Protected check:", protected)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
