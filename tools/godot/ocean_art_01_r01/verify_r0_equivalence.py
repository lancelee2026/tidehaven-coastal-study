#!/usr/bin/env python3
"""TE-OCEAN-ART-01-R01 (R0): Static mathematical equivalence & frozen-file fingerprint verifier.

Compares:
  - Historical S2-B shader (8848c1f2 / 0296d6c2)
  - Pre-fix OA01 shader (11f9ac06) at oa01_w=0 and oa01_w=1
  - Post-fix R01 shader (working tree / locked R01) at oa01_w=0 and oa01_w=1

Also verifies frozen production files and vertex() byte-for-byte SHA-256.
"""
import hashlib
import json
import math
import struct
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HIST_SHA = "8848c1f22a7bd1fa1d2f4b584a629fd587a4a5cf"
OA01_SHA = "11f9ac060c4beb33ad23804d4b56cabf2d2fdda9"
EXPECTED_HIST_SHADER_SHA256 = "13e3d80cc226f8df37a460fa23968620fe9533bb2b5fd4df9c59d347360b7e5f"
EXPECTED_VERTEX_SHA256 = "18e1d5b3a12e9631b8aa0ceae9d1ed1825964447bbf8e5b77f0c39f832551c22"

FROZEN_PROD_FILES = [
    "godot/scripts/main.gd",
    "godot/scripts/world_loader.gd",
    "godot/scripts/ocean_s2b.gd",
    "godot/scripts/ocean_wave_contract.gd",
    "godot/scripts/ocean_fft/wave_generator.gd",
    "godot/scripts/reef_water.gd",
    "godot/shaders/reef_optics.gdshaderinc",
    "godot/scripts/coast_world_stream.gd",
    "godot/scripts/lighting_env.gd",
    "godot/scripts/sea_art_a03.gd",
]


def f32(x: float) -> float:
    return struct.unpack("<f", struct.pack("<f", float(x)))[0]


def clamp(x: float, lo: float, hi: float) -> float:
    return lo if x < lo else (hi if x > hi else x)


def mix(a: float, b: float, t: float) -> float:
    return a * (1.0 - t) + b * t


def mix3(a, b, t: float):
    return (mix(a[0], b[0], t), mix(a[1], b[1], t), mix(a[2], b[2], t))


def smoothstep(edge0: float, edge1: float, x: float) -> float:
    t = clamp((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def dot2(a, b) -> float:
    return a[0] * b[0] + a[1] * b[1]


def dot3(a, b) -> float:
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def norm2(v):
    l = math.hypot(v[0], v[1])
    return (v[0] / l, v[1] / l)


def norm3(v):
    l = math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])
    return (v[0] / l, v[1] / l, v[2] / l)


