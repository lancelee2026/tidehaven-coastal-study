#!/usr/bin/env python3
"""TE-G03 Single-Source Deterministic Godot Production Resource Sync Pipeline.

Reads strictly read-only from web/ and art/, and produces a 100% self-contained
godot/assets/ tree:
  - data/ JSONs & ground-height.bin
  - sky/ EXR skies
  - textures/ A7 wind-waves + A8 coastal terrain (grass/sand/trail/sand-normal/ground-light)
  - audio/ CC0 original seamless coastal & hearth WAV loops
  - glb/ Core-Spec sanitized GLBs (kit, props, luminaires, cottage_a87_phase1, outdoors_a8)
  - manifest.json with SHA-256 + license provenance
"""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
GODOT_ASSETS = os.path.join(REPO_ROOT, "godot", "assets")
DATA_DIR = os.path.join(GODOT_ASSETS, "data")
WORLDS_DIR = os.path.join(DATA_DIR, "worlds")
SKY_DIR = os.path.join(GODOT_ASSETS, "sky")
TEX_DIR = os.path.join(GODOT_ASSETS, "textures")
AUDIO_DIR = os.path.join(GODOT_ASSETS, "audio")
GLB_DIR = os.path.join(GODOT_ASSETS, "glb")
BLENDER_BIN = "/Applications/Blender.app/Contents/MacOS/Blender"

sys.path.insert(0, os.path.dirname(__file__))
import prepare_godot_assets as glb_sanitizer  # noqa: E402


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def copy_clean(src, dst):
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    shutil.copy2(src, dst)


def build_items_contract():
    """Build unified schemaVersion=1.0 item & luminaire placement contract."""
    with open(os.path.join(REPO_ROOT, "web", "assets", "rc2", "luminaires.json")) as f:
        src = json.load(f)

    placement_rules = {
        "coastal_opal_pendant": {
            "category": "fixed_fixture",
            "placeableByPlayer": False,
            "holdableByPlayer": False,
            "allowedSurfaces": ["ceiling"],
            "halfExtentsM": [0.18, 0.22, 0.18],
            "bottomAnchorY": 0.0,
            "minClearanceM": 0.04,
            "maxPlaceDistM": 0.0,
        },
        "shared_coastal_table_lamp": {
            "category": "luminaire",
            "placeableByPlayer": True,
            "holdableByPlayer": False,
            "allowedSurfaces": ["tabletop", "counter", "desk", "bench", "shelf", "floor"],
            "halfExtentsM": [0.16, 0.27, 0.16],
            "bottomAnchorY": 0.0,
            "minClearanceM": 0.03,
            "maxPlaceDistM": 4.2,
        },
        "shared_coastal_floor_lamp": {
            "category": "luminaire",
            "placeableByPlayer": True,
            "holdableByPlayer": False,
            "allowedSurfaces": ["floor", "porch", "terrain"],
            "halfExtentsM": [0.22, 0.78, 0.22],
            "bottomAnchorY": 0.0,
            "minClearanceM": 0.05,
            "maxPlaceDistM": 4.2,
        },
        "shared_coastal_flashlight": {
            "category": "luminaire_handheld",
            "placeableByPlayer": True,
            "holdableByPlayer": True,
            "allowedSurfaces": ["tabletop", "counter", "desk", "bench", "shelf", "floor", "porch"],
            "halfExtentsM": [0.06, 0.04, 0.12],
            "bottomAnchorY": 0.0,
            "minClearanceM": 0.02,
            "maxPlaceDistM": 4.2,
            "heldOffsetLocal": [0.18, -0.14, -0.25],
        },
        "shared_coastal_candlestick": {
            "category": "luminaire",
            "placeableByPlayer": True,
            "holdableByPlayer": False,
            "allowedSurfaces": ["tabletop", "counter", "desk", "bench", "shelf", "floor"],
            "halfExtentsM": [0.075, 0.13, 0.075],
            "bottomAnchorY": 0.0,
            "minClearanceM": 0.02,
            "maxPlaceDistM": 4.2,
        },
    }

    items = {}
    for aid, lspec in src["luminaires"].items():
        rule = placement_rules[aid]
        items[aid] = {
            "assetId": aid,
            "label": lspec["label"],
            "category": rule["category"],
            "placeableByPlayer": rule["placeableByPlayer"],
            "holdableByPlayer": rule["holdableByPlayer"],
            "allowedSurfaces": rule["allowedSurfaces"],
            "halfExtentsM": rule["halfExtentsM"],
            "bottomAnchorY": rule["bottomAnchorY"],
            "minClearanceM": rule["minClearanceM"],
            "maxPlaceDistM": rule["maxPlaceDistM"],
            "heldOffsetLocal": rule.get("heldOffsetLocal", None),
            "luminaire": {
                "lightType": lspec["lightType"],
                "color": lspec["color"],
                "intensity": lspec["intensity"],
                "physicalRadiusM": lspec["physicalRadiusM"],
                "localEmitterAnchor": lspec["localEmitterAnchor"],
                "localDirection": lspec["localDirection"],
                "beam": lspec["beam"],
                "shade": lspec.get("shade", {}),
                "emissiveMeshHints": lspec.get("emissiveMeshHints", []),
                "shadowPolicy": lspec.get("shadowPolicy", {"castShadow": True}),
            },
        }

    contract = {
        "schemaVersion": "1.0.0",
        "source": "web/assets/rc2/luminaires.json",
        "surfaceTypes": ["floor", "porch", "terrain", "tabletop", "counter", "desk", "bench", "shelf", "wall", "ceiling"],
        "maxSlopeCos": 0.90,
        "items": items,
    }
    out_path = os.path.join(DATA_DIR, "items_contract.json")
    with open(out_path, "w") as f:
        json.dump(contract, f, indent=2, ensure_ascii=False)
        f.write("\n")
    return out_path


