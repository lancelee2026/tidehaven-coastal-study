#!/usr/bin/env python3
"""TE-PERF-RENDER-01 HOLD Independent Targeted QA (L2)
Static & Offline Audit (QA-0, QA-A static, QA-B static, QA-C static).
Zero edits to production code/assets/scenes/shaders/saves/historical evidence.
"""
from __future__ import annotations

import gzip
import hashlib
import json
import math
import pathlib
import struct
import subprocess
from collections import Counter, defaultdict

REPO = pathlib.Path("/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20")
DEV_EVID = REPO / "handoff/evidence/perf-render-01"
OUT_DIR = REPO / "handoff/evidence/perf-render-01-qa"


def pct_fl(xs: list[float], p: float) -> float:
    s = sorted(xs)
    return round(s[min(len(s) - 1, int(math.floor((len(s) - 1) * p)))], 3)


def pct_nr(xs: list[float], p: float) -> float:
    s = sorted(xs)
    return round(s[min(len(s) - 1, max(0, int(math.ceil(len(s) * p)) - 1))], 3)


def stats(vals: list[float]) -> dict:
    n = len(vals)
    tot = sum(vals)
    return {
        "n": n,
        "fps": round(1000.0 * n / tot, 3) if tot > 0 else 0.0,
        "meanMs": round(tot / n, 3) if n > 0 else 0.0,
        "p50Ms": pct_fl(vals, 0.50),
        "p95FloorMs": pct_fl(vals, 0.95),
        "p95NrMs": pct_nr(vals, 0.95),
        "p99Ms": pct_nr(vals, 0.99),
        "maxMs": round(max(vals), 3) if vals else 0.0,
        "over23012": sum(1 for x in vals if x > 23.012),
        "over33333": sum(1 for x in vals if x > 33.333),
        "over50": sum(1 for x in vals if x > 50.0),
        "over100": sum(1 for x in vals if x > 100.0),
    }


def load_gz_json(path: pathlib.Path) -> dict:
    with gzip.open(path, "rb") as f:
        return json.loads(f.read().decode("utf-8"))


def parse_glb(path: pathlib.Path) -> dict:
    data = path.read_bytes()
    magic, version, length = struct.unpack_from("<4sII", data, 0)
    assert magic == b"glTF" and version == 2, f"Invalid GLB: {path}"
    chunk_len, chunk_type = struct.unpack_from("<II", data, 12)
    assert chunk_type == 0x4E4F534A
    gltf = json.loads(data[20 : 20 + chunk_len].decode("utf-8"))
    return gltf


def mat4_mul(a, b):
    out = [0.0] * 16
    for col in range(4):
        for row in range(4):
            s = 0.0
            for k in range(4):
                s += a[k * 4 + row] * b[col * 4 + k]
            out[col * 4 + row] = s
    return out


def node_local_mat(node: dict) -> list[float]:
    if "matrix" in node:
        return [float(x) for x in node["matrix"]]
    tx, ty, tz = [float(x) for x in node.get("translation", [0, 0, 0])]
    qx, qy, qz, qw = [float(x) for x in node.get("rotation", [0, 0, 0, 1])]
    sx, sy, sz = [float(x) for x in node.get("scale", [1, 1, 1])]
    xx, yy, zz = qx * qx, qy * qy, qz * qz
    xy, xz, yz = qx * qy, qx * qz, qy * qz
    wx, wy, wz = qw * qx, qw * qy, qw * qz
    return [
        (1 - 2 * (yy + zz)) * sx, (2 * (xy + wz)) * sx, (2 * (xz - wy)) * sx, 0.0,
        (2 * (xy - wz)) * sy, (1 - 2 * (xx + zz)) * sy, (2 * (yz + wx)) * sy, 0.0,
        (2 * (xz + wy)) * sz, (2 * (yz - wx)) * sz, (1 - 2 * (xx + yy)) * sz, 0.0,
        tx, ty, tz, 1.0,
    ]


def xform_pt(m, p):
    x, y, z = p
    return (
        m[0] * x + m[4] * y + m[8] * z + m[12],
        m[1] * x + m[5] * y + m[9] * z + m[13],
        m[2] * x + m[6] * y + m[10] * z + m[14],
    )


