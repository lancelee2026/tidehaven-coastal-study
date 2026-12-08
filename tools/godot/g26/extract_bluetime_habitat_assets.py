#!/usr/bin/env python3
"""Reproducible CC0-1.0 asset extractor for TE-G26-REEF-HABITAT-PRODUCTION.

Extracts verified CC0-1.0 tropical fish and benthic reef-habitat assets from:
  lancelee2026/bluetime@72c124f6d396ff4caee53944c37db42bcc63d807

Outputs into godot/assets/reef/:
  - blue_tang_cc0.glb        (World Fish / CodePawl Paracanthurus hepatus, CC0-1.0)
  - tang_albedo_cc0.webp     (512x512 compact WebP albedo)
  - clownfish_cc0.glb        (Grab3D Clownfish, CC0-1.0)
  - clownfish_albedo_cc0.webp(512x512 compact WebP albedo)
  - sand_star_cc0.glb        (ffish.asia Sand Sea Star Astropecten scoparius, CC0-1.0)
  - star_albedo_cc0.webp     (512x512 compact WebP albedo)
  - pencil_urchin_cc0.glb    (Emily Hauf / PRI Heterocentrotus mamillatus, CC0-1.0)
  - urchin_albedo_cc0.webp   (512x512 compact WebP albedo)
  - g26_reef_habitat_licenses.json (Full provenance & SHA-256 manifest, including reused local CC0 corals/kelp/herring)
"""

from __future__ import annotations

import base64
import hashlib
import io
import json
import math
import os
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
        "G26_BLUETIME_CACHE",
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


def parse_ts_const(ts_text: str, name: str):
    import re
    marker = f"export const {name}"
    idx = ts_text.find(marker)
    if idx < 0:
        raise ValueError(f"Could not find {marker}")
    eq = ts_text.find("=", idx)
    start = eq + 1
    semi = ts_text.find(";\n", start)
    if semi < 0:
        semi = ts_text.rfind(";")
    raw = ts_text[start:semi].strip()
    raw = re.sub(r"as\s+const\s*$", "", raw).strip()
    raw = re.sub(r"([{,\n]\s*)([A-Za-z_]\w*)\s*:", r'\1"\2":', raw)
    raw = re.sub(r",(\s*[}\]])", r"\1", raw)
    return json.loads(raw)


def decode_mesh_delta(encoded: str, vertices: int, width: int, indices: int) -> bytes:
    """Exact port of bluetime/apps/blue-hour/studies/reef-canyon/mesh-delta.ts."""
    raw = base64.b64decode(encoded)
    out = bytearray((vertices * width + indices) * 2)
    offset = 0

    def series(count: int, start: int, stride: int, signed: bool) -> None:
        nonlocal offset
        last = 0
        for i in range(count):
            value = 0
            shift = 0
            while True:
                if offset >= len(raw) or shift > 14:
                    raise ValueError("Invalid packed reef mesh")
                byte = raw[offset]
                offset += 1
                value |= (byte & 127) << shift
                shift += 7
                if not (byte & 128):
                    break
            delta = (value >> 1) ^ -(value & 1)
            last += delta
            pos = (start + i * stride) * 2
            if signed:
                # Wrap cleanly to int16
                s16 = ((last + 32768) & 0xFFFF) - 32768
                struct.pack_into("<h", out, pos, s16)
            else:
                u16 = last & 0xFFFF
                struct.pack_into("<H", out, pos, u16)

    for ch in range(width):
        series(vertices, ch, width, True)
    series(indices, vertices * width, 1, False)
    if offset != len(raw):
        raise ValueError(f"Unexpected packed reef mesh size: {offset} != {len(raw)}")
    return bytes(out)


def decode_model(model: dict):
    colored = bool(model.get("colored", False))
    width = 3 if colored else 2
    stride = 6 + width
    vcount = int(model["vertices"])
    scales = model.get("scales") or [16384, 16384, 16384, 8192, 8192, 8192, 16384, 16384, 16384]
    if model.get("deltaIndices") is not None:
        raw = decode_mesh_delta(model["data"], vcount, stride, int(model["deltaIndices"]))
    else:
        raw = base64.b64decode(model["data"])

    vert_bytes = vcount * stride * 2
    positions, normals, uvs = [], [], []
    for i in range(vcount):
        vals = struct.unpack_from(f"<{stride}h", raw, i * stride * 2)
        positions.append((vals[0] / scales[0], vals[1] / scales[1], vals[2] / scales[2]))
        nx, ny, nz = vals[3] / scales[3], vals[4] / scales[4], vals[5] / scales[5]
        nl = math.sqrt(nx * nx + ny * ny + nz * nz)
        normals.append((nx / nl, ny / nl, nz / nl) if nl > 1e-8 else (0.0, 1.0, 0.0))
        uvs.append((vals[6] / scales[6], vals[7] / scales[7]))
    icount = (len(raw) - vert_bytes) // 2
    indices = list(struct.unpack_from(f"<{icount}H", raw, vert_bytes))
    return positions, normals, uvs, indices


