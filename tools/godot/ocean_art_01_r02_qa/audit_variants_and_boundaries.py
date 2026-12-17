#!/usr/bin/env python3
"""Independent QA-A static, selector, optical-boundary, and dev-evidence audit
for TE-OCEAN-ART-01-R02 (locked production source 1f0ebac9226e87ed2738f9582195a9c8bff5e37c).

Read-only with respect to production code, shaders, assets, saves, and historical evidence.
"""
from __future__ import annotations

import gzip
import hashlib
import json
import math
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path("/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20")
PROD_SHA = "1f0ebac9226e87ed2738f9582195a9c8bff5e37c"
R01_SHA = "26b08b63a9db1f0c3e27241d77d334912c94aa9d"
HIST_SHA = "8848c1f22a7bd1fa1d2f4b584a629fd587a4a5cf"
DEV_HEAD = "8d008215177f723fa3d00924835a9e2dfc57459b"


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def git_show(rev_path: str) -> str:
    return subprocess.check_output(["git", "-C", str(ROOT), "show", rev_path]).decode("utf-8")


def preprocess_gdshader(shader_path: pathlib.Path) -> str:
    defines: set[str] = set()
    out: list[str] = []

    def walk(lines: list[str]) -> None:
        stack: list[bool] = []
        for line in lines:
            s = line.strip()
            if s.startswith("#define "):
                if all(stack):
                    defines.add(s.split()[1])
                continue
            if s.startswith("#ifdef "):
                stack.append(s.split()[1] in defines)
                continue
            if s.startswith("#ifndef "):
                stack.append(s.split()[1] not in defines)
                continue
            if s == "#else":
                stack[-1] = not stack[-1]
                continue
            if s == "#endif":
                stack.pop()
                continue
            if not all(stack):
                continue
            m = re.match(r'#include\s+"res://([^"]+)"', s)
            if m:
                inc = ROOT / "godot" / m.group(1)
                walk(inc.read_text(encoding="utf-8").splitlines())
                continue
            out.append(line)

    walk(shader_path.read_text(encoding="utf-8").splitlines())
    return "\n".join(out) + "\n"


def normalize_lines(text: str) -> list[str]:
    res: list[str] = []
    for line in text.splitlines():
        code = line.split("//", 1)[0].strip()
        if code:
            res.append(code)
    return res


def extract_function(text: str, sig_prefix: str) -> list[str]:
    lines = text.splitlines()
    start = None
    for i, l in enumerate(lines):
        if l.strip().startswith(sig_prefix):
            start = i
            break
    if start is None:
        raise ValueError(f"Function not found: {sig_prefix}")
    depth = 0
    started = False
    collected: list[str] = []
    for l in lines[start:]:
        code = l.split("//", 1)[0]
        collected.append(l)
        depth += code.count("{") - code.count("}")
        if "{" in code:
            started = True
        if started and depth == 0:
            break
    return normalize_lines("\n".join(collected))


def clamp(x: float, lo: float, hi: float) -> float:
    return lo if x < lo else (hi if x > hi else x)


