"""Build 4 production-candidate coastal luminaire assets into web/assets/rc2/luminaires.glb.

Reproducible Blender 5.3 procedural source script (MIT / project-owned).
Units: meters, +Y up in glTF (Blender Z up -> glTF Y up automatically via export_yup=True).
Origin: floor-centre (resting cleanly at Y=0).
Assets produced:
  1. shared_coastal_table_lamp   (glazed ceramic base + brass stem + warm linen drum shade + bulb)
  2. shared_coastal_floor_lamp   (oak/brass standing lamp + wide tapered linen shade + bulb)
  3. shared_coastal_flashlight   (anodized sea-green aluminum + brass bezel + lens/reflector, pointing +Z)
  4. shared_coastal_candlestick  (glazed stoneware dish with handle + beeswax pillar + glowing wick)
"""
import hashlib
import json
import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / 'web/assets/rc2'
OUT_GLB = OUT_DIR / 'luminaires.glb'
CATALOG_PATH = ROOT / 'web/assets/te01/catalog.json'


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, base_color, roughness=0.5, metallic=0.0, material_class='opaque',
             emission_color=None, emission_strength=0.0, transmission=0.0, ior=1.45, double_sided=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.use_backface_culling = not double_sided
    bs = m.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Base Color'].default_value = (*base_color, 1.0)
    bs.inputs['Roughness'].default_value = roughness
    bs.inputs['Metallic'].default_value = metallic
    if 'IOR' in bs.inputs:
        bs.inputs['IOR'].default_value = ior
    if transmission > 0.0 and 'Transmission Weight' in bs.inputs:
        bs.inputs['Transmission Weight'].default_value = transmission
    if emission_color is not None and 'Emission Color' in bs.inputs:
        bs.inputs['Emission Color'].default_value = (*emission_color, 1.0)
        bs.inputs['Emission Strength'].default_value = emission_strength
    m['materialClass'] = material_class
    return m