def aabb_world(m, bmin, bmax):
    pts = []
    for dx in (bmin[0], bmax[0]):
        for dy in (bmin[1], bmax[1]):
            for dz in (bmin[2], bmax[2]):
                pts.append(xform_pt(m, (dx, dy, dz)))
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    zs = [p[2] for p in pts]
    return [round(min(xs), 3), round(min(ys), 3), round(min(zs), 3)], [round(max(xs), 3), round(max(ys), 3), round(max(zs), 3)]


def audit_glb_cottage_filter(glb_path: pathlib.Path) -> dict:
    gltf = parse_glb(glb_path)
    nodes = gltf.get("nodes", [])
    meshes = gltf.get("meshes", [])
    accessors = gltf.get("accessors", [])
    materials = gltf.get("materials", [])
    scenes = gltf.get("scenes", [])

    ident = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]
    world_mats = {}

    def walk(idx, parent_m):
        m = mat4_mul(parent_m, node_local_mat(nodes[idx]))
        world_mats[idx] = m
        for ch in nodes[idx].get("children", []):
            walk(ch, m)

    if scenes:
        for r in scenes[0].get("nodes", []):
            walk(r, ident)
    else:
        for i in range(len(nodes)):
            if i not in world_mats:
                walk(i, ident)

    records = []
    for idx, node in enumerate(nodes):
        if "mesh" not in node:
            continue
        mesh = meshes[node["mesh"]]
        raw_name = node.get("name", mesh.get("name", f"node_{idx}"))
        nm = raw_name.lower()
        mat_names = []
        tris = 0
        bmin = [1e9, 1e9, 1e9]
        bmax = [-1e9, -1e9, -1e9]
        for prim in mesh.get("primitives", []):
            if "material" in prim:
                mat_names.append(materials[prim["material"]].get("name", ""))
            if "indices" in prim:
                tris += accessors[prim["indices"]]["count"] // 3
            elif "POSITION" in prim.get("attributes", {}):
                tris += accessors[prim["attributes"]["POSITION"]]["count"] // 3
            pos_idx = prim.get("attributes", {}).get("POSITION")
            if pos_idx is not None:
                acc = accessors[pos_idx]
                if "min" in acc and "max" in acc:
                    for k in range(3):
                        bmin[k] = min(bmin[k], float(acc["min"][k]))
                        bmax[k] = max(bmax[k], float(acc["max"][k]))

        wm = world_mats.get(idx, ident)
        wbmin, wbmax = aabb_world(wm, bmin, bmax) if bmin[0] < 1e8 else ([0, 0, 0], [0, 0, 0])
        size = [round(wbmax[k] - wbmin[k], 3) for k in range(3)]
        center = [round((wbmin[k] + wbmax[k]) * 0.5, 3) for k in range(3)]

        # Exact replication of asset_library.gd::_configure_cottage_subtree
        is_glass = False
        is_fixture_emit = False
        is_curtain = False
        is_ground = ("ground" in nm) or ("far meadow" in nm) or ("cove and intertidal" in nm)
        is_door_or_prop = any(k in nm for k in ("door", "pocket", "chair", "cup", "book", "kettle", "aspidistra"))
        toks = [t for t in nm.replace("|", " ").replace("_", " ").strip().split(" ") if t]
        cat_tok = toks[0] if toks else ""
        is_non_structural_prop = (
            cat_tok in ("furniture", "collected", "botanical", "a3", "a5", "a6", "a87")
            or (cat_tok == "a85" and not any(k in nm for k in ("shutter", "masonry", "chimney", "wall", "mantel")))
        )
        for mn in mat_names:
            ml = mn.lower()
            if "casement glass" in ml or "casement glass" in nm:
                is_glass = True
            elif ml.startswith("a5 light") or ml.startswith("a85 light") or ml == "a5 bedside linen" or ml == "glass lamp":
                is_fixture_emit = True
            elif "curtain" in nm or "curtains_open" in ml:
                is_curtain = True

        if is_glass:
            bucket = "GLASS_DISABLED"
            gi_off = "DISABLED"
            gi_on = "DISABLED"
        elif is_fixture_emit or is_curtain:
            bucket = "EMISSIVE_OR_CURTAIN_DYNAMIC"
            gi_off = "DYNAMIC"
            gi_on = "DYNAMIC"
        elif is_door_or_prop:
            bucket = "LEGACY_DOOR_OR_PROP_DYNAMIC"
            gi_off = "DYNAMIC"
            gi_on = "DYNAMIC"
        elif is_non_structural_prop:
            bucket = "PERF_RENDER_01_DEMOTED"
            gi_off = "STATIC"
            gi_on = "DYNAMIC"
        else:
            bucket = "RETAINED_STATIC"
            gi_off = "STATIC"
            gi_on = "STATIC"

        # Check indoor vs outdoor rough placement (cottage region X=[-12.95, 0.10], Z=[-7.45, 0.08], Y=[2.2, 6.2])
        in_cottage = (-13.2 <= center[0] <= 0.4) and (-7.8 <= center[2] <= 0.4) and (1.5 <= center[1] <= 7.0)
        # Flag suspicious keywords for structural / hearth / lighting / large bounce surfaces
        struct_suspect = any(k in nm for k in (
            "wall", "floor", "ceiling", "roof", "beam", "hearth", "fireplace", "chimney",
            "mantel", "cabinet", "counter", "island", "stair", "beam", "pergola", "window",
            "sash", "frame", "mullion", "sill", "shutter", "porch", "deck", "stone", "plaster",
            "shelf", "bookshelf", "wardrobe", "bed", "sofa", "rug", "table", "lamp", "light",
            "sconce", "pendant", "lantern", "fire", "ember", "stove", "oven", "sink",
        ))
        records.append({
            "name": raw_name,
            "catTok": cat_tok,
            "bucket": bucket,
            "giOff": gi_off,
            "giOn": gi_on,
            "surfaces": len(mesh.get("primitives", [])),
            "materials": mat_names,
            "tris": tris,
            "aabbMin": wbmin,
            "aabbMax": wbmax,
            "size": size,
            "center": center,
            "inCottageBox": in_cottage,
            "keywordFlag": struct_suspect,
            "castShadow": "OFF" if (is_glass or is_fixture_emit or is_curtain or is_ground) else "ON",
        })

    by_bucket = Counter(r["bucket"] for r in records)
    tris_by_bucket = defaultdict(int)
    for r in records:
        tris_by_bucket[r["bucket"]] += r["tris"]
    demoted = [r for r in records if r["bucket"] == "PERF_RENDER_01_DEMOTED"]
    demoted_by_cat = Counter(r["catTok"] for r in demoted)
    demoted_tris_by_cat = defaultdict(int)
    for r in demoted:
        demoted_tris_by_cat[r["catTok"]] += r["tris"]
    demoted_large_or_suspect = [
        r for r in demoted
        if r["keywordFlag"] or max(r["size"]) >= 1.2 or r["tris"] >= 10000
    ]
    return {
        "glb": str(glb_path.relative_to(REPO)),
        "totalMeshNodes": len(records),
        "totalTriangles": sum(r["tris"] for r in records),
        "countsByBucket": dict(by_bucket),
        "trianglesByBucket": dict(tris_by_bucket),
        "demotedCount": len(demoted),
        "demotedTriangles": sum(r["tris"] for r in demoted),
        "demotedByCatTok": dict(demoted_by_cat),
        "demotedTrianglesByCatTok": dict(demoted_tris_by_cat),
        "demotedInCottageCount": sum(1 for r in demoted if r["inCottageBox"]),
        "demotedOutsideCottageCount": sum(1 for r in demoted if not r["inCottageBox"]),
        "demotedLargeOrBounceRelevant": sorted(demoted_large_or_suspect, key=lambda x: -max(x["size"])),
        "demotedFullList": demoted,
        "retainedStaticList": [
            {"name": r["name"], "catTok": r["catTok"], "tris": r["tris"], "size": r["size"], "center": r["center"], "inCottageBox": r["inCottageBox"]}
            for r in records if r["bucket"] == "RETAINED_STATIC"
        ],
    }


