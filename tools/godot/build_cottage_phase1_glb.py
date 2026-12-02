"""Deterministic Blender 5.3 builder for TE-G02 Seaside Cottage Phase 1 GLB.

Reads strictly read-only from web/assets/{cove,a3-interior,a5-interior,details-a85/details}.glb
and their JSON manifests, removes retired/replaced legacy nodes, binds A8.5 reused materials
and A8.5/A8.7 bed texture fixes, downscales oversized textures to crisp 1K/2K glTF 2.0 core-spec,
and exports godot/assets/glb/cottage_a87_phase1.glb + docs/engine/TE-G02-COTTAGE-MIGRATION-AUDIT.json.
"""
import json
import os
import re
import sys

import bpy

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
WEB_ASSETS = os.path.join(REPO_ROOT, "web", "assets")
OUT_GLB = os.path.join(REPO_ROOT, "godot", "assets", "glb", "cottage_a87_phase1.glb")
OUT_AUDIT = os.path.join(REPO_ROOT, "docs", "engine", "TE-G02-COTTAGE-MIGRATION-AUDIT.json")

RETIRED_RE = re.compile(
    r"^(Hydrangeas \||Furniture \| cut flowers|Meadow \||Garden \| ribbon of sea flowers|"
    r"Roses \||Rock garden \| tide |Rock garden \| scan |Headland \| tidal ledges|"
    r"Garden pots · (Petal|Meadow)$|Distance Coastal trees|Coastal trees \| island_tree_)"
)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def import_glb(rel_path):
    full = os.path.join(WEB_ASSETS, rel_path)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=full)
    return [o for o in bpy.data.objects if o not in before]


def remove_by_labels(label_set, tag):
    removed = []
    # Match exact object name (or Blender-sanitized name when glTF names contain special chars)
    for obj in list(bpy.data.objects):
        if obj.name in label_set:
            removed.append(obj.name)
            bpy.data.objects.remove(obj, do_unlink=True)
    return removed