def add_lathe(name, profile_rz, segments=32, mat=None, parent=None, double_sided=False):
    """Revolve list of (radius, z) pairs around Blender Z axis."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    rings = []
    for r, z in profile_rz:
        if r <= 1e-5:
            v = bm.verts.new((0.0, 0.0, z))
            rings.append([v])
        else:
            ring = []
            for s in range(segments):
                ang = (2.0 * math.pi * s) / segments
                ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
            rings.append(ring)

    for idx in range(len(rings) - 1):
        a, b = rings[idx], rings[idx + 1]
        if len(a) == 1 and len(b) > 1:
            for s in range(segments):
                bm.faces.new((a[0], b[(s + 1) % segments], b[s]))
        elif len(a) > 1 and len(b) == 1:
            for s in range(segments):
                bm.faces.new((a[s], a[(s + 1) % segments], b[0]))
        elif len(a) > 1 and len(b) > 1:
            for s in range(segments):
                sn = (s + 1) % segments
                bm.faces.new((a[s], a[sn], b[sn], b[s]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    for p in mesh.polygons:
        p.use_smooth = True
    if mat:
        obj.data.materials.append(mat)
        obj['materialClass'] = mat['materialClass']
    if parent:
        obj.parent = parent
    return obj


def add_cylinder(name, radius, depth, loc=(0, 0, 0), rot=(0, 0, 0), segments=24, mat=None, parent=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=segments, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    for p in obj.data.polygons:
        p.use_smooth = True
    if mat:
        obj.data.materials.append(mat)
        obj['materialClass'] = mat['materialClass']
    if parent:
        obj.parent = parent
    return obj


def add_sphere(name, radius, loc=(0, 0, 0), scale=(1, 1, 1), segments=24, rings=16, mat=None, parent=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=radius, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    for p in obj.data.polygons:
        p.use_smooth = True
    if mat:
        obj.data.materials.append(mat)
        obj['materialClass'] = mat['materialClass']
    if parent:
        obj.parent = parent
    return obj


def make_root(asset_id):
    empty = bpy.data.objects.new(asset_id, None)
    empty['assetId'] = asset_id
    bpy.context.scene.collection.objects.link(empty)
    return empty


def build_table_lamp(mats):
    root = make_root('shared_coastal_table_lamp')
    # Glazed coastal stoneware gourd base (height 0.24m)
    base_profile = [
        (0.0, 0.0), (0.068, 0.0), (0.072, 0.012), (0.082, 0.045),
        (0.086, 0.095), (0.078, 0.145), (0.056, 0.195), (0.032, 0.228), (0.028, 0.242), (0.0, 0.242),
    ]
    add_lathe('table_lamp_ceramic_base', base_profile, 36, mats['ceramic_sea'], root)
    # Brushed brass collar, stem, socket & pull chain
    add_cylinder('table_lamp_brass_stem', 0.011, 0.075, loc=(0, 0, 0.275), segments=20, mat=mats['brass'], parent=root)
    add_cylinder('table_lamp_brass_collar', 0.026, 0.014, loc=(0, 0, 0.246), segments=24, mat=mats['brass'], parent=root)
    # Warm opal bulb inside shade (at Z=0.32m -> glTF Y=0.32m)
    add_sphere('table_lamp_bulb', 0.028, loc=(0, 0, 0.325), scale=(1, 1, 1.15), mat=mats['emitter_warm'], parent=root)
    # Translucent linen drum shade (open top & bottom, slightly tapered, with thin rim thickness)
    shade_profile = [
        (0.140, 0.255), (0.142, 0.258), (0.124, 0.448), (0.120, 0.452),
        (0.116, 0.448), (0.135, 0.258), (0.140, 0.255),
    ]
    add_lathe('table_lamp_linen_shade', shade_profile, 40, mats['shade_linen'], root, double_sided=True)
    # Brass harp finial on top
    add_sphere('table_lamp_finial', 0.012, loc=(0, 0, 0.466), mat=mats['brass'], parent=root)
    return root


def build_floor_lamp(mats):
    root = make_root('shared_coastal_floor_lamp')
    # Weighted coastal oak + brass foot base (diameter 0.31m)
    foot_profile = [
        (0.0, 0.0), (0.155, 0.0), (0.155, 0.018), (0.142, 0.028),
        (0.060, 0.036), (0.028, 0.048), (0.024, 0.065), (0.0, 0.065),
    ]
    add_lathe('floor_lamp_oak_foot', foot_profile, 36, mats['oak_warm'], root)
    # Turned oak lower column + brushed brass upper pole
    add_cylinder('floor_lamp_oak_column', 0.019, 0.84, loc=(0, 0, 0.48), segments=24, mat=mats['oak_warm'], parent=root)
    add_cylinder('floor_lamp_brass_joint', 0.023, 0.035, loc=(0, 0, 0.90), segments=24, mat=mats['brass'], parent=root)
    add_cylinder('floor_lamp_brass_pole', 0.012, 0.42, loc=(0, 0, 1.11), segments=20, mat=mats['brass'], parent=root)
    # Warm opal bulb at Z=1.35m (glTF Y=1.35m)
    add_sphere('floor_lamp_bulb', 0.032, loc=(0, 0, 1.355), scale=(1, 1, 1.15), mat=mats['emitter_warm'], parent=root)
    # Wide warm linen drum shade (Z=1.26m..1.53m, Ø 0.40m -> 0.34m)
    shade_profile = [
        (0.200, 1.260), (0.203, 1.264), (0.172, 1.528), (0.168, 1.532),
        (0.164, 1.528), (0.195, 1.264), (0.200, 1.260),
    ]
    add_lathe('floor_lamp_linen_shade', shade_profile, 44, mats['shade_linen'], root, double_sided=True)
    return root


def build_flashlight(mats):
    root = make_root('shared_coastal_flashlight')
    # Resting horizontally on floor/table, pointing along glTF +Z (which is Blender -Y!).
    # Lathe around Z then rotate +90 deg around X so local +Z maps to Blender -Y -> glTF +Z!
    body_profile = [
        (0.0, -0.115), (0.019, -0.115), (0.021, -0.105), (0.021, 0.045),
        (0.025, 0.062), (0.030, 0.085), (0.030, 0.105), (0.024, 0.105), (0.022, 0.088), (0.0, 0.088),
    ]
    body = add_lathe('flashlight_body', body_profile, 28, mats['anodized_teal'], root)
    body.location = (0.0, 0.0, 0.030)
    body.rotation_euler = (math.pi * 0.5, 0.0, 0.0)

    # Brass bezel ring at head
    bezel_profile = [
        (0.024, 0.102), (0.031, 0.102), (0.031, 0.118), (0.025, 0.118), (0.024, 0.102),
    ]
    bezel = add_lathe('flashlight_brass_bezel', bezel_profile, 28, mats['brass'], root)
    bezel.location = (0.0, 0.0, 0.030)
    bezel.rotation_euler = (math.pi * 0.5, 0.0, 0.0)

    # Brass tail switch button
    tail = add_cylinder('flashlight_switch', 0.008, 0.010, loc=(0.0, -0.020, 0.050), segments=16, mat=mats['brass'], parent=root)

    # Glowing warm-white reflector/emitter disk inside bezel (at Blender Y=-0.106, Z=0.030 -> glTF (0, 0.030, +0.106))
    emitter = add_cylinder('flashlight_emitter', 0.023, 0.006, loc=(0.0, -0.106, 0.030), rot=(math.pi * 0.5, 0.0, 0.0), segments=24, mat=mats['emitter_flashlight'], parent=root)

    # Subtle resting rubber collar feet so it sits naturally on table without rolling
    add_cylinder('flashlight_collar_rear', 0.0225, 0.012, loc=(0.0, 0.075, 0.030), rot=(math.pi * 0.5, 0.0, 0.0), segments=20, mat=mats['brass'], parent=root)
    return root


def build_candlestick(mats):
    root = make_root('shared_coastal_candlestick')
    # Glazed stoneware candle saucer dish (Ø 0.136m)
    dish_profile = [
        (0.0, 0.0), (0.050, 0.0), (0.068, 0.014), (0.070, 0.024),
        (0.064, 0.026), (0.056, 0.014), (0.030, 0.012), (0.028, 0.032),
        (0.024, 0.032), (0.022, 0.012), (0.0, 0.012),
    ]
    add_lathe('candlestick_dish', dish_profile, 32, mats['ceramic_terracotta'], root)
    # Small finger ring handle on +X side
    bpy.ops.mesh.primitive_torus_add(major_radius=0.017, minor_radius=0.0045, location=(0.076, 0.0, 0.024), rotation=(math.pi * 0.5, 0.0, 0.0))
    handle = bpy.context.active_object
    handle.name = 'candlestick_handle'
    for p in handle.data.polygons:
        p.use_smooth = True
    handle.data.materials.append(mats['ceramic_terracotta'])
    handle['materialClass'] = 'opaque'
    handle.parent = root

    # Beeswax pillar candle (Z=0.012m..0.175m, Ø 0.046m, slightly cupped melted top)
    wax_profile = [
        (0.0, 0.012), (0.023, 0.012), (0.0235, 0.090), (0.0225, 0.168),
        (0.019, 0.174), (0.011, 0.167), (0.0, 0.165),
    ]
    add_lathe('candlestick_beeswax', wax_profile, 28, mats['beeswax'], root)
    # Dark braided wick
    add_cylinder('candlestick_wick', 0.0014, 0.014, loc=(0, 0, 0.173), segments=8, mat=mats['wick'], parent=root)
    # Warm glowing candle flame bead (teardrop, Z=0.194m -> glTF Y=0.194m; full animated flame kept in A8.8)
    add_sphere('candlestick_flame_bead', 0.0085, loc=(0, 0, 0.194), scale=(0.85, 0.85, 1.95), segments=16, rings=12, mat=mats['emitter_candle'], parent=root)
    return root


def main():
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    clear_scene()

    mats = {
        'ceramic_sea': make_mat('CoastalGlazedCeramic', (0.31, 0.44, 0.43), roughness=0.28, metallic=0.0, material_class='opaque'),
        'ceramic_terracotta': make_mat('CoastalTerracottaDish', (0.56, 0.34, 0.25), roughness=0.34, metallic=0.0, material_class='opaque'),
        'brass': make_mat('BrushedCoastalBrass', (0.76, 0.58, 0.30), roughness=0.30, metallic=0.90, material_class='opaque'),
        'oak_warm': make_mat('TurnedCoastalOak', (0.38, 0.26, 0.16), roughness=0.52, metallic=0.0, material_class='opaque'),
        'anodized_teal': make_mat('MarineAnodizedMetal', (0.10, 0.22, 0.21), roughness=0.36, metallic=0.72, material_class='opaque'),
        'beeswax': make_mat('NaturalBeeswax', (0.86, 0.78, 0.62), roughness=0.44, metallic=0.0, material_class='opaque'),
        'wick': make_mat('CandleWick', (0.06, 0.05, 0.04), roughness=0.90, metallic=0.0, material_class='opaque'),
        'shade_linen': make_mat('WarmLinenLampShade', (0.88, 0.82, 0.72), roughness=0.84, metallic=0.0, material_class='fabric', double_sided=True),
        'emitter_warm': make_mat('WarmOpalBulb', (0.98, 0.94, 0.86), roughness=0.22, metallic=0.0, material_class='emissive', emission_color=(1.0, 0.82, 0.58), emission_strength=1.0),
        'emitter_flashlight': make_mat('FlashlightLED', (0.98, 0.97, 0.92), roughness=0.14, metallic=0.1, material_class='emissive', emission_color=(1.0, 0.95, 0.84), emission_strength=1.4),
        'emitter_candle': make_mat('CandleFlameEmitter', (1.0, 0.84, 0.48), roughness=0.20, metallic=0.0, material_class='emissive', emission_color=(1.0, 0.68, 0.26), emission_strength=2.2),
    }

    roots = [
        build_table_lamp(mats),
        build_floor_lamp(mats),
        build_flashlight(mats),
        build_candlestick(mats),
    ]

    bpy.context.view_layer.update()

    # Measure exact bounding boxes in glTF (+Y up) coordinates
    sizes = {}
    for root in roots:
        pts = []
        for ch in root.children_recursive:
            if ch.type == 'MESH':
                for v in ch.bound_box:
                    w = ch.matrix_world @ Vector(v)
                    # Blender (x, y, z) -> glTF (x, z, -y)
                    pts.append((w.x, w.z, -w.y))
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        zs = [p[2] for p in pts]
        sizes[root['assetId']] = [round(max(xs) - min(xs), 3), round(max(ys) - min(ys), 3), round(max(zs) - min(zs), 3)]

    bpy.ops.export_scene.gltf(
        filepath=str(OUT_GLB),
        export_format='GLB',
        export_yup=True,
        export_extras=True,
        export_materials='EXPORT',
    )

    digest = hashlib.sha256(OUT_GLB.read_bytes()).hexdigest()
    print(f"Exported {OUT_GLB} ({OUT_GLB.stat().st_size} bytes, sha256={digest})")
    print("Measured glTF sizes:", json.dumps(sizes, indent=2))

    # Additively register new luminaires in web/assets/te01/catalog.json without touching existing 21 assets
    catalog = json.loads(CATALOG_PATH.read_text())
    purposes = {
        'shared_coastal_table_lamp': 'Glazed stoneware coastal table lamp with warm linen drum shade',
        'shared_coastal_floor_lamp': 'Turned oak and brushed brass floor lamp with wide linen shade',
        'shared_coastal_flashlight': 'Anodized marine-metal coastal flashlight with directional beam',
        'shared_coastal_candlestick': 'Terracotta dish candlestick with beeswax pillar and wick emitter',
    }
    for aid, sz in sizes.items():
        catalog[aid] = {
            'pack': 'luminaires',
            'purpose': purposes[aid],
            'file': '/assets/rc2/luminaires.glb',
            'sha256': digest,
            'size': sz,
            'revision': 'RC2.1',
            'units': 'm',
            'up': '+Y',
            'origin': 'floor-centre',
            'representation': 'GLB 2.0',
            'source': 'tools/blender/build_rc2_luminaires.py',
            'license': 'Project-original procedural (MIT)',
        }
    CATALOG_PATH.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n')
    print("Updated catalog.json additively with 4 formal luminaires (total entries:", len(catalog), ")")


if __name__ == '__main__':
    main()
