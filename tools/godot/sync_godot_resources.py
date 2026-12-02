#!/usr/bin/env python3
"""TE-G02 Single-Source Deterministic Godot Production Resource Sync Pipeline.

Reads strictly read-only from web/ and art/, and produces a 100% self-contained
godot/assets/ tree (data JSONs, EXR skies, sanitized glTF 2.0 Core-Spec GLBs,
unified item/luminaire placement contract, Seaside Cottage Phase 1 world descriptor,
and SHA-256 + license manifest) so exported macOS/Windows builds run completely
detached from the source repository.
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
GLB_DIR = os.path.join(GODOT_ASSETS, "glb")
BLENDER_BIN = "/Applications/Blender.app/Contents/MacOS/Blender"

# Import sanitizer from prepare_godot_assets.py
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
    """Build unified schemaVersion=1.0 item & luminaire placement contract.

    Shared by BOTH placeable luminaires AND held flashlight (zero hardcoded
    flashlight/item parameters in player_controller.gd!). Extensible to future
    furniture, decor, and caught/traded items.
    """
    with open(os.path.join(REPO_ROOT, "web", "assets", "rc2", "luminaires.json")) as f:
        src = json.load(f)

    # Physical placement footprint (halfExtents [x,y,z], bottomAnchorY, allowedSurfaces)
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


def build_cottage_world_descriptor():
    """Generate clean data-driven world descriptor for Seaside Cottage Phase 1."""
    with open(os.path.join(REPO_ROOT, "web", "assets", "survey.json")) as f:
        survey = json.load(f)
    with open(os.path.join(REPO_ROOT, "web", "assets", "details-a85", "calibration.json")) as f:
        cal = json.load(f)

    lay = survey["layout"]
    # Convert Blender XY [xmin, xmax, ymin, ymax] -> Godot XZ [x0, x1, z0, z1] (z = -by)
    blocks_godot = []
    for i, b in enumerate(lay["blocks"]):
        # Skip block[6] which is the static open front door leaf [-7.02, -6.9, 0.005, 1.02]
        # (handled dynamically by the interactive front door AnimatableBody3D!)
        if abs(b[0] - (-7.02)) < 0.02 and abs(b[1] - (-6.9)) < 0.02:
            continue
        x0, x1 = float(b[0]), float(b[1])
        z0, z1 = -float(b[3]), -float(b[2])
        blocks_godot.append([round(x0, 4), round(x1, 4), round(z0, 4), round(z1, 4)])

    # Convert calibration.json nightLights -> standardized public fixture entries
    # (No hidden room fills or special shaders: strictly real physical fixtures from A8.5!)
    fixtures = []
    for nl in cal["nightLights"]:
        pos = nl["position"]
        hex_col = f"#{int(nl['color']):06x}"
        aim = nl.get("aim", None)
        entry = {
            "id": "cottage_" + nl["id"],
            "at": [round(float(pos[0]), 4), round(float(pos[1]), 4), round(float(pos[2]), 4)],
            "color": hex_col,
            "intensity": round(float(nl["intensity"]), 3),
            "radius": float(nl.get("radius", 0.055)),
            "type": "spot" if aim else "omni",
            "shadow": nl["id"] in ["dining", "porch", "bedside", "floor", "reading"],
        }
        if aim:
            entry["target"] = [
                round(float(pos[0]) + float(aim[0]) * 2.0, 4),
                round(float(pos[1]) + float(aim[1]) * 2.0, 4),
                round(float(pos[2]) + float(aim[2]) * 2.0, 4),
            ]
            entry["angle"] = 0.88
            entry["penumbra"] = 0.62
        fixtures.append(entry)

    # Convert survey cameras (Blender XYZ -> Godot [x, z, -y])
    def b2g(pt):
        return [round(float(pt[0]), 3), round(float(pt[2]), 3), round(-float(pt[1]), 3)]

    world = {
        "id": "cottage_a87_phase1",
        "label": "海边小屋 · 一期迁移 (A8.5/A8.7)",
        "kind": "monolithic_glb",
        "glbResPath": "res://assets/glb/cottage_a87_phase1.glb",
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
            "walkBoundsBlenderXY": [-24.0, 14.0, -24.0, 26.0],
        },
        "colliders": blocks_godot,
        "doors": [
            {
                "id": "cottage_front_door",
                "label": "小屋前门",
                "nodeHint": "door",
                "hinge": [-7.00, 2.68, 0.0],
                "leafSize": [1.06, 2.18, 0.07],
                "leafCenterLocal": [0.53, 1.09, 0.0],
                "openYaw": 1.48,
                "closedYaw": 0.0,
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
                "doorCenter": [-9.12, 3.78, -3.73],
                "closedPosOffset": [0.0, 0.0, 0.0],
                "openSlideDelta": [0.0, 0.0, 0.96],
                "colliderSize": [0.14, 2.20, 1.08],
                "startOpen": True,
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
            "kitchen_dining_view": {"pos": [-1.85, 4.30, -2.10], "look": [-6.20, 3.55, -5.60]},
            "courtyard_exterior": {"pos": b2g(survey["cameras"]["A2"][0]), "look": b2g(survey["cameras"]["A2"][1])},
            "coast_approach": {"pos": b2g(survey["cameras"]["A1"][0]), "look": b2g(survey["cameras"]["A1"][1])},
        },
        "courtyardProps": [
            {"asset": "shared_cove_olive_tree", "at": [-11.2, 2.35, 3.25], "yaw": 0.6, "scale": 1.15},
            {"asset": "shared_cove_olive_tree", "at": [-1.35, 1.55, 11.4], "yaw": 2.1, "scale": 1.25},
            {"asset": "shared_cove_olive_tree", "at": [1.75, 2.25, -9.4], "yaw": 1.2, "scale": 1.10},
        ],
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
    os.makedirs(DATA_DIR, exist_ok=True)
    os.makedirs(WORLDS_DIR, exist_ok=True)
    os.makedirs(SKY_DIR, exist_ok=True)
    os.makedirs(GLB_DIR, exist_ok=True)

    # 1. Sync static JSON & binary data from read-only web/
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
    ]
    for rel_src, rel_dst in copies:
        copy_clean(os.path.join(REPO_ROOT, rel_src), os.path.join(GODOT_ASSETS, rel_dst))

    # 2. Build unified item contract & Seaside Cottage Phase 1 world descriptor
    build_items_contract()
    build_cottage_world_descriptor()

    # 3. Ensure TE01/RC2 GLBs are Core-Spec sanitized
    for pack in ["kit.glb", "props.glb", "luminaires.glb"]:
        if not os.path.exists(os.path.join(GLB_DIR, pack)):
            subprocess.check_call([sys.executable, os.path.join(os.path.dirname(__file__), "prepare_godot_assets.py")])
            break

    # 4. Build Seaside Cottage Phase 1 GLB via Blender 5.3 + Core-Spec glTF sanitizer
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

    # 5. Build deterministic manifest.json with SHA-256 + license provenance from art/credits.json
    credits_path = os.path.join(REPO_ROOT, "art", "credits.json")
    credits_data = json.load(open(credits_path)) if os.path.exists(credits_path) else []
    license_counts = {}
    if isinstance(credits_data, list):
        for entry in credits_data:
            if isinstance(entry, dict):
                lic = str(entry.get("license", "unspecified"))
                license_counts[lic] = license_counts.get(lic, 0) + 1
    elif isinstance(credits_data, dict):
        license_counts = credits_data.get("licenses", {"summary": "see art/credits.json"})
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
        "schemaVersion": "1.0.0",
        "godotTargetVersion": "4.7.2.stable.official.ed1daf0bf",
        "sourceWebReadOnly": True,
        "fileCount": len(manifest_files),
        "totalBytes": sum(v["bytes"] for v in manifest_files.values()),
        "creditsSource": "art/credits.json",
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