def pack_glb(name: str, positions, normals, uvs, indices, out_path: Path) -> dict:
    bin_buf = bytearray()
    buffer_views = []
    accessors = []

    def add_view(raw_bytes: bytes, target: int) -> int:
        while len(bin_buf) % 4 != 0:
            bin_buf.append(0)
        offset = len(bin_buf)
        bin_buf.extend(raw_bytes)
        buffer_views.append({"buffer": 0, "byteOffset": offset, "byteLength": len(raw_bytes), "target": target})
        return len(buffer_views) - 1

    def add_vec(tuples, acc_type: str, fmt: str, bounds=False) -> int:
        raw = bytearray()
        for t in tuples:
            raw.extend(struct.pack(fmt, *t))
        bv = add_view(bytes(raw), 34962)
        acc = {"bufferView": bv, "componentType": 5126, "count": len(tuples), "type": acc_type}
        if bounds:
            xs, ys, zs = [p[0] for p in tuples], [p[1] for p in tuples], [p[2] for p in tuples]
            acc["min"] = [min(xs), min(ys), min(zs)]
            acc["max"] = [max(xs), max(ys), max(zs)]
        accessors.append(acc)
        return len(accessors) - 1

    pos_acc = add_vec(positions, "VEC3", "<3f", bounds=True)
    nrm_acc = add_vec(normals, "VEC3", "<3f")
    uv_acc = add_vec(uvs, "VEC2", "<2f")
    idx_raw = struct.pack(f"<{len(indices)}H", *indices)
    idx_bv = add_view(idx_raw, 34963)
    accessors.append({
        "bufferView": idx_bv,
        "componentType": 5123,
        "count": len(indices),
        "type": "SCALAR",
        "min": [min(indices)],
        "max": [max(indices)],
    })
    idx_acc = len(accessors) - 1

    while len(bin_buf) % 4 != 0:
        bin_buf.append(0)

    gltf = {
        "asset": {"version": "2.0", "generator": "TE-G26 extract_bluetime_habitat_assets.py"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"name": name, "mesh": 0}],
        "meshes": [{
            "name": name,
            "primitives": [{
                "attributes": {"POSITION": pos_acc, "NORMAL": nrm_acc, "TEXCOORD_0": uv_acc},
                "indices": idx_acc,
                "mode": 4,
            }],
        }],
        "accessors": accessors,
        "bufferViews": buffer_views,
        "buffers": [{"byteLength": len(bin_buf)}],
    }
    json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    while len(json_bytes) % 4 != 0:
        json_bytes += b" "
    total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_buf)
    glb = (
        struct.pack("<III", 0x46546C67, 2, total_len)
        + struct.pack("<II", len(json_bytes), 0x4E4F534A)
        + json_bytes
        + struct.pack("<II", len(bin_buf), 0x004E4942)
        + bytes(bin_buf)
    )
    out_path.write_bytes(glb)
    xs, ys, zs = [p[0] for p in positions], [p[1] for p in positions], [p[2] for p in positions]
    return {
        "file": out_path.name,
        "bytes": len(glb),
        "sha256": sha256_bytes(glb),
        "vertices": len(positions),
        "triangles": len(indices) // 3,
        "min": [round(min(xs), 4), round(min(ys), 4), round(min(zs), 4)],
        "max": [round(max(xs), 4), round(max(ys), 4), round(max(zs), 4)],
    }


