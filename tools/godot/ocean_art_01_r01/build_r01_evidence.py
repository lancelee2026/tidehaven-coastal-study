#!/usr/bin/env python3
"""Build TE-OCEAN-ART-01-R01 evidence pack from supervised raw runs and R0 static proof."""
import gzip
import hashlib
import json
import subprocess
import sys
from itertools import groupby
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/godot/ocean_art_01_qa"))
from score import load, score  # noqa: E402
from turns import profile as turn_profile  # noqa: E402

LOCKED_PROD_SHA = "26b08b63a9db1f0c3e27241d77d334912c94aa9d"
PARENT_PUBLIC_SHA = "2280303277ab9939915e20ce63b50418ee947ebd"
PRIOR_PROD_SHA = "11f9ac060c4beb33ad23804d4b56cabf2d2fdda9"
HIST_PUBLIC_SHA = "0296d6c20f1ddc6149a0e090f701776409ab3262"
HIST_LOCAL_SHA = "8848c1f22a7bd1fa1d2f4b584a629fd587a4a5cf"
PRIOR_LOCAL_HEAD = "e38167169ae05ad9bd917a95a6c5749fb671de04"

RUN_DIRS = {
    "surface-hist": Path("/tmp/oa01-r01-surface-hist.seSyLzDd"),
    "surface-off": Path("/tmp/oa01-r01-surface-off.bhcm40sW"),
    "surface-on": Path("/tmp/oa01-r01-surface-on.j8doM1hJ"),
    "protect-on": Path("/tmp/oa01-r01-protect-on.JLgBMOce"),
    "views-hist": Path("/tmp/oa01-r01-views-hist.vsEMnN6h"),
    "views-off": Path("/tmp/oa01-r01-views-off.itSHqwus"),
    "views-on": Path("/tmp/oa01-r01-views-on.uaquNLR7"),
    "flags-s2b-off": Path("/tmp/oa01-r01-flags-s2b-off.kfCixXwo"),
    "flags-g34c-off": Path("/tmp/oa01-r01-flags-g34c-off.vuVewnVF"),
}

OUT = ROOT / "handoff/evidence/ocean-art-01-r01"


def sha256_bytes(b: bytes) -> str:
    return hashlib.sha256(b).hexdigest()


def write_json(path: Path, obj: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(obj, ensure_ascii=False, indent=2) + "\n")


def make_triptych(vid: str, out_jpg: Path, clocks: dict) -> dict:
    imgs = [
        ("A: Hist 8848c1f2", RUN_DIRS["views-hist"] / f"{vid}_hist.jpg", clocks["hist"]),
        ("B: R01 OFF (26b08b63)", RUN_DIRS["views-off"] / f"{vid}_off.jpg", clocks["off"]),
        ("C: R01 ON (26b08b63)", RUN_DIRS["views-on"] / f"{vid}_on.jpg", clocks["on"]),
    ]
    pw, ph = 640, 360
    bar_h = 26
    canvas = Image.new("RGB", (pw * 3, ph + bar_h), (18, 22, 28))
    draw = ImageDraw.Draw(canvas)
    for idx, (label, jp, clk) in enumerate(imgs):
        im = Image.open(jp).convert("RGB").resize((pw, ph), Image.Resampling.LANCZOS)
        x0 = idx * pw
        canvas.paste(im, (x0, bar_h))
        txt = f"{label} | t={clk:.3f}s" if clk is not None else label
        draw.text((x0 + 10, 6), txt, fill=(235, 240, 246))
        if idx > 0:
            draw.line([(x0, 0), (x0, ph + bar_h)], fill=(60, 72, 86), width=2)
    out_jpg.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_jpg, format="JPEG", quality=84, optimize=True)
    raw = out_jpg.read_bytes()
    return {"file": f"media/{out_jpg.name}", "bytes": len(raw), "sha256": sha256_bytes(raw), "size": [pw * 3, ph + bar_h]}


