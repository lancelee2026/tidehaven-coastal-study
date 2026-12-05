#!/usr/bin/env python3
"""
TE-G21-REEF-LIFE-RECOVERY Reproducible Asset Converter.

Reads strictly from frozen bluetime@72c124f (apps/blue-hour/studies/reef-canyon):
  1. Decodes auditedModels.crab (Chasmagnathus convexus, ffish.asia / floraZia.com, CC-BY-4.0),
     applies exact shore-models.ts carapace trim + Catmull-Rom sculpted palms & movable pincers,
     partitions into articulated GLB hierarchy (Carapace -> Arm -> Forearm -> Palm -> Finger),
     and writes godot/assets/reef/mudflat-crab.glb + godot/assets/reef/crab-color.webp.
  2. Decodes 4 edited underwater scuba regulator breath recordings from scuba-recording.ts
     (timsc / Freesound 274491 / CC0-1.0) using exact dive-sound.ts logarithmic de-companding
     and encodes compact Ogg Vorbis clips to godot/assets/audio/scuba_breath_01..04.ogg.
  3. Writes SHA-256 provenance manifest to godot/assets/reef/g21_provenance.json.
"""

import base64
import hashlib
import json
import math
import os
import re
import struct
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np
from PIL import Image

BLUETIME_ROOT = Path("/Users/lancelee/Desktop/编程/XHS游戏工厂/海下拾光/apps/blue-hour/studies/reef-canyon")
REPO_ROOT = Path("/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20")
REEF_OUT = REPO_ROOT / "godot/assets/reef"
AUDIO_OUT = REPO_ROOT / "godot/assets/audio"

CHELIPEDS = [
    {"side": 1, "tag": "R", "shoulder": np.array([0.151, 0.224, -0.144]), "elbow": np.array([0.223, 0.260, -0.151]),
     "wrist": np.array([0.278, 0.219, -0.161]), "palmEnd": 0.122},
    {"side": -1, "tag": "L", "shoulder": np.array([-0.154, 0.212, -0.132]), "elbow": np.array([-0.226, 0.241, -0.139]),
     "wrist": np.array([-0.282, 0.199, -0.149]), "palmEnd": 0.109},
]


def sha256_file(p: Path) -> str:
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def smoothstep(x: float, e0: float, e1: float) -> float:
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3.0 - 2.0 * t)


def palm_boundary(x: float, y: float, joint: dict) -> float:
    return x - abs(float(joint["wrist"][0])) + (float(joint["wrist"][1]) - y) * 1.25


def catmull_rom_point(pts: list[np.ndarray], u: float) -> np.ndarray:
    """Centripetal / Three.js-compatible CatmullRomCurve3 evaluation on 4 control points."""
    n = len(pts) - 1
    p = n * u
    idx = min(int(math.floor(p)), n - 1)
    t = p - idx
    p0 = pts[max(0, idx - 1)]
    p1 = pts[idx]
    p2 = pts[min(n, idx + 1)]
    p3 = pts[min(n, idx + 2)]
    t2 = t * t
    t3 = t2 * t
    return 0.5 * (
        (2.0 * p1)
        + (-p0 + p2) * t
        + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
        + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
    )