def build_cottage_outdoors_a8():
    """Extract compact, clean A8 outdoor instancing data for MultiMeshInstance3D."""
    src_path = os.path.join(REPO_ROOT, "web", "assets", "outdoors-a8", "layer.json")
    with open(src_path) as f:
        layer = json.load(f)

    # Keep only valid matrices within the playable coastal cove ([-26, 18] x [-30, 26])
    # and strictly outside the cottage footprint so zero grass/rocks clip indoors.
    def in_house_or_porch(x, z):
        # House: x in [-13.2, 0.3], z in [-7.7, 0.3]; Porch: x in [-8.3, -3.8], z in [0.0, 3.3]
        if -13.25 <= x <= 0.35 and -7.75 <= z <= 0.35:
            return True
        if -8.35 <= x <= -3.75 and 0.0 <= z <= 3.30:
            return True
        return False

    keep_keys = [
        "steps", "ledge", "weathered", "low-shrub",
        "hydrangea", "lavender", "daisies", "ivy",
        "grass-a", "grass-b", "grass-mat",
    ]
    out_instances = {}
    for key in keep_keys:
        mats = layer.get("instances", {}).get(key, [])
        filtered = []
        for m in mats:
            x, y, z = float(m[12]), float(m[13]), float(m[14])
            if key in ("grass-a", "grass-b", "grass-mat"):
                if x < -22.0 or x > 12.0 or z < -24.0 or z > 22.0:
                    continue
                if in_house_or_porch(x, z):
                    continue
            filtered.append([round(float(v), 4) for v in m])
        # Keep dense foreground grass without overloading distant unseen slopes
        if key == "grass-mat" and len(filtered) > 650:
            filtered = filtered[:650]
        out_instances[key] = filtered

    # Olive tree placements from A8 oliveReplacements
    olives = []
    for name, m in layer.get("oliveReplacements", {}).items():
        olives.append({
            "sourceName": name,
            "matrix": [round(float(v), 4) for v in m],
        })

    out = {
        "schemaVersion": "1.0.0",
        "source": "web/assets/outdoors-a8/layer.json",
        "glbResPath": "res://assets/glb/outdoors_a8.glb",
        "nodeMap": {
            "steps": "A8 steps",
            "ledge": "A8 ledge",
            "weathered": "A8 weathered",
            "low-shrub": "A8 low-shrub",
            "hydrangea": "A8 hydrangea",
            "lavender": "A8 lavender",
            "daisies": "A8 daisies",
            "ivy": "A8 ivy",
            "grass-a": "A8 grass-a",
            "grass-b": "A8 grass-b",
            "grass-mat": "A8 grass-mat",
            "olive-near": "A8 olive-near",
        },
        "instances": out_instances,
        "olives": olives,
    }
    out_path = os.path.join(DATA_DIR, "cottage_outdoors_a8.json")
    with open(out_path, "w") as f:
        json.dump(out, f, separators=(",", ":"), ensure_ascii=False)
        f.write("\n")
    return out_path