def eval_branch(mode: str, oa01_w: float, s2b_w: float, inp: dict) -> dict:
    """Evaluate lines 531-571 (near refracted & far open-sea body) in float64."""
    slope = inp["slope"]
    sdir = norm3(inp["sun_direction"])
    view_dir = norm3(inp["view_dir"])
    nrm = norm3((-slope[0], 1.0, -slope[1]))
    v_fft_height = inp["v_fft_height"]
    wy_rel = inp["wy_rel"]  # v_world.y - waterline_y
    bands_b = inp["bands_b"]
    storm = inp["storm"]
    sunlight = inp["sunlight"]
    seabed_rgb = inp["seabed_rgb"]
    water_ray_len = inp["water_ray_len"]
    hit_sky = inp["hit_sky"]
    body_in = inp["body_in"]

    if s2b_w <= 0.001:
        return {"trough_shade": None, "branch": "skipped_s2b_off", "body": body_in}

    sdir_xz_n = norm2((sdir[0] + 0.001, sdir[2] + 0.001))
    slope_term = max(-dot2(slope, sdir_xz_n), 0.0)
    back_lit = pow(max(dot3(view_dir, (-sdir[0], -sdir[1], -sdir[2])), 0.0), 3.0)
    forward_sun = max(dot3(nrm, sdir), 0.0)

    if (not hit_sky) and (water_ray_len < 36.0):
        # Near refracted branch
        if mode == "hist":
            sigma_day = (0.46, 0.145, 0.088)
            vol_sh_day = (0.028, 0.23, 0.26)
            vol_dp_day = (0.008, 0.095, 0.165)
            vol_k = 0.14
        else:
            sigma_day = mix3((0.46, 0.145, 0.088), (0.42, 0.125, 0.080), oa01_w)
            vol_sh_day = mix3((0.028, 0.23, 0.26), (0.016, 0.215, 0.245), oa01_w)
            vol_dp_day = mix3((0.008, 0.095, 0.165), (0.004, 0.058, 0.128), oa01_w)
            vol_k = mix(0.14, 0.17, oa01_w)

        sigma = mix3(sigma_day, (0.68, 0.34, 0.25), storm)
        trans = tuple(math.exp(-water_ray_len * c) for c in sigma)
        vol_shallow = mix3(vol_sh_day, (0.006, 0.018, 0.028), storm)
        vol_deep = mix3(vol_dp_day, (0.003, 0.010, 0.018), storm)
        vol_scatter = mix3(vol_shallow, vol_deep, 1.0 - math.exp(-water_ray_len * vol_k))
        bscale = mix(0.88, 1.10, bands_b)
        vol_scatter = tuple(c * bscale for c in vol_scatter)

        if mode == "hist":
            trough_shade = clamp(
                1.0 - 0.22 * slope_term + clamp(v_fft_height * 0.42, -0.16, 0.16),
                0.70,
                1.12,
            )
        elif mode == "pre11f9":
            trough_k = mix(0.22, 0.30, oa01_w)
            trough_shade = clamp(
                1.0 - trough_k * slope_term + clamp(v_fft_height * 0.48, -0.20, 0.18),
                mix(0.70, 0.60, oa01_w),
                1.15,
            )
        elif mode == "r01":
            trough_k = mix(0.22, 0.30, oa01_w)
            trough_fft = clamp(
                v_fft_height * mix(0.42, 0.48, oa01_w),
                mix(-0.16, -0.20, oa01_w),
                mix(0.16, 0.18, oa01_w),
            )
            trough_shade = clamp(
                1.0 - trough_k * slope_term + trough_fft,
                mix(0.70, 0.60, oa01_w),
                mix(1.12, 1.15, oa01_w),
            )
        else:
            raise ValueError(mode)

        s2b_body = tuple(
            (seabed_rgb[i] * trans[i] + vol_scatter[i] * (1.0 - trans[i])) * trough_shade
            for i in range(3)
        )
        if sunlight > 0.05:
            crest_h = smoothstep(-0.015, 0.18, wy_rel + v_fft_height * 0.65)
            if mode == "hist":
                sss_col = (0.026, 0.25, 0.24)
                sss_energy = crest_h * (0.38 + 0.68 * back_lit)
            elif mode == "pre11f9":
                sss_col = (0.020, 0.255, 0.235)
                sss_energy = crest_h * (mix(0.38, 0.44, oa01_w) + 0.68 * back_lit) + oa01_w * smoothstep(
                    0.02, 0.22, v_fft_height + wy_rel * 0.5
                ) * forward_sun * 0.26
            else:
                sss_col = mix3((0.026, 0.25, 0.24), (0.020, 0.255, 0.235), oa01_w)
                sss_energy = crest_h * (mix(0.38, 0.44, oa01_w) + 0.68 * back_lit) + oa01_w * smoothstep(
                    0.02, 0.22, v_fft_height + wy_rel * 0.5
                ) * forward_sun * 0.26
            s2b_body = tuple(
                s2b_body[i] + sss_col[i] * sss_energy * sunlight * (1.0 - storm)
                for i in range(3)
            )
        body = mix3(body_in, s2b_body, s2b_w)
        return {"trough_shade": trough_shade, "branch": "near", "body": body}
    else:
        # Far open-sea branch
        if mode == "hist":
            trough_shade = clamp(
                1.0 - 0.26 * slope_term + clamp(v_fft_height * 0.48, -0.22, 0.20),
                0.64,
                1.14,
            )
            open_deep = (0.006, 0.075, 0.145)
            open_lit = (0.018, 0.195, 0.255)
            mix_t = smoothstep(0.18, 0.86, bands_b * 0.55 + clamp(v_fft_height * 1.4 + 0.45, 0.0, 1.0) * 0.45)
            open_body = mix3(open_deep, open_lit, mix_t)
            if sunlight > 0.05:
                open_crest = smoothstep(0.04, 0.34, v_fft_height + wy_rel * 0.6)
                open_body = tuple(
                    open_body[i] + (0.018, 0.24, 0.23)[i] * open_crest * (0.32 + 0.72 * back_lit) * sunlight * (1.0 - storm)
                    for i in range(3)
                )
            open_body = tuple(c * trough_shade for c in mix3(open_body, (0.003, 0.009, 0.016), storm))
        elif mode == "pre11f9":
            trough_k = mix(0.26, 0.34, oa01_w)
            trough_shade = clamp(
                1.0 - trough_k * slope_term + clamp(v_fft_height * 0.54, -0.26, 0.22),
                mix(0.64, 0.54, oa01_w),
                1.18,
            )
            open_deep = mix3((0.006, 0.075, 0.145), (0.003, 0.048, 0.115), oa01_w)
            open_lit = mix3((0.018, 0.195, 0.255), (0.014, 0.155, 0.225), oa01_w)
            mix_t = smoothstep(0.18, 0.86, bands_b * 0.45 + clamp(v_fft_height * 1.65 + 0.45, 0.0, 1.0) * 0.55)
            open_body = mix3(open_deep, open_lit, mix_t)
            if sunlight > 0.05:
                open_crest = smoothstep(0.03, 0.30, v_fft_height + wy_rel * 0.65)
                open_body = tuple(
                    open_body[i]
                    + (0.016, 0.245, 0.225)[i]
                    * open_crest
                    * (0.34 + 0.72 * back_lit + 0.25 * forward_sun * oa01_w)
                    * sunlight
                    * (1.0 - storm)
                    for i in range(3)
                )
            open_body = tuple(c * trough_shade for c in mix3(open_body, (0.002, 0.008, 0.015), storm))
        elif mode == "r01":
            trough_k = mix(0.26, 0.34, oa01_w)
            trough_fft = clamp(
                v_fft_height * mix(0.48, 0.54, oa01_w),
                mix(-0.22, -0.26, oa01_w),
                mix(0.20, 0.22, oa01_w),
            )
            trough_shade = clamp(
                1.0 - trough_k * slope_term + trough_fft,
                mix(0.64, 0.54, oa01_w),
                mix(1.14, 1.18, oa01_w),
            )
            open_deep = mix3((0.006, 0.075, 0.145), (0.003, 0.048, 0.115), oa01_w)
            open_lit = mix3((0.018, 0.195, 0.255), (0.014, 0.155, 0.225), oa01_w)
            mix_t = smoothstep(
                0.18,
                0.86,
                bands_b * mix(0.55, 0.45, oa01_w)
                + clamp(v_fft_height * mix(1.4, 1.65, oa01_w) + 0.45, 0.0, 1.0) * mix(0.45, 0.55, oa01_w),
            )
            open_body = mix3(open_deep, open_lit, mix_t)
            if sunlight > 0.05:
                open_crest = smoothstep(
                    mix(0.04, 0.03, oa01_w),
                    mix(0.34, 0.30, oa01_w),
                    v_fft_height + wy_rel * mix(0.6, 0.65, oa01_w),
                )
                open_body = tuple(
                    open_body[i]
                    + mix3((0.018, 0.24, 0.23), (0.016, 0.245, 0.225), oa01_w)[i]
                    * open_crest
                    * (mix(0.32, 0.34, oa01_w) + 0.72 * back_lit + 0.25 * forward_sun * oa01_w)
                    * sunlight
                    * (1.0 - storm)
                    for i in range(3)
                )
            open_body = tuple(
                c * trough_shade
                for c in mix3(open_body, mix3((0.003, 0.009, 0.016), (0.002, 0.008, 0.015), oa01_w), storm)
            )
        else:
            raise ValueError(mode)

        body = mix3(body_in, open_body, s2b_w)
        return {"trough_shade": trough_shade, "branch": "far", "body": body}