def audit_outdoors_a8() -> dict:
    p = REPO / "godot/assets/data/cottage_outdoors_a8.json"
    d = json.loads(p.read_text(encoding="utf-8"))
    no_shadow = {"grass-a", "grass-b", "grass-mat", "daisies", "ivy"}
    cats = []
    total = 0
    rock_instances = 0
    veg_instances = 0
    for cat, mats in d.get("instances", {}).items():
        if not mats:
            continue
        is_rock = cat in ("weathered", "ledge", "rock", "boulder", "stone")
        cats.append({
            "category": cat,
            "nodeName": f"A8_MM_{cat}",
            "protoTarget": d.get("nodeMap", {}).get(cat, ""),
            "count": len(mats),
            "castShadow": "OFF" if cat in no_shadow else "ON",
            "semanticKind": "coastal_rock_scan" if is_rock else "vegetation_or_scatter",
            "giOff": "STATIC",
            "giOn": "DYNAMIC",
        })
        total += len(mats)
        if is_rock:
            rock_instances += len(mats)
        else:
            veg_instances += len(mats)
    olives = d.get("olives", [])
    if olives:
        cats.append({
            "category": "olives",
            "nodeName": "A8_MM_olives",
            "protoTarget": "A8 olive-near",
            "count": len(olives),
            "castShadow": "ON",
            "semanticKind": "olive_tree",
            "giOff": "STATIC",
            "giOn": "DYNAMIC",
        })
        total += len(olives)
        veg_instances += len(olives)
    return {
        "sourceJson": str(p.relative_to(REPO)),
        "glbResPath": d.get("glbResPath"),
        "multiMeshCount": len(cats),
        "totalInstances": total,
        "vegetationInstances": veg_instances,
        "rockInstancesDemoted": rock_instances,
        "categories": cats,
    }