def save_webp(raw_bytes: bytes, out_name: str, max_side: int = 512, quality: int = 84, keep_alpha: bool = False) -> dict:
    im = Image.open(io.BytesIO(raw_bytes)).convert("RGBA" if keep_alpha else "RGB")
    if max(im.size) > max_side:
        im.thumbnail((max_side, max_side), Image.Resampling.LANCZOS)
    dst = OUT_DIR / out_name
    im.save(dst, "WEBP", quality=quality, method=6)
    b = dst.read_bytes()
    return {
        "file": out_name,
        "size": list(im.size),
        "bytes": len(b),
        "sha256": sha256_bytes(b),
        "sourceSha256": sha256_bytes(raw_bytes),
    }


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    audited_ts = fetch_bytes("apps/blue-hour/studies/reef-canyon/audited-models.ts").decode("utf-8")
    audited = parse_ts_const(audited_ts, "auditedModels")
    assets_ts = fetch_bytes("apps/blue-hour/studies/reef-canyon/assets.ts").decode("utf-8")
    clown_model = parse_ts_const(assets_ts, "fishArt")

    specs = [
        ("blue_tang", "BlueTang", audited["tang"], "blue_tang_cc0.glb", "apps/blue-hour/studies/reef-canyon/wildlife-textures/tang-color.png", "tang_albedo_cc0.webp", "CC0-1.0", "World Fish by CodePawl (fish-kit method by @nachat_dayo) - Paracanthurus hepatus"),
        ("clownfish", "Clownfish", clown_model, "clownfish_cc0.glb", "apps/blue-hour/public/assets/textures/fish.jpg", "clownfish_albedo_cc0.webp", "CC0-1.0", "Grab3D Clownfish (https://grab3d.com/models/animals/clownfish/)"),
        ("sand_star", "SandSeaStar", audited["star"], "sand_star_cc0.glb", "apps/blue-hour/studies/reef-canyon/wildlife-textures/star-color.jpg", "star_albedo_cc0.webp", "CC0-1.0", "ffish.asia / floraZia.com - Sand Sea Star (Astropecten scoparius)"),
        ("pencil_urchin", "PencilUrchin", audited["urchin"], "pencil_urchin_cc0.glb", "apps/blue-hour/studies/reef-canyon/wildlife-textures/urchin-color.jpg", "urchin_albedo_cc0.webp", "CC0-1.0", "Emily Hauf, Paleontological Research Institution - Heterocentrotus mamillatus"),
    ]

    extracted = {}
    total_bytes = 0
    for key, node_name, model, glb_name, tex_rel, tex_out, lic, creator in specs:
        pos, nrm, uvs, idx = decode_model(model)
        glb_info = pack_glb(node_name, pos, nrm, uvs, idx, OUT_DIR / glb_name)
        tex_info = save_webp(fetch_bytes(tex_rel), tex_out, max_side=512, quality=84, keep_alpha=tex_rel.endswith(".png"))
        total_bytes += glb_info["bytes"] + tex_info["bytes"]
        extracted[key] = {
            "license": lic,
            "creator": creator,
            "sourceRepo": "lancelee2026/bluetime",
            "sourceCommit": BLUETIME_COMMIT,
            "mesh": glb_info,
            "albedo": tex_info,
        }

    manifest = {
        "phase": "TE-G26-REEF-HABITAT-PRODUCTION",
        "sourceRepo": "lancelee2026/bluetime",
        "sourceCommit": BLUETIME_COMMIT,
        "totalNewBinaryBytes": total_bytes,
        "reusedLocalAssets": {
            "branching_coral": {
                "file": "reef-canyon-ecology.glb (branching) + branching-color.webp",
                "license": "CC0-1.0 (Smithsonian Open Access NMNH Acropora secale USNM 268)",
                "status": "EXISTING_LOCAL_REUSED",
            },
            "massive_coral": {
                "file": "reef-canyon-ecology.glb (massive) + massive-color.webp",
                "license": "CC0-1.0 (Smithsonian Open Access NMNH Goniastrea favulus USNM 91201)",
                "status": "EXISTING_LOCAL_REUSED",
            },
            "kelp_and_seagrass": {
                "file": "reef-canyon-ecology.glb (kelp, seagrass) + living-tissue-atlas.jpg",
                "license": "CC0-1.0 (project-original procedural geometry + atlas)",
                "status": "EXISTING_LOCAL_REUSED",
            },
            "pacific_herring": {
                "file": "pacific-herring.glb + herring-color.jpg",
                "license": "CC0-1.0 (ffish.asia / floraZia.com Clupea pallasii)",
                "status": "EXISTING_LOCAL_REUSED",
            },
            "reef_rock_profiles": {
                "file": "experiments/g19/reef-profiles.bin + reef-stone-color/relief.webp",
                "license": "CC0-1.0 (Poly Haven Coast Land Rocks 02)",
                "status": "EXISTING_LOCAL_REUSED",
            },
        },
        "extractedAssets": extracted,
    }
    mpath = OUT_DIR / "g26_reef_habitat_licenses.json"
    mpath.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(json.dumps(manifest, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
