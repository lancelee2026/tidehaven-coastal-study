#!/usr/bin/env python3
"""Reproducible CC0-1.0 asset extractor for TE-G25-SEA-LIFE-PRODUCTION.

Extracts verified CC0-1.0 / project-original marine life assets from:
  lancelee2026/bluetime@72c124f6d396ff4caee53944c37db42bcc63d807

Outputs into godot/assets/reef/:
  - sea_turtle_cc0.glb       (Grab3D CC0-1.0, restLift unbent + 4-flipper weights in COLOR_0)
  - turtle_albedo_cc0.webp   (Grab3D CC0-1.0 albedo from bluetime turtle.jpg)
  - common_octopus_cc0.glb   (Innerscene CC0-1.0 skin + landmarks, arm bindings in COLOR_0.a & TEXCOORD_0/1)
  - eel_color_cc0.webp       (Project-original CC0-1.0 from bluetime eel-color.jpg)
  - eel_normal_cc0.webp      (Project-original CC0-1.0 from bluetime eel-normal.jpg)
  - g25_sea_life_licenses.json (Full provenance & SHA-256 manifest)
"""

from __future__ import annotations

import base64
import hashlib
import io
import json
import math
import os
import re
import struct
import urllib.request
from pathlib import Path

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[3]
OUT_DIR = REPO_ROOT / "godot" / "assets" / "reef"
BLUETIME_COMMIT = "72c124f6d396ff4caee53944c37db42bcc63d807"
BLUETIME_RAW = f"https://raw.githubusercontent.com/lancelee2026/bluetime/{BLUETIME_COMMIT}/"
CACHE_DIR = Path(
    os.environ.get(
        "G25_BLUETIME_CACHE",
        "/Users/lancelee/.gemini/antigravity/brain/8ab0a222-2612-4979-96cb-67c8cf45fd7e/scratch/bluetime_ref",
    )
)