def audit_qa0_inherited() -> dict:
    out = {}
    for fname in [
        "p0_diag.json.gz",
        "ab_vis_budget.json.gz",
        "ab_sdfgi_off_diag.json.gz",
        "candidate_aba.json.gz",
        "formal_surface_on.json.gz",
        "formal_surface_off.json.gz",
        "formal_surface_oa_off.json.gz",
        "formal_reef_on.json.gz",
        "formal_rain_night_on.json.gz",
        "formal_rain_night_on_invalid_neg.json.gz",
    ]:
        p = DEV_EVID / "raw" / fname
        d = load_gz_json(p)
        run = d.get("run", {})
        host = d.get("host", {})
        sup = d.get("supervisor", {})
        samples = host.get("samples", []) if isinstance(host, dict) else host
        therms = sorted({s.get("thermalState") for s in samples if s.get("thermalState") is not None})
        pwrs = sorted({s.get("powerSource") or s.get("power") for s in samples if (s.get("powerSource") or s.get("power")) is not None})
        rec = {
            "gamePid": sup.get("gamePid"),
            "gameExit": sup.get("gameExit"),
            "loggerPid": sup.get("loggerPid"),
            "loggerExit": sup.get("loggerExit"),
            "thermalStates": therms,
            "powerSources": pwrs,
            "pmsetThermWarnAny": any(bool(s.get("pmsetThermWarn")) for s in samples),
        }
        if "windows" in run and run["windows"]:
            w0 = run["windows"][0]
            raw_ms = [float(x) for x in w0.get("rawFrameMs", [])]
            if raw_ms:
                rec["window0"] = stats(raw_ms)
                rec["allowedOverP95BudgetN"] = int(math.floor(len(raw_ms) * 0.05))
            gpu_ms = [float(x) for x in run.get("timerGpuMs", [])]
            rec["timerGpuMsAllZeroOrEmpty"] = all(x == 0.0 for x in gpu_ms)
            rec["timerGpuMsSamples"] = len(gpu_ms)
            # Extract >100ms spikes with nearest route entry
            route = run.get("route", [])
            spikes = []
            for idx, v in enumerate(raw_ms):
                if v > 100.0:
                    rt = min(route, key=lambda r: abs(r.get("frameEnd", -99999) - idx)) if route else {}
                    spikes.append({
                        "frameIdx": idx,
                        "wallMs": round(v, 3),
                        "leg": rt.get("leg"),
                        "yaw": rt.get("yaw"),
                        "dyaw": rt.get("dyaw"),
                        "feet": rt.get("feet"),
                        "dc": rt.get("counters", {}).get("drawCalls"),
                        "tris": rt.get("counters", {}).get("triangles"),
                        "active": rt.get("active"),
                        "visible": rt.get("visible"),
                        "loaded": rt.get("loaded"),
                        "released": rt.get("released"),
                        "aboveFar": rt.get("aboveFar"),
                        "outcropShadows": rt.get("outcropShadows"),
                        "offshoreTownCull": rt.get("offshoreTownCull"),
                    })
            rec["over100Spikes"] = spikes
        if "segments" in run and run["segments"]:
            segs = {}
            for seg in run["segments"]:
                lbl = seg["label"]
                frames = seg.get("frames", [])
                vals = [float(f["wallMs"]) for f in frames]
                s = stats(vals)
                max_f = max(frames, key=lambda f: float(f["wallMs"])) if frames else {}
                s["maxFrameDetail"] = {
                    "wallMs": max_f.get("wallMs"),
                    "gdProcMs": max_f.get("gdProcMs"),
                    "drawWaitMs": max_f.get("drawWaitMs"),
                    "physMs": max_f.get("physMs"),
                    "rCpuMs": max_f.get("rCpuMs"),
                    "dc": max_f.get("dc"),
                    "yaw": max_f.get("yaw"),
                    "dyaw": max_f.get("dyaw"),
                    "feet": max_f.get("feet"),
                    "act": max_f.get("act"),
                    "vis": max_f.get("vis"),
                }
                segs[lbl] = s
            rec["segments"] = segs
        out[fname] = rec
    return out