def sample_curve_frenet(pts: list[np.ndarray], sections: int):
    # Arc-length reparameterization matching Three.js getPointAt() + computeFrenetFrames()
    dense_n = 200
    dense = [catmull_rom_point(pts, i / dense_n) for i in range(dense_n + 1)]
    arc = [0.0]
    for i in range(1, dense_n + 1):
        arc.append(arc[-1] + float(np.linalg.norm(dense[i] - dense[i - 1])))
    total = arc[-1]

    def at_u(u: float) -> np.ndarray:
        target = u * total
        lo, hi = 0, dense_n
        while lo < hi:
            mid = (lo + hi) // 2
            if arc[mid] < target:
                lo = mid + 1
            else:
                hi = mid
        if lo == 0:
            return dense[0].copy()
        a0, a1 = arc[lo - 1], arc[lo]
        frac = (target - a0) / max(1e-9, a1 - a0)
        return dense[lo - 1] * (1.0 - frac) + dense[lo] * frac

    centers = [at_u(i / sections) for i in range(sections + 1)]
    tangents = []
    for i in range(sections + 1):
        if i == 0:
            v = centers[1] - centers[0]
        elif i == sections:
            v = centers[sections] - centers[sections - 1]
        else:
            v = centers[i + 1] - centers[i - 1]
        nrm = np.linalg.norm(v)
        tangents.append(v / max(1e-9, nrm))

    # Parallel transport Frenet frame
    t0 = tangents[0]
    ax = np.array([1.0, 0.0, 0.0]) if abs(t0[0]) <= min(abs(t0[1]), abs(t0[2])) else (
        np.array([0.0, 1.0, 0.0]) if abs(t0[1]) <= abs(t0[2]) else np.array([0.0, 0.0, 1.0])
    )
    vec = np.cross(t0, ax)
    vec /= max(1e-9, np.linalg.norm(vec))
    normals = [np.cross(t0, vec)]
    normals[0] /= max(1e-9, np.linalg.norm(normals[0]))
    binormals = [np.cross(t0, normals[0])]
    for i in range(1, sections + 1):
        n_prev = normals[i - 1].copy()
        c = np.cross(tangents[i - 1], tangents[i])
        cn = np.linalg.norm(c)
        if cn > 1e-6:
            c /= cn
            theta = math.acos(max(-1.0, min(1.0, float(np.dot(tangents[i - 1], tangents[i])))))
            # Rodrigues rotation
            ct, st = math.cos(theta), math.sin(theta)
            n_cur = n_prev * ct + np.cross(c, n_prev) * st + c * np.dot(c, n_prev) * (1.0 - ct)
        else:
            n_cur = n_prev
        n_cur /= max(1e-9, np.linalg.norm(n_cur))
        normals.append(n_cur)
        b_cur = np.cross(tangents[i], n_cur)
        b_cur /= max(1e-9, np.linalg.norm(b_cur))
        binormals.append(b_cur)
    return centers, normals, binormals


def sculpt_tube(pts: list[np.ndarray], moving: bool, palm: bool):
    sections, sides = 16, 16
    centers, normals, binormals = sample_curve_frenet(pts, sections)
    pos, uvs, cols, idx = [], [], [], []
    for ring in range(sections + 1):
        t = ring / sections
        center = centers[ring]
        palm_w = 0.029 + 0.022 * (math.sin(math.pi * t) ** 0.76) - 0.006 * smoothstep(t, 0.72, 1.0)
        finger_w = (0.022 if moving else 0.026) * (0.85 + 0.20 * math.sin(math.pi * t)) * (1.0 - 0.965 * (t ** 1.36))
        radius = palm_w if palm else finger_w
        for j in range(sides):
            angle = j / sides * math.pi * 2.0
            ridges = 1.0 + 0.027 * math.sin(31.0 * t + 3.0 * angle) + 0.019 * math.cos(23.0 * t - 5.0 * angle)
            vtx = (
                center
                + normals[ring] * (math.cos(angle) * radius * ridges)
                + binormals[ring] * (math.sin(angle) * radius * (0.90 if palm else 0.78))
            )
            pos.append(vtx)
            if palm:
                u = 0.339 + 0.016 * math.cos(angle) + t * 0.011
                v_three = 0.489 + 0.008 * math.sin(angle) + t * 0.002
                rim = smoothstep(t, 0.76, 0.99)
                shade = 0.87 + 0.14 * math.sin(angle) + 0.08 * math.sin(23.0 * t + 4.0 * angle)
                cols.append([shade * (0.74 + 0.26 * rim), shade * (0.78 + 0.22 * rim), shade * (0.94 + 0.08 * rim)])
            else:
                u = 0.349 + 0.006 * math.cos(angle) - t * 0.005
                v_three = 0.494 + 0.0025 * math.sin(angle)
                enamel = 0.94 + 0.37 * smoothstep(t, 0.10, 0.87)
                cols.append([enamel, enamel * 1.03, enamel * 1.08])
            # bluetime engine.ts loads crab-color with flipY=false (already GLTF top-down V)
            uvs.append([u, v_three])
            if ring < sections:
                a = ring * sides + j
                b = ring * sides + (j + 1) % sides
                idx.extend([a, b, a + sides, b, b + sides, a + sides])
    for ring in (0, sections):
        a = ring * sides
        for j in range(1, sides - 1):
            if ring == 0:
                idx.extend([a, a + j + 1, a + j])
            else:
                idx.extend([a, a + j, a + j + 1])

    P = np.array(pos, dtype=np.float32)
    U = np.array(uvs, dtype=np.float32)
    C = np.clip(np.array(cols, dtype=np.float32), 0.0, 2.0)
    I = np.array(idx, dtype=np.uint32)
    # Compute smooth vertex normals
    N = np.zeros_like(P)
    v0 = P[I[0::3]]
    v1 = P[I[1::3]]
    v2 = P[I[2::3]]
    fn = np.cross(v1 - v0, v2 - v0)
    for k in range(3):
        np.add.at(N, I[k::3], fn)
    lens = np.linalg.norm(N, axis=1, keepdims=True)
    N = N / np.maximum(lens, 1e-8)
    return P, N.astype(np.float32), U, C, I