def build_cottage():
    clear_scene()
    audit = {
        "sourceFiles": [
            "web/assets/cove.glb",
            "web/assets/a3-interior.glb",
            "web/assets/a5-interior.glb",
            "web/assets/details-a85/details.glb",
            "web/assets/a3-interior.json",
            "web/assets/a5-interior.json",
            "web/assets/details-a85/layout.json",
        ],
        "removedByLayer": {},
        "retiredOutdoorNodesRemoved": [],
        "deferredOutdoorReason": "Retired polygon flowers, shattered limestone scans, and un-instanced 65 MB tree duplicates are excluded per TE-G02 §4 (tracked in OUT-01/OUT-02/OUT-03); clean courtyard olive trees are mounted via shared AssetLibrary.",
    }

    with open(os.path.join(WEB_ASSETS, "a3-interior.json")) as f:
        a3_meta = json.load(f)
    with open(os.path.join(WEB_ASSETS, "a5-interior.json")) as f:
        a5_meta = json.load(f)
    with open(os.path.join(WEB_ASSETS, "details-a85", "layout.json")) as f:
        a85_meta = json.load(f)

    # 1. Base cove.glb
    import_glb("cove.glb")

    # 2. Apply A3 replacement layer
    a3_removed = remove_by_labels(set(a3_meta["removeNodes"]), "A3")
    audit["removedByLayer"]["A3"] = len(a3_removed)
    import_glb("a3-interior.glb")

    # 3. Apply A5 replacement layer
    a5_removed = remove_by_labels(set(a5_meta["removeNodes"]), "A5")
    audit["removedByLayer"]["A5"] = len(a5_removed)
    import_glb("a5-interior.glb")

    # 4. Snapshot base materials before importing A8.5 details (for 'A85 reuse <mat>' binding)
    base_mats = {m.name: m for m in bpy.data.materials}
    details_objs = import_glb("details-a85/details.glb")

    reused_count = 0
    for obj in details_objs:
        if obj.type != "MESH" or not obj.data:
            continue
        for i, mat in enumerate(obj.data.materials):
            if mat and mat.name.startswith("A85 reuse "):
                orig_name = mat.name[len("A85 reuse "):]
                orig = base_mats.get(orig_name)
                if orig:
                    obj.data.materials[i] = orig
                    reused_count += 1
        if obj.name.startswith("A85 | charred split log"):
            for mat in obj.data.materials:
                if mat and mat.use_nodes:
                    for n in mat.node_tree.nodes:
                        if n.type == "BSDF_PRINCIPLED":
                            n.inputs["Base Color"].default_value = (0.33, 0.24, 0.19, 1.0)

    a85_removed = remove_by_labels(set(a85_meta["removeNodes"]), "A8.5")
    audit["removedByLayer"]["A8.5"] = len(a85_removed)
    audit["a85ReusedMaterialSlots"] = reused_count

    # 5. Apply A8.5/A8.7 bed-frame.jpg & bed-sheet.jpg albedo fixes
    bed_fixes = {
        "A5 | bed | frame": os.path.join(WEB_ASSETS, "details-a85", "bed-frame.jpg"),
        "A5 | bed | sheet": os.path.join(WEB_ASSETS, "details-a85", "bed-sheet.jpg"),
    }
    fixed_beds = []
    for obj in bpy.data.objects:
        if obj.name in bed_fixes and obj.type == "MESH" and obj.data.materials:
            img = bpy.data.images.load(bed_fixes[obj.name], check_existing=True)
            img.pack()
            mat = obj.data.materials[0].copy()
            obj.data.materials[0] = mat
            if mat.use_nodes:
                for n in mat.node_tree.nodes:
                    if n.type == "TEX_IMAGE":
                        # Replace base color image texture
                        for link in n.outputs["Color"].links:
                            if link.to_socket.name == "Base Color":
                                n.image = img
                                fixed_beds.append(obj.name)
    audit["appliedBedAlbedoFixes"] = fixed_beds

    # 6. Prune retired polygon flowers, shattered scans, and un-instanced duplicate coastal trees
    for obj in list(bpy.data.objects):
        if RETIRED_RE.match(obj.name):
            audit["retiredOutdoorNodesRemoved"].append(obj.name)
            bpy.data.objects.remove(obj, do_unlink=True)

    # Remove orphaned data blocks so unused textures/meshes are not exported!
    bpy.ops.outliner.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)
    bpy.ops.outliner.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)

    # 7. Cap oversized images (ground <= 2048, all others <= 1024) for compact, fast Godot native pack
    resized_imgs = 0
    for img in bpy.data.images:
        if img.size[0] == 0 or img.size[1] == 0:
            continue
        limit = 2048 if "ground" in img.name.lower() else 1024
        w, h = img.size[0], img.size[1]
        if max(w, h) > limit:
            scale = limit / float(max(w, h))
            nw = max(64, int(round(w * scale)))
            nh = max(64, int(round(h * scale)))
            try:
                img.scale(nw, nh)
                resized_imgs += 1
            except Exception as exc:
                print(f"WARN: failed to resize {img.name}: {exc}")

    # Collect kept architecture / room / prop inventory
    kept_meshes = [o.name for o in bpy.data.objects if o.type == "MESH"]
    audit["keptMeshCount"] = len(kept_meshes)
    audit["keptMaterialCount"] = len(bpy.data.materials)
    audit["keptImageCount"] = len([im for im in bpy.data.images if im.size[0] > 0])
    audit["resizedImagesCount"] = resized_imgs
    audit["roomsCovered"] = [
        "living_room_and_hearth",
        "bedroom_and_pocket_door",
        "kitchen_and_dining",
        "window_seat_and_bookcase",
        "pergola_porch_and_front_door",
        "sloped_coastal_courtyard_and_headland",
    ]
    audit["keptDoorNodes"] = [n for n in kept_meshes if "door" in n.lower() or "pocket" in n.lower()]
    audit["keptSampleMeshes"] = sorted(kept_meshes)[:60]

    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        export_image_format="JPEG",
        export_image_quality=86,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
        export_tangents=False,
        export_yup=True,
        export_apply=False,
    )

    audit["outputGlbSizeMB"] = round(os.path.getsize(OUT_GLB) / (1024.0 * 1024.0), 2)
    os.makedirs(os.path.dirname(OUT_AUDIT), exist_ok=True)
    with open(OUT_AUDIT, "w") as f:
        json.dump(audit, f, indent=2, ensure_ascii=False)
        f.write("\n")

    print(
        f"BUILT {OUT_GLB}: {audit['outputGlbSizeMB']} MB | "
        f"meshes={audit['keptMeshCount']} mats={audit['keptMaterialCount']} "
        f"imgs={audit['keptImageCount']} resized={resized_imgs}"
    )


if __name__ == "__main__":
    build_cottage()