def audit_town_and_los() -> dict:
    town01 = json.loads((REPO / "godot/assets/data/worlds/coastal_town_01.json").read_text())
    town23 = json.loads((REPO / "godot/assets/data/worlds/coastal_town_g23.json").read_text())
    town_r01 = json.loads((REPO / "godot/assets/data/worlds/coastal_town_g23_r01.json").read_text())
    cottage_def = json.loads((REPO / "godot/assets/data/worlds/cottage_a87_phase1.json").read_text())

    # Terrain sampler from ground-height.bin (same as world_loader.gd)
    terr = cottage_def["terrain"]
    xmin, xmax, zmin, zmax, nx, nz = terr["grid"]
    nx, nz = int(nx), int(nz)
    hbytes = (REPO / "godot/assets/data/ground-height.bin").read_bytes()
    heights = struct.unpack(f"<{nx * nz}f", hbytes)

    def sample_bed(x: float, z: float) -> float:
        u = max(0.0, min(1.0, (x - xmin) / (xmax - xmin))) * (nx - 1)
        v = max(0.0, min(1.0, (z - zmin) / (zmax - zmin))) * (nz - 1)
        ix = min(nx - 2, int(math.floor(u)))
        iz = min(nz - 2, int(math.floor(v)))
        fx = u - ix
        fz = v - iz
        a = heights[iz * nx + ix]
        b = heights[iz * nx + ix + 1]
        c = heights[(iz + 1) * nx + ix + 1]
        d = heights[(iz + 1) * nx + ix]
        if fx >= fz:
            return a + fx * (b - a) + fz * (c - b)
        return a + fx * (c - d) + fz * (d - a)

    moves = town_r01.get("moves", {})
    buildings = []
    for b in town01.get("buildings", []):
        iid = b.get("instanceId", b.get("id", ""))
        at = list(moves.get(iid, {}).get("at", b["at"]))
        buildings.append({
            "id": iid,
            "role": b.get("role", "modular"),
            "source": "mounted_buildings+coastal_town_01",
            "at": at,
            "roofEstY": round(sample_bed(at[0], at[2]) + 6.5, 2),
            "culledByOffshoreVis": True,
        })
    for b in town23.get("buildings", []):
        iid = b["id"]
        at = list(moves.get(iid, {}).get("at", b["at"]))
        bed = sample_bed(at[0], at[2])
        roof_y = max(bed, float(at[1])) + 7.5
        buildings.append({
            "id": iid,
            "role": b.get("role", b.get("kind", "production")),
            "source": "coastal_town.production_buildings",
            "at": at,
            "roofEstY": round(roof_y, 2),
            "culledByOffshoreVis": True,
        })

    # Check upland
    upland = town23.get("upland", {})

    # 3D line-of-sight over cottage terrain grid from representative points INSIDE offshore_far_town zone (x >= 11.5, z >= -16.0)
    # Note: ground-height.bin covers [xmin..xmax, zmin..zmax]
    vantages = [
        {"name": "PoseA_surface_NW", "eye": [18.93, 0.35, 7.16], "inOffshoreZone": True},
        {"name": "SurfLeg_NE_turn_corner", "eye": [34.0, 0.35, -2.2], "inOffshoreZone": True},
        {"name": "Near_Z_boundary_surf", "eye": [22.0, 0.35, -15.5], "inOffshoreZone": True},
        {"name": "Near_Z_boundary_boat_eye", "eye": [26.0, 1.80, -15.5], "inOffshoreZone": True},
        {"name": "Offshore_east_boat_eye", "eye": [55.0, 1.80, -12.0], "inOffshoreZone": True},
        {"name": "Far_open_sea_boat_eye", "eye": [80.0, 1.80, 0.0], "inOffshoreZone": True},
        {"name": "Boat_berth_just_north_exit", "eye": [17.26, 1.80, -23.8], "inOffshoreZone": False},
    ]

    los_results = []
    for v in vantages:
        ex, ey, ez = v["eye"]
        clear_targets = []
        occluded_targets = []
        for b in buildings:
            tx, ty, tz = float(b["at"][0]), float(b["roofEstY"]), float(b["at"][2])
            dist = math.hypot(tx - ex, tz - ez)
            steps = max(40, int(dist / 1.5))
            max_block = -1e9
            block_at = None
            for s in range(2, steps - 1):
                t = s / float(steps)
                px = ex + (tx - ex) * t
                pz = ez + (tz - ez) * t
                py = ey + (ty - ey) * t
                # Only sample where terrain grid covers (within grid bounds)
                if xmin <= px <= xmax and zmin <= pz <= zmax:
                    gy = sample_bed(px, pz)
                    diff = gy - py
                    if diff > max_block:
                        max_block = diff
                        block_at = [round(px, 1), round(gy, 2), round(pz, 1), round(py, 2)]
            item = {
                "target": b["id"],
                "distM": round(dist, 1),
                "targetRoofY": ty,
                "maxTerrainAboveRayM": round(max_block, 2) if max_block > -1e8 else None,
                "maxBlockPoint": block_at,
                "terrainClearsRay": max_block < 0.0,
            }
            if max_block < 0.0:
                clear_targets.append(item)
            else:
                occluded_targets.append(item)
        los_results.append({
            "vantage": v["name"],
            "eye": v["eye"],
            "inOffshoreZone": v["inOffshoreZone"],
            "terrainClearTargetsCount": len(clear_targets),
            "terrainClearTargetsSample": sorted(clear_targets, key=lambda x: x["distM"])[:8],
            "terrainOccludedCount": len(occluded_targets),
        })

    return {
        "terrainGridBounds": {"xmin": xmin, "xmax": xmax, "zmin": zmin, "zmax": zmax, "nx": nx, "nz": nz},
        "buildingsInventoryCount": len(buildings),
        "buildings": buildings,
        "uplandKeys": list(upland.keys()) if isinstance(upland, dict) else [],
        "losStaticGeometryScreen": los_results,
        "note": "Static terrain-grid LOS only screens terrain occlusion inside ground-height.bin bounds (no trees/upland mesh/rocks); live first-person camera screenshots at these vantages are required for definitive proof.",
    }


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    qa0 = audit_qa0_inherited()
    cottage_gi = audit_glb_cottage_filter(REPO / "godot/assets/glb/cottage_a87_phase1.glb")
    outdoors_glb_gi = audit_glb_cottage_filter(REPO / "godot/assets/glb/outdoors_a8.glb")
    scans_glb_gi = audit_glb_cottage_filter(REPO / "godot/assets/town/g11a-coast-scans.glb")
    outdoors_mm = audit_outdoors_a8()
    town_los = audit_town_and_los()

    # Check tool availability for QA-C
    xctrace_chk = subprocess.run(["xctrace", "version"], capture_output=True, text=True)
    sample_chk = subprocess.run(["which", "sample"], capture_output=True, text=True)

    summary = {
        "qa0InheritedReverify": qa0,
        "qaATownAndLosStatic": town_los,
        "qaBCottageGlbGiAudit": {
            "totalMeshNodes": cottage_gi["totalMeshNodes"],
            "totalTriangles": cottage_gi["totalTriangles"],
            "countsByBucket": cottage_gi["countsByBucket"],
            "trianglesByBucket": cottage_gi["trianglesByBucket"],
            "demotedCount": cottage_gi["demotedCount"],
            "demotedTriangles": cottage_gi["demotedTriangles"],
            "demotedByCatTok": cottage_gi["demotedByCatTok"],
            "demotedTrianglesByCatTok": cottage_gi["demotedTrianglesByCatTok"],
            "demotedInCottageCount": cottage_gi["demotedInCottageCount"],
            "demotedOutsideCottageCount": cottage_gi["demotedOutsideCottageCount"],
            "demotedLargeOrBounceRelevantCount": len(cottage_gi["demotedLargeOrBounceRelevant"]),
            "demotedLargeOrBounceRelevantTop30": cottage_gi["demotedLargeOrBounceRelevant"][:30],
            "retainedStaticCount": len(cottage_gi["retainedStaticList"]),
            "retainedStaticList": cottage_gi["retainedStaticList"],
        },
        "qaBProtoGlbSideEffectCheck": {
            "outdoors_a8_glb": {
                "totalMeshNodes": outdoors_glb_gi["totalMeshNodes"],
                "demotedMatchesAppendedBeforeFree": outdoors_glb_gi["demotedCount"],
                "demotedNames": [r["name"] for r in outdoors_glb_gi["demotedFullList"]],
            },
            "g11a_coast_scans_glb": {
                "totalMeshNodes": scans_glb_gi["totalMeshNodes"],
                "demotedMatchesAppendedBeforeFree": scans_glb_gi["demotedCount"],
                "demotedNames": [r["name"] for r in scans_glb_gi["demotedFullList"]],
            },
        },
        "qaBOutdoorsA8MultiMeshAudit": outdoors_mm,
        "qaCPlatformProfilerAvailability": {
            "xcodeAppInstalled": pathlib.Path("/Applications/Xcode.app").exists(),
            "xctraceExitCode": xctrace_chk.returncode,
            "xctraceStderr": xctrace_chk.stderr.strip(),
            "samplePath": sample_chk.stdout.strip(),
        },
    }

    (OUT_DIR / "static-audit-summary.json").write_text(
        json.dumps(summary, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    (OUT_DIR / "gi-demoted-meshes-full.json").write_text(
        json.dumps(cottage_gi["demotedFullList"], indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )

    print("=== QA-0 FORMAL REVERIFY ===")
    for k in ["formal_surface_on.json.gz", "formal_surface_off.json.gz", "formal_surface_oa_off.json.gz", "formal_reef_on.json.gz", "formal_rain_night_on.json.gz"]:
        w = qa0[k]["window0"]
        print(f"  {k}: FPS={w['fps']} mean={w['meanMs']} P95fl={w['p95FloorMs']} P95nr={w['p95NrMs']} max={w['maxMs']} >23.012={w['over23012']} >100={w['over100']} exit={qa0[k]['gameExit']}/{qa0[k]['loggerExit']} therm={qa0[k]['thermalStates']} gpuZero={qa0[k]['timerGpuMsAllZeroOrEmpty']}")
    print("=== QA-0 ABLATIONS ===")
    for k in ["ab_vis_budget.json.gz", "ab_sdfgi_off_diag.json.gz", "candidate_aba.json.gz"]:
        print(f"  {k}:")
        for lbl, s in qa0[k]["segments"].items():
            print(f"    {lbl}: FPS={s['fps']} mean={s['meanMs']} P95fl={s['p95FloorMs']} P95nr={s['p95NrMs']} max={s['maxMs']} maxDetail={s['maxFrameDetail']}")
    print("=== QA-B COTTAGE GLB GI ===")
    print("  buckets:", cottage_gi["countsByBucket"])
    print("  tris:", cottage_gi["trianglesByBucket"])
    print("  demoted by catTok:", cottage_gi["demotedByCatTok"])
    print("  demoted inCottage:", cottage_gi["demotedInCottageCount"], "outside:", cottage_gi["demotedOutsideCottageCount"])
    print("  outdoors_a8.glb demoted before free:", outdoors_glb_gi["demotedCount"], [r["name"] for r in outdoors_glb_gi["demotedFullList"]])
    print("  g11a-coast-scans.glb demoted before free:", scans_glb_gi["demotedCount"])
    print("=== QA-B OUTDOORS A8 MULTIMESH ===")
    print(f"  count={outdoors_mm['multiMeshCount']} totalInstances={outdoors_mm['totalInstances']} veg={outdoors_mm['vegetationInstances']} rocks={outdoors_mm['rockInstancesDemoted']}")
    for c in outdoors_mm["categories"]:
        print(f"    {c['nodeName']}: n={c['count']} shadow={c['castShadow']} kind={c['semanticKind']}")
    print("=== QA-A LOS STATIC SCREEN ===")
    for r in town_los["losStaticGeometryScreen"]:
        print(f"  {r['vantage']} eye={r['eye']} inZone={r['inOffshoreZone']}: clearTargets={r['terrainClearTargetsCount']}/{town_los['buildingsInventoryCount']} sample={[x['target']+'@'+str(x['distM'])+'m' for x in r['terrainClearTargetsSample'][:5]]}")


if __name__ == "__main__":
    main()