def smoothstep(e0: float, e1: float, x: float) -> float:
    t = clamp((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def mix(a: float, b: float, t: float) -> float:
    return a * (1.0 - t) + b * t


def vmix(a: tuple[float, ...], b: tuple[float, ...], t: float) -> tuple[float, ...]:
    return tuple(mix(x, y, t) for x, y in zip(a, b))


def vadd(a: tuple[float, ...], b: tuple[float, ...]) -> tuple[float, ...]:
    return tuple(x + y for x, y in zip(a, b))


def vscale(a: tuple[float, ...], s: float) -> tuple[float, ...]:
    return tuple(x * s for x in a)


def vdot(a: tuple[float, ...], b: tuple[float, ...]) -> float:
    return sum(x * y for x, y in zip(a, b))


def vnorm(a: tuple[float, ...]) -> tuple[float, ...]:
    l = math.sqrt(vdot(a, a))
    return tuple(x / l for x in a)


def vmax_abs_diff(a: tuple[float, ...], b: tuple[float, ...]) -> float:
    return max(abs(x - y) for x, y in zip(a, b))


def eval_sky_r01_vs_r02(
    storm: float,
    sunlight: float,
    d_in: tuple[float, float, float] = (0.35, 0.25, -0.90),
    rough_amt: float = 0.14,
) -> dict:
    d = vnorm((d_in[0], max(d_in[1], 0.004), d_in[2]))
    up = clamp(d[1], 0.0, 1.0)
    sdir = vnorm((0.49, 0.59, 0.63))
    sun_dot = max(vdot(d, sdir), 0.0)
    rough_blur = clamp(rough_amt * 1.45, 0.0, 1.0)
    sun_color = (1.0, 0.90, 0.76)
    sky_zenith = (0.18, 0.37, 0.62)
    sky_horizon = (0.62, 0.74, 0.80)
    sky_storm_w = clamp(storm * 0.96 + (1.0 - sunlight) * 0.52, 0.0, 1.0)

    def day_sky_fn():
        day_z = (0.052, 0.245, 0.625)
        day_m = (0.145, 0.460, 0.790)
        day_h = (0.475, 0.725, 0.865)
        ds = vmix(day_m, day_z, smoothstep(0.07, 0.58, up))
        ds = vmix(ds, day_h, (1.0 - up) ** mix(3.40, 1.75, rough_blur))
        ds = vadd(ds, vscale(sun_color, (sun_dot ** mix(8.0, 4.5, rough_blur)) * 0.14 * sunlight))
        ds = vadd(ds, vscale(sun_color, (sun_dot ** mix(52.0, 16.0, rough_blur)) * 0.24 * sunlight * (1.0 - rough_blur * 0.65)))
        return ds

    def storm_sky_fn():
        sz = vmix(sky_zenith, (0.012, 0.022, 0.040), 0.55)
        sh = vmix(sky_horizon, (0.036, 0.058, 0.090), 0.55)
        ss = vmix(sz, sh, (1.0 - up) ** mix(2.2, 1.4, rough_blur))
        ss = vadd(ss, vscale((0.055, 0.082, 0.125), (sun_dot ** 14.0) * 0.18))
        return ss

    # R01 always computes both and mixes continuously
    ds_ref = day_sky_fn()
    ss_ref = storm_sky_fn()
    ref_col = vmix(ds_ref, ss_ref, sky_storm_w)

    # R02 exact branch logic (coastal_ocean_common.gdshaderinc L204-221)
    r02_col = (0.0, 0.0, 0.0)
    if sky_storm_w < 0.999:
        r02_col = day_sky_fn()
    if sky_storm_w > 0.001:
        ss_r02 = storm_sky_fn()
        r02_col = ss_r02 if (sky_storm_w > 0.999) else vmix(r02_col, ss_r02, sky_storm_w)

    return {
        "storm": storm,
        "sunlight": sunlight,
        "sky_storm_w": round(sky_storm_w, 6),
        "r01_rgb": [round(x, 6) for x in ref_col],
        "r02_rgb": [round(x, 6) for x in r02_col],
        "maxAbsDiffLinearRgb": round(vmax_abs_diff(ref_col, r02_col), 8),
        "exactBoundaryZeroBugTriggered": (sky_storm_w == 0.999),
    }


def eval_ggx_r01_vs_r02() -> dict:
    # Compare _oa01_ggx_spec (R01) vs hoisted _oa01_ggx_lobe (R02) across angles & storm moon_dir
    sdir = vnorm((0.49, 0.59, 0.63))
    moon_r01 = vnorm((0.45, 0.52, -0.72))
    moon_r02 = (0.451985, 0.522294, -0.723176)
    max_sun_err = 0.0
    max_moon_err = 0.0

    def r01_ggx(nrm, vdir, ldir, ra):
        hv = vnorm(vadd(vdir, ldir))
        NoH = max(vdot(nrm, hv), 0.0)
        NoV = max(vdot(nrm, vdir), 0.001)
        NoL = max(vdot(nrm, ldir), 0.0)
        a2 = ra * ra
        denom = NoH * NoH * (a2 - 1.0) + 1.0
        D = a2 / max(3.14159265 * denom * denom, 0.0001)
        k = (ra + 1.0) * (ra + 1.0) * 0.125
        gv = NoV / (NoV * (1.0 - k) + k)
        gl = NoL / (NoL * (1.0 - k) + k)
        spec = (D * gv * gl) / max(4.0 * NoV * NoL + 0.001, 0.001)
        return clamp(spec * NoL, 0.0, 12.0)

    def r02_ggx(nrm, vdir, ldir, ra):
        hv = vnorm(vadd(vdir, ldir))
        NoH = max(vdot(nrm, hv), 0.0)
        NoV = max(vdot(nrm, vdir), 0.001)
        NoL = max(vdot(nrm, ldir), 0.0)
        inv_d4 = 1.0 / max(4.0 * NoV * NoL + 0.001, 0.001)
        a2 = ra * ra
        denom = (NoH * NoH) * (a2 - 1.0) + 1.0
        D = a2 / max(3.14159265 * denom * denom, 0.0001)
        k = (ra + 1.0) * (ra + 1.0) * 0.125
        gv = NoV / (NoV * (1.0 - k) + k)
        gl = NoL / (NoL * (1.0 - k) + k)
        return clamp((D * gv * gl) * inv_d4 * NoL, 0.0, 12.0)

    for vdir in [vnorm((-0.8, 0.12, -0.5)), vnorm((-0.4, 0.6, -0.6)), vnorm((0.1, 0.95, 0.2))]:
        for nrm in [vnorm((0.0, 1.0, 0.0)), vnorm((-0.18, 1.0, 0.12)), vnorm((0.25, 1.0, -0.22))]:
            for ra in [0.02, 0.065, 0.12, 0.25, 0.36]:
                max_sun_err = max(max_sun_err, abs(r01_ggx(nrm, vdir, sdir, ra) - r02_ggx(nrm, vdir, sdir, ra)))
                max_moon_err = max(max_moon_err, abs(r01_ggx(nrm, vdir, moon_r01, ra) - r02_ggx(nrm, vdir, moon_r02, ra)))

    # Also check capillary precomputed constants 1.0007508 & 1.0023583
    d0_exact = 1.0 / math.sqrt(0.92 * 0.92 + 0.39 * 0.39)
    d1_exact = 1.0 / math.sqrt(0.68 * 0.68 + 0.73 * 0.73)
    return {
        "sunGgxMaxAbsDiff": max_sun_err,
        "moonGgxPrecomputedDirMaxAbsDiff": max_moon_err,
        "capillaryD0InvLenDiff": abs(d0_exact - 1.0007508),
        "capillaryD1InvLenDiff": abs(d1_exact - 1.0023583),
    }


def eval_detail_and_waterline_boundaries() -> dict:
    # 1. detail > 0.0001 distance boundary
    detail_cases = []
    for dist in [74.0, 75.0, 77.0, 77.6, 77.65, 77.7, 77.9, 78.0, 85.0]:
        det = 1.0 - smoothstep(14.0, 78.0, dist)
        skipped_in_r02 = (det <= 0.0001)
        # worst-case riffle/lace slope contribution = (0.5*0.25 + 0.5*0.125) * (det * 0.10) = 0.01875 * det
        max_slope_delta = (0.01875 * det) if skipped_in_r02 else 0.0
        # worst-case foam contribution <= ~1.0 * det
        max_foam_delta = det if skipped_in_r02 else 0.0
        detail_cases.append({
            "distM": dist,
            "detail": round(det, 8),
            "r02SkipsRiffleLaceAndNearFoam": skipped_in_r02,
            "maxRippleSlopeDelta": round(max_slope_delta, 8),
            "maxFoamDeltaBound": round(max_foam_delta, 8),
        })

    # 2. full_submerged = (uw_mask >= 0.999) waterline continuity sweep
    waterline_cases = []
    surf_col = (0.45, 0.72, 0.85)
    under_col = (0.03, 0.25, 0.34)
    base_alpha = 0.96
    tir_alpha = 0.996
    for dy in [-0.03, 0.0, 0.05, 0.125, 0.130, 0.134, 0.137, 0.139, 0.140, 0.20]:
        below = smoothstep(-0.025, 0.14, dy)
        uw_mask = below  # cam_w.x >= 5.0
        full_sub = (uw_mask >= 0.999)
        r01_c = vmix(surf_col, under_col, uw_mask)
        r02_c = under_col if full_sub else vmix(surf_col, under_col, uw_mask)
        r01_a = mix(base_alpha, tir_alpha, uw_mask)
        r02_a = tir_alpha if full_sub else mix(base_alpha, tir_alpha, uw_mask)
        waterline_cases.append({
            "vWorldMinusCamY": dy,
            "uwMask": round(uw_mask, 6),
            "belowGe095MeniscusFallback": (below >= 0.95 and not full_sub),
            "r02FullSubmergedSkip": full_sub,
            "maxColorDeltaLinearRgb": round(vmax_abs_diff(r01_c, r02_c), 8),
            "alphaDelta": round(abs(r01_a - r02_a), 8),
        })

    return {
        "detailThresholdCases": detail_cases,
        "waterlineMeniscusCases": waterline_cases,
    }


def pct_fl(xs: list[float], p: float) -> float:
    s = sorted(xs)
    return float(s[min(len(s) - 1, int(math.floor(len(s) * p)))])


def pct_nr(xs: list[float], p: float) -> float:
    s = sorted(xs)
    return float(s[min(len(s) - 1, max(0, int(math.ceil(len(s) * p)) - 1))])


def recompute_dev_raw() -> dict:
    raw_dir = ROOT / "handoff/evidence/ocean-art-01-r02/raw"

    def lg(name: str) -> dict:
        return json.loads(gzip.decompress((raw_dir / name).read_bytes()).decode("utf-8"))

    windows_out = {}
    for run in ["r1_ho", "r1_cnc", "surface_on", "surface_off", "reef_on", "reef_off", "v09_on"]:
        d = lg(f"{run}_run.json.gz")
        sup = lg(f"{run}_supervisor.json.gz")
        host = lg(f"{run}_host.json.gz")
        samples = host.get("samples", [])
        therms = sorted(set(str(s.get("thermalState")) for s in samples))
        pwrs = sorted(set(str(s.get("powerSource", s.get("powerMode"))) for s in samples))
        wlist = []
        for w in d.get("windows", []):
            xs = [float(x) for x in w["rawFrameMs"]]
            n = len(xs)
            tot = sum(xs)
            wlist.append({
                "label": w.get("label", w.get("name")),
                "frames": n,
                "measuredSecs": round(float(w.get("secs", tot / 1000.0)), 3),
                "fps": round(n / (tot / 1000.0), 3),
                "meanMs": round(tot / n, 3),
                "p50Ms": round(pct_fl(xs, 0.50), 3),
                "p95FloorMs": round(pct_fl(xs, 0.95), 3),
                "p95NearestRankMs": round(pct_nr(xs, 0.95), 3),
                "p99FloorMs": round(pct_fl(xs, 0.99), 3),
                "p99NearestRankMs": round(pct_nr(xs, 0.99), 3),
                "maxMs": round(max(xs), 3),
                "over23_012Ms": sum(1 for x in xs if x > 23.012),
                "over100Ms": sum(1 for x in xs if x > 100.0),
            })
        windows_out[run] = {
            "gameExit": sup.get("gameExit"),
            "loggerExit": sup.get("loggerExit"),
            "stop": sup.get("stop"),
            "thermalStates": therms,
            "powerModes": pwrs,
            "shaderResourcePath": d.get("manifest", {}).get("shaderResourcePath"),
            "windows": wlist,
        }

    # Check dev C1/N/C2 exact deltas
    c1, n_seg, c2 = windows_out["r1_cnc"]["windows"]
    avg_mean = 0.5 * (c1["meanMs"] + c2["meanMs"])
    avg_p95_fl = 0.5 * (c1["p95FloorMs"] + c2["p95FloorMs"])
    avg_p95_nr = 0.5 * (c1["p95NearestRankMs"] + c2["p95NearestRankMs"])
    dev_cnc_check = {
        "c1MeanMs": c1["meanMs"],
        "nMeanMs": n_seg["meanMs"],
        "c2MeanMs": c2["meanMs"],
        "driftMeanMs": round(abs(c2["meanMs"] - c1["meanMs"]), 3),
        "driftP95FloorMs": round(abs(c2["p95FloorMs"] - c1["p95FloorMs"]), 3),
        "driftP95NrMs": round(abs(c2["p95NearestRankMs"] - c1["p95NearestRankMs"]), 3),
        "deltaMeanVsAvgC": round(n_seg["meanMs"] - avg_mean, 3),
        "deltaP95FloorVsAvgC": round(n_seg["p95FloorMs"] - avg_p95_fl, 3),
        "deltaP95NrVsAvgC": round(n_seg["p95NearestRankMs"] - avg_p95_nr, 3),
        "marginBeyond0800MsP95Nr": round(-(n_seg["p95NearestRankMs"] - avg_p95_nr) - 0.800, 3),
    }

    # Audit protect_on vs reef_on vs g34c_off
    pon = lg("protect_on_run.json.gz")
    pon_sup = lg("protect_on_supervisor.json.gz")
    ron = lg("reef_on_run.json.gz")
    ron_sup = lg("reef_on_supervisor.json.gz")
    g34 = lg("g34c_off_run.json.gz")
    g34_sup = lg("g34c_off_supervisor.json.gz")

    return {
        "recomputedTenWindows": windows_out,
        "devCncRecomputed": dev_cnc_check,
        "protectOnAudit": {
            "gameExit": pon_sup.get("gameExit"),
            "loggerExit": pon_sup.get("loggerExit"),
            "topLevelTotal": len(pon["checks"]),
            "topLevelTrue": sum(1 for v in pon["checks"].values() if v is True),
            "topLevelFalseKeys": sorted(k for k, v in pon["checks"].items() if v is False),
            "isolatedChecks": pon.get("isolated", {}).get("checks", {}),
        },
        "reefOnPostWindowAudit": {
            "gameExit": ron_sup.get("gameExit"),
            "loggerExit": ron_sup.get("loggerExit"),
            "topLevelTotal": len(ron["checks"]),
            "topLevelTrue": sum(1 for v in ron["checks"].values() if v is True),
            "topLevelFalseKeys": sorted(k for k, v in ron["checks"].items() if v is False),
            "nestedIsolatedChecksCount": len(ron.get("isolated", {}).get("checks", {})),
            "nestedIsolatedChecks": ron.get("isolated", {}).get("checks", {}),
            "isolatedInventory": ron.get("isolated", {}).get("inventory", {}),
            "isolatedObserved": ron.get("isolated", {}).get("observed", []),
            "isolatedSchema": ron.get("isolated", {}).get("schema"),
            "isolatedStory": ron.get("isolated", {}).get("story"),
            "note": "protect_on (12/16, 4 false, exit=1) and reef_on (16/16 top-level + 7/7 nested isolated.checks, exit=0) are two separate processes covering disjoint scopes (protect_on covers V06/V08/FFT/shoreLoop; reef_on covers reef perf + native abalone/conch/butterfly/isolated F5-F9/boatPreserved).",
        },
        "g34cOffDevEvidenceAudit": {
            "gameExit": g34_sup.get("gameExit"),
            "loggerExit": g34_sup.get("loggerExit"),
            "manifestErrors": g34.get("manifestErrors"),
            "shaderResourcePath": g34.get("manifest", {}).get("shaderResourcePath"),
            "g34cEnabled": g34.get("manifest", {}).get("g34cEnabled"),
            "oceanS2bEnabled": g34.get("manifest", {}).get("oceanS2bEnabled"),
            "oceanArt01Enabled": g34.get("manifest", {}).get("oceanArt01Enabled"),
            "lifeArt02Enabled": g34.get("manifest", {}).get("lifeArt02Enabled"),
            "lifeArt03Enabled": g34.get("manifest", {}).get("lifeArt03Enabled"),
            "s2bWeight": g34.get("manifest", {}).get("s2bWeight"),
            "oaWeight": g34.get("manifest", {}).get("oaWeight"),
            "checks": g34.get("checks"),
            "reusedClean": True,
        },
    }


def main() -> int:
    # 1. Production diff scope vs R01
    prod_diff_files = subprocess.check_output(
        ["git", "-C", str(ROOT), "diff", "--name-only", f"{R01_SHA}..{PROD_SHA}", "--", "godot"]
    ).decode().splitlines()
    # Check working tree godot diff vs PROD_SHA is empty
    godot_dirty = subprocess.check_output(
        ["git", "-C", str(ROOT), "diff", "--name-only", PROD_SHA, "--", "godot"]
    ).decode().splitlines()

    # 2. Preprocess both variants independently
    off_src = preprocess_gdshader(ROOT / "godot/shaders/coastal_ocean.gdshader")
    on_src = preprocess_gdshader(ROOT / "godot/shaders/coastal_ocean_oa01.gdshader")
    hist_src = git_show(f"{HIST_SHA}:godot/shaders/coastal_ocean.gdshader")
    r01_src = git_show(f"{R01_SHA}:godot/shaders/coastal_ocean.gdshader")

    def vertex_sha(txt: str) -> str:
        return sha256_bytes(txt[txt.index("void vertex()"):txt.index("void fragment()")].encode("utf-8"))

    v_shas = {
        "hist_8848c1f2": vertex_sha(hist_src),
        "r01_26b08b63": vertex_sha(r01_src),
        "r02_off": vertex_sha(off_src),
        "r02_on": vertex_sha(on_src),
    }

    # Check OFF helper functions & uniforms & fragment individually
    off_helpers = [
        "vec3 ocean_shape(",
        "float bed_height(",
        "float _s2b_hash21(",
        "float _s2b_noise2(",
        "vec3 eval_s2b_water_light(",
        "vec3 eval_sky_radiance(",
        "vec3 eval_s2b_sky_reflection(",
        "void vertex()",
        "void fragment()",
    ]
    helper_eq = {}
    for sig in off_helpers:
        helper_eq[sig] = (extract_function(hist_src, sig) == extract_function(off_src, sig))

    hist_uniforms = [l for l in normalize_lines(hist_src) if l.startswith("uniform ")]
    off_uniforms = [l for l in normalize_lines(off_src) if l.startswith("uniform ")]
    on_uniforms = [l for l in normalize_lines(on_src) if l.startswith("uniform ")]
    extra_off_uniforms = [u for u in off_uniforms if u not in hist_uniforms]
    missing_off_uniforms = [u for u in hist_uniforms if u not in off_uniforms]

    # Check oa01_optics_weight is unreferenced in OFF body
    off_after_uniforms = off_src[off_src.index("varying "):]
    oa01_ref_in_off_body = ("oa01_optics_weight" in off_after_uniforms)
    # Check dead symbols
    off_norm = "\n".join(normalize_lines(off_src))
    on_norm = "\n".join(normalize_lines(on_src))
    off_forbidden = ["_oa01_fbm2", "_oa01_noise_grad", "eval_oa01_sky_reflection", "_oa01_capillary_slope", "_oa01_rain_ripples", "_oa01_ggx", "dFdx(", "dFdy(", "oa01_w", "oa01_rough"]
    on_forbidden = ["eval_sky_radiance", "eval_s2b_sky_reflection", "oa01_w", "s2b_fresnel", "s2b_rmix", "legacy_lobe", "snell_rim"]

    # 3. Codebase grep audit for uniform writes & materials
    def grep_scripts(pattern: str) -> list[str]:
        p = subprocess.run(
            ["grep", "-rn", pattern, "godot/scripts"],
            cwd=str(ROOT), capture_output=True, text=True
        )
        return [l for l in p.stdout.splitlines() if l.strip()]

    # 4. Run 22 local body endpoint checks independently (using verify_glsl_endpoints parser on preprocessed source)
    sys.path.insert(0, str(ROOT / "tools/godot/ocean_art_01_r01_qa"))
    import verify_glsl_endpoints as vge  # type: ignore

    qa_cases = json.loads((ROOT / "handoff/evidence/ocean-art-01-r01-qa/glsl-equivalence.json").read_text())["cases"]
    dev_cases = json.loads((ROOT / "handoff/evidence/ocean-art-01-r01/r0-equivalence.json").read_text())["cases"]
    inputs_map = {c["case"]: c["inputs"] for c in dev_cases}
    inputs_map.update({
        "qa_near_fft_neg_clamp_edge_lo": {"hit_sky": False, "water_ray_len": 5.0, "storm": 0.0, "sunlight": 1.0, "slope": [0.0, 0.0], "v_fft_height": -0.40, "wy_rel": -0.05, "bands_b": 0.5},
        "qa_near_fft_pos_clamp_edge_hi": {"hit_sky": False, "water_ray_len": 5.0, "storm": 0.0, "sunlight": 1.0, "slope": [0.0, 0.0], "v_fft_height": 0.39, "wy_rel": 0.08, "bands_b": 0.5},
        "qa_near_fft_mid_neg": {"hit_sky": False, "water_ray_len": 12.0, "storm": 0.3, "sunlight": 0.8, "slope": [-0.25, 0.15], "v_fft_height": -0.35, "wy_rel": 0.01, "bands_b": 0.4},
        "qa_near_raylen_35_99": {"hit_sky": False, "water_ray_len": 35.99, "storm": 0.0, "sunlight": 1.0, "slope": [-0.1, -0.2], "v_fft_height": 0.22, "wy_rel": 0.12, "bands_b": 0.7},
        "qa_far_raylen_36_00_exact": {"hit_sky": False, "water_ray_len": 36.0, "storm": 0.0, "sunlight": 1.0, "slope": [-0.1, -0.2], "v_fft_height": 0.22, "wy_rel": 0.12, "bands_b": 0.7},
        "qa_far_fft_neg_clamp_edge_lo": {"hit_sky": True, "water_ray_len": 80.0, "storm": 0.0, "sunlight": 1.0, "slope": [0.0, 0.0], "v_fft_height": -0.47, "wy_rel": -0.1, "bands_b": 0.5},
        "qa_far_fft_pos_clamp_edge_hi": {"hit_sky": True, "water_ray_len": 80.0, "storm": 0.0, "sunlight": 1.0, "slope": [0.0, 0.0], "v_fft_height": 0.43, "wy_rel": 0.15, "bands_b": 0.5},
        "qa_far_sunlight_005_inactive": {"hit_sky": True, "water_ray_len": 50.0, "storm": 0.0, "sunlight": 0.05, "slope": [0.1, -0.1], "v_fft_height": 0.25, "wy_rel": 0.15, "bands_b": 0.6},
        "qa_far_sunlight_0051_active": {"hit_sky": True, "water_ray_len": 50.0, "storm": 0.0, "sunlight": 0.051, "slope": [0.1, -0.1], "v_fft_height": 0.25, "wy_rel": 0.15, "bands_b": 0.6},
        "qa_far_rain_clear_mix_storm085": {"hit_sky": True, "water_ray_len": 65.0, "storm": 0.85, "sunlight": 0.2, "slope": [-0.4, -0.3], "v_fft_height": -0.18, "wy_rel": 0.05, "bands_b": 0.25},
    })

    def compile_blk(src: str, s_m: str, e_m: str, lbl: str):
        blk = list(vge.extract_block(src.splitlines(), s_m, e_m))
        while blk and blk[-1].strip() in ("", "}"):
            if blk[-1].strip() == "}":
                if sum(l.count("}") for l in blk) > sum(l.count("{") for l in blk):
                    blk.pop()
                    continue
                break
            blk.pop()
        return compile(vge.transpile_glsl_block(blk), lbl, "exec")

    c_hist = compile_blk(hist_src, "if (!hit_sky && water_ray_len < 36.0) {", "float refl_mix =", "<hist>")
    c_r01 = compile_blk(r01_src, "if (!hit_sky && water_ray_len < 36.0) {", "float refl_mix =", "<r01>")
    c_off = compile_blk(off_src, "if (!hit_sky && water_ray_len < 36.0) {", "float refl_mix =", "<off>")
    c_on = compile_blk(on_src, "vec2 sdir_xz = normalize(sdir.xz + vec2(0.001));", "s2b_used_refraction = true;", "<on>")

    max_off_22 = 0.0
    max_on_22 = 0.0
    for c in qa_cases:
        inp = inputs_map[c["case"]]
        eh = vge.make_env(inp, 0.0, 1.0)
        eo = vge.make_env(inp, 0.0, 1.0)
        er = vge.make_env(inp, 1.0, 1.0)
        en = vge.make_env(inp, 1.0, 1.0)
        exec(c_hist, {}, eh)
        exec(c_off, {}, eo)
        exec(c_r01, {}, er)
        exec(c_on, {}, en)
        max_off_22 = max(max_off_22, vge.max_vec_err(eo["body"], eh["body"]))
        max_on_22 = max(max_on_22, vge.max_vec_err(en["body"], er["body"]))

    # 5. Sky weather transition sweep (including exact sky_storm_w == 0.999!)
    # sky_storm_w = storm * 0.96 + (1 - sunlight) * 0.52
    # For sky_storm_w == 0.999 with sunlight=0.0 -> storm = (0.999 - 0.52)/0.96 = 0.49895833333333334
    sky_sweep = [
        eval_sky_r01_vs_r02(0.0, 1.0),                 # exact clear day (0.0)
        eval_sky_r01_vs_r02(0.0005, 1.0),              # near-zero skip (0.00048 <= 0.001)
        eval_sky_r01_vs_r02(0.001, 1.0),               # near-zero skip (0.00096 <= 0.001)
        eval_sky_r01_vs_r02(0.50, 0.50),               # mid-transition (0.74)
        eval_sky_r01_vs_r02(0.498, 0.0),               # 0.99808 (< 0.999)
        eval_sky_r01_vs_r02((0.999 - 0.52) / 0.96, 0.0),  # EXACT 0.999 boundary!
        eval_sky_r01_vs_r02(0.4995, 0.0),              # 0.99952 (> 0.999)
        eval_sky_r01_vs_r02(1.0, 0.0),                 # exact rain-night (1.0)
    ]

    result = {
        "task": "TE-OCEAN-ART-01-R02",
        "phase": "HOLD_INDEPENDENT_TARGETED_QA_L2",
        "lockedProductionSourceSha": PROD_SHA,
        "priorR01ProductionSourceSha": R01_SHA,
        "historicalBaselineSha": HIST_SHA,
        "devLocalHead": DEV_HEAD,
        "productionScopeAudit": {
            "godotFilesChangedVsR01": prod_diff_files,
            "godotDirtyVsLockedProd": godot_dirty,
            "onlyAuthorizedFourFilesChanged": (
                sorted(prod_diff_files) == [
                    "godot/scripts/world_loader.gd",
                    "godot/shaders/coastal_ocean.gdshader",
                    "godot/shaders/coastal_ocean_common.gdshaderinc",
                    "godot/shaders/coastal_ocean_oa01.gdshader",
                ]
                and len(godot_dirty) == 0
            ),
            "productionFileSha256": {
                rel: {
                    "bytes": (ROOT / rel).stat().st_size,
                    "sha256": sha256_bytes((ROOT / rel).read_bytes()),
                }
                for rel in sorted(prod_diff_files)
            },
        },
        "preprocessorAndHistoricalOffAudit": {
            "sourceTextSizesBytes": {
                "hist_8848c1f2": len(hist_src.encode("utf-8")),
                "r01_26b08b63_combined": len(r01_src.encode("utf-8")),
                "r02_off_preprocessed": len(off_src.encode("utf-8")),
                "r02_on_preprocessed": len(on_src.encode("utf-8")),
                "sourceLengthVsGpuInstructionNote": "Preprocessed byte length (-26.7% ON vs R01) is text size only; Metal GPU instruction count, register pressure, and occupancy are NOT measured and remain UNKNOWN.",
            },
            "vertexBlockSha256": v_shas,
            "vertexAllByteIdentical": (len(set(v_shas.values())) == 1),
            "offAllFunctionsNormalizedIdenticalTo8848c1f2": helper_eq,
            "offUniformAudit": {
                "histUniformCount": len(hist_uniforms),
                "offUniformCount": len(off_uniforms),
                "onUniformCount": len(on_uniforms),
                "extraOffUniforms": extra_off_uniforms,
                "missingOffUniforms": missing_off_uniforms,
                "oa01OpticsWeightReferencedInOffBody": oa01_ref_in_off_body,
            },
            "deadCrossVariantSymbolAudit": {
                "offForbiddenHits": [t for t in off_forbidden if t in off_norm],
                "onForbiddenHits": [t for t in on_forbidden if t in on_norm],
            },
        },
        "selectorAndUniformWriterAudit": {
            "oa01OpticsWeightScriptRefs": grep_scripts("oa01_optics_weight"),
            "s2bOpticsWeightScriptRefs": grep_scripts("s2b_optics_weight"),
            "a01ArtWeightLightingRefs": grep_scripts("a01_art_weight"),
            "addOceanPlaneRefs": grep_scripts("add_ocean_plane"),
            "coastalOceanShaderLoadRefs": grep_scripts("coastal_ocean"),
            "findings": {
                "oa01OpticsWeightPostLoadNonEndpointWrites": False,
                "s2bOpticsWeightPostLoadNonEndpointWrites": False,
                "a01ArtWeightNonBinaryRuntimePreserved": True,
                "townWorldSingleOceanShaderMaterial": True,
                "perFrameShaderSwitchingInProduction": False,
                "addOceanPlaneUsedInTownWorld": False,
            },
        },
        "localBody22CaseTranspilation": {
            "scopeLimitation": "Transpiled block covers ONLY the local near/far trough-crest-color body section inside if (below < 0.95). It does NOT prove full-fragment or GPU pixel identity.",
            "casesTested": len(qa_cases),
            "r02OffMaxAbsErrVs8848c1f2": max_off_22,
            "r02OnMaxAbsErrVs26b08b63On": max_on_22,
        },
        "onOpticalBoundaryAudit": {
            "skyStormWeightSweep": sky_sweep,
            "ggxAndPrecomputedConstants": eval_ggx_r01_vs_r02(),
            "detailAndWaterlineSweeps": eval_detail_and_waterline_boundaries(),
            "classification": {
                "provenMathematicalDifferencesVsR01On": [
                    "full_submerged = (uw_mask >= 0.999): skips surface path in [0.999, 1.0) waterline sliver (~7 mm vertical band when cam_w.x >= 5.0); bounded error <= 0.001 * |surface - under| (~<= 0.001 linear RGB / <= 0.001 alpha).",
                    "eval_oa01_sky_reflection sky_storm_w < 0.999 / > 0.001 / > 0.999: exact 0.0 at pure day (0.0) and pure rain-night (1.0), but NOT exact identity during weather transitions; error <= 0.001 * |day_sky - storm_sky| in (0, 0.001] and (0.999, 1.0); exact boundary sky_storm_w == 0.999 misses both <0.999 and >0.999 so evaluates mix(vec3(0), storm_sky, 0.999) (still <= ~0.001 diff, minor non-exhaustive partition bug).",
                    "detail > 0.0001 skip (dist in [77.63m, 78.0m)): zeroes riffle/lace slope (<= 1.9e-6) and nearshore foam (<= 1e-4); exact 0.0 for dist >= 78.0m; a03_hull_collar > 0.001 preserves riffle/lace sampling beyond 78m.",
                    "foam > 0.0001 skip: skips foam mix for foam <= 1e-4 (error <= 1e-4 linear RGB).",
                    "sunlight > 0.05 && storm < 0.999 and sunlight > 0.001 && dist < 320.0: exact 0.0 at endpoints (storm==1.0, sunlight==0.0, dist>=320m); skips tiny transitional slivers (0.999 <= storm < 1.0 or 0 < sunlight <= 0.001).",
                    "Precomputed direction constants (capillary 1.0007508 / 1.0023583, moon_dir) and algebraic pow/division rewrites: float32 ULP-level differences (~1e-7 to 1e-6).",
                    "Hardcoded s2b_optics_weight=1 / oa01_optics_weight=1 inside ON fragment(): safe under world_loader.gd:784 invariant, but would silently ignore non-1 weights if ever bound outside that contract."
                ],
                "potentiallyVisibleOrDerivativeRisks": [
                    "Implicit-LOD texture(ripples, uv_b/uv_r/uv_l) (declared filter_linear_mipmap) moved into non-uniform branches if (!full_submerged) (L813) and if (detail > 0.0001 || a03_hull_collar > 0.001) (L820). Boundary 2x2 quads straddling the waterline or 78m/hull-collar edge have partially inactive lanes, making implicit mip derivatives technically undefined per GLSL/MSL spec (visually mitigated because weights at both seams are <= 0.001, but real spec-level divergence from R01 where ripples was sampled unconditionally).",
                    "Positive fix in R02 ON: uw_mip now reuses hoisted uniform-flow dpx/dpy (abs(dpx)+abs(dpy)) instead of calling fwidth(p) inside non-uniform if (below > 0.001)."
                ],
                "unknownGpuMicroarchitecture": [
                    "Godot 4.7.2 Metal viewport_get_measured_render_time_gpu returns 0.0 (pass-level GPU timing UNKNOWN).",
                    "No Metal shader ISA / VGPR / occupancy dump available; cannot attribute ~0.8ms delta specifically to register count vs dead branch elimination vs ALU vs texture fetch skipping."
                ],
            },
        },
        "devEvidenceIndependentAudit": recompute_dev_raw(),
    }

    out_path = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else (ROOT / "handoff/evidence/ocean-art-01-r02-qa/static-and-optical-audit.json")
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(result, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"WROTE {out_path} ({out_path.stat().st_size} bytes)")
    print("onlyAuthorizedFourFilesChanged:", result["productionScopeAudit"]["onlyAuthorizedFourFilesChanged"])
    print("vertexAllByteIdentical:", result["preprocessorAndHistoricalOffAudit"]["vertexAllByteIdentical"])
    print("offAllFunctionsNormalizedIdenticalTo8848c1f2:", all(helper_eq.values()))
    print("22-case max errs (OFF / ON):", max_off_22, max_on_22)
    print("sky_storm_w == 0.999 diff:", [x for x in sky_sweep if x["exactBoundaryZeroBugTriggered"]])
    print("dev C1/N/C2 recomputed:", result["devEvidenceIndependentAudit"]["devCncRecomputed"])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