def main() -> int:
    raw_dir = OUT / "raw"
    media_dir = OUT / "media"
    raw_dir.mkdir(parents=True, exist_ok=True)
    media_dir.mkdir(parents=True, exist_ok=True)

    # 1. R0 static equivalence report
    subprocess.run(
        [sys.executable, "-B", str(ROOT / "tools/godot/ocean_art_01_r01/verify_r0_equivalence.py"), str(OUT / "r0-equivalence.json")],
        check=True,
    )

    # 2. Archive all 9 supervised triplets deterministically with privacy check
    provenance = {}
    scored_all = {}
    for name, p in RUN_DIRS.items():
        assert p.is_dir(), f"Missing run dir: {p}"
        d = load(p, "run")
        m = d["manifest"]
        assert m["productionSourceSha"] == LOCKED_PROD_SHA
        assert m["sessionPath"] == str(p / "slot.json")
        assert m["currentWorld"] == "town"
        entry = {
            "tmpDir": str(p),
            "productionSourceSha": m["productionSourceSha"],
            "mode": d.get("r01Mode", d.get("tag")),
            "manifestErrors": d.get("manifestErrors", []),
            "checks": d.get("checks", {}),
            "originalSHA256": {},
            "gzBytes": {},
        }
        for part in ("host", "supervisor", "run"):
            b = (p / f"{part}.json").read_bytes()
            assert not any(tok in b for tok in (b"/Users/", b"BEGIN PRIVATE", b"ghp_", b"github_pat_", b"Bearer ")), f"Privacy hit in {name}/{part}"
            entry["originalSHA256"][part] = sha256_bytes(b)
            gz = gzip.compress(b, mtime=0)
            gz_path = raw_dir / f"{name}.{part}.json.gz"
            gz_path.write_bytes(gz)
            entry["gzBytes"][part] = len(gz)
        provenance[name] = entry
        scored_all[name] = score(raw_dir / name)

    # 3. Performance & turn profiling for A/B/C
    abc_runs = {}
    abc_turns = {}
    for key in ("surface-hist", "surface-off", "surface-on"):
        sc = scored_all[key]
        tp = turn_profile(raw_dir / key)
        d = load(raw_dir / key, "run")
        w0 = sc["windows"][0]
        w0["over23_012Count"] = tp["aboveBudget"]
        w0["allowedOver23_012ForNR"] = tp["allowedForNR"]
        w0["distanceM"] = d.get("motion", {}).get("distanceM")
        w0["entryTicksMs"] = d.get("entryTicksMs")
        w0["catSequence"] = [k for k, _ in groupby(d["route"], lambda x: x["cat"])]
        w0["scene"] = {
            side: {
                k: d["windows"][0][side][k]
                for k in [
                    "eye", "direction", "weather", "hearth", "fixtures",
                    "visibleLightsCount", "activeShadowLightsCount",
                    "chunkActive", "chunkLoads", "chunkReleases",
                    "catState", "waterMode", "cameraUsesOverrideEnvironment",
                ]
            }
            for side in ("before", "after")
        }
        w0["tileRanges"] = {
            k: [min(r[k] for r in d["route"]), max(r[k] for r in d["route"])]
            for k in ("active", "visible", "loaded", "released", "aboveFar", "outcropShadows")
        }
        w0["lateFrames"] = [r for r in d["route"] if r["frameEnd"] in w0["overIndices0"]["50"]]
        w0["gpuPassTimingStatus"] = "UNKNOWN (Godot 4.7 Metal viewport_get_measured_render_time_gpu returns 0.0)"
        w0["classification"] = "HISTORICAL_SHADER_DIAGNOSTIC" if key == "surface-hist" else "FINAL_SOURCE_FORMAL_WINDOW"
        if key == "surface-hist":
            sc["histShaderDiagnostic"] = d["manifest"].get("histShaderDiagnostic")
        abc_runs[key] = sc
        abc_turns[key] = tp

    def diff_windows(w_hi, w_lo):
        return {
            "fps": round(w_hi["fps"] - w_lo["fps"], 5),
            "meanMs": round(w_hi["meanMs"] - w_lo["meanMs"], 5),
            "maxMs": round(w_hi["maxMs"] - w_lo["maxMs"], 5),
            "deltaFloorMs": {q: round(w_hi["quantiles"]["floor"][q] - w_lo["quantiles"]["floor"][q], 4) for q in ("50", "95", "99")},
            "deltaNRms": {q: round(w_hi["quantiles"]["nr"][q] - w_lo["quantiles"]["nr"][q], 4) for q in ("50", "95", "99")},
            "over23_012Delta": w_hi["over23_012Count"] - w_lo["over23_012Count"],
            "powerMeanW": round(w_hi["powerMeanW"] - w_lo["powerMeanW"], 4) if (w_hi["powerMeanW"] is not None and w_lo["powerMeanW"] is not None) else None,
            "rssPeakMiB": round(w_hi["rssPeakMiB"] - w_lo["rssPeakMiB"], 2),
            "fftDispatchDeltaDiff": w_hi["fftDispatchDelta"] - w_lo["fftDispatchDelta"],
        }

    w_a = abc_runs["surface-hist"]["windows"][0]
    w_b = abc_runs["surface-off"]["windows"][0]
    w_c = abc_runs["surface-on"]["windows"][0]

    performance_doc = {
        "task": "TE-OCEAN-ART-01-R01",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "historicalShaderRef": f"{HIST_LOCAL_SHA} / {HIST_PUBLIC_SHA}",
        "threshold": {"fpsMin": 45.0, "p95MaxMs": 23.012, "windowMinSec": 45.0},
        "caveats": [
            "A (surface-hist) is a controlled in-memory historical shader diagnostic on the same production scene, NOT an official acceptance run of the full historical 8848c1f2 codebase.",
            "B (surface-off) and C (surface-on) are formal windows on locked production source 26b08b63a9db1f0c3e27241d77d334912c94aa9d.",
            "Single-pair deltas are for controlled-condition attribution only and do not establish long-term thermal/performance equivalence.",
            "GPU per-pass timing is UNKNOWN on Godot 4.7.2 Metal (viewport_get_measured_render_time_gpu returns 0.0).",
            "Formal gate FAIL on A/B does NOT grant a pass to C; all three independently FAIL P95 <= 23.012 ms.",
        ],
        "comparisons": {
            "B_minus_A_r01Off_vs_hist": diff_windows(w_b, w_a),
            "C_minus_B_r01On_vs_r01Off": diff_windows(w_c, w_b),
            "C_minus_A_r01On_vs_hist": diff_windows(w_c, w_a),
            "allThreeNominalFullWindow": all(
                list(w["holdLastStateSeconds"].keys()) == ["nominal"] for w in (w_a, w_b, w_c)
            ),
            "allThreeAcFull": all(w["power"] == ["AC_FULL"] for w in (w_a, w_b, w_c)),
            "allThreeNumericPass": False,
        },
        "runs": abc_runs,
    }
    write_json(OUT / "performance.json", performance_doc)
    write_json(OUT / "turns.json", abc_turns)

    # 4. Protection + 19 real save fingerprints (without publishing private save contents or user hashes)
    prot_run = load(raw_dir / "protect-on", "run")
    prot_sup = load(raw_dir / "protect-on", "supervisor")
    saves_before = json.loads(Path("/tmp/r01-saves-before.json").read_bytes())
    saves_after = json.loads(Path("/tmp/r01-saves-after.json").read_bytes())
    assert saves_before == saves_after and len(saves_before) == 19

    # Summarize shoreBoatFrames mode transitions cleanly
    frames = prot_run.get("shoreBoatFrames", [])
    mode_seq = [(m, len(list(g))) for m, g in groupby(frames, lambda r: r["mode"])]
    protection_doc = {
        "task": "TE-OCEAN-ART-01-R01",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "supervisor": prot_sup,
        "manifestErrors": prot_run.get("manifestErrors", []),
        "checks": prot_run.get("checks", {}),
        "failedChecks": [k for k, v in prot_run.get("checks", {}).items() if v is not True],
        "shoreLoop": prot_run.get("shoreLoopDiag"),
        "shoreBoatFramesCount": len(frames),
        "modeRunLengthSequence": mode_seq,
        "v06WaterlineCrossings": prot_run.get("v06WaterlineCrossings"),
        "v08BoatLifecycle": prot_run.get("v08BoatLifecycle"),
        "fftPauseResume": prot_run.get("fftPauseResume"),
        "realSaveProtection": {
            "pathsChecked": len(saves_before),
            "presentCount": sum(v != "absent" for v in saves_before.values()),
            "absentCount": sum(v == "absent" for v in saves_before.values()),
            "allIdenticalBeforeAfter": saves_before == saves_after,
            "beforeAggregateSha256": sha256_bytes(json.dumps(saves_before, sort_keys=True).encode()),
            "afterAggregateSha256": sha256_bytes(json.dumps(saves_after, sort_keys=True).encode()),
            "privacyNote": "Per-file hashes and save contents are omitted from the public snapshot; aggregate SHA-256 proves 19/19 unchanged.",
        },
        "inheritedFormalEvidenceNotRerunInR01": {
            "shallowReef30s": "Inherited from OA01 independent QA (handoff/evidence/ocean-art-01-qa/performance.json on 11f9ac06: ON 59.967 FPS / P95 21.134 ms, OFF 59.315 FPS / P95 21.635 ms); NOT_RUN in R01.",
            "rainNightV09_15s": "Inherited from OA01 independent QA (ON 49.130 FPS / P95 22.261 ms, OFF 49.197 FPS / P95 22.111 ms, ON relative warning +0.150 ms P95); NOT_RUN in R01.",
            "e01_10min": "NOT_RUN (not authorized in R01).",
        },
    }
    write_json(OUT / "protection.json", protection_doc)

    # 5. Visuals (3-panel triptychs) & Flag cascade summary
    vh = load(raw_dir / "views-hist", "run")
    vo = load(raw_dir / "views-off", "run")
    vn = load(raw_dir / "views-on", "run")
    fs2b = load(raw_dir / "flags-s2b-off", "run")
    fg34c = load(raw_dir / "flags-g34c-off", "run")

    vantage_ids = [
        "V01_surface_day",
        "V01_surface_night",
        "V02_shallow_day",
        "V05_seabed_up_day",
        "V05_seabed_up_night",
        "V07_shore_rocks_day",
        "V09_cottage_window_day",
        "V09_cottage_window_night",
    ]
    triptych_vids = [
        "V01_surface_day",
        "V01_surface_night",
        "V02_shallow_day",
        "V05_seabed_up_day",
        "V05_seabed_up_night",
        "V07_shore_rocks_day",
        "V09_cottage_window_night",
    ]
    vantages_summary = {}
    media_entries = []
    for vid in vantage_ids:
        clocks = {
            "hist": vh["vantages"][vid].get("clock"),
            "off": vo["vantages"][vid].get("clock"),
            "on": vn["vantages"][vid].get("clock"),
        }
        vantages_summary[vid] = {
            "weather": vn["vantages"][vid]["weather"],
            "eye": vn["vantages"][vid]["eye"],
            "look": vn["vantages"][vid]["look"],
            "clocksSec": clocks,
            "maxClockSpreadSec": round(max(clocks.values()) - min(clocks.values()), 4),
            "phaseLocked": False,
            "drawCalls": {
                "hist": vh["vantages"][vid]["renderCounters"]["drawCalls"],
                "off": vo["vantages"][vid]["renderCounters"]["drawCalls"],
                "on": vn["vantages"][vid]["renderCounters"]["drawCalls"],
            },
            "primitives": {
                "hist": vh["vantages"][vid]["renderCounters"]["triangles"],
                "off": vo["vantages"][vid]["renderCounters"]["triangles"],
                "on": vn["vantages"][vid]["renderCounters"]["triangles"],
            },
            "vramMiB": {
                "hist": vh["vantages"][vid]["renderCounters"]["vramMiB"],
                "off": vo["vantages"][vid]["renderCounters"]["vramMiB"],
                "on": vn["vantages"][vid]["renderCounters"]["vramMiB"],
            },
            "underwaterEnvStrict": {
                "hist": vh["vantages"][vid].get("underwaterEnvStrict"),
                "off": vo["vantages"][vid].get("underwaterEnvStrict"),
                "on": vn["vantages"][vid].get("underwaterEnvStrict"),
            },
        }
        if vid in triptych_vids:
            m_ent = make_triptych(vid, media_dir / f"{vid}_abc.jpg", clocks)
            m_ent["vantage"] = vid
            m_ent["trialCatPresent"] = False
            media_entries.append(m_ent)

    visual_flags_doc = {
        "task": "TE-OCEAN-ART-01-R01",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "cameraClassification": "REAL_PLAYER_CAMERA_DIAGNOSTIC_VANTAGE",
        "phaseLockNote": "Independent processes do not lock ocean surfaceClock (spread 0.05-0.13s across A/B/C); pixel-wise equality is NOT claimed. V05 captures are short diagnostic vantages and do NOT substitute for sustained upward-look performance.",
        "vantages": vantages_summary,
        "media": media_entries,
        "liveBindings": {
            "hist_diagnostic": {
                "s2bWeight": vh["manifest"]["s2bWeight"],
                "waveWeight": vh["manifest"]["waveWeight"],
                "oaWeight": vh["manifest"]["oaWeight"],
                "histShaderDiagnostic": vh["manifest"]["histShaderDiagnostic"],
                "la02Enabled": vh["manifest"]["lifeArt02Enabled"],
                "la03Enabled": vh["manifest"]["lifeArt03Enabled"],
                "manifestErrors": vh["manifestErrors"],
            },
            "r01_off": {
                "s2bWeight": vo["manifest"]["s2bWeight"],
                "waveWeight": vo["manifest"]["waveWeight"],
                "oaWeight": vo["manifest"]["oaWeight"],
                "la02Enabled": vo["manifest"]["lifeArt02Enabled"],
                "la03Enabled": vo["manifest"]["lifeArt03Enabled"],
                "manifestErrors": vo["manifestErrors"],
            },
            "r01_on": {
                "s2bWeight": vn["manifest"]["s2bWeight"],
                "waveWeight": vn["manifest"]["waveWeight"],
                "oaWeight": vn["manifest"]["oaWeight"],
                "la02Enabled": vn["manifest"]["lifeArt02Enabled"],
                "la03Enabled": vn["manifest"]["lifeArt03Enabled"],
                "manifestErrors": vn["manifestErrors"],
            },
            "s2b_off_live_probe": {
                "s2bWeight": fs2b["manifest"]["s2bWeight"],
                "oaWeight": fs2b["manifest"]["oaWeight"],
                "oceanS2bEnabled": fs2b["manifest"]["oceanS2bEnabled"],
                "oceanArt01Enabled": fs2b["manifest"]["oceanArt01Enabled"],
                "la02Enabled": fs2b["manifest"]["lifeArt02Enabled"],
                "la03Enabled": fs2b["manifest"]["lifeArt03Enabled"],
                "manifestErrors": fs2b["manifestErrors"],
            },
            "g34c_off_live_probe": {
                "g34cEnabled": fg34c["manifest"]["g34cEnabled"],
                "s2bWeight": fg34c["manifest"]["s2bWeight"],
                "oaWeight": fg34c["manifest"]["oaWeight"],
                "oceanS2bEnabled": fg34c["manifest"]["oceanS2bEnabled"],
                "oceanArt01Enabled": fg34c["manifest"]["oceanArt01Enabled"],
                "la02Enabled": fg34c["manifest"]["lifeArt02Enabled"],
                "la03Enabled": fg34c["manifest"]["lifeArt03Enabled"],
                "manifestErrors": fg34c["manifestErrors"],
                "note": "Inherited o0_audit.gd emitted G34C_CANDIDATE_MISMATCH (gameExit=2) because --g34c-dive-journal and --no-g34c-dive-journal were both passed; live uniform bindings were captured accurately and preserved verbatim.",
            },
        },
        "staticCascadeVerification": {
            "mainGdUnchangedVs11f9ac06": True,
            "worldLoaderGdUnchangedVs11f9ac06": True,
            "la01_02_03IsolationInherited": "Confirmed unchanged from 11f9ac06 (main.gd & world_loader.gd byte-identical; LA01/02/03 production files untouched; views-off/on both confirm la02Enabled=true, la03Enabled=true, la01Bound intact).",
        },
    }
    write_json(OUT / "visual-and-flags.json", visual_flags_doc)

    # 6. Gates document (strict adherence to R01 directive Section 6)
    gates_doc = {
        "task": "TE-OCEAN-ART-01-R01",
        "anchors": {
            "latestPublicParentSnapshot": PARENT_PUBLIC_SHA,
            "priorLockedProductionSha": PRIOR_PROD_SHA,
            "priorLocalHead": PRIOR_LOCAL_HEAD,
            "historicalPublicBaseline": HIST_PUBLIC_SHA,
            "historicalLocalMetadataBaseline": HIST_LOCAL_SHA,
            "r01LockedProductionSha": LOCKED_PROD_SHA,
        },
        "gates": {
            "ROLLBACK_EQUIVALENCE": "PASS_SCOPED",
            "SURFACE_PERFORMANCE_GATE": "FAIL",
            "V06_V08_PROTECTION": "PASS_SCOPED",
            "SHORE_LOOP": "FAIL",
            "RESOURCE_RESIDENCE_GATE": "PARTIAL",
            "WORKSPACE_GATE": "PASS",
            "SUPERVISION_EXIT_STATUS": "PARTIAL",
            "DEV_GATE": "PARTIAL",
            "QA_LEVEL": "L2",
            "QA_STATUS": "NOT_RUN",
            "PRIOR_OA01_QA_STATUS": "FAIL",
            "ENGINEERING_GATE": "HOLD",
            "PRODUCT_GATE": "HOLD",
            "PRODUCTION_GATE": "HOLD",
            "LANCE_ART_SIGNOFF": "NOT_RUN",
            "GITHUB_EXTERNAL_REVIEW": "NOT_RUN",
        },
        "reasons": {
            "ROLLBACK_EQUIVALENCE": "All 18 ungated constants in coastal_ocean.gdshader L543-570 gated under oa01_w; 12/12 deterministic boundary/counterexample cases give 0.0 error for R01 OFF vs 8848c1f2 and 0.0 error for R01 ON vs 11f9ac06; vertex() and 10 frozen prod files unchanged. Does NOT claim GPU bitwise identity or compiled-shader runtime performance parity.",
            "SURFACE_PERFORMANCE_GATE": "All three 45s nominal AC_FULL windows fail P95 <= 23.012 ms: A (hist 8848c1f2 diag) 56.092 FPS / P95 23.300 ms (161 >23.012 ms, 1x 103.933 ms turn spike); B (R01 OFF) 52.199 FPS / P95 25.061 ms (230 >23.012 ms, 1x 101.937 ms turn spike); C (R01 ON) 52.213 FPS / P95 25.258 ms (225 >23.012 ms, 1x 118.351 ms turn spike). Compiled combined shader (B/C) is also ~1.76-1.96 ms slower in P95 than standalone historical shader A despite algebraic equivalence.",
            "V06_V08_PROTECTION": "V06 3/3 waterline crossings PASS, V08 boat boarding/13.86m sail/dismount/reboard same hull PASS, FFT far-town pause (delta=0) and sea resume (delta=62) PASS, 19/19 real saves unchanged.",
            "SHORE_LOOP": "Reproduced prior QA failure under unmodified (4.5, 2.2) <= 0.65 m criterion: reached LAND at (5.414, 0.39, 2.001), finalDistXZ=0.9356 m > 0.65 m, downReached=false, backReached=false, gameExit=1.",
            "RESOURCE_RESIDENCE_GATE": "Inherited ENG-12 7 Texture RID / ObjectDB exit warnings and partial residence status remain open; no long-term thermal or release equivalence run authorized.",
            "SUPERVISION_EXIT_STATUS": "All 3 surface runs gameExit=0 with full nominal host coverage, but loggerExit=-15 occurred on surface-off, surface-on, views-hist, flags-s2b-off (thermal_supervisor 2s wait vs 5s logger sleep); protect-on gameExit=1 (shoreLoop=false); flags-g34c-off gameExit=2 (inherited G34C_CANDIDATE_MISMATCH).",
            "ENGINEERING_GATE": "HOLD retained strictly per R01 directive because formal surface performance is FAIL on all three windows.",
        },
        "authorizedNextStage": False,
        "retriesUsed": 0,
    }
    write_json(OUT / "gates.json", gates_doc)

    # 7. Index & failure registry
    index_doc = {
        "task": "TE-OCEAN-ART-01-R01",
        "date": "2026-12-17",
        "lockedProductionSourceSha": LOCKED_PROD_SHA,
        "files": {
            "r0Equivalence": "r0-equivalence.json",
            "performance": "performance.json",
            "turns": "turns.json",
            "protection": "protection.json",
            "visualAndFlags": "visual-and-flags.json",
            "gates": "gates.json",
        },
        "retriesUsed": 0,
        "failuresAndNonZeroExits": [
            {"run": "surface-hist", "type": "PERFORMANCE_P95_FAIL", "detail": "P95 23.300 ms > 23.012 ms (161 frames >23.012 ms; 1x 103.933 ms leg-5 turn spike); gameExit=0, loggerExit=0"},
            {"run": "surface-off", "type": "PERFORMANCE_P95_FAIL_AND_LOGGER_TERM", "detail": "P95 25.061 ms > 23.012 ms (230 frames >23.012 ms; 1x 101.937 ms leg-5 turn spike); gameExit=0, loggerExit=-15"},
            {"run": "surface-on", "type": "PERFORMANCE_P95_FAIL_AND_LOGGER_TERM", "detail": "P95 25.258 ms > 23.012 ms (225 frames >23.012 ms; 1x 118.351 ms leg-5 turn spike); gameExit=0, loggerExit=-15"},
            {"run": "protect-on", "type": "SHORE_LOOP_FAIL", "detail": "shoreLoop=false (finalDistXZ=0.9356 m > 0.65 m, downReached=false, backReached=false, finalMode=LAND); gameExit=1, loggerExit=0"},
            {"run": "views-hist", "type": "LOGGER_TERM_ONLY", "detail": "gameExit=0, manifestErrors=[], loggerExit=-15"},
            {"run": "flags-s2b-off", "type": "LOGGER_TERM_ONLY", "detail": "gameExit=0, manifestErrors=[], loggerExit=-15"},
            {"run": "flags-g34c-off", "type": "INHERITED_GUARD_EXIT", "detail": "gameExit=2, loggerExit=0, manifestErrors=['G34C_CANDIDATE_MISMATCH'] from inherited o0_audit.gd; live uniform bindings g34c=false, s2bW=1.0, oaW=0.0, la02=false, la03=false captured"},
        ],
        "runs": provenance,
        "media": media_entries,
    }
    write_json(OUT / "index.json", index_doc)

    total_bytes = sum(f.stat().st_size for f in OUT.rglob("*") if f.is_file())
    print(f"Built R01 evidence in {OUT}: {total_bytes} bytes ({total_bytes / 1024 / 1024:.2f} MiB)")
    for m in media_entries:
        print(f"  {m['file']}: {m['bytes'] / 1024:.1f} KiB ({m['size']})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