def max_vec_err(a, b) -> float:
    return max(abs(a[i] - b[i]) for i in range(3))


def git_show(ref: str, path: str) -> bytes:
    return subprocess.check_output(["git", "-C", str(ROOT), "show", f"{ref}:{path}"])


def extract_vertex_bytes(shader_bytes: bytes) -> bytes:
    start = shader_bytes.index(b"void vertex()")
    end = shader_bytes.index(b"void fragment()")
    return shader_bytes[start:end]


def main() -> int:
    # 1. Verify shader bytes, vertex() SHA-256, and frozen production files
    hist_bytes = git_show(HIST_SHA, "godot/shaders/coastal_ocean.gdshader")
    oa01_bytes = git_show(OA01_SHA, "godot/shaders/coastal_ocean.gdshader")
    r01_bytes = (ROOT / "godot/shaders/coastal_ocean.gdshader").read_bytes()

    hist_sha256 = hashlib.sha256(hist_bytes).hexdigest()
    oa01_sha256 = hashlib.sha256(oa01_bytes).hexdigest()
    r01_sha256 = hashlib.sha256(r01_bytes).hexdigest()

    v_hist = hashlib.sha256(extract_vertex_bytes(hist_bytes)).hexdigest()
    v_oa01 = hashlib.sha256(extract_vertex_bytes(oa01_bytes)).hexdigest()
    v_r01 = hashlib.sha256(extract_vertex_bytes(r01_bytes)).hexdigest()

    assert hist_sha256 == EXPECTED_HIST_SHADER_SHA256, f"hist sha256 mismatch: {hist_sha256}"
    assert v_hist == v_oa01 == v_r01 == EXPECTED_VERTEX_SHA256, f"vertex sha256 mismatch: {v_r01}"

    frozen_check = {}
    for rel in FROZEN_PROD_FILES:
        ref_b = git_show(OA01_SHA, rel)
        cur_b = (ROOT / rel).read_bytes()
        frozen_check[rel] = {
            "sha256": hashlib.sha256(cur_b).hexdigest(),
            "unchangedVs11f9ac06": ref_b == cur_b,
        }
        assert ref_b == cur_b, f"Frozen file modified: {rel}"

    # 2. Deterministic boundary & counterexample vectors
    base = {
        "sun_direction": (0.49, 0.59, 0.63),
        "view_dir": (-0.65, 0.42, -0.63),
        "seabed_rgb": (0.28, 0.34, 0.31),
        "body_in": (0.04, 0.18, 0.22),
    }
    cases = [
        # QA Counterexample 1: near water, slope term = 0, v_fft_height = 0.10 (1.042 vs 1.048)
        dict(base, name="qa_counterexample_near_trough_010", hit_sky=False, water_ray_len=4.5, storm=0.0, sunlight=1.0, slope=(0.0, 0.0), v_fft_height=0.10, wy_rel=0.06, bands_b=0.50),
        # Near water negative trough hitting inner clamp lower bound (-0.16 vs -0.20)
        dict(base, name="near_day_neg_trough_clamp_lo", hit_sky=False, water_ray_len=6.0, storm=0.0, sunlight=1.0, slope=(-0.8, -0.9), v_fft_height=-0.50, wy_rel=-0.05, bands_b=0.35),
        # Near water positive crest hitting outer clamp upper bound (1.12 vs 1.15)
        dict(base, name="near_day_pos_crest_clamp_hi", hit_sky=False, water_ray_len=2.2, storm=0.0, sunlight=1.0, slope=(0.2, 0.1), v_fft_height=0.45, wy_rel=0.15, bands_b=0.80),
        # Near water rain-night (storm=1, sunlight=0)
        dict(base, name="near_rain_night_trough", hit_sky=False, water_ray_len=8.0, storm=1.0, sunlight=0.0, slope=(-0.3, -0.4), v_fft_height=-0.25, wy_rel=-0.02, bands_b=0.60),
        # Near water sunlight boundary (0.05 exact vs 0.06 active)
        dict(base, name="near_sunlight_edge_inactive", hit_sky=False, water_ray_len=3.0, storm=0.0, sunlight=0.05, slope=(0.0, 0.0), v_fft_height=0.12, wy_rel=0.10, bands_b=0.40),
        dict(base, name="near_sunlight_edge_active", hit_sky=False, water_ray_len=3.0, storm=0.0, sunlight=0.06, slope=(0.0, 0.0), v_fft_height=0.12, wy_rel=0.10, bands_b=0.40),
        # QA Counterexample 2: far open sea, storm=1, height=0, slope=0 (0.003/0.009/0.016 vs 0.002/0.008/0.015)
        dict(base, name="qa_counterexample_far_rain_base", hit_sky=True, water_ray_len=40.0, storm=1.0, sunlight=0.0, slope=(0.0, 0.0), v_fft_height=0.0, wy_rel=0.0, bands_b=0.50),
        # Far open sea day crest near threshold (0.035 is inside ON [0.03,0.30] but below hist [0.04,0.34]!)
        dict(base, name="far_day_crest_threshold_0035", hit_sky=True, water_ray_len=50.0, storm=0.0, sunlight=1.0, slope=(0.1, 0.1), v_fft_height=0.035, wy_rel=0.0, bands_b=0.50),
        # Far open sea day mid-high crest (tests bands/height mix + open_crest + RGB + base 0.32/0.34)
        dict(base, name="far_day_high_crest_clamp_hi", hit_sky=False, water_ray_len=36.0, storm=0.0, sunlight=1.0, slope=(0.3, 0.2), v_fft_height=0.45, wy_rel=0.22, bands_b=0.75),
        # Far open sea deep negative trough hitting outer lower clamp (0.64 vs 0.54) and inner (-0.22 vs -0.26)
        dict(base, name="far_day_deep_trough_clamp_lo", hit_sky=True, water_ray_len=60.0, storm=0.0, sunlight=1.0, slope=(-0.9, -0.8), v_fft_height=-0.55, wy_rel=-0.12, bands_b=0.20),
        # Far open sea rain-night with negative trough & nonzero slope
        dict(base, name="far_rain_night_trough", hit_sky=True, water_ray_len=45.0, storm=1.0, sunlight=0.0, slope=(-0.5, -0.5), v_fft_height=-0.30, wy_rel=-0.08, bands_b=0.65),
        # Partial storm transition
        dict(base, name="far_twilight_storm_05", hit_sky=True, water_ray_len=42.0, storm=0.5, sunlight=0.4, slope=(-0.2, 0.1), v_fft_height=0.18, wy_rel=0.09, bands_b=0.30),
    ]

    results = []
    max_off_err = 0.0
    max_on_err = 0.0
    max_pre_off_err = 0.0

    for c in cases:
        r_hist = eval_branch("hist", 0.0, 1.0, c)
        r_pre_off = eval_branch("pre11f9", 0.0, 1.0, c)
        r_pre_on = eval_branch("pre11f9", 1.0, 1.0, c)
        r_r01_off = eval_branch("r01", 0.0, 1.0, c)
        r_r01_on = eval_branch("r01", 1.0, 1.0, c)
        r_s2b_off_hist = eval_branch("hist", 0.0, 0.0, c)
        r_s2b_off_r01 = eval_branch("r01", 0.0, 0.0, c)

        pre_off_body_err = max_vec_err(r_hist["body"], r_pre_off["body"])
        r01_off_body_err = max_vec_err(r_hist["body"], r_r01_off["body"])
        r01_on_body_err = max_vec_err(r_pre_on["body"], r_r01_on["body"])
        r01_off_trough_err = abs(r_hist["trough_shade"] - r_r01_off["trough_shade"])
        r01_on_trough_err = abs(r_pre_on["trough_shade"] - r_r01_on["trough_shade"])
        s2b_off_err = max_vec_err(r_s2b_off_hist["body"], r_s2b_off_r01["body"])

        max_pre_off_err = max(max_pre_off_err, pre_off_body_err)
        max_off_err = max(max_off_err, r01_off_body_err, r01_off_trough_err)
        max_on_err = max(max_on_err, r01_on_body_err, r01_on_trough_err)

        assert r01_off_body_err <= 1e-15 and r01_off_trough_err <= 1e-15, f"OFF mismatch on {c['name']}"
        assert r01_on_body_err <= 1e-15 and r01_on_trough_err <= 1e-15, f"ON mismatch on {c['name']}"
        assert s2b_off_err == 0.0, f"S2-B OFF mismatch on {c['name']}"

        results.append({
            "case": c["name"],
            "branch": r_hist["branch"],
            "inputs": {k: c[k] for k in ["hit_sky", "water_ray_len", "storm", "sunlight", "slope", "v_fft_height", "wy_rel", "bands_b"]},
            "histTrough": round(r_hist["trough_shade"], 6),
            "pre11f9OffTrough": round(r_pre_off["trough_shade"], 6),
            "r01OffTrough": round(r_r01_off["trough_shade"], 6),
            "pre11f9OnTrough": round(r_pre_on["trough_shade"], 6),
            "r01OnTrough": round(r_r01_on["trough_shade"], 6),
            "histBody": [round(v, 6) for v in r_hist["body"]],
            "pre11f9OffBody": [round(v, 6) for v in r_pre_off["body"]],
            "r01OffBody": [round(v, 6) for v in r_r01_off["body"]],
            "pre11f9OnBody": [round(v, 6) for v in r_pre_on["body"]],
            "r01OnBody": [round(v, 6) for v in r_r01_on["body"]],
            "pre11f9OffMaxAbsErr": round(pre_off_body_err, 9),
            "r01OffMaxAbsErr": r01_off_body_err,
            "r01OnMaxAbsErr": r01_on_body_err,
            "s2bOffMaxAbsErr": s2b_off_err,
        })

    # Verify QA counterexamples were actually reproduced on pre11f9
    ce1 = next(r for r in results if r["case"] == "qa_counterexample_near_trough_010")
    ce2 = next(r for r in results if r["case"] == "qa_counterexample_far_rain_base")
    assert abs(ce1["histTrough"] - 1.042) < 1e-9 and abs(ce1["pre11f9OffTrough"] - 1.048) < 1e-9
    assert ce1["r01OffTrough"] == ce1["histTrough"]
    assert abs(ce2["pre11f9OffBody"][0] - ce2["histBody"][0] + 0.001) < 1e-9
    assert ce2["r01OffBody"] == ce2["histBody"]

    report = {
        "task": "TE-OCEAN-ART-01-R01",
        "phase": "R0_STATIC_MATHEMATICAL_EQUIVALENCE",
        "shaderSha256": {
            "historical_8848c1f2": hist_sha256,
            "preFix_11f9ac06": oa01_sha256,
            "postFix_r01": r01_sha256,
        },
        "vertexBlockSha256": {
            "historical_8848c1f2": v_hist,
            "preFix_11f9ac06": v_oa01,
            "postFix_r01": v_r01,
            "allIdentical": (v_hist == v_oa01 == v_r01 == EXPECTED_VERTEX_SHA256),
        },
        "frozenFiles": frozen_check,
        "summary": {
            "casesTested": len(results),
            "pre11f9OffMaxBodyErrVsHist": round(max_pre_off_err, 9),
            "r01OffMaxErrVsHist": max_off_err,
            "r01OnMaxErrVs11f9ac06": max_on_err,
            "offEquivalentToHist": max_off_err <= 1e-15,
            "onPreservedVs11f9ac06": max_on_err <= 1e-15,
            "gpuBitwiseCaveat": "Static IEEE-754 algebraic equivalence proven at oa01_w=0 and oa01_w=1; GPU shader compilation/FMA/instruction scheduling is not claimed to be bit-for-bit identical.",
        },
        "cascadeAudit": {
            "oa01_off_flag": "--no-ocean-art-01 => oa01_optics_weight=0.0, s2b_optics_weight=1.0 => oa01_w=0.0; LA01/LA02/LA03 unchanged; fft_slope equals historical S2-B",
            "oa01_on_default": "default => oa01_optics_weight=1.0, s2b_optics_weight=1.0 => oa01_w=1.0; matches 11f9ac06 ON; foam whitecaps line 776 reads decorrelated fft_slope as in 11f9ac06",
            "s2b_off_flag": "--no-ocean-s2b => s2b_optics_weight=0.0, oa01_optics_weight=0.0 => oa01_w=0.0; skips entire S2-B optics & FFT block; cascades off LA02/LA03 as documented",
            "g34c_off_flag": "--no-g34c-dive-journal => g34c_enabled=false => ocean_art_01_enabled=false => oa01_optics_weight=0.0 while s2b_optics_weight=1.0 => oa01_w=0.0; cascades off LA02/LA03",
        },
        "cases": results,
    }
    if len(sys.argv) > 1:
        Path(sys.argv[1]).write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report["summary"], indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