def extract_submesh(P, N, U, C, tri_indices, pivot: np.ndarray):
    """Extract triangles and re-index locally relative to node pivot."""
    if len(tri_indices) == 0:
        return None
    flat = np.array(tri_indices, dtype=np.uint32)
    uniq, inv = np.unique(flat, return_inverse=True)
    p_loc = (P[uniq] - pivot.astype(np.float32)).astype(np.float32)
    n_loc = N[uniq].astype(np.float32)
    u_loc = U[uniq].astype(np.float32)
    c_loc = C[uniq].astype(np.float32)
    return p_loc, n_loc, u_loc, c_loc, inv.astype(np.uint32)


def merge_parts(parts):
    ps, ns, us, cs, idxs = [], [], [], [], []
    off = 0
    for p, n, u, c, i in parts:
        ps.append(p)
        ns.append(n)
        us.append(u)
        cs.append(c)
        idxs.append(i + off)
        off += len(p)
    return (
        np.concatenate(ps, axis=0),
        np.concatenate(ns, axis=0),
        np.concatenate(us, axis=0),
        np.concatenate(cs, axis=0),
        np.concatenate(idxs, axis=0),
    )


def write_glb(nodes_spec: list[dict], out_glb: Path, tex_path: Path):
    """Write a clean glTF 2.0 binary (.glb) with embedded crab texture and articulated node hierarchy."""
    bin_chunks = bytearray()
    buffer_views = []
    accessors = []
    meshes = []

    def add_bv(raw_bytes: bytes, target=None):
        while len(bin_chunks) % 4 != 0:
            bin_chunks.append(0)
        offset = len(bin_chunks)
        bin_chunks.extend(raw_bytes)
        bv = {"buffer": 0, "byteOffset": offset, "byteLength": len(raw_bytes)}
        if target is not None:
            bv["target"] = target
        idx = len(buffer_views)
        buffer_views.append(bv)
        return idx

    def add_acc(arr: np.ndarray, comp_type: int, acc_type: str, target=None, with_minmax=False):
        raw = arr.tobytes()
        bv_idx = add_bv(raw, target=target)
        acc = {
            "bufferView": bv_idx,
            "componentType": comp_type,
            "count": len(arr),
            "type": acc_type,
        }
        if with_minmax:
            acc["min"] = [float(x) for x in arr.min(axis=0)]
            acc["max"] = [float(x) for x in arr.max(axis=0)]
        idx = len(accessors)
        accessors.append(acc)
        return idx

    # Embed WebP or PNG/JPEG texture inside GLB so Godot imports material + albedo automatically
    img_bytes = tex_path.read_bytes()
    img_bv = add_bv(img_bytes)
    mime = "image/jpeg" if tex_path.suffix.lower() in (".jpg", ".jpeg") else "image/png"

    mesh_by_name = {}
    for spec in nodes_spec:
        if spec.get("mesh") is None:
            continue
        P, N, U, C, I = spec["mesh"]
        # Clamp vertex colors to [0, 1] for standard glTF COLOR_0 compatibility (preserve tonal contrast via /1.35 scale? No, keep [0, 1] accurate)
        C_srgb = np.clip(C, 0.0, 1.0).astype(np.float32)
        p_acc = add_acc(P.astype(np.float32), 5126, "VEC3", 34962, with_minmax=True)
        n_acc = add_acc(N.astype(np.float32), 5126, "VEC3", 34962)
        u_acc = add_acc(U.astype(np.float32), 5126, "VEC2", 34962)
        c_acc = add_acc(C_srgb, 5126, "VEC3", 34962)
        i_acc = add_acc(I.astype(np.uint32), 5125, "SCALAR", 34963)
        m_idx = len(meshes)
        meshes.append({
            "name": spec["name"] + "Mesh",
            "primitives": [{
                "attributes": {"POSITION": p_acc, "NORMAL": n_acc, "TEXCOORD_0": u_acc, "COLOR_0": c_acc},
                "indices": i_acc,
                "material": 0,
            }],
        })
        mesh_by_name[spec["name"]] = m_idx

    name_to_node = {spec["name"]: idx for idx, spec in enumerate(nodes_spec)}
    gltf_nodes = []
    root_children = []
    for spec in nodes_spec:
        nd = {"name": spec["name"]}
        tr = spec.get("translation")
        if tr is not None:
            nd["translation"] = [float(x) for x in tr]
        if spec["name"] in mesh_by_name:
            nd["mesh"] = mesh_by_name[spec["name"]]
        ch = [name_to_node[c] for c in spec.get("children", [])]
        if ch:
            nd["children"] = ch
        gltf_nodes.append(nd)
        if spec.get("is_root"):
            root_children.append(name_to_node[spec["name"]])

    while len(bin_chunks) % 4 != 0:
        bin_chunks.append(0)

    gltf = {
        "asset": {"version": "2.0", "generator": "TE-G21 build_g21_assets.py"},
        "scene": 0,
        "scenes": [{"name": "MudflatCrab", "nodes": root_children}],
        "nodes": gltf_nodes,
        "meshes": meshes,
        "materials": [{
            "name": "MudflatCrabMat",
            "pbrMetallicRoughness": {
                "baseColorTexture": {"index": 0},
                "metallicFactor": 0.0,
                "roughnessFactor": 0.61,
            },
        }],
        "textures": [{"sampler": 0, "source": 0}],
        "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}],
        "images": [{"bufferView": img_bv, "mimeType": mime}],
        "accessors": accessors,
        "bufferViews": buffer_views,
        "buffers": [{"byteLength": len(bin_chunks)}],
    }

    json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    while len(json_bytes) % 4 != 0:
        json_bytes += b" "

    total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_chunks)
    with open(out_glb, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, total_len))
        f.write(struct.pack("<II", len(json_bytes), 0x4E4F534A))
        f.write(json_bytes)
        f.write(struct.pack("<II", len(bin_chunks), 0x004E4942))
        f.write(bin_chunks)