def build_cottage_world_descriptor():
    """Generate clean data-driven world descriptor for Seaside Cottage (TE-G03 Complete Environment)."""
    with open(os.path.join(REPO_ROOT, "web", "assets", "survey.json")) as f:
        survey = json.load(f)
    with open(os.path.join(REPO_ROOT, "web", "assets", "details-a85", "calibration.json")) as f:
        cal = json.load(f)
    with open(os.path.join(REPO_ROOT, "web", "assets", "windows-a6", "layout.json")) as f:
        win_layout = json.load(f)

    lay = survey["layout"]
    blocks_godot = []
    for b in lay["blocks"]:
        # Skip static open front door block [-7.02, -6.9, 0.005, 1.02] (handled by interactive door!)
        if abs(b[0] - (-7.02)) < 0.02 and abs(b[1] - (-6.9)) < 0.02:
            continue
        x0, x1 = float(b[0]), float(b[1])
        z0, z1 = -float(b[3]), -float(b[2])
        blocks_godot.append([round(x0, 4), round(x1, 4), round(z0, 4), round(z1, 4)])

    # Standardized public fixture entries from A8.5 calibration (hearth separated as interactive toggle!)
    # Calibrated intensities: avoid G02 table/bedside hotspot blowout while preserving warm night atmosphere.
    intensity_cap = {
        "table": 0.72,
        "dining": 5.8,
        "porch": 4.4,
        "bedside": 2.9,
        "hall": 3.4,
        "floor": 3.9,
        "reading": 4.6,
        "sink-task": 2.8,
        "prep-task": 1.6,
    }
    fixtures = []
    for nl in cal["nightLights"]:
        if nl["id"] == "hearth":
            continue  # Handled by dedicated interactive Hearth Fireplace (H key)!
        pos = nl["position"]
        hex_col = f"#{int(nl['color']):06x}"
        aim = nl.get("aim", None)
        entry = {
            "id": "cottage_" + nl["id"],
            "at": [round(float(pos[0]), 4), round(float(pos[1]), 4), round(float(pos[2]), 4)],
            "color": hex_col,
            "intensity": round(float(intensity_cap.get(nl["id"], nl["intensity"])), 3),
            "radius": max(0.08, float(nl.get("radius", 0.08))),
            "type": "spot" if aim else "omni",
            # Limit fixed shadow casters to 4 primary fixtures for crisp shadows + 60fps at 1080p Medium
            "shadow": nl["id"] in ["dining", "porch", "bedside", "reading"],
        }
        if aim:
            entry["target"] = [
                round(float(pos[0]) + float(aim[0]) * 2.0, 4),
                round(float(pos[1]) + float(aim[1]) * 2.0, 4),
                round(float(pos[2]) + float(aim[2]) * 2.0, 4),
            ]
            entry["angle"] = 0.92
            entry["penumbra"] = 0.65
        fixtures.append(entry)

    def b2g(pt):
        return [round(float(pt[0]), 3), round(float(pt[2]), 3), round(-float(pt[1]), 3)]

    world = {
        "id": "cottage_a87_phase1",
        "label": "海边小屋 · 完整环境 (TE-G03)",
        "kind": "monolithic_glb",
        "glbResPath": "res://assets/glb/cottage_a87_phase1.glb",
        "outdoorsDataResPath": "res://assets/data/cottage_outdoors_a8.json",
        "floorY": float(survey["floor"]),
        "eyeHeight": float(lay["eye"]),
        "region": {
            "min": [-12.85, 2.68, -7.35],
            "max": [0.0, 5.85, 0.0],
        },
        "rooms": [
            {"id": "living_kitchen_dining", "min": [-9.12, 2.68, -7.35], "max": [0.0, 5.85, 0.0]},
            {"id": "bedroom", "min": [-12.85, 2.68, -7.35], "max": [-9.12, 5.20, -2.16]},
        ],
        "terrain": {
            "heightFile": "res://assets/data/ground-height.bin",
            "grid": lay["grid"],
            "houseRectBlenderXY": lay["walls"],
            "porchRectBlenderXY": [-8.135, -3.965, -3.055, -0.097],
            "stepsRectBlenderXY": [-7.39, -5.83, -3.70, -3.055],
            "walkBoundsBlenderXY": [-22.0, 14.0, -22.0, 22.0],
            "waterlineY": 0.034,
            "safeWadeMinBedY": -0.18,
        },
        "colliders": blocks_godot,
        "doors": [
            {
                "id": "cottage_front_door",
                "label": "小屋前门",
                "kind": "hinged",
                "nodeHints": [
                    "A85 | retained Sash | Porch elevation · Sea green",
                    "Sash | fitted brass lever set",
                    "Sash | Porch elevation · Warm wood",
                ],
                "hinge": [-6.97, 2.68, -0.01],
                "leafSize": [0.09, 2.16, 1.00],
                "leafCenterLocal": [0.0, 1.08, -0.50],
                "openYaw": 0.0,
                "closedYaw": -1.5708,
                "startOpen": True,
            },
            {
                "id": "cottage_bedroom_door",
                "label": "卧室移门",
                "kind": "pocket_slide",
                "nodeHints": [
                    "A85 | pocket bead",
                    "A85 | pocket door backing",
                    "A85 | pocket door rails",
                    "A85 | pocket door stiles",
                    "A85 | pull finger recess",
                    "A85 | recessed door panels",
                ],
                "openAnchor": [-9.24, 3.73, -4.92],
                "closedSlideDelta": [0.0, 0.0, 1.18],
                "colliderSize": [0.14, 2.16, 1.12],
                "startOpen": True,
            },
        ],
        "windows": win_layout.get("windows", []),
        "seaWindowInteractive": {
            "id": "cottage_sea_window",
            "label": "观海窗",
            "anchor": [-0.35, 4.10, -2.52],
            "startOpen": False,
        },
        "hearth": {
            "id": "cottage_hearth",
            "label": "海边壁炉",
            "lightAt": [-8.62, 3.22, -5.82],
            "fireCenter": [-8.81, 3.05, -5.83],
            "color": "#ff8d3b",
            "baseEnergy": 1.55,
            "range": 7.5,
            "startOn": True,
            "tongues": [
                [-8.715, -5.96, 2.950, 0.127, 0.32, 0.20],
                [-8.816, -5.715, 2.953, 0.140, 0.41, 2.20],
                [-8.791, -5.840, 2.971, 0.145, 0.43, -0.41],
                [-8.900, -5.894, 2.943, 0.152, 0.38, 1.84],
                [-8.853, -5.671, 2.947, 0.102, 0.27, 4.30],
                [-8.754, -5.756, 2.973, 0.131, 0.33, 2.83],
                [-8.880, -6.005, 2.937, 0.095, 0.26, 5.41],
            ],
        },
        "seating": [
            {
                "id": "window_bench",
                "label": "观海窗榻",
                "anchor": [-0.65, 3.15, -2.55],
                "sitEye": [-0.58, 3.88, -2.55],
                "lookAt": [8.50, 2.40, -2.55],
                "standPos": [-1.35, 2.68, -2.55],
            },
            {
                "id": "living_sofa",
                "label": "客厅布艺沙发",
                "anchor": [-2.75, 3.10, -2.15],
                "sitEye": [-2.75, 3.86, -2.15],
                "lookAt": [-8.40, 3.35, -5.60],
                "standPos": [-3.10, 2.68, -2.95],
            },
            {
                "id": "porch_chair",
                "label": "门廊木椅",
                "anchor": [-4.90, 3.10, 1.55],
                "sitEye": [-4.90, 3.85, 1.55],
                "lookAt": [6.00, 1.90, 4.80],
                "standPos": [-5.65, 2.68, 1.45],
            },
        ],
        "fixtures": fixtures,
        "spawnPose": {
            "eye": [-5.03, 4.32, -0.92],
            "look": [-1.2, 3.75, -3.8],
        },
        "cameras": {
            "living_day_night": {"pos": b2g(survey["cameras"]["B1"][0]), "look": b2g(survey["cameras"]["B1"][1])},
            "bedroom_view": {"pos": [-9.45, 4.26, -3.65], "look": [-11.8, 3.45, -5.55]},
            "kitchen_hearth_view": {"pos": [-2.65, 4.24, -2.55], "look": [-8.55, 3.38, -5.78]},
            "courtyard_shore_view": {"pos": [-3.60, 4.45, 7.60], "look": [4.50, 1.40, -2.20]},
            "courtyard_exterior": {"pos": b2g(survey["cameras"]["A2"][0]), "look": b2g(survey["cameras"]["A2"][1])},
            "rain_window_closeup": {"pos": [-1.28, 4.16, -2.62], "look": [1.80, 3.82, -2.42]},
            "coast_approach": {"pos": b2g(survey["cameras"]["A1"][0]), "look": b2g(survey["cameras"]["A1"][1])},
        },
        "sampleLuminaires": [
            {"id": "cottage-table-1", "assetId": "shared_coastal_table_lamp", "at": [-3.05, 3.14, -3.72], "yaw": 0.4},
            {"id": "cottage-candle-1", "assetId": "shared_coastal_candlestick", "at": [-6.25, 3.44, -4.65], "yaw": 0.0},
            {"id": "cottage-floor-1", "assetId": "shared_coastal_floor_lamp", "at": [-0.85, 2.68, -5.65], "yaw": -0.8},
            {"id": "cottage-torch-1", "assetId": "shared_coastal_flashlight", "at": [-10.30, 3.45, -2.65], "yaw": -1.35},
        ],
    }

    out_path = os.path.join(WORLDS_DIR, "cottage_a87_phase1.json")
    os.makedirs(WORLDS_DIR, exist_ok=True)
    with open(out_path, "w") as f:
        json.dump(world, f, indent=2, ensure_ascii=False)
        f.write("\n")
    return out_path


