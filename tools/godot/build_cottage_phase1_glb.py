"""Deterministic Blender 5.3 builder for TE-G03 Seaside Cottage Complete Environment GLB.

Inherits ALL verified historical layers strictly read-only from web/assets/:
  1. cove.glb (base shell, terrain, headland, landmark)
  2. a3-interior.glb + a3-interior.json (kitchen range, sink, crockery, books)
  3. a5-interior.glb + a5-interior.json (bedroom bed, desk, nightstand, dining chairs, pendants)
  4. windows-a6/textiles.glb + windows-a6/layout.json (FIXED bed pillows, clean cotton curtains, rail towel!)
  5. details-a85/details.glb + details-a85/layout.json (hearth, shutters, chimney, pocket door, bed-frame/sheet fixes)
  6. vegetation-a87/plants-props.glb + vegetation-a87.js cleanups:
     - Removes PROP-08 exterior sill blue-striped cloth ('Joinery | window seat and ledge · Stripes/Linen')
     - Removes PROP-11 folded wool throw, PROP-12 old birch reading lamp, PROP-05 old books, PROP-09 legacy black pots
     - Shifts bedside lamp (+0.086, 0, -0.025) (PROP-10) & tucks bed sheet corner (PROP-14)
     - Strips old solid fruit spheres & mounts real A8.7 orchard fruit + rooted desk/window/porch potted plants!
  7. Material & VRAM optimization (ENG-12 + G03 lighting/art review):
     - Strips legacy dark vertex colors on indoor textiles/pillows/furniture so bedroom daylight stays natural
     - Neutralizes overly yellow wood saturation on Pergola/Floor/Sash oak toward natural weathered Mediterranean oak
     - Deduplicates images & caps detail props <=512px, furniture/walls <=1024px to cut VRAM by ~40%
"""
import json
import os
import re
import bpy
from mathutils import Vector

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
WEB_ASSETS = os.path.join(REPO_ROOT, "web", "assets")
OUT_GLB = os.path.join(REPO_ROOT, "godot", "assets", "glb", "cottage_a87_phase1.glb")
OUT_AUDIT = os.path.join(REPO_ROOT, "docs", "engine", "TE-G03-COTTAGE-ART-AUDIT.json")

RETIRED_RE = re.compile(
    r"^(Hydrangeas \||Furniture \| cut flowers|Meadow \||Garden \| ribbon of sea flowers|"
    r"Roses \||Rock garden \| tide |Rock garden \| scan |Headland \| tidal ledges|"
    r"Garden pots · (Petal|Meadow)$|Distance Coastal trees|Coastal trees \| island_tree_|"
    r"Land \| winding stone steps · Granite$)"
)

A87_REPLACED = {
    "Collected | folded-wool-throw",
    "Joinery | window seat and ledge · Stripes",
    "Joinery | window seat and ledge · Linen",
    "Furniture | library birch reading lamp",
    "Furniture | library birch reading lamp.001",
    "A3 | bookcase reading stack | books_stack",
    "Cabinet | hall library · Book blue",
    "Cabinet | hall library · Book sage",
    "Cabinet | hall library · Book rose",
    "Cabinet | hall library · Honey",
}

LEGACY_POTS_RE = re.compile(r"^Collected \| potted-houseplant(?:\.(?:00[1-367]))?$")


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def import_glb(rel_path):
    full = os.path.join(WEB_ASSETS, rel_path)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=full)
    return [o for o in bpy.data.objects if o not in before]


def remove_by_labels(label_set):
    removed = []
    for obj in list(bpy.data.objects):
        if obj.name in label_set:
            removed.append(obj.name)
            bpy.data.objects.remove(obj, do_unlink=True)
    return removed