def build_crab():
    src_models = BLUETIME_ROOT / "audited-models.ts"
    src_tex = BLUETIME_ROOT / "wildlife-textures/crab-color.jpg"
    txt = src_models.read_text(encoding="utf-8")
    m = re.search(r'crab:\s*\{\s*"data"\s*:\s*"([^"]+)"\s*,\s*"vertices"\s*:\s*(\d+)\s*,\s*"colored"\s*:\s*false\s*\}', txt)
    assert m, "Failed to locate crab entry in audited-models.ts"
    b64, vcount = m.group(1), int(m.group(2))
    raw = base64.b64decode(b64)
    stride = 8
    vbytes = vcount * stride * 2
    vdata = np.frombuffer(raw[:vbytes], dtype="<i2").reshape((vcount, stride))
    idata = np.frombuffer(raw[vbytes:], dtype="<u2")

    P = vdata[:, 0:3].astype(np.float32) / 16384.0
    N = vdata[:, 3:6].astype(np.float32) / 8192.0
    U_three = vdata[:, 6:8].astype(np.float32) / 16384.0
    # bluetime engine.ts uses flipY=false for crab-color, so scan UVs are already GLTF top-down V.
    U = U_three.astype(np.float32)
    C = np.ones((vcount, 3), dtype=np.float32)

    # Apply exact shore-models.ts rigCrab() carapace trim BEFORE scaling Y
    kept_tris = []
    for k in range(0, len(idata), 3):
        tri = (int(idata[k]), int(idata[k + 1]), int(idata[k + 2]))
        ok = True
        for j in tri:
            x, y0, z = float(P[j, 0]), float(P[j, 1]), float(P[j, 2])
            lateral = abs(x)
            rear_edge = 0.032 - 0.126 * smoothstep(lateral, 0.12, 0.205)
            fused_leg = 0.034 * smoothstep(lateral, 0.10, 0.15) * (1.0 - smoothstep(y0, 0.17, 0.26))
            y = y0 * 0.79 - 0.006
            joint = CHELIPEDS[0] if x > 0 else CHELIPEDS[1]
            scan_palm = lateral > 0.149 and z < -0.078 and palm_boundary(lateral, y, joint) > -0.018
            if not (z < rear_edge - fused_leg and not scan_palm):
                ok = False
                break
        if ok:
            kept_tris.append(tri)

    # Scale Y and re-normalize scan normals (exact shore-models.ts lines 210-221)
    P[:, 1] = P[:, 1] * 0.79 - 0.006
    N[:, 1] = N[:, 1] / 0.79
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-8)

    # Partition scanned triangles into Carapace, ArmR/L, ForearmR/L for clean articulated hierarchy
    carapace_tris = []
    arm_tris = {"R": [], "L": []}
    forearm_tris = {"R": [], "L": []}

    for tri in kept_tris:
        cx = (P[tri[0], 0] + P[tri[1], 0] + P[tri[2], 0]) / 3.0
        cy = (P[tri[0], 1] + P[tri[1], 1] + P[tri[2], 1]) / 3.0
        cz = (P[tri[0], 2] + P[tri[1], 2] + P[tri[2], 2]) / 3.0
        joint = CHELIPEDS[0] if cx >= 0 else CHELIPEDS[1]
        side = joint["side"]
        tag = joint["tag"]
        lateral = cx * side
        arm_w = smoothstep(lateral, 0.149, 0.205) * (1.0 - smoothstep(cz, -0.086, -0.047))
        if arm_w < 0.35:
            carapace_tris.extend(tri)
        else:
            eb = joint["elbow"]
            fa = joint["wrist"] - eb
            fa = fa / np.linalg.norm(fa)
            along = float(np.dot(np.array([cx, cy, cz]) - eb, fa))
            if along > 0.002:
                forearm_tris[tag].extend(tri)
            else:
                arm_tris[tag].extend(tri)

    # Build articulated node list
    nodes_spec = []
    carapace_mesh = extract_submesh(P, N, U, C, carapace_tris, np.zeros(3))
    nodes_spec.append({
        "name": "Carapace",
        "is_root": True,
        "translation": [0.0, 0.0, 0.0],
        "children": ["ArmR", "ArmL"],
        "mesh": carapace_mesh,
    })

    total_tris = len(carapace_mesh[4]) // 3
    for j in CHELIPEDS:
        side, tag = j["side"], j["tag"]
        sh, eb, wr, pe = j["shoulder"], j["elbow"], j["wrist"], j["palmEnd"]
        hinge = np.array([side * 0.256, pe + 0.033, -0.174])

        # Sculpt palm + fixed lower pincer (child of Wrist)
        palm_curve = [
            np.array([side * (abs(wr[0]) - 0.010), wr[1] + 0.013, wr[2]]),
            np.array([side * 0.299, pe + 0.079, -0.156]),
            np.array([side * 0.279, pe + 0.048, -0.153]),
            np.array([side * 0.250, pe + 0.024, -0.155]),
        ]
        fixed_curve = [
            np.array([side * (0.254 + 0.007), pe + 0.041, -0.134]),
            np.array([side * (0.254 - 0.021), pe - 0.081 * 0.17, -0.134 + 0.008]),
            np.array([side * (0.254 - 0.060), pe - 0.081 * 0.62, -0.134 + 0.007]),
            np.array([side * (0.254 - 0.077), pe - 0.081, -0.134 - 0.019]),
        ]
        moving_curve = [
            np.array([side * (0.257 + 0.007), pe + 0.041, -0.175]),
            np.array([side * (0.257 - 0.021), pe - 0.062 * 0.17, -0.175 - 0.009]),
            np.array([side * (0.257 - 0.060), pe - 0.062 * 0.62, -0.175 - 0.007]),
            np.array([side * (0.257 - 0.068), pe - 0.062, -0.175 + 0.011]),
        ]
        p_palm = sculpt_tube(palm_curve, moving=False, palm=True)
        p_fixed = sculpt_tube(fixed_curve, moving=False, palm=False)
        p_mov = sculpt_tube(moving_curve, moving=True, palm=False)

        palm_merged = merge_parts([p_palm, p_fixed])
        palm_local = (palm_merged[0] - wr.astype(np.float32), palm_merged[1], palm_merged[2], palm_merged[3], palm_merged[4])
        finger_local = (p_mov[0] - hinge.astype(np.float32), p_mov[1], p_mov[2], p_mov[3], p_mov[4])

        arm_mesh = extract_submesh(P, N, U, C, arm_tris[tag], sh)
        forearm_mesh = extract_submesh(P, N, U, C, forearm_tris[tag], eb)

        for m_item in (arm_mesh, forearm_mesh, palm_local, finger_local):
            if m_item is not None:
                total_tris += len(m_item[4]) // 3

        nodes_spec.extend([
            {"name": f"Arm{tag}", "translation": sh.tolist(), "children": [f"Forearm{tag}"], "mesh": arm_mesh},
            {"name": f"Forearm{tag}", "translation": (eb - sh).tolist(), "children": [f"Palm{tag}"], "mesh": forearm_mesh},
            {"name": f"Palm{tag}", "translation": (wr - eb).tolist(), "children": [f"Finger{tag}"], "mesh": palm_local},
            {"name": f"Finger{tag}", "translation": (hinge - wr).tolist(), "children": [], "mesh": finger_local},
        ])

    # Export standalone webp texture too for procedural walking legs & custom underwater optics shader
    out_webp = REEF_OUT / "crab-color.webp"
    Image.open(src_tex).convert("RGB").save(out_webp, "WEBP", quality=86, method=6)

    out_glb = REEF_OUT / "mudflat-crab.glb"
    write_glb(nodes_spec, out_glb, src_tex)
    print(f"Built {out_glb.name} ({out_glb.stat().st_size // 1024} KiB, {total_tris} tris) + {out_webp.name} ({out_webp.stat().st_size // 1024} KiB)")
    return {
        "model": "godot/assets/reef/mudflat-crab.glb",
        "model_sha256": sha256_file(out_glb),
        "model_bytes": out_glb.stat().st_size,
        "triangles": total_tris,
        "texture": "godot/assets/reef/crab-color.webp",
        "texture_sha256": sha256_file(out_webp),
        "texture_bytes": out_webp.stat().st_size,
        "source_file": "bluetime@72c124f:apps/blue-hour/studies/reef-canyon/audited-models.ts (crab)",
        "source_texture_sha256": sha256_file(src_tex),
        "upstream_title": "Mudflat crab (Chasmagnathus convexus), male",
        "upstream_creator": "ffish.asia / floraZia.com",
        "upstream_license": "CC-BY-4.0",
        "upstream_url": "https://sketchfab.com/3d-models/cc0-mudflat-crab-c-convexus-18274b2d31cb4c58aba07c5f9c6fa950",
        "upstream_sha256": "ea6cb330576fdbbf0845bde94a2332a3538bba542a4a8dfa7b14c50e80dd9e49",
    }