def main():
    skip_blender = "--skip-blender" in sys.argv
    for d in (DATA_DIR, WORLDS_DIR, SKY_DIR, TEX_DIR, AUDIO_DIR, GLB_DIR):
        os.makedirs(d, exist_ok=True)

    # 1. Sync static JSON, binary heightfield, EXR skies, and A7/A8 textures from read-only web/
    copies = [
        ("web/assets/te01/catalog.json", "data/catalog.json"),
        ("web/engine/environment-presets.json", "data/environment-presets.json"),
        ("web/assets/ground-height.bin", "data/ground-height.bin"),
        ("web/worlds/coastal_cafe_01.json", "data/worlds/coastal_cafe_01.json"),
        ("web/worlds/coastal_grocery_01.json", "data/worlds/coastal_grocery_01.json"),
        ("web/worlds/rendering_lab_01.json", "data/worlds/rendering_lab_01.json"),
        ("web/worlds/transport.json", "data/worlds/transport.json"),
        ("web/assets/te03/physical-day.exr", "sky/physical-day.exr"),
        ("web/assets/te03/physical-overcast.exr", "sky/physical-overcast.exr"),
        ("web/assets/te03/physical-night.exr", "sky/physical-night.exr"),
        ("web/assets/wind-waves.png", "textures/wind-waves.png"),
        ("web/assets/outdoors-a8/grass.jpg", "textures/grass.jpg"),
        ("web/assets/outdoors-a8/sand.jpg", "textures/sand.jpg"),
        ("web/assets/outdoors-a8/trail.jpg", "textures/trail.jpg"),
        ("web/assets/outdoors-a8/sand-normal.jpg", "textures/sand-normal.jpg"),
        ("web/assets/vegetation-a87/ground-light.png", "textures/ground-light.png"),
    ]
    for rel_src, rel_dst in copies:
        copy_clean(os.path.join(REPO_ROOT, rel_src), os.path.join(GODOT_ASSETS, rel_dst))

    # 2. Generate CC0 original coastal & hearth ambient WAV loops
    subprocess.check_call([sys.executable, os.path.join(os.path.dirname(__file__), "generate_coastal_audio.py")])

    # 3. Build unified item contract, A8 outdoors instancing data, and Cottage descriptor
    build_items_contract()
    build_cottage_outdoors_a8()
    build_cottage_world_descriptor()

    # 4. Ensure TE01/RC2 GLBs are Core-Spec sanitized
    for pack in ["kit.glb", "props.glb", "luminaires.glb"]:
        if not os.path.exists(os.path.join(GLB_DIR, pack)):
            subprocess.check_call([sys.executable, os.path.join(os.path.dirname(__file__), "prepare_godot_assets.py")])
            break

    # 5. Sanitize A8 outdoors vegetation/rocks/steps GLB
    outdoors_src = Path(REPO_ROOT) / "web" / "assets" / "outdoors-a8" / "plants.glb"
    outdoors_dst = Path(GLB_DIR) / "outdoors_a8.glb"
    outdoors_stats = glb_sanitizer.sanitize_glb(outdoors_src, outdoors_dst)
    print("SANITIZED outdoors_a8.glb:", outdoors_stats)

    # 6. Build Seaside Cottage GLB (with A6 textiles, A8.7 cleanup, vertex-color strip, VRAM texture cap)
    cottage_glb = os.path.join(GLB_DIR, "cottage_a87_phase1.glb")
    raw_glb = cottage_glb + ".raw.glb"
    if not skip_blender or (not os.path.exists(cottage_glb) and not os.path.exists(raw_glb)):
        cmd = [
            BLENDER_BIN, "-b", "-t", "8", "--python-exit-code", "1",
            "-P", os.path.join(os.path.dirname(__file__), "build_cottage_phase1_glb.py"),
        ]
        subprocess.check_call(cmd)
        os.replace(cottage_glb, raw_glb)
    if os.path.exists(raw_glb):
        stats = glb_sanitizer.sanitize_glb(Path(raw_glb), Path(cottage_glb))
        os.remove(raw_glb)
        print("SANITIZED cottage_a87_phase1.glb:", stats)

    # 7. Build deterministic manifest.json with SHA-256 + license provenance
    credits_path = os.path.join(REPO_ROOT, "art", "credits.json")
    credits_data = json.load(open(credits_path)) if os.path.exists(credits_path) else []
    audio_lic_path = os.path.join(AUDIO_DIR, "audio_licenses.json")
    audio_lic = json.load(open(audio_lic_path)) if os.path.exists(audio_lic_path) else {}
    license_counts = {}
    if isinstance(credits_data, list):
        for entry in credits_data:
            if isinstance(entry, dict):
                lic = str(entry.get("license", "unspecified"))
                license_counts[lic] = license_counts.get(lic, 0) + 1
    elif isinstance(credits_data, dict):
        license_counts = dict(credits_data.get("licenses", {"summary": "see art/credits.json"}))
    if audio_lic.get("files"):
        license_counts["CC0-1.0 (Tidehaven Procedural Audio)"] = len(audio_lic["files"])

    manifest_files = {}
    for root, _, files in os.walk(GODOT_ASSETS):
        for fn in sorted(files):
            if fn == "manifest.json" or fn.endswith(".import"):
                continue
            full = os.path.join(root, fn)
            rel = os.path.relpath(full, GODOT_ASSETS).replace(os.sep, "/")
            manifest_files[rel] = {
                "bytes": os.path.getsize(full),
                "sha256": sha256_file(full),
            }

    manifest = {
        "schemaVersion": "1.1.0",
        "godotTargetVersion": "4.7.2.stable.official.ed1daf0bf",
        "sourceWebReadOnly": True,
        "fileCount": len(manifest_files),
        "totalBytes": sum(v["bytes"] for v in manifest_files.values()),
        "creditsSource": "art/credits.json",
        "audioLicenseSource": "godot/assets/audio/audio_licenses.json",
        "creditsEntryCount": len(credits_data) if isinstance(credits_data, list) else 0,
        "licenseSummary": license_counts,
        "files": manifest_files,
    }
    manifest_path = os.path.join(DATA_DIR, "manifest.json")
    with open(manifest_path, "w") as f:
        json.dump(manifest, f, indent=2, ensure_ascii=False)
        f.write("\n")

    print(
        f"SYNC_COMPLETE: {manifest['fileCount']} files, "
        f"{manifest['totalBytes'] / (1024*1024):.2f} MB total -> {manifest_path}"
    )


if __name__ == "__main__":
    main()
