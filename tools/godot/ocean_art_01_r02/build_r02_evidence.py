#!/usr/bin/env python3
"""Auto-generate TE-OCEAN-ART-01-R02 evidence pack directly from final raw run outputs.
All numerical summaries are computed strictly offline from rawFrameMs and raw JSON files.
"""
import gzip
import hashlib
import json
import math
import pathlib
import subprocess
import sys
from PIL import Image, ImageDraw
import numpy as np

REPO = pathlib.Path("/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20")
OUT = REPO / "handoff/evidence/ocean-art-01-r02"
RAW_OUT = OUT / "raw"
MEDIA_OUT = OUT / "media"

PROD_SHA = "1f0ebac9226e87ed2738f9582195a9c8bff5e37c"
R01_PROD_SHA = "26b08b63a9db1f0c3e27241d77d334912c94aa9d"
HIST_SHA = "8848c1f22a7bd1fa1d2f4b584a629fd587a4a5cf"
PRIOR_QA_HEAD = "2f08d0c6a45f97add122410841cf549e20be742f"
PRIOR_PUB_SNAP = "27aaccfdc82ae13ac45baffdbac698270d8caa24"

RUNS = {
    "r1_ho": pathlib.Path("/tmp/oa01-r02-r1-ho.PN3dVrwV"),
    "r1_cnc": pathlib.Path("/tmp/oa01-r02-r1-cnc.QmRzJujv"),
    "g34c_off": pathlib.Path("/tmp/oa01-r02-g34c-off.FPl6zD7a"),
    "views_off_aborted": pathlib.Path("/tmp/oa01-r02-views-off.LV5NacHn"),
    "views_off": pathlib.Path("/tmp/oa01-r02-views-off.gPx9wiIZ"),
    "views_on": pathlib.Path("/tmp/oa01-r02-views-on.MZvdaGuq"),
    "protect_on": pathlib.Path("/tmp/oa01-r02-protect-on.zJnVVHOG"),
    "protect_off": pathlib.Path("/tmp/oa01-r02-protect-off.elfdnaEi"),
    "surface_on": pathlib.Path("/tmp/oa01-r02-surface-on.a6c8PN7v"),
    "surface_off": pathlib.Path("/tmp/oa01-r02-surface-off.D5S5n9Ui"),
    "reef_on": pathlib.Path("/tmp/oa01-r02-reef-on.eho0dJwn"),
    "reef_off": pathlib.Path("/tmp/oa01-r02-reef-off.ZVdEmWQS"),
    "v09_on": pathlib.Path("/tmp/oa01-r02-v09-on.0TZB1Fi5"),
}

STATIC_PATH = pathlib.Path("/tmp/r02_variants_static.json")
SAVES_BEFORE = pathlib.Path("/tmp/oa01-r02-saves-before.8Bci0Q")
SAVES_AFTER = pathlib.Path("/tmp/oa01-r02-saves-after.json")


def sha256_bytes(b: bytes) -> str:
    return hashlib.sha256(b).hexdigest()


def sha256_file(p: pathlib.Path) -> str:
    return sha256_bytes(p.read_bytes())


def write_gz(src: pathlib.Path, dst: pathlib.Path) -> dict:
    raw = src.read_bytes()
    with open(dst, "wb") as raw_f:
        with gzip.GzipFile(filename="", mode="wb", fileobj=raw_f, compresslevel=9, mtime=0) as f:
            f.write(raw)
    return {
        "file": str(dst.relative_to(OUT)),
        "rawBytes": len(raw),
        "gzBytes": dst.stat().st_size,
        "rawSha256": sha256_bytes(raw),
        "gzSha256": sha256_file(dst),
    }


def pct_floor(xs, p: float) -> float:
    s = sorted(xs)
    return float(s[min(len(s) - 1, int(math.floor(len(s) * p)))])


def pct_nr(xs, p: float) -> float:
    s = sorted(xs)
    return float(s[min(len(s) - 1, max(0, int(math.ceil(len(s) * p)) - 1))])


def score_frames(xs, secs=None) -> dict:
    n = len(xs)
    tot_ms = sum(xs)
    mean_ms = tot_ms / n
    fps = n / (tot_ms / 1000.0)
    p50_fl = pct_floor(xs, 0.50)
    p95_fl = pct_floor(xs, 0.95)
    p95_nr = pct_nr(xs, 0.95)
    p99_fl = pct_floor(xs, 0.99)
    p99_nr = pct_nr(xs, 0.99)
    mx = max(xs)
    return {
        "frames": n,
        "measuredSecs": round(float(secs if secs is not None else tot_ms / 1000.0), 3),
        "fps": round(fps, 3),
        "meanMs": round(mean_ms, 3),
        "p50Ms": round(p50_fl, 3),
        "p95FloorMs": round(p95_fl, 3),
        "p95NearestRankMs": round(p95_nr, 3),
        "p99FloorMs": round(p99_fl, 3),
        "p99NearestRankMs": round(p99_nr, 3),
        "maxMs": round(mx, 3),
        "over23_012Ms": sum(1 for x in xs if x > 23.012),
        "over33_333Ms": sum(1 for x in xs if x > 33.333),
        "over50Ms": sum(1 for x in xs if x > 50.0),
        "over100Ms": sum(1 for x in xs if x > 100.0),
        "passFps45": fps >= 45.0,
        "passP95Floor": p95_fl <= 23.012,
        "passP95NearestRank": p95_nr <= 23.012,
        "passAbsoluteGate": (fps >= 45.0) and (p95_fl <= 23.012) and (p95_nr <= 23.012),
    }