def build_scuba_breaths():
    src_ts = BLUETIME_ROOT / "scuba-recording.ts"
    txt = src_ts.read_text(encoding="utf-8")
    m = re.search(r"export const recordedBreaths\s*=\s*\[(.*?)\];", txt, re.S)
    assert m, "Failed to locate recordedBreaths in scuba-recording.ts"
    clips = re.findall(r'"([^"]+)"', m.group(1))
    assert len(clips) >= 4, f"Expected >=4 breath clips, found {len(clips)}"

    # Pick 4 well-spaced distinct breath clips (indices 0, 2, 4, 6) for non-repetitive calm cadence
    selected_indices = [0, 2, 4, 6] if len(clips) >= 7 else list(range(min(4, len(clips))))
    scale = math.log(256.0) / 127.0
    sr = 16000
    outputs = []

    with tempfile.TemporaryDirectory() as tmpdir:
        for out_i, src_i in enumerate(selected_indices, start=1):
            raw = base64.b64decode(clips[src_i])
            codes = np.frombuffer(raw, dtype=np.uint8).astype(np.int32) - 128
            samples = np.sign(codes) * np.expm1(np.abs(codes) * scale) / 255.0
            pcm16 = np.clip(samples * 32767.0, -32768, 32767).astype("<i2")
            wav_path = Path(tmpdir) / f"scuba_breath_{out_i:02d}.wav"
            with wave.open(str(wav_path), "wb") as wf:
                wf.setnchannels(1)
                wf.setsampwidth(2)
                wf.setframerate(sr)
                wf.writeframes(pcm16.tobytes())
            mp3_path = AUDIO_OUT / f"scuba_breath_{out_i:02d}.mp3"
            subprocess.run(
                ["/opt/homebrew/bin/ffmpeg", "-y", "-loglevel", "error", "-i", str(wav_path),
                 "-c:a", "libmp3lame", "-b:a", "64k", str(mp3_path)],
                check=True,
            )
            dur = len(pcm16) / float(sr)
            outputs.append({
                "file": f"godot/assets/audio/scuba_breath_{out_i:02d}.mp3",
                "source_clip_index": src_i,
                "seconds": round(dur, 3),
                "bytes": mp3_path.stat().st_size,
                "sha256": sha256_file(mp3_path),
            })
            print(f"Encoded {mp3_path.name} ({dur:.2f}s, {mp3_path.stat().st_size // 1024} KiB)")

    return {
        "upstream_title": "Under water sounds while scuba diving",
        "upstream_creator": "timsc",
        "upstream_url": "https://freesound.org/people/timsc/sounds/274491/",
        "upstream_license": "CC0-1.0",
        "upstream_download_sha256": "fac0c26fe3c7ded27bd063c45f88d958ed94b58d3f93239c73fd89ed7419f56b",
        "source_ts": "bluetime@72c124f:apps/blue-hour/studies/reef-canyon/scuba-recording.ts",
        "source_ts_sha256": sha256_file(src_ts),
        "clips": outputs,
    }


def main():
    crab_info = build_crab()
    scuba_info = build_scuba_breaths()
    manifest = {
        "stage": "TE-G21-REEF-LIFE-RECOVERY",
        "source_commit": "bluetime@72c124f6d396ff4caee53944c37db42bcc63d807",
        "crab": crab_info,
        "moon_jelly": {
            "source": "bluetime@72c124f:apps/blue-hour/studies/reef-canyon/moon-jellies.ts",
            "license": "Project-original procedural anatomy & shader (MIT / Tidehaven)",
            "runtime_files": ["godot/scripts/reef_g21_life.gd", "godot/shaders/moon_jelly.gdshader"],
        },
        "shallow_seagrass": {
            "source": "bluetime@72c124f:apps/blue-hour/studies/reef-canyon/ecology.ts (meadowGeometry)",
            "license": "Project-original procedural geometry & reef_foliage.gdshader (MIT / Tidehaven)",
        },
        "scuba_breaths": scuba_info,
    }
    out_json = REEF_OUT / "g21_provenance.json"
    out_json.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Wrote provenance manifest -> {out_json}")


if __name__ == "__main__":
    main()