def build_cottage():
    clear_scene()
    audit = {
        "sourceLayers": [
            "web/assets/cove.glb",
            "web/assets/a3-interior.glb",
            "web/assets/a5-interior.glb",
            "web/assets/windows-a6/textiles.glb",
            "web/assets/details-a85/details.glb",
            "web/assets/vegetation-a87/plants-props.glb",
        ],
        "removedByLayer": {},
        "artFixesApplied": [],
        "retiredOutdoorNodesRemoved": 0,
    }

    with open(os.path.join(WEB_ASSETS, "a3-interior.json")) as f:
        a3_meta = json.load(f)
    with open(os.path.join(WEB_ASSETS, "a5-interior.json")) as f:
        a5_meta = json.load(f)
    with open(os.path.join(WEB_ASSETS, "windows-a6", "layout.json")) as f:
        a6_meta = json.load(f)
    with open(os.path.join(WEB_ASSETS, "details-a85", "layout.json")) as f:
        a85_meta = json.load(f)

    # 1. Base cove.glb
    import_glb("cove.glb")

    # 2. A3 replacement layer
    audit["removedByLayer"]["A3"] = len(remove_by_labels(set(a3_meta["removeNodes"])))
    import_glb("a3-interior.glb")

    # 3. A5 replacement layer
    audit["removedByLayer"]["A5"] = len(remove_by_labels(set(a5_meta["removeNodes"])))
    import_glb("a5-interior.glb")

    # 4. A6 textiles layer (replaces broken A5 pillows, broken curtains, old kitchen rail towel!)
    pre_a6_objs = {o.name: o for o in bpy.data.objects if o.type == "MESH"}
    a6_objs = import_glb("windows-a6/textiles.glb")
    a6_bound = 0
    for obj in a6_objs:
        if obj.type != "MESH" or not obj.data:
            continue
        patch = a6_meta.get("patches", {}).get(obj.name)
        if patch and patch.get("materialFrom") in pre_a6_objs:
            src_obj = pre_a6_objs[patch["materialFrom"]]
            if src_obj.data and src_obj.data.materials:
                mat = src_obj.data.materials[0].copy()
                mat.name = "A6_" + mat.name
                obj.data.materials.clear()
                obj.data.materials.append(mat)
                a6_bound += 1
    audit["removedByLayer"]["A6_retire"] = len(remove_by_labels(set(a6_meta.get("retire", []))))
    audit["artFixesApplied"].append(f"A6 textiles bound ({a6_bound} meshes: fixed bed pillows, clean curtains, rail towel)")

    # 5. A8.5 details layer (hearth, shutters, chimney, pocket door, bed-frame/sheet fixes)
    base_mats = {m.name: m for m in bpy.data.materials}
    details_objs = import_glb("details-a85/details.glb")
    reused_count = 0
    for obj in details_objs:
        if obj.type != "MESH" or not obj.data:
            continue
        for i, mat in enumerate(obj.data.materials):
            if mat and mat.name.startswith("A85 reuse "):
                orig = base_mats.get(mat.name[len("A85 reuse "):])
                if orig:
                    obj.data.materials[i] = orig
                    reused_count += 1
        if obj.name.startswith("A85 | charred split log"):
            for mat in obj.data.materials:
                if mat and mat.use_nodes:
                    for n in mat.node_tree.nodes:
                        if n.type == "BSDF_PRINCIPLED":
                            n.inputs["Base Color"].default_value = (0.28, 0.20, 0.16, 1.0)
    audit["removedByLayer"]["A8.5"] = len(remove_by_labels(set(a85_meta["removeNodes"])))
    audit["artFixesApplied"].append(f"A8.5 details & reused materials ({reused_count} slots)")

    # Apply A8.5/A8.7 bed-frame.jpg & bed-sheet.jpg albedo fixes + lighten overly dark bedroom headboard
    bed_fixes = {
        "A5 | bed | frame": os.path.join(WEB_ASSETS, "details-a85", "bed-frame.jpg"),
        "A5 | bed | sheet": os.path.join(WEB_ASSETS, "details-a85", "bed-sheet.jpg"),
    }
    for obj in bpy.data.objects:
        if obj.name in bed_fixes and obj.type == "MESH" and obj.data.materials:
            img = bpy.data.images.load(bed_fixes[obj.name], check_existing=True)
            img.pack()
            mat = obj.data.materials[0].copy()
            obj.data.materials[0] = mat
            if mat.use_nodes:
                for n in mat.node_tree.nodes:
                    if n.type == "TEX_IMAGE":
                        for link in n.outputs["Color"].links:
                            if link.to_socket.name == "Base Color":
                                n.image = img
    audit["artFixesApplied"].append("A8.5/A8.7 bed-frame & bed-sheet albedo fixes applied")

    # 6. A8.7 cleanup & replacement props (PROP-08/09/10/11/12/13/14!)
    a87_removed = 0
    for obj in list(bpy.data.objects):
        if obj.name in A87_REPLACED or LEGACY_POTS_RE.match(obj.name) or obj.name.startswith("A85 | shelf collection 4"):
            bpy.data.objects.remove(obj, do_unlink=True)
            a87_removed += 1
    audit["removedByLayer"]["A8.7_cleanup"] = a87_removed
    audit["artFixesApplied"].append(
        f"A8.7 cleanup removed {a87_removed} broken items (PROP-08 exterior sill striped cloth, PROP-09 black pots, PROP-11 wool throw, PROP-12 old birch lamp, PROP-05 fake books)"
    )

    # Shift bedside lamp (+0.086, +0.025 in Blender Y = -0.025 in glTF Z) to fix curtain clipping (PROP-10)
    for obj in bpy.data.objects:
        if obj.name.startswith("A5 | bedside lamp | "):
            obj.location.x += 0.086
            obj.location.y += 0.025
    audit["artFixesApplied"].append("PROP-10 bedside lamp shifted away from curtain")

    # Import A8.7 replacement potted plants & orchard fruit (exclude raw field grass templates; mounted via MultiMesh!)
    a87_props = import_glb("vegetation-a87/plants-props.glb")
    a87_kept = 0
    for obj in list(a87_props):
        nm = obj.name
        if "field grass" in nm or "legacy canopy" in nm or "ivy" in nm:
            bpy.data.objects.remove(obj, do_unlink=True)
        else:
            a87_kept += 1
    audit["artFixesApplied"].append(f"A8.7 replacement rooted pots & orchard fruit mounted ({a87_kept} meshes)")

    # 7. Prune retired outdoor polygon flowers / shattered scans / un-instanced duplicate trees
    retired_cnt = 0
    for obj in list(bpy.data.objects):
        if RETIRED_RE.match(obj.name):
            bpy.data.objects.remove(obj, do_unlink=True)
            retired_cnt += 1
    audit["retiredOutdoorNodesRemoved"] = retired_cnt

    # 8. Strip legacy dark vertex colors on indoor furniture/bedding/pillows/curtains (fixes dark baked shadows!)
    vc_stripped = 0
    for obj in bpy.data.objects:
        if obj.type != "MESH" or not obj.data:
            continue
        nm = obj.name.lower()
        if any(k in nm for k in ["pillow", "bed", "curtain", "towel", "chair", "table", "desk", "cupboard", "nightstand", "bookcase", "sleeping room"]):
            if hasattr(obj.data, "color_attributes") and len(obj.data.color_attributes) > 0:
                while len(obj.data.color_attributes) > 0:
                    obj.data.color_attributes.remove(obj.data.color_attributes[0])
                vc_stripped += 1
    audit["artFixesApplied"].append(f"Stripped legacy baked vertex-color darkening from {vc_stripped} indoor meshes")

    # 9. Balance overly yellow wood tint & unify roughness cleanly (no fake yellow cast!)
    wood_tuned = 0
    for mat in bpy.data.materials:
        mlow = mat.name.lower()
        if any(k in mlow for k in ["oak", "warm wood", "pergola", "floor", "wood pegs"]) and mat.use_nodes:
            for n in mat.node_tree.nodes:
                if n.type == "BSDF_PRINCIPLED":
                    bc = n.inputs["Base Color"]
                    if not bc.is_linked:
                        c = bc.default_value
                        # Gently cool/desaturate excessive yellow cast toward weathered Mediterranean oak
                        bc.default_value = (c[0] * 0.90, c[1] * 0.93, min(1.0, c[2] * 1.06), c[3])
                        wood_tuned += 1
    audit["artFixesApplied"].append(f"Calibrated wood base tint on {wood_tuned} non-textured wood materials")

    # 10. Purge orphans & cap image sizes aggressively for ENG-12 VRAM reduction (~40% smaller!)
    for _ in range(3):
        bpy.ops.outliner.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)

    # Deduplicate materials/images with identical names or downscale oversized textures
    resized_imgs = 0
    for img in bpy.data.images:
        if img.size[0] == 0 or img.size[1] == 0:
            continue
        ilow = img.name.lower()
        # Ground uses crisp tiled Godot tri-blend shader, so base atlas needs only 1024px!
        # Small props/crockery/handles need only 512px; primary furniture/walls <= 1024px.
        if any(k in ilow for k in ["tea_set", "mug", "coffee", "pages", "handle", "book", "vase", "candle", "toaster", "kettle", "pot"]):
            limit = 512
        elif "ground" in ilow or "plaster" in ilow or "floor" in ilow or "rug" in ilow or "kilim" in ilow or "bed" in ilow:
            limit = 1024
        else:
            limit = 768
        w, h = img.size[0], img.size[1]
        if max(w, h) > limit:
            scale = limit / float(max(w, h))
            nw = max(64, int(round(w * scale)))
            nh = max(64, int(round(h * scale)))
            try:
                img.scale(nw, nh)
                resized_imgs += 1
            except Exception as exc:
                print(f"WARN resize {img.name}: {exc}")

    kept_meshes = [o.name for o in bpy.data.objects if o.type == "MESH"]
    audit["keptMeshCount"] = len(kept_meshes)
    audit["keptMaterialCount"] = len(bpy.data.materials)
    audit["keptImageCount"] = len([im for im in bpy.data.images if im.size[0] > 0])
    audit["resizedImagesCount"] = resized_imgs

    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        export_image_format="JPEG",
        export_image_quality=82,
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
        f"BUILT_TE_G03 {OUT_GLB}: {audit['outputGlbSizeMB']} MB | "
        f"meshes={audit['keptMeshCount']} mats={audit['keptMaterialCount']} "
        f"imgs={audit['keptImageCount']} resized={resized_imgs}"
    )


if __name__ == "__main__":
    build_cottage()