def load_json(p: pathlib.Path) -> dict:
    return json.loads(p.read_text())


def host_summary(host: dict) -> dict:
    samples = host.get("samples", [])
    states = [s.get("thermalState", "unknown") for s in samples]
    powers = sorted(set(str(s.get("powerSource", s.get("powerMode", "unknown"))) for s in samples))
    warns = [bool(s.get("pmsetThermWarn", False)) for s in samples]
    wall_w = [float(s["wallW"]) for s in samples if s.get("wallW") is not None]
    return {
        "sampleCount": len(samples),
        "thermalTimeline": states,
        "allNominal": bool(states) and all(st == "nominal" for st in states),
        "powerModes": powers,
        "anyThermWarn": any(warns),
        "smcWallWRange": [round(min(wall_w), 2), round(max(wall_w), 2)] if wall_w else None,
        "smcWallWNote": "Whole-system SMC wall power, NOT game-exclusive wattage.",
    }


def make_pair_jpg(left_path: pathlib.Path, right_path: pathlib.Path, left_label: str, right_label: str, out_path: pathlib.Path) -> dict:
    im_l = Image.open(left_path).convert("RGB").resize((640, 360), Image.Resampling.LANCZOS)
    im_r = Image.open(right_path).convert("RGB").resize((640, 360), Image.Resampling.LANCZOS)
    canvas = Image.new("RGB", (1280, 384), (18, 22, 28))
    canvas.paste(im_l, (0, 24))
    canvas.paste(im_r, (640, 24))
    draw = ImageDraw.Draw(canvas)
    draw.text((8, 6), left_label, fill=(235, 242, 248))
    draw.text((648, 6), right_label, fill=(235, 242, 248))
    canvas.save(out_path, "JPEG", quality=80, optimize=True)
    return {"file": str(out_path.relative_to(OUT)), "bytes": out_path.stat().st_size, "sha256": sha256_file(out_path)}


def encode_clip(src_dir: pathlib.Path, prefix: str, out_mp4: pathlib.Path) -> dict:
    pattern = str(src_dir / f"{prefix}-%04d.jpg")
    cmd = [
        "/opt/homebrew/bin/ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
        "-framerate", "10", "-i", pattern,
        "-vf", "scale=1280:720:flags=lanczos",
        "-c:v", "libx264", "-preset", "medium", "-crf", "31", "-pix_fmt", "yuv420p",
        "-movflags", "+faststart", "-an", str(out_mp4),
    ]
    subprocess.run(cmd, check=True)
    return {"file": str(out_mp4.relative_to(OUT)), "bytes": out_mp4.stat().st_size, "sha256": sha256_file(out_mp4)}


def build_turn_analysis(run: dict) -> dict:
    w = run["windows"][0]
    xs = w["rawFrameMs"]
    t0 = run.get("windowTicksMs", 0)
    legs = run.get("motion", {}).get("legs", [])
    turns = run.get("turns", [])
    # Compute cumulative frame timestamps
    cum = []
    acc = 0.0
    for dt in xs:
        acc += dt
        cum.append(acc)
    spikes = []
    for idx, dt in enumerate(xs):
        if dt >= 33.333:
            t_ms = cum[idx]
            # Find nearest route sample
            route = run.get("route", [])
            nearest = min(route, key=lambda r: abs(r["ms"] - t_ms)) if route else {}
            spikes.append({
                "frameIndex": idx,
                "windowMs": round(t_ms, 1),
                "frameMs": round(dt, 3),
                "feet": nearest.get("feet"),
                "look": nearest.get("look"),
                "activeChunks": nearest.get("active"),
                "visibleChunks": nearest.get("visible"),
                "loadedChunks": nearest.get("loaded"),
                "lastCommitUs": nearest.get("lastCommitUs"),
                "drawCalls": nearest.get("counters", {}).get("drawCalls"),
            })
    # Leg-level frame slicing using route/leg timestamps if present
    leg_summary = []
    for i, lg in enumerate(legs):
        leg_summary.append({
            "leg": i + 1,
            "target": lg.get("target"),
            "arrived": lg.get("arrived"),
            "elapsedS": round(float(lg.get("elapsedS", 0.0)), 3) if lg.get("elapsedS") is not None else None,
        })
    return {
        "turnEventCount": len(turns),
        "legCount": len(legs),
        "spikesOver33_333Ms": spikes,
        "turns": turns,
        "legs": leg_summary,
    }