def fetch_bytes(rel_path: str) -> bytes:
    cached = CACHE_DIR / Path(rel_path).name
    if cached.exists():
        return cached.read_bytes()
    url = BLUETIME_RAW + rel_path
    with urllib.request.urlopen(url, timeout=30) as resp:
        data = resp.read()
    if CACHE_DIR.exists():
        cached.write_bytes(data)
    return data


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def smoothstep(edge0: float, edge1: float, x: float) -> float:
    if abs(edge1 - edge0) < 1e-9:
        return 1.0 if x >= edge1 else 0.0
    t = max(0.0, min(1.0, (x - edge0) / (edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def clamp(v: float, lo: float, hi: float) -> float:
    return lo if v < lo else (hi if v > hi else v)


def parse_ts_const(ts_text: str, name: str):
    marker = f"export const {name}="
    idx = ts_text.find(marker)
    if idx < 0:
        raise ValueError(f"Could not find {marker}")
    start = idx + len(marker)
    # Find matching JSON end before trailing semicolon + newline or EOF
    semi = ts_text.find(";\n", start)
    if semi < 0:
        semi = ts_text.rfind(";")
    raw = ts_text[start:semi].strip()
    return json.loads(raw)


def decode_packed_model(model: dict):
    """Exact port of bluetime/apps/blue-hour/studies/reef-canyon/audit-mesh.ts."""
    assert "deltaIndices" not in model or model["deltaIndices"] is None, "Unexpected deltaIndices"
    colored = bool(model["colored"])
    width = 3 if colored else 2
    stride = 6 + width
    vcount = int(model["vertices"])
    scales = model.get("scales") or [16384, 16384, 16384, 8192, 8192, 8192, 16384, 16384, 16384]
    raw = base64.b64decode(model["data"])
    vert_bytes = vcount * stride * 2
    positions = []
    normals = []
    details = []
    for i in range(vcount):
        off = i * stride * 2
        vals = struct.unpack_from(f"<{stride}h", raw, off)
        positions.append((vals[0] / scales[0], vals[1] / scales[1], vals[2] / scales[2]))
        nx, ny, nz = vals[3] / scales[3], vals[4] / scales[4], vals[5] / scales[5]
        nlen = math.sqrt(nx * nx + ny * ny + nz * nz)
        if nlen > 1e-8:
            nx, ny, nz = nx / nlen, ny / nlen, nz / nlen
        else:
            nx, ny, nz = 0.0, 1.0, 0.0
        normals.append((nx, ny, nz))
        if colored:
            details.append((
                clamp(vals[6] / scales[6], 0.0, 1.0),
                clamp(vals[7] / scales[7], 0.0, 1.0),
                clamp(vals[8] / scales[8], 0.0, 1.0),
            ))
        else:
            details.append((vals[6] / scales[6], vals[7] / scales[7]))
    icount = (len(raw) - vert_bytes) // 2
    indices = list(struct.unpack_from(f"<{icount}H", raw, vert_bytes))
    return positions, normals, details, indices


def pack_glb(nodes_data: list[dict], out_path: Path) -> dict:
    """Write a minimal valid glTF 2.0 binary (.glb) with multiple named mesh nodes."""
    bin_buf = bytearray()
    buffer_views = []
    accessors = []
    meshes = []
    nodes = []

    def add_view(raw_bytes: bytes, target: int | None = None) -> int:
        while len(bin_buf) % 4 != 0:
            bin_buf.append(0)
        offset = len(bin_buf)
        bin_buf.extend(raw_bytes)
        view = {"buffer": 0, "byteOffset": offset, "byteLength": len(raw_bytes)}
        if target is not None:
            view["target"] = target
        buffer_views.append(view)
        return len(buffer_views) - 1

    def add_vec_accessor(tuples, comp_type: int, acc_type: str, fmt: str, target: int | None = 34962, with_bounds=False) -> int:
        raw = bytearray()
        for t in tuples:
            raw.extend(struct.pack(fmt, *t))
        bv = add_view(bytes(raw), target)
        acc = {
            "bufferView": bv,
            "componentType": comp_type,
            "count": len(tuples),
            "type": acc_type,
        }
        if with_bounds:
            xs = [t[0] for t in tuples]
            ys = [t[1] for t in tuples]
            zs = [t[2] for t in tuples]
            acc["min"] = [min(xs), min(ys), min(zs)]
            acc["max"] = [max(xs), max(ys), max(zs)]
        accessors.append(acc)
        return len(accessors) - 1

    def add_index_accessor(indices: list[int]) -> int:
        max_idx = max(indices) if indices else 0
        if max_idx < 65536:
            raw = struct.pack(f"<{len(indices)}H", *indices)
            comp_type = 5123  # UNSIGNED_SHORT
        else:
            raw = struct.pack(f"<{len(indices)}I", *indices)
            comp_type = 5125  # UNSIGNED_INT
        bv = add_view(raw, 34963)
        accessors.append({
            "bufferView": bv,
            "componentType": comp_type,
            "count": len(indices),
            "type": "SCALAR",
            "min": [min(indices)],
            "max": [max_idx],
        })
        return len(accessors) - 1

    stats = {}
    for nd in nodes_data:
        attrs = {}
        attrs["POSITION"] = add_vec_accessor(nd["positions"], 5126, "VEC3", "<3f", with_bounds=True)
        attrs["NORMAL"] = add_vec_accessor(nd["normals"], 5126, "VEC3", "<3f")
        if "uv0" in nd and nd["uv0"] is not None:
            attrs["TEXCOORD_0"] = add_vec_accessor(nd["uv0"], 5126, "VEC2", "<2f")
        if "uv1" in nd and nd["uv1"] is not None:
            attrs["TEXCOORD_1"] = add_vec_accessor(nd["uv1"], 5126, "VEC2", "<2f")
        if "color4" in nd and nd["color4"] is not None:
            attrs["COLOR_0"] = add_vec_accessor(nd["color4"], 5126, "VEC4", "<4f")
        idx_acc = add_index_accessor(nd["indices"])
        mesh_idx = len(meshes)
        meshes.append({
            "name": nd["name"],
            "primitives": [{"attributes": attrs, "indices": idx_acc, "mode": 4}],
        })
        nodes.append({"name": nd["name"], "mesh": mesh_idx})
        xs = [p[0] for p in nd["positions"]]
        ys = [p[1] for p in nd["positions"]]
        zs = [p[2] for p in nd["positions"]]
        stats[nd["name"]] = {
            "vertices": len(nd["positions"]),
            "triangles": len(nd["indices"]) // 3,
            "min": [round(min(xs), 4), round(min(ys), 4), round(min(zs), 4)],
            "max": [round(max(xs), 4), round(max(ys), 4), round(max(zs), 4)],
        }

    while len(bin_buf) % 4 != 0:
        bin_buf.append(0)

    gltf = {
        "asset": {"version": "2.0", "generator": "TE-G25 extract_bluetime_sea_life.py"},
        "scene": 0,
        "scenes": [{"nodes": list(range(len(nodes)))}],
        "nodes": nodes,
        "meshes": meshes,
        "accessors": accessors,
        "bufferViews": buffer_views,
        "buffers": [{"byteLength": len(bin_buf)}],
    }
    json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    while len(json_bytes) % 4 != 0:
        json_bytes += b" "

    total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_buf)
    header = struct.pack("<III", 0x46546C67, 2, total_len)
    chunk_json = struct.pack("<II", len(json_bytes), 0x4E4F534A) + json_bytes
    chunk_bin = struct.pack("<II", len(bin_buf), 0x004E4942) + bytes(bin_buf)
    glb_bytes = header + chunk_json + chunk_bin
    out_path.write_bytes(glb_bytes)
    return {"bytes": len(glb_bytes), "sha256": sha256_bytes(glb_bytes), "nodes": stats}


def build_turtle() -> dict:
    assets_ts = fetch_bytes("apps/blue-hour/studies/reef-canyon/assets.ts").decode("utf-8")
    turtle_model = parse_ts_const(assets_ts, "turtleArt")
    positions, normals, uvs, indices = decode_packed_model(turtle_model)

    # Port exact turtle-swim.ts frontWeight, restLift & flipper weights into COLOR_0:
    #   R = frontWeight, G = rearWeight, B = 1.0 if side > 0 else 0.0, A = flex
    def front_weight(x: float, y: float, lateral: float) -> float:
        root = smoothstep(-0.075, 0.24, x) * (1.0 - smoothstep(0.83, 1.02, x)) * (1.0 - smoothstep(0.067, 0.255, y))
        return smoothstep(0.445, 0.71, lateral) * (root + (1.0 - root) * smoothstep(0.67, 0.84, lateral))

    def rest_lift(lateral: float) -> float:
        span = clamp((lateral - 0.52) / 0.83, 0.0, 1.0)
        return 0.49 * (span ** 1.16) * smoothstep(0.52, 0.69, lateral)

    out_pos = []
    out_nrm = []
    out_col = []
    front_weighted = 0
    rear_weighted = 0

    for (x, y, z), (nx, ny, nz) in zip(positions, normals):
        side = 1.0 if z >= 0.0 else -1.0
        lateral = side * z
        fw = front_weight(x, y, lateral)
        rw = smoothstep(0.23, 0.49, lateral) * (1.0 - smoothstep(-1.17, -0.92, x))
        flex = clamp((lateral - 0.64) / 0.70, 0.0, 1.0) if fw >= 0.002 else 0.0
        px, py, pz = x, y, z
        nnx, nny, nnz = nx, ny, nz
        if fw >= 0.002:
            front_weighted += 1
            # Unbend the scan pose before adding the swimming stroke (exact turtle-swim.ts)
            py += rest_lift(lateral) * fw
            near = lateral - 0.004
            far = lateral + 0.004
            grad = (rest_lift(far) * front_weight(x, y, far) - rest_lift(near) * front_weight(x, y, near)) / 0.008
            nnz -= side * grad * nny
            nl = math.sqrt(nnx * nnx + nny * nny + nnz * nnz)
            if nl > 1e-8:
                nnx, nny, nnz = nnx / nl, nny / nl, nnz / nl
        else:
            fw = 0.0
        if rw >= 0.002:
            rear_weighted += 1
        else:
            rw = 0.0
        out_pos.append((px, py, pz))
        out_nrm.append((nnx, nny, nnz))
        out_col.append((fw, rw, 1.0 if side > 0.0 else 0.0, flex))

    glb_info = pack_glb(
        [
            {
                "name": "SeaTurtle",
                "positions": out_pos,
                "normals": out_nrm,
                "uv0": uvs,
                "color4": out_col,
                "indices": indices,
            }
        ],
        OUT_DIR / "sea_turtle_cc0.glb",
    )
    glb_info["frontFlipperVerts"] = front_weighted
    glb_info["rearFlipperVerts"] = rear_weighted

    # Convert turtle.jpg -> compact high-quality WebP
    turtle_jpg = fetch_bytes("apps/blue-hour/public/assets/textures/turtle.jpg")
    im = Image.open(io.BytesIO(turtle_jpg)).convert("RGB")
    tex_path = OUT_DIR / "turtle_albedo_cc0.webp"
    im.save(tex_path, "WEBP", quality=86, method=6)
    tex_bytes = tex_path.read_bytes()

    return {
        "glb": glb_info,
        "albedo": {
            "file": tex_path.name,
            "size": list(im.size),
            "bytes": len(tex_bytes),
            "sha256": sha256_bytes(tex_bytes),
            "sourceSha256": sha256_bytes(turtle_jpg),
        },
    }


def build_octopus() -> dict:
    octo_ts = fetch_bytes("apps/blue-hour/studies/reef-canyon/octopus-asset.ts").decode("utf-8")
    octo_meta = json.loads(fetch_bytes("apps/blue-hour/studies/reef-canyon/OCTOPUS_ASSET.json").decode("utf-8"))
    model = parse_ts_const(octo_ts, "octopusModel")
    landmarks = parse_ts_const(octo_ts, "octopusLandmarks")
    arms_raw = parse_ts_const(octo_ts, "octopusArms")

    pos, nrm, cols, idx = decode_packed_model(model)
    l_pos, l_nrm, l_cols, l_idx = decode_packed_model(landmarks)

    # Exact port of bindArms(geometry, arms) from bluetime octopus.ts:
    # arms_raw has 8 arms x 24 joints, each joint[0..2] = rest position.
    arm_count = len(arms_raw)
    joint_count = len(arms_raw[0])
    arm_dirs = []
    for a in range(arm_count):
        o = arms_raw[a][0]
        m = arms_raw[a][10]
        dx, dz = m[0] - o[0], m[2] - o[2]
        dl = math.hypot(dx, dz) or 1.0
        arm_dirs.append((dx / dl, dz / dl))

    uv0 = []  # (arm_idx / 8.0, at / 23.0)
    uv1 = []  # (arm_outward_x, arm_outward_z)
    col4 = [] # (r, g, b, arm_weight)

    arm_bound = 0
    for (px, py, pz), (cr, cg, cb) in zip(pos, cols):
        # Dorsal mantle stays free to ventilate without being pulled by rear arms
        if py > 0.176 and pz < 0.04:
            uv0.append((0.0, 0.0))
            uv1.append((0.0, 0.0))
            col4.append((cr, cg, cb, 0.0))
            continue
        best = 1e9
        best_arm = 0
        best_at = 0.0
        for a in range(arm_count):
            joints = arms_raw[a]
            for j in range(joint_count - 1):
                sx, sy, sz = joints[j][0], joints[j][1], joints[j][2]
                ex, ey, ez = joints[j + 1][0], joints[j + 1][1], joints[j + 1][2]
                lx, ly, lz = ex - sx, ey - sy, ez - sz
                lsq = lx * lx + ly * ly + lz * lz
                u = clamp(((px - sx) * lx + (py - sy) * ly + (pz - sz) * lz) / max(lsq, 1e-9), 0.0, 1.0)
                gx, gy, gz = sx + lx * u - px, sy + ly * u - py, sz + lz * u - pz
                gap = gx * gx + gy * gy + gz * gz
                if gap < best:
                    best = gap
                    best_arm = a
                    best_at = j + u
        web_w = 1.0 - smoothstep(0.043, 0.092, math.sqrt(best))
        w = smoothstep(0.0, 3.1, best_at) * (web_w + (1.0 - web_w) * smoothstep(2.0, 6.0, best_at))
        if w > 0.002:
            arm_bound += 1
        uv0.append((float(best_arm) / 8.0, best_at / float(joint_count - 1)))
        uv1.append(arm_dirs[best_arm])
        col4.append((cr, cg, cb, w))

    l_col4 = [(r, g, b, 1.0) for (r, g, b) in l_cols]

    glb_info = pack_glb(
        [
            {
                "name": "OctopusSkin",
                "positions": pos,
                "normals": nrm,
                "uv0": uv0,
                "uv1": uv1,
                "color4": col4,
                "indices": idx,
            },
            {
                "name": "OctopusFeatures",
                "positions": l_pos,
                "normals": l_nrm,
                "color4": l_col4,
                "indices": l_idx,
            },
        ],
        OUT_DIR / "common_octopus_cc0.glb",
    )
    glb_info["armBoundVerts"] = arm_bound
    glb_info["sourceMeta"] = octo_meta
    return glb_info


def build_eel_textures() -> dict:
    res = {}
    for src_name, dst_name, q in [
        ("eel-color.jpg", "eel_color_cc0.webp", 86),
        ("eel-normal.jpg", "eel_normal_cc0.webp", 88),
    ]:
        raw = fetch_bytes(f"apps/blue-hour/studies/reef-canyon/wildlife-textures/{src_name}")
        im = Image.open(io.BytesIO(raw)).convert("RGB")
        # Resize 512x2048 -> 256x1024 for compact repo footprint while keeping razor-sharp spots on 0.58m eel
        im_small = im.resize((256, 1024), Image.Resampling.LANCZOS)
        dst = OUT_DIR / dst_name
        im_small.save(dst, "WEBP", quality=q, method=6)
        b = dst.read_bytes()
        res[dst_name] = {
            "size": list(im_small.size),
            "bytes": len(b),
            "sha256": sha256_bytes(b),
            "sourceSha256": sha256_bytes(raw),
        }
    return res


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    turtle_info = build_turtle()
    octopus_info = build_octopus()
    eel_info = build_eel_textures()

    manifest = {
        "phase": "TE-G25-SEA-LIFE-PRODUCTION",
        "sourceRepo": "lancelee2026/bluetime",
        "sourceCommit": BLUETIME_COMMIT,
        "species": {
            "sea_turtle": {
                "license": "CC0-1.0",
                "creator": "Grab3D (https://grab3d.com/models/animals/sea-turtle/)",
                "sourcePaths": [
                    "apps/blue-hour/studies/reef-canyon/assets.ts (turtleArt)",
                    "apps/blue-hour/public/assets/textures/turtle.jpg",
                    "apps/blue-hour/studies/reef-canyon/turtle-swim.ts",
                ],
                "assets": turtle_info,
            },
            "common_octopus": {
                "license": "CC0-1.0",
                "creator": "Innerscene (Common octopus)",
                "sourcePaths": [
                    "apps/blue-hour/studies/reef-canyon/octopus-asset.ts",
                    "apps/blue-hour/studies/reef-canyon/OCTOPUS_ASSET.json",
                    "apps/blue-hour/studies/reef-canyon/octopus.ts",
                ],
                "assets": octopus_info,
            },
            "bubble_tip_anemone": {
                "license": "CC0-1.0 (project-original procedural geometry)",
                "creator": "Blue Hour / Tidehaven project original",
                "sourcePaths": [
                    "apps/blue-hour/studies/reef-canyon/anemones.ts",
                ],
                "notes": "Generated procedurally at runtime in godot/scripts/reef_g25_life.gd (pedal column, folded oral disc, 89 bulb-tipped tentacles, 2 palettes, GPU sway).",
            },
            "spotted_garden_eel": {
                "license": "CC0-1.0 (project-original procedural geometry & texture)",
                "creator": "Blue Hour / Tidehaven project original",
                "sourcePaths": [
                    "apps/blue-hour/studies/reef-canyon/reef-discoveries.ts",
                    "apps/blue-hour/studies/reef-canyon/authoring/make-eel-texture.py",
                    "apps/blue-hour/studies/reef-canyon/wildlife-textures/eel-color.jpg",
                    "apps/blue-hour/studies/reef-canyon/wildlife-textures/eel-normal.jpg",
                ],
                "assets": eel_info,
            },
        },
    }
    mpath = OUT_DIR / "g25_sea_life_licenses.json"
    mpath.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(json.dumps(manifest, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