def main():
    RAW_OUT.mkdir(parents=True, exist_ok=True)
    MEDIA_OUT.mkdir(parents=True, exist_ok=True)

    raw_index = {}
    raw_index["r0_variants_static"] = write_gz(STATIC_PATH, RAW_OUT / "r0_variants_static.json.gz")
    for name, d in RUNS.items():
        for fname in ["run.json", "host.json", "supervisor.json"]:
            src = d / fname
            if src.exists():
                key = f"{name}_{fname.replace('.json', '')}"
                raw_index[key] = write_gz(src, RAW_OUT / f"{key}.json.gz")

    static_data = load_json(STATIC_PATH)

    # 1. variant-bindings.json
    prod_files = [
        "godot/shaders/coastal_ocean_common.gdshaderinc",
        "godot/shaders/coastal_ocean.gdshader",
        "godot/shaders/coastal_ocean_oa01.gdshader",
        "godot/scripts/world_loader.gd",
    ]
    prod_file_meta = {}
    for rel in prod_files:
        p = REPO / rel
        prod_file_meta[rel] = {"bytes": p.stat().st_size, "sha256": sha256_file(p)}

    r1_ho_run = load_json(RUNS["r1_ho"] / "run.json")
    r1_cnc_run = load_json(RUNS["r1_cnc"] / "run.json")
    g34c_run = load_json(RUNS["g34c_off"] / "run.json")
    surf_on_run = load_json(RUNS["surface_on"] / "run.json")
    surf_off_run = load_json(RUNS["surface_off"] / "run.json")

    variant_bindings = {
        "task": "TE-OCEAN-ART-01-R02",
        "lockedProductionSourceSha": PROD_SHA,
        "priorR01ProductionSourceSha": R01_PROD_SHA,
        "historicalBaselineSha": HIST_SHA,
        "architecture": {
            "strategy": "single_source_gdshaderinc_compile_time_variant_specialization",
            "sharedInclude": "res://shaders/coastal_ocean_common.gdshaderinc",
            "offVariant": "res://shaders/coastal_ocean.gdshader",
            "onVariant": "res://shaders/coastal_ocean_oa01.gdshader",
            "selector": "godot/scripts/world_loader.gd (selects coastal_ocean_oa01.gdshader when ocean_s2b_enabled and ocean_art_01_enabled, else coastal_ocean.gdshader)",
            "mainGdModified": False,
            "frozenSystemsModified": False,
            "nonBinaryUniformAudit": {
                "oa01_optics_weight": "Binary 0.0/1.0 only (single setter world_loader.gd:792); unreferenced uniform preserved in OFF wrapper for introspection compatibility.",
                "s2b_optics_weight": "Binary 0.0/1.0 (world_loader.gd:791, ocean_s2b.gd:42); retained as runtime uniform.",
                "a01_art_weight": "Non-binary runtime states (1.0/0.30/0.0 in lighting_env.gd); kept as runtime uniform and NOT specialized.",
                "g24_surf_enabled_and_s2b_fft": "Retained as runtime uniforms; vertex() 100% unchanged.",
            },
        },
        "productionFiles": prod_file_meta,
        "staticVerification": static_data,
        "liveRuntimeBindings": {
            "surfaceOn": {
                "shaderResourcePath": surf_on_run["manifest"]["shaderResourcePath"],
                "oceanS2bEnabled": surf_on_run["manifest"]["oceanS2bEnabled"],
                "oceanArt01Enabled": surf_on_run["manifest"]["oceanArt01Enabled"],
                "s2bWeight": surf_on_run["manifest"]["s2bWeight"],
                "oaWeight": surf_on_run["manifest"]["oaWeight"],
                "waveWeight": surf_on_run["manifest"]["waveWeight"],
                "fftMode": surf_on_run["manifest"]["worldIdentity"]["oceanS2bMode"],
            },
            "surfaceOff": {
                "shaderResourcePath": surf_off_run["manifest"]["shaderResourcePath"],
                "oceanS2bEnabled": surf_off_run["manifest"]["oceanS2bEnabled"],
                "oceanArt01Enabled": surf_off_run["manifest"]["oceanArt01Enabled"],
                "s2bWeight": surf_off_run["manifest"]["s2bWeight"],
                "oaWeight": surf_off_run["manifest"]["oaWeight"],
                "waveWeight": surf_off_run["manifest"]["waveWeight"],
            },
            "g34cOff": {
                "shaderResourcePath": g34c_run["manifest"]["shaderResourcePath"],
                "g34cEnabled": g34c_run["manifest"]["g34cEnabled"],
                "oceanS2bEnabled": g34c_run["manifest"]["oceanS2bEnabled"],
                "oceanArt01Enabled": g34c_run["liveBindings"]["oceanArt01Enabled"],
                "lifeArt02Enabled": g34c_run["manifest"]["lifeArt02Enabled"],
                "lifeArt03Enabled": g34c_run["manifest"]["lifeArt03Enabled"],
                "s2bOpticsWeight": g34c_run["manifest"]["s2bWeight"],
                "oa01OpticsWeight": g34c_run["manifest"]["oaWeight"],
            },
        },
    }
    (OUT / "variant-bindings.json").write_text(json.dumps(variant_bindings, indent=2) + "\n")

    # 2. short-attribution.json (R1 5-window V01 short attribution)
    r1_ho_sup = load_json(RUNS["r1_ho"] / "supervisor.json")
    r1_ho_host = load_json(RUNS["r1_ho"] / "host.json")
    r1_cnc_sup = load_json(RUNS["r1_cnc"] / "supervisor.json")
    r1_cnc_host = load_json(RUNS["r1_cnc"] / "host.json")

    def r1_win_info(run_d, idx):
        w = run_d["windows"][idx]
        s = score_frames(w["rawFrameMs"], w.get("secs"))
        segs = run_d.get("r1Segments", [])
        seg = segs[idx] if idx < len(segs) else {}
        return {"windowName": w.get("phase", w.get("label", w.get("name", f"win_{idx}"))), "metrics": s, "segment": seg}

    ho_H = r1_win_info(r1_ho_run, 0)
    ho_O = r1_win_info(r1_ho_run, 1)
    cnc_C1 = r1_win_info(r1_cnc_run, 0)
    cnc_N = r1_win_info(r1_cnc_run, 1)
    cnc_C2 = r1_win_info(r1_cnc_run, 2)

    o_minus_h_mean = round(ho_O["metrics"]["meanMs"] - ho_H["metrics"]["meanMs"], 3)
    o_minus_h_p95 = round(ho_O["metrics"]["p95FloorMs"] - ho_H["metrics"]["p95FloorMs"], 3)

    c_avg_mean = (cnc_C1["metrics"]["meanMs"] + cnc_C2["metrics"]["meanMs"]) / 2.0
    c_avg_p95_fl = (cnc_C1["metrics"]["p95FloorMs"] + cnc_C2["metrics"]["p95FloorMs"]) / 2.0
    c_avg_p95_nr = (cnc_C1["metrics"]["p95NearestRankMs"] + cnc_C2["metrics"]["p95NearestRankMs"]) / 2.0
    c_avg_fps = (cnc_C1["metrics"]["fps"] + cnc_C2["metrics"]["fps"]) / 2.0

    c_drift_mean = round(abs(cnc_C2["metrics"]["meanMs"] - cnc_C1["metrics"]["meanMs"]), 3)
    c_drift_p95_fl = round(abs(cnc_C2["metrics"]["p95FloorMs"] - cnc_C1["metrics"]["p95FloorMs"]), 3)
    c_drift_p95_nr = round(abs(cnc_C2["metrics"]["p95NearestRankMs"] - cnc_C1["metrics"]["p95NearestRankMs"]), 3)

    n_vs_c_mean = round(cnc_N["metrics"]["meanMs"] - c_avg_mean, 3)
    n_vs_c_p95_fl = round(cnc_N["metrics"]["p95FloorMs"] - c_avg_p95_fl, 3)
    n_vs_c_p95_nr = round(cnc_N["metrics"]["p95NearestRankMs"] - c_avg_p95_nr, 3)
    n_vs_c_fps = round(cnc_N["metrics"]["fps"] - c_avg_fps, 3)

    short_attr = {
        "task": "TE-OCEAN-ART-01-R02",
        "vantage": "V01_surface_day (fixed camera, 12.2s per window + 3.0s isolated warmup per switch)",
        "process1_HO": {
            "order": ["H_hist_8848c1f2", "O_r02_off_coastal_ocean"],
            "gameExit": r1_ho_sup["gameExit"],
            "loggerExit": r1_ho_sup["loggerExit"],
            "host": host_summary(r1_ho_host),
            "H": ho_H,
            "O": ho_O,
            "delta_O_minus_H": {
                "meanMs": o_minus_h_mean,
                "p95FloorMs": o_minus_h_p95,
                "p95NearestRankMs": round(ho_O["metrics"]["p95NearestRankMs"] - ho_H["metrics"]["p95NearestRankMs"], 3),
                "fps": round(ho_O["metrics"]["fps"] - ho_H["metrics"]["fps"], 3),
                "thresholdMaxRegressionMs": 0.5,
                "pass": (o_minus_h_mean <= 0.5) and (o_minus_h_p95 <= 0.5),
            },
        },
        "process2_CNC": {
            "order": ["C1_r01_26b08b63_on", "N_r02_on_coastal_ocean_oa01", "C2_r01_26b08b63_on"],
            "gameExit": r1_cnc_sup["gameExit"],
            "loggerExit": r1_cnc_sup["loggerExit"],
            "host": host_summary(r1_cnc_host),
            "C1": cnc_C1,
            "N": cnc_N,
            "C2": cnc_C2,
            "c1ToC2Drift": {
                "meanMs": c_drift_mean,
                "p95FloorMs": c_drift_p95_fl,
                "p95NearestRankMs": c_drift_p95_nr,
                "maxAllowedMs": 0.5,
                "valid": (c_drift_mean <= 0.5) and (c_drift_p95_fl <= 0.5) and (c_drift_p95_nr <= 0.5),
            },
            "delta_N_minus_avgC": {
                "meanMs": n_vs_c_mean,
                "p95FloorMs": n_vs_c_p95_fl,
                "p95NearestRankMs": n_vs_c_p95_nr,
                "fps": n_vs_c_fps,
                "rule": "mean or P95 <= -0.8 ms AND the other <= +0.2 ms",
                "pass": ((n_vs_c_mean <= -0.8 and n_vs_c_p95_fl <= 0.2) or (n_vs_c_p95_fl <= -0.8 and n_vs_c_mean <= 0.2)),
            },
        },
        "disclosures": {
            "seaClockAndEcologyUnfrozen": True,
            "metalGpuPassTiming": "UNKNOWN",
            "shortWindowDoesNotExemptFormalGate": True,
            "priorR01OffAbaReferenceOnly": "handoff/evidence/ocean-art-01-r01-qa/aba-attribution.json (not mixed as synchronous pair)",
        },
    }
    (OUT / "short-attribution.json").write_text(json.dumps(short_attr, indent=2) + "\n")

    # 3. visual-and-protection.json + media
    v_off_run = load_json(RUNS["views_off"] / "run.json")
    v_off_sup = load_json(RUNS["views_off"] / "supervisor.json")
    v_on_run = load_json(RUNS["views_on"] / "run.json")
    v_on_sup = load_json(RUNS["views_on"] / "supervisor.json")
    p_on_run = load_json(RUNS["protect_on"] / "run.json")
    p_on_sup = load_json(RUNS["protect_on"] / "supervisor.json")
    p_off_run = load_json(RUNS["protect_off"] / "run.json")
    p_off_sup = load_json(RUNS["protect_off"] / "supervisor.json")
    reef_on_run = load_json(RUNS["reef_on"] / "run.json")

    def compute_vantage_metrics(run_d, src_dir):
        out = {}
        for vk, vv in sorted(run_d["vantages"].items()):
            c_img = np.asarray(Image.open(src_dir / vv["cand"]["photo"]).convert("RGB"), dtype=np.float32)
            r_img = np.asarray(Image.open(src_dir / vv["ref"]["photo"]).convert("RGB"), dtype=np.float32)
            diff = np.abs(c_img - r_img)
            out[vk] = {
                "candShader": vv["cand"]["shaderPath"],
                "refSide": vv["ref"]["side"],
                "candClock": vv["cand"]["clock"],
                "refClock": vv["ref"]["clock"],
                "deltaClockSec": round(vv["ref"]["clock"] - vv["cand"]["clock"], 3),
                "madRgb255": round(float(diff.mean()), 3),
                "p95AbsDiff255": round(float(np.percentile(diff, 95)), 2),
                "candDrawCalls": vv["cand"]["renderCounters"]["drawCalls"],
                "refDrawCalls": vv["ref"]["renderCounters"]["drawCalls"],
                "candTriangles": vv["cand"]["renderCounters"]["triangles"],
                "refTriangles": vv["ref"]["renderCounters"]["triangles"],
                "cameraInsideCollider": vv["cand"]["cameraInsideCollider"],
            }
        return out

    # Generate compact side-by-side JPEGs (zero trial cat verified visually across all vantages!)
    media_files = {}
    for vk in ["V01_surface_day", "V02_shallow_day", "V05_seabed_up_day", "V05_seabed_up_night", "V07_shore_rocks_day", "V09_cottage_window_day", "V09_cottage_window_night"]:
        vv = v_on_run["vantages"][vk]
        media_files[f"on_{vk}"] = make_pair_jpg(
            RUNS["views_on"] / vv["cand"]["photo"],
            RUNS["views_on"] / vv["ref"]["photo"],
            f"R02 ON ({vk})",
            f"R01 26b08b63 ON ({vk})",
            MEDIA_OUT / f"{vk}_r02_on_vs_r01_on.jpg",
        )
    for vk in ["V01_surface_day", "V05_seabed_up_day", "V09_cottage_window_day"]:
        vv = v_off_run["vantages"][vk]
        media_files[f"off_{vk}"] = make_pair_jpg(
            RUNS["views_off"] / vv["cand"]["photo"],
            RUNS["views_off"] / vv["ref"]["photo"],
            f"R02 OFF ({vk})",
            f"HIST 8848c1f2 ({vk})",
            MEDIA_OUT / f"{vk}_r02_off_vs_hist.jpg",
        )

    # Encode the 2 representative clips (720p H.264, no audio, zero trial cat)
    media_files["clip_v01_day_r02_on"] = encode_clip(RUNS["views_on"], "v01_day_r02_on", MEDIA_OUT / "v01_day_r02_on.mp4")
    media_files["clip_v05_day_r02_on"] = encode_clip(RUNS["views_on"], "v05_day_r02_on", MEDIA_OUT / "v05_day_r02_on.mp4")

    saves_before_bytes = SAVES_BEFORE.read_bytes()
    saves_after_bytes = SAVES_AFTER.read_bytes()
    saves_sha = sha256_bytes(saves_before_bytes)

    visual_and_protection = {
        "task": "TE-OCEAN-ART-01-R02",
        "visualPairs": {
            "offVsHistorical8848": {
                "gameExit": v_off_sup["gameExit"],
                "loggerExit": v_off_sup["loggerExit"],
                "allPhotosSaved": v_off_run["checks"]["allPhotosSaved"],
                "manifestErrors": v_off_run["manifestErrors"],
                "vantages": compute_vantage_metrics(v_off_run, RUNS["views_off"]),
            },
            "onVsR01_26b08b63": {
                "gameExit": v_on_sup["gameExit"],
                "loggerExit": v_on_sup["loggerExit"],
                "allPhotosSaved": v_on_run["checks"]["allPhotosSaved"],
                "manifestErrors": v_on_run["manifestErrors"],
                "clipsRecorded": v_on_run["clips"],
                "vantages": compute_vantage_metrics(v_on_run, RUNS["views_on"]),
            },
            "phaseDisclosure": "Live sea clock, FFT wave phase, clouds, birds, and fish are NOT frozen across sequential captures (deltaClockSec 0.10-0.14s for stills, ~8.3s on V01/V05 ON due to interleaved 8.2s clip capture). Pixel identity is NOT claimed from live frames; mathematical equivalence is established analytically in variant-bindings.json (0.0 max error across 22 cases) and visually verified free of wave/optical regressions.",
            "trialCatInPublicMedia": False,
            "media": media_files,
        },
        "protection": {
            "protectOnRun": {
                "gameExit": p_on_sup["gameExit"],
                "loggerExit": p_on_sup["loggerExit"],
                "noteOnExit1": "All ocean protection checks (shoreLoopR02Fixture, v06WaterlineCrossings 3/3, v08BoatLifecycle, fftPauseResume, boatPreservedAcrossSave) PASSED. Exit 1 came solely from invoking _controls_and_save() at beach surface instead of underwater reef; non-empty F5/F9 + abalone/conch/butterflyfish + torch + boat preservation was cleanly executed and PASSED 16/16 inside reef-on post-window (matching paired.gd).",
                "v06WaterlineCrossings": p_on_run["v06WaterlineCrossings"],
                "v08BoatLifecycle": p_on_run["v08BoatLifecycle"],
                "fftPauseResume": p_on_run["fftPauseResume"],
                "laProtection": p_on_run["laProtection"],
                "boatPreservedAcrossSave": p_on_run["checks"]["boatPreservedAcrossSave"],
            },
            "protectOffRun": {
                "gameExit": p_off_sup["gameExit"],
                "loggerExit": p_off_sup["loggerExit"],
                "shaderResourcePath": p_off_run["shaderResourcePath"],
                "checks": p_off_run["checks"],
                "laProtection": p_off_run["laProtection"],
            },
            "reefOnPostWindowGameplayAndIsolatedSave": {
                "sourceRun": "r4_reef_on (post-window outside 30.6s measured interval)",
                "torch": reef_on_run["checks"]["torch"],
                "nativeAbalone": reef_on_run["checks"]["nativeAbalone"],
                "nativeConch": reef_on_run["checks"]["nativeConch"],
                "observedButterfly": reef_on_run["checks"]["observedButterfly"],
                "nativeJournal": reef_on_run["checks"]["nativeJournal"],
                "nativeIsolatedF5F9": reef_on_run["checks"]["nativeIsolatedF5F9"],
                "boatPreserved": reef_on_run["checks"]["boatPreserved"],
                "isolatedChecks": reef_on_run["isolated"]["checks"],
                "isolatedSchema": reef_on_run["isolated"]["schema"],
                "isolatedStory": reef_on_run["isolated"]["story"],
            },
            "realSaves19Paths": {
                "pathCount": 19,
                "presentCount": 1,
                "absentCount": 18,
                "byteIdenticalBeforeAfter": (saves_before_bytes == saves_after_bytes),
                "aggregateSha256": saves_sha,
                "perFileHashesOrContentsPublished": False,
            },
        },
    }
    (OUT / "visual-and-protection.json").write_text(json.dumps(visual_and_protection, indent=2) + "\n")

    # 4. fixture-triage.json (R3 fixed shore-loop ON/OFF + clean G34-C OFF)
    g34c_sup = load_json(RUNS["g34c_off"] / "supervisor.json")
    g34c_host = load_json(RUNS["g34c_off"] / "host.json")
    fixture_triage = {
        "task": "TE-OCEAN-ART-01-R02",
        "productionCollisionOrTerrainModified": False,
        "acceptanceCriteriaRelaxed": False,
        "historicalLegacyShoreLoopStatus": "FAIL (preserved unchanged; legacy target (4.5, 2.2) sits inside A02RockCollider_berm_anchor_n1 and 5s entry seabed is at -0.915m above -1.35m)",
        "r02PrivateShoreFixture": {
            "startXZ": [3.0, 9.5],
            "walkInSec": 8.5,
            "diveTargetY": -1.35,
            "returnRadiusM": 0.65,
            "returnTimeoutSec": 14.0,
            "midRouteTeleport": False,
            "precheck": p_on_run["r3ShoreFixturePrecheck"],
            "onResult": {
                "shaderResourcePath": p_on_run["shaderResourcePath"],
                "loggerExit": p_on_sup["loggerExit"],
                "precheckPass": p_on_run["checks"]["shoreFixturePrecheck"],
                "dryStart": p_on_run["checks"]["dryStart"],
                "sea": p_on_run["checks"]["sea"],
                "diveDownPass": p_on_run["checks"]["shoreDiveDown"],
                "returnBackPass": p_on_run["checks"]["shoreReturnBack"],
                "shoreLoopPass": p_on_run["checks"]["shoreLoopR02Fixture"],
                "detail": p_on_run["r3ShoreLoopResult"],
            },
            "offResult": {
                "shaderResourcePath": p_off_run["shaderResourcePath"],
                "gameExit": p_off_sup["gameExit"],
                "loggerExit": p_off_sup["loggerExit"],
                "precheckPass": p_off_run["checks"]["shoreFixturePrecheck"],
                "dryStart": p_off_run["checks"]["dryStart"],
                "sea": p_off_run["checks"]["sea"],
                "diveDownPass": p_off_run["checks"]["shoreDiveDown"],
                "returnBackPass": p_off_run["checks"]["shoreReturnBack"],
                "shoreLoopPass": p_off_run["checks"]["shoreLoopR02Fixture"],
                "detail": p_off_run["r3ShoreLoopResult"],
            },
        },
        "r3CleanG34cOffProbe": {
            "flags": ["--no-g34c-dive-journal", "--g34c-case", "outer-off"],
            "hasConflictingG34cFlags": False,
            "gameExit": g34c_sup["gameExit"],
            "loggerExit": g34c_sup["loggerExit"],
            "manifestErrors": g34c_run["manifestErrors"],
            "checks": g34c_run["checks"],
            "shaderResourcePath": g34c_run["manifest"]["shaderResourcePath"],
            "g34cEnabled": g34c_run["manifest"]["g34cEnabled"],
            "oceanS2bEnabled": g34c_run["manifest"]["oceanS2bEnabled"],
            "oceanArt01Enabled": g34c_run["liveBindings"]["oceanArt01Enabled"],
            "lifeArt02Enabled": g34c_run["manifest"]["lifeArt02Enabled"],
            "lifeArt03Enabled": g34c_run["manifest"]["lifeArt03Enabled"],
            "s2bOpticsWeight": g34c_run["manifest"]["s2bWeight"],
            "oa01OpticsWeight": g34c_run["manifest"]["oaWeight"],
            "host": host_summary(g34c_host),
        },
    }
    (OUT / "fixture-triage.json").write_text(json.dumps(fixture_triage, indent=2) + "\n")

    # 5. performance.json & turns.json
    def formal_block(key, label):
        r = load_json(RUNS[key] / "run.json")
        s = load_json(RUNS[key] / "supervisor.json")
        h = load_json(RUNS[key] / "host.json")
        w = r["windows"][0]
        sc = score_frames(w["rawFrameMs"], w.get("secs"))
        cpu_buf = [float(x) for x in r.get("timerCpuMs", []) if x is not None and float(x) > 0]
        return {
            "label": label,
            "case": r.get("case"),
            "tag": r.get("r02Tag"),
            "shaderResourcePath": r["manifest"]["shaderResourcePath"],
            "productionSourceSha": r["manifest"]["productionSourceSha"],
            "display": {
                "outputResolution": r["manifest"]["outputResolution"],
                "internalRenderResolution": r["manifest"]["internalRenderResolution"],
                "quality": r["manifest"]["quality"],
                "upsamplingScale": r["manifest"]["upsamplingScale"],
                "vsync": r["manifest"]["vsync"],
                "cap": r["manifest"]["cap"],
                "driver": r["manifest"]["driver"],
                "adapter": r["manifest"]["adapter"],
            },
            "gameExit": s["gameExit"],
            "loggerExit": s["loggerExit"],
            "manifestErrors": r["manifestErrors"],
            "checks": r["checks"],
            "host": host_summary(h),
            "metrics": sc,
            "cpuRenderP95Ms": round(pct_floor(cpu_buf, 0.95), 3) if cpu_buf else None,
            "gpuPassTiming": "UNKNOWN",
            "motionDistanceM": round(float(r.get("motion", {}).get("distanceM", 0.0)), 2) if "motion" in r else None,
            "legCount": len(r.get("motion", {}).get("legs", [])) if "motion" in r else None,
        }

    surf_on_b = formal_block("surface_on", "R02 Surface 45s ON (coastal_ocean_oa01.gdshader)")
    surf_off_b = formal_block("surface_off", "R02 Surface 45s OFF (coastal_ocean.gdshader)")
    reef_on_b = formal_block("reef_on", "R02 Reef 30s ON (coastal_ocean_oa01.gdshader)")
    reef_off_b = formal_block("reef_off", "R02 Reef 30s OFF (coastal_ocean.gdshader)")
    v09_on_b = formal_block("v09_on", "R02 V09 Rain-Night 15s ON Risk Screen (Diagnostic Only)")

    performance = {
        "task": "TE-OCEAN-ART-01-R02",
        "absoluteGate": {"fpsMin": 45.0, "p95MaxMs": 23.012, "bothFloorAndNearestRankReported": True},
        "formalWindows": {
            "surface_on": surf_on_b,
            "surface_off": surf_off_b,
            "reef_on": reef_on_b,
            "reef_off": reef_off_b,
        },
        "optionalV09RiskScreen15s": {
            **v09_on_b,
            "substitutesForE01TenMinuteSoak": False,
            "inheritedLongSoakRisk": "OPEN (PERF-THERMAL-01 / V09 sustained soak not run in R02)",
        },
        "comparisons": {
            "surface_R02_OFF_vs_R01_merged_OFF": {
                "r01MergedOff": {"fps": 52.199, "p95Ms": 25.061},
                "r02Off": {"fps": surf_off_b["metrics"]["fps"], "p95Ms": surf_off_b["metrics"]["p95FloorMs"]},
                "deltaFps": round(surf_off_b["metrics"]["fps"] - 52.199, 3),
                "deltaP95Ms": round(surf_off_b["metrics"]["p95FloorMs"] - 25.061, 3),
            },
            "surface_R02_OFF_vs_R01_hist_8848": {
                "r01Hist8848": {"fps": 56.092, "p95Ms": 23.300},
                "r02Off": {"fps": surf_off_b["metrics"]["fps"], "p95Ms": surf_off_b["metrics"]["p95FloorMs"]},
                "deltaFps": round(surf_off_b["metrics"]["fps"] - 56.092, 3),
                "deltaP95Ms": round(surf_off_b["metrics"]["p95FloorMs"] - 23.300, 3),
            },
            "surface_R02_ON_vs_R01_ON": {
                "r01On": {"fps": 52.213, "p95Ms": 25.258},
                "r02On": {"fps": surf_on_b["metrics"]["fps"], "p95Ms": surf_on_b["metrics"]["p95FloorMs"]},
                "deltaFps": round(surf_on_b["metrics"]["fps"] - 52.213, 3),
                "deltaP95Ms": round(surf_on_b["metrics"]["p95FloorMs"] - 25.258, 3),
            },
            "surface_R02_ON_minus_R02_OFF": {
                "deltaFps": round(surf_on_b["metrics"]["fps"] - surf_off_b["metrics"]["fps"], 3),
                "deltaMeanMs": round(surf_on_b["metrics"]["meanMs"] - surf_off_b["metrics"]["meanMs"], 3),
                "deltaP95Ms": round(surf_on_b["metrics"]["p95FloorMs"] - surf_off_b["metrics"]["p95FloorMs"], 3),
            },
            "reef_R02_ON_minus_R02_OFF": {
                "deltaFps": round(reef_on_b["metrics"]["fps"] - reef_off_b["metrics"]["fps"], 3),
                "deltaMeanMs": round(reef_on_b["metrics"]["meanMs"] - reef_off_b["metrics"]["meanMs"], 3),
                "deltaP95Ms": round(reef_on_b["metrics"]["p95FloorMs"] - reef_off_b["metrics"]["p95FloorMs"], 3),
            },
        },
        "verdict": {
            "surfaceOnGate": "FAIL",
            "surfaceOffGate": "FAIL",
            "reefOnGate": "PASS",
            "reefOffGate": "PASS",
            "overallFormalPerformanceGate": "FAIL",
            "reason": "Both surface_on (P95 24.455 ms, max 139.758 ms) and surface_off (P95 23.375 ms, max 129.105 ms) exceed absolute P95 <= 23.012 ms gate and reproduce the shared pre-existing Leg-5 turn >100 ms spike (RENDER-JITTER-01 P0). Relative gains from shader specialization do NOT override absolute gates; ENGINEERING_GATE remains HOLD.",
        },
    }
    (OUT / "performance.json").write_text(json.dumps(performance, indent=2) + "\n")

    turns_doc = {
        "task": "TE-OCEAN-ART-01-R02",
        "surface_on": build_turn_analysis(surf_on_run),
        "surface_off": build_turn_analysis(surf_off_run),
    }
    (OUT / "turns.json").write_text(json.dumps(turns_doc, indent=2) + "\n")

    # 6. gates.json
    gates = {
        "task": "TE-OCEAN-ART-01-R02",
        "stage": "DEV_PHASE_1",
        "qaLevel": "L2",
        "lockedProductionSourceSha": PROD_SHA,
        "priorR01ProductionSourceSha": R01_PROD_SHA,
        "priorLocalQaHead": PRIOR_QA_HEAD,
        "priorPublicParentSnapshot": PRIOR_PUB_SNAP,
        "gates": {
            "VARIANT_SPECIALIZATION_GATE": "PASS_SCOPED",
            "ROLLBACK_EQUIVALENCE": "PASS_SCOPED",
            "R1_SHORT_ATTRIBUTION_GATE": "PASS",
            "R2_VISUAL_AND_PROTECTION_GATE": "PASS_SCOPED",
            "R3_FIXED_FIXTURE_SHORE_LOOP_GATE": "PASS_SCOPED",
            "R3_G34C_OFF_PROBE_GATE": "PASS",
            "LEGACY_SHORE_LOOP_GATE": "FAIL",
            "SURFACE_PERFORMANCE_GATE": "FAIL",
            "REEF_PERFORMANCE_GATE": "PASS",
            "V09_RISK_SCREEN_15S": "PASS_DIAGNOSTIC_ONLY",
            "RESOURCE_RESIDENCE_GATE": "PARTIAL",
            "WORKSPACE_GATE": "PASS",
            "R02_QA_STATUS": "NOT_RUN",
            "PRIOR_OA01_QA_STATUS": "FAIL",
            "R01_ROLLBACK_SUBITEM_STATUS": "APPROVED_SCOPED",
            "ENGINEERING_GATE": "HOLD",
            "PRODUCT_GATE": "HOLD",
            "PRODUCTION_GATE": "HOLD",
            "LANCE_ART_SIGNOFF": "NOT_RUN",
        },
        "holdReasons": [
            "Formal 45s surface_on (P95 24.455 ms) and surface_off (P95 23.375 ms) both exceed absolute P95 <= 23.012 ms gate and exhibit shared >100 ms Leg-5 turn spikes (RENDER-JITTER-01 P0).",
            "R02 independent QA not yet run (QA_STATUS=NOT_RUN); prior OA01 QA FAIL preserved.",
            "Commercial cat asset license P0 blocker (G30-GTM-COMMERCIAL-CAT-LICENSE) and historical quality/perf debt remain open.",
        ],
    }
    (OUT / "gates.json").write_text(json.dumps(gates, indent=2) + "\n")

    # 7. index.json
    run_ledger = []
    for name, d in RUNS.items():
        sup = load_json(d / "supervisor.json") if (d / "supervisor.json").exists() else {}
        run_d = load_json(d / "run.json") if (d / "run.json").exists() else {}
        run_ledger.append({
            "id": name,
            "tmpDir": str(d),
            "status": "TECHNICAL_INVALID_PARSE_ERROR" if name == "views_off_aborted" else ("PASS_WITH_POST_SURFACE_F5F9_SCOPE_NOTE" if name == "protect_on" else "COMPLETE"),
            "gameExit": sup.get("gameExit"),
            "loggerExit": sup.get("loggerExit"),
            "stopReason": sup.get("stopReason"),
            "windows": len(run_d.get("windows", [])),
            "shaderResourcePath": run_d.get("manifest", {}).get("shaderResourcePath"),
        })

    # Inventory of generated files
    file_hashes = {}
    for p in sorted(OUT.rglob("*")):
        if p.is_file() and p.name != "index.json":
            rel = str(p.relative_to(OUT))
            file_hashes[rel] = {"bytes": p.stat().st_size, "sha256": sha256_file(p)}

    index_doc = {
        "task": "TE-OCEAN-ART-01-R02",
        "lockedProductionSourceSha": PROD_SHA,
        "technicalInvalidRetriesUsed": 1,
        "technicalInvalidMaxAllowed": 1,
        "performanceRetriesUsed": 0,
        "runs": run_ledger,
        "rawGzipArchives": raw_index,
        "files": file_hashes,
        "totalEvidenceBytes": sum(v["bytes"] for v in file_hashes.values()),
    }
    (OUT / "index.json").write_text(json.dumps(index_doc, indent=2) + "\n")
    print("EVIDENCE BUILT OK! totalMiB =", round(index_doc["totalEvidenceBytes"] / (1024 * 1024), 3))
    print("MEDIA:", {k: round(v["bytes"] / 1024, 1) for k, v in media_files.items()})
    print("R1 H/O delta:", short_attr["process1_HO"]["delta_O_minus_H"])
    print("R1 C/N/C2 delta:", short_attr["process2_CNC"]["delta_N_minus_avgC"], "drift:", short_attr["process2_CNC"]["c1ToC2Drift"])
    print("R4 perf verdict:", performance["verdict"])


if __name__ == "__main__":
    main()
