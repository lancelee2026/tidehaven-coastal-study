#!/usr/bin/env python3
"""
SEA-ART-A02 · Deterministic CC0-1.0 Blender 5.3 Asset Builder.
Builds two compact, high-craft GLB packs for Tidehaven:
  1. godot/assets/town/coast_assets_a02_cc0.glb
     - CoastMarramGrass_Tall   (3D curved V-section coastal marram grass clump)
     - CoastFescue_Tuft        (fine pillowy coastal fescue tussock)
     - CoastRosemaryScrub      (woody branching Mediterranean coastal scrub)
     - CoastSeaThrift          (organic grass cushion + subtle coastal blossoms)
     - CoastLimestone_OutcropA (stratified weathered limestone coastal outcrop)
     - CoastLimestone_OutcropB (broad stepped coastal rock ledge)
     - CoastCobble_Cluster     (5 nested sea-rounded tidal cobbles)
     - CoastDriftwood_Log      (weathered sun-bleached coastal driftwood)
  2. godot/assets/reef/reef_assets_a02_cc0.glb
     - Seagrass_CoreTall       (botanical Zostera/Posidonia V-section eelgrass + basal rhizome sheath)
     - Seagrass_MidCluster     (mid-meadow dense arched seagrass cluster)
     - Seagrass_EdgeShoots     (delicate tapering edge seagrass shoots)
     - Kelp_OceanFrond         (graceful ruffled marine Laminaria kelp ribbons + holdfast)
     - BrainCoral_DomeA        (sculpted organic lobed Diploria/Goniastrea brain coral head)
     - BrainCoral_DomeB        (broad low boulder brain coral dome)
     - PlateCoral_Shelf        (tiered calcareous Montipora/Turbinaria plate coral colony)
     - ReefStratified_Ledge    (weathered porous marine limestone shelf rock)

License: CC0-1.0 (100% original procedural/sculpted geometry generated via Blender Python API).
Usage:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/blender/build_sea_art_a02_assets.py
"""

import math
import os
import random
import bpy
import bmesh
from mathutils import Vector, Matrix, noise


REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TOWN_GLB = os.path.join(REPO_ROOT, "godot", "assets", "town", "coast_assets_a02_cc0.glb")
REEF_GLB = os.path.join(REPO_ROOT, "godot", "assets", "reef", "reef_assets_a02_cc0.glb")


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_smooth(mesh):
    for poly in mesh.polygons:
        poly.use_smooth = True


def make_vc_material(name, roughness=0.78, metallic=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    attr = nt.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Col"
    nt.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def make_simple_material(name, color=(0.5, 0.5, 0.5, 1.0), roughness=0.88):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def add_v_blade(bm, col_layer, uv_layer, base_pos, dir_xy, height, base_w, arch, twist, segs,
                v_depth, root_col, mid_col, tip_col, droop=0.0, ribbon_wave=0.0, phase=0.0):
    """Adds a 3-vertex-wide curved V-profile botanical blade (smooth normal roll, zero flat card look)."""
    d = Vector((dir_xy[0], dir_xy[1], 0.0)).normalized()
    side = Vector((-d.y, d.x, 0.0))
    rings = []
    for s in range(segs + 1):
        t = s / float(segs)
        # Taper gently near tip with realistic grass/eelgrass silhouette
        if t < 0.12:
            w = base_w * (0.76 + 0.24 * (t / 0.12))
        else:
            w = base_w * (1.0 - pow((t - 0.12) / 0.88, 1.65) * 0.90)
        # Arch outward + optional gentle drooping tip
        reach = arch * (t * t) + droop * pow(max(0.0, t - 0.45) / 0.55, 2.2)
        z = height * t - droop * 0.35 * pow(max(0.0, t - 0.55) / 0.45, 2.4)
        # Twist & optional sinusoidal edge ripple (for marine kelp)
        ang = twist * t
        s_vec = (side * math.cos(ang) + d * math.sin(ang)).normalized()
        n_vec = (d * math.cos(ang) - side * math.sin(ang)).normalized()
        center = Vector(base_pos) + d * reach + Vector((0.0, 0.0, z))
        # V-fold depth gives crisp natural midrib highlight and organic 3D volume
        fold = v_depth * (1.0 - t * 0.72)
        ripple_l = math.sin(t * 14.0 + phase) * ribbon_wave * math.sin(t * math.pi)
        ripple_r = math.sin(t * 14.0 + phase + 2.1) * ribbon_wave * math.sin(t * math.pi)

        p_l = center - s_vec * w + n_vec * (fold + ripple_l)
        p_m = center - n_vec * (fold * 0.55)
        p_r = center + s_vec * w + n_vec * (fold + ripple_r)

        v_l = bm.verts.new(p_l)
        v_m = bm.verts.new(p_m)
        v_r = bm.verts.new(p_r)

        # Interpolate vertex color smoothly (root -> mid -> tip)
        if t < 0.42:
            k = t / 0.42
            c = [root_col[i] * (1.0 - k) + mid_col[i] * k for i in range(4)]
        else:
            k = (t - 0.42) / 0.58
            c = [mid_col[i] * (1.0 - k) + tip_col[i] * k for i in range(4)]
        # Darken center crease slightly for organic midrib shading
        c_mid = [c[0] * 0.90, c[1] * 0.92, c[2] * 0.88, c[3]]
        rings.append((v_l, v_m, v_r, t, c, c_mid))

    for s in range(segs):
        l0, m0, r0, t0, c0, cm0 = rings[s]
        l1, m1, r1, t1, c1, cm1 = rings[s + 1]
        quads = [
            ((l0, m0, m1, l1), (0.0, 0.5, 0.5, 0.0), (t0, t0, t1, t1), (c0, cm0, cm1, c1)),
            ((m0, r0, r1, m1), (0.5, 1.0, 1.0, 0.5), (t0, t0, t1, t1), (cm0, c0, c1, cm1)),
        ]
        for verts, us, vs, cols in quads:
            try:
                f = bm.faces.new(verts)
                for idx, loop in enumerate(f.loops):
                    loop[uv_layer].uv = (us[idx], vs[idx])
                    loop[col_layer] = cols[idx]
            except ValueError:
                pass


def add_basal_sheath_mound(bm, col_layer, uv_layer, radius_xy, height_z, base_z, col_bot, col_top, segs=8):
    """Adds a grounded basal rhizome/sheath crown so grass & seagrass never look like floating bare sticks."""
    ring_bot = []
    ring_mid = []
    for i in range(segs):
        a = (i / float(segs)) * math.tau
        wob = 0.85 + 0.30 * math.sin(a * 3.0 + 0.7)
        r = radius_xy * wob
        ring_bot.append(bm.verts.new((math.cos(a) * r, math.sin(a) * r, base_z)))
        ring_mid.append(bm.verts.new((math.cos(a) * r * 0.62, math.sin(a) * r * 0.62, base_z + height_z * 0.65)))
    top_v = bm.verts.new((0.0, 0.0, base_z + height_z))

    for i in range(segs):
        j = (i + 1) % segs
        try:
            f1 = bm.faces.new((ring_bot[i], ring_bot[j], ring_mid[j], ring_mid[i]))
            for idx, lp in enumerate(f1.loops):
                lp[uv_layer].uv = (i / float(segs), 0.0 if idx < 2 else 0.08)
                lp[col_layer] = col_bot if idx < 2 else col_top
            f2 = bm.faces.new((ring_mid[i], ring_mid[j], top_v))
            for idx, lp in enumerate(f2.loops):
                lp[uv_layer].uv = (0.5, 0.08 if idx < 2 else 0.12)
                lp[col_layer] = col_top
        except ValueError:
            pass


def build_coast_grass_object(name, seed, blade_count, h_range, w_range, arch_range, spread_r,
                             root_c, mid_c, tip_c, aged_tip_c, mat, segs=5):
    rng = random.Random(seed)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    col_layer = bm.loops.layers.color.new("Col")

    # Subtle dark earthy root crown anchoring the tuft cleanly into soil/sand
    add_basal_sheath_mound(bm, col_layer, uv_layer, spread_r * 1.05, 0.045, -0.025,
                           (root_c[0] * 0.72, root_c[1] * 0.70, root_c[2] * 0.65, 1.0),
                           (root_c[0] * 0.92, root_c[1] * 0.90, root_c[2] * 0.85, 1.0), segs=7)

    for i in range(blade_count):
        ang = (i / float(blade_count)) * math.tau + rng.uniform(-0.24, 0.24)
        rad = spread_r * math.sqrt(rng.uniform(0.05, 1.0))
        bx = math.cos(ang) * rad
        by = math.sin(ang) * rad
        h = rng.uniform(*h_range)
        w = rng.uniform(*w_range)
        arch = rng.uniform(*arch_range) * (0.75 + 0.5 * (rad / max(spread_r, 0.01)))
        twist = rng.uniform(-0.55, 0.55)
        droop = rng.uniform(0.03, 0.14) * h
        aged = rng.random() < 0.34
        # Per-blade organic hue variation (warm sun-dried straw vs lush coastal sage-olive)
        v_mul = rng.uniform(0.86, 1.14)
        rc = (root_c[0] * v_mul, root_c[1] * v_mul, root_c[2] * v_mul, 1.0)
        mc = (mid_c[0] * v_mul, mid_c[1] * v_mul, mid_c[2] * v_mul, 1.0)
        tc_base = aged_tip_c if aged else tip_c
        tc = (tc_base[0] * v_mul, tc_base[1] * v_mul, tc_base[2] * v_mul, 1.0)
        add_v_blade(bm, col_layer, uv_layer, (bx, by, -0.015), (math.cos(ang), math.sin(ang)),
                    h, w, arch, twist, segs, w * 0.42, rc, mc, tc, droop=droop)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    set_smooth(mesh)
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def build_rosemary_scrub(name, seed, mat):
    """Organic 3D woody Mediterranean coastal scrub (branching stems + dense dusty sage-olive foliage rosettes)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    col_layer = bm.loops.layers.color.new("Col")

    bark_bot = (0.16, 0.12, 0.09, 1.0)
    bark_top = (0.28, 0.22, 0.16, 1.0)

    # 5 organic twisted woody branches
    branch_tips = []
    for b in range(6):
        ang = (b / 6.0) * math.tau + rng.uniform(-0.3, 0.3)
        h = rng.uniform(0.28, 0.48)
        lean = rng.uniform(0.14, 0.34)
        p0 = Vector((math.cos(ang) * 0.04, math.sin(ang) * 0.04, -0.03))
        p1 = Vector((math.cos(ang) * (lean * 0.55), math.sin(ang) * (lean * 0.55), h * 0.52))
        p2 = Vector((math.cos(ang + 0.2) * lean, math.sin(ang + 0.2) * lean, h))
        branch_tips.append((p1, 0.18))
        branch_tips.append((p2, 0.22))
        # Build tapered 5-sided stem
        for s_idx, (pa, pb, ra, rb) in enumerate([(p0, p1, 0.026, 0.018), (p1, p2, 0.018, 0.010)]):
            dv = (pb - pa).normalized()
            ref = Vector((1, 0, 0)) if abs(dv.x) < 0.8 else Vector((0, 1, 0))
            u_ax = dv.cross(ref).normalized()
            v_ax = dv.cross(u_ax).normalized()
            r0, r1 = [], []
            for k in range(5):
                ca = math.cos(k * math.tau / 5.0)
                sa = math.sin(k * math.tau / 5.0)
                r0.append(bm.verts.new(pa + (u_ax * ca + v_ax * sa) * ra))
                r1.append(bm.verts.new(pb + (u_ax * ca + v_ax * sa) * rb))
            for k in range(5):
                kn = (k + 1) % 5
                f = bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
                for idx, lp in enumerate(f.loops):
                    lp[uv_layer].uv = (k / 5.0, 0.0 if idx < 2 else 0.5)
                    lp[col_layer] = bark_bot if (s_idx == 0 and idx < 2) else bark_top

    # Dense organic 3D foliage tufts clustered around each branch node (real 3D leaf sprigs!)
    for center, rad in branch_tips:
        sprigs = 14
        for s in range(sprigs):
            az = rng.uniform(0.0, math.tau)
            el = rng.uniform(-0.18, 0.85)
            d = Vector((math.cos(az) * math.cos(el), math.sin(az) * math.cos(el), math.sin(el))).normalized()
            off = d * rng.uniform(0.02, rad * 0.65)
            leaf_len = rng.uniform(0.11, 0.19)
            leaf_w = rng.uniform(0.026, 0.044)
            # Dusty Mediterranean rosemary/sage olive-green palette (NO blue!)
            shade = rng.uniform(0.80, 1.15)
            c_base = (0.14 * shade, 0.21 * shade, 0.11 * shade, 1.0)
            c_tip = (0.28 * shade, 0.36 * shade, 0.20 * shade, 1.0)
            # 3D folded diamond sprig (2 tris bent along spine)
            side = d.cross(Vector((0, 0, 1)))
            if side.length < 0.01:
                side = Vector((1, 0, 0))
            side.normalize()
            up_n = side.cross(d).normalized()
            p_base = center + off
            p_mid_c = p_base + d * (leaf_len * 0.52) - up_n * 0.012
            p_mid_l = p_base + d * (leaf_len * 0.48) - side * leaf_w + up_n * 0.014
            p_mid_r = p_base + d * (leaf_len * 0.48) + side * leaf_w + up_n * 0.014
            p_tip = p_base + d * leaf_len + up_n * 0.008
            vb = bm.verts.new(p_base)
            vmc = bm.verts.new(p_mid_c)
            vml = bm.verts.new(p_mid_l)
            vmr = bm.verts.new(p_mid_r)
            vt = bm.verts.new(p_tip)
            for tri, cols, v_uvs in [
                ((vb, vml, vmc), (c_base, c_tip, c_base), ((0.5, 0.0), (0.0, 0.5), (0.5, 0.5))),
                ((vb, vmc, vmr), (c_base, c_base, c_tip), ((0.5, 0.0), (0.5, 0.5), (1.0, 0.5))),
                ((vml, vt, vmc), (c_tip, c_tip, c_base), ((0.0, 0.5), (0.5, 1.0), (0.5, 0.5))),
                ((vmc, vt, vmr), (c_base, c_tip, c_tip), ((0.5, 0.5), (0.5, 1.0), (1.0, 0.5))),
            ]:
                try:
                    f = bm.faces.new(tri)
                    for idx, lp in enumerate(f.loops):
                        lp[uv_layer].uv = v_uvs[idx]
                        lp[col_layer] = cols[idx]
                except ValueError:
                    pass

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    set_smooth(mesh)
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def build_sea_thrift(name, seed, mat):
    """Organic coastal Armeria maritima (sea thrift): compact green cushion + slender stems + warm dusty-cream/rose blooms."""
    rng = random.Random(seed)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    col_layer = bm.loops.layers.color.new("Col")

    # Compact grass cushion
    for i in range(16):
        ang = (i / 16.0) * math.tau + rng.uniform(-0.2, 0.2)
        rad = rng.uniform(0.02, 0.14)
        add_v_blade(bm, col_layer, uv_layer, (math.cos(ang) * rad, math.sin(ang) * rad, -0.015),
                    (math.cos(ang), math.sin(ang)), rng.uniform(0.14, 0.24), 0.014, rng.uniform(0.06, 0.12),
                    rng.uniform(-0.3, 0.3), 4, 0.006,
                    (0.11, 0.18, 0.08, 1.0), (0.20, 0.30, 0.13, 1.0), (0.31, 0.38, 0.18, 1.0))

    # 7 flowering stems topped with warm dusty-rose / cream coastal flower heads
    for s in range(7):
        ang = (s / 7.0) * math.tau + rng.uniform(-0.35, 0.35)
        rad = rng.uniform(0.03, 0.11)
        h = rng.uniform(0.24, 0.38)
        lean = rng.uniform(0.05, 0.13)
        bx, by = math.cos(ang) * rad, math.sin(ang) * rad
        tx, ty = bx + math.cos(ang) * lean, by + math.sin(ang) * lean
        # Stem (thin 2-segment V-blade)
        add_v_blade(bm, col_layer, uv_layer, (bx, by, -0.01), (math.cos(ang), math.sin(ang)),
                    h, 0.006, lean, 0.0, 3, 0.003,
                    (0.14, 0.22, 0.10, 1.0), (0.22, 0.30, 0.14, 1.0), (0.28, 0.34, 0.16, 1.0))
        # Flower head (compact faceted icosphere bud in warm dusty rose / coastal cream)
        bud_c = (0.86, 0.62, 0.68, 1.0) if (s % 2 == 0) else (0.94, 0.88, 0.72, 1.0)
        res = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=rng.uniform(0.026, 0.036),
                                         matrix=Matrix.Translation((tx, ty, h + 0.015)))
        for v in res["verts"]:
            for f in v.link_faces:
                for lp in f.loops:
                    lp[uv_layer].uv = (0.5, 0.95)
                    lp[col_layer] = bud_c

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    set_smooth(mesh)
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def build_stratified_rock(name, seed, scale_xyz, strata_freq, strata_amp, crag_amp, flat_bottom, mat, subdivs=3):
    """Weathered stratified coastal/marine limestone rock with horizontal bedding planes & crisp bevels."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdivs, radius=1.0)
    off = Vector((seed * 7.31, seed * 3.17, seed * 5.43))

    for v in bm.verts:
        p = v.co.copy()
        # Base asymmetric rock silhouette
        n1 = noise.noise(p * 1.15 + off)
        n2 = noise.noise(p * 2.45 + off * 1.7)
        n3 = noise.noise(p * 5.20 + off * 2.3)
        # Stratified sedimentary limestone ledges (terraced stepped bands in Z)
        strata_phase = p.z * strata_freq + n1 * 1.8
        strata = (math.sin(strata_phase) + 0.35 * math.sin(strata_phase * 2.0 + 0.6)) * strata_amp
        # Directional erosion bevel
        disp = 1.0 + n1 * crag_amp + n2 * (crag_amp * 0.45) + n3 * (crag_amp * 0.16) + strata
        p.x *= scale_xyz[0] * disp
        p.y *= scale_xyz[1] * disp
        p.z *= scale_xyz[2] * (0.94 + n1 * 0.22 + strata * 0.55)
        # Flatten & widen lower skirt so rock seats deeply with ZERO floating undersides
        if flat_bottom and p.z < -scale_xyz[2] * 0.32:
            p.z = -scale_xyz[2] * 0.32 + (p.z + scale_xyz[2] * 0.32) * 0.18
            p.x *= 1.08
            p.y *= 1.08
        v.co = p

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    uv_layer = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        n = f.normal
        for lp in f.loops:
            co = lp.vert.co
            if abs(n.z) >= abs(n.x) and abs(n.z) >= abs(n.y):
                lp[uv_layer].uv = (co.x * 0.45, co.y * 0.45)
            elif abs(n.x) >= abs(n.y):
                lp[uv_layer].uv = (co.y * 0.45, co.z * 0.45)
            else:
                lp[uv_layer].uv = (co.x * 0.45, co.z * 0.45)

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    set_smooth(mesh)
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def build_cobble_cluster(name, seed, mat):
    """5 nested sea-rounded coastal tidal cobbles with varied ellipses & grounded flat bases."""
    rng = random.Random(seed)
    bm = bmesh.new()
    specs = [
        ((0.0, 0.0, 0.02), (0.34, 0.26, 0.16), 0.2),
        ((0.36, 0.16, 0.01), (0.24, 0.19, 0.12), 1.4),
        ((-0.30, 0.22, 0.01), (0.22, 0.16, 0.11), 2.5),
        ((0.12, -0.30, 0.00), (0.20, 0.15, 0.10), 0.9),
        ((-0.24, -0.22, 0.00), (0.16, 0.13, 0.09), 3.1),
    ]
    for idx, (pos, sc, yaw) in enumerate(specs):
        res = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
        rot = Matrix.Rotation(yaw, 4, 'Z')
        off = Vector((seed + idx * 4.1, idx * 2.7, 1.3))
        for v in res["verts"]:
            p = v.co.copy()
            d = 1.0 + 0.14 * noise.noise(p * 1.8 + off)
            p.x *= sc[0] * d
            p.y *= sc[1] * d
            p.z *= sc[2] * d
            if p.z < -sc[2] * 0.4:
                p.z = -sc[2] * 0.4
            v.co = (rot @ p) + Vector(pos)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    uv_layer = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        for lp in f.loops:
            lp[uv_layer].uv = (lp.vert.co.x * 0.9, lp.vert.co.y * 0.9)

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    set_smooth(mesh)
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def build_driftwood_log(name, seed, mat):
    """Weathered sun-bleached coastal driftwood timber with organic curve & root flare."""
    bm = bmesh.new()
    segs = 14
    rings_n = 10
    rings = []
    for s in range(segs + 1):
        t = s / float(segs)
        x = (t - 0.5) * 2.15
        y = math.sin(t * 3.4) * 0.14 + 0.06 * math.cos(t * 7.0)
        z = 0.08 + math.sin(t * math.pi) * 0.04
        # Taper from root flare to weathered tip
        r_base = 0.13 * (1.28 - 0.65 * t) + 0.025 * math.exp(-((t - 0.35) * 9.0) ** 2)
        ring = []
        for k in range(rings_n):
            a = (k / float(rings_n)) * math.tau
            flute = 1.0 + 0.16 * math.sin(a * 3.0 + t * 4.0) + 0.09 * math.cos(a * 5.0 - t * 6.0)
            rr = r_base * flute
            # Taper caps at both ends
            if s == 0 or s == segs:
                rr *= 0.25
            ring.append(bm.verts.new((x, y + math.cos(a) * rr, z + math.sin(a) * rr * 0.85)))
        rings.append((ring, t))

    uv_layer = bm.loops.layers.uv.new("UVMap")
    for s in range(segs):
        r0, t0 = rings[s]
        r1, t1 = rings[s + 1]
        for k in range(rings_n):
            kn = (k + 1) % rings_n
            f = bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
            u0, u1 = k / float(rings_n), (k + 1) / float(rings_n)
            for idx, lp in enumerate(f.loops):
                lp[uv_layer].uv = (u0 if idx in (0, 3) else u1, t0 * 2.5 if idx < 2 else t1 * 2.5)

    # Cap ends
    bm.faces.new(list(reversed(rings[0][0])))
    bm.faces.new(rings[-1][0])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    set_smooth(mesh)
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def build_seagrass_clump(name, seed, blade_count, h_range, w_range, arch_range, spread_r, lean_dir, mat, segs=7):
    """
    Botanical coastal Zostera/Posidonia seagrass clump:
    - Grounded basal rhizome/sheath tuft (eliminates disconnected floating stems!)
    - 3-vertex curved V-section ribbon blades with natural current-swept lean & arch
    - Vertex color encodes: R = blade age/warmth (0.2..0.95), G = root-to-tip height & AO, B = sheath/midrib
    """
    rng = random.Random(seed)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    col_layer = bm.loops.layers.color.new("Col")

    # Basal rhizome & sand-embedded leaf sheath collar (y=-0.05..+0.07 in Godot = z in Blender)
    add_basal_sheath_mound(bm, col_layer, uv_layer, spread_r * 1.05, 0.085, -0.05,
                           (0.32, 0.14, 0.25, 1.0), (0.42, 0.28, 0.45, 1.0), segs=8)

    ld = Vector((lean_dir[0], lean_dir[1])).normalized()
    for i in range(blade_count):
        ang = (i / float(blade_count)) * math.tau + rng.uniform(-0.30, 0.30)
        rad = spread_r * math.sqrt(rng.uniform(0.04, 1.0))
        bx = math.cos(ang) * rad
        by = math.sin(ang) * rad
        # Blend radial splay with cohesive ocean current lean so meadow reads as alive & flowing
        rad_dir = Vector((math.cos(ang), math.sin(ang)))
        d2 = (rad_dir * 0.58 + ld * 0.42).normalized()
        h = rng.uniform(*h_range)
        w = rng.uniform(*w_range)
        arch = rng.uniform(*arch_range)
        twist = rng.uniform(-0.75, 0.75)
        droop = rng.uniform(0.04, 0.16) * h
        # R = natural outer-blade golden/olive aging variation
        age_r = rng.uniform(0.55, 0.96) if (rad > spread_r * 0.62 and rng.random() < 0.45) else rng.uniform(0.18, 0.58)
        rc = (age_r * 0.8, 0.16, 0.45, 1.0)
        mc = (age_r, 0.62, 0.75, 1.0)
        tc = (min(1.0, age_r * 1.15), 1.0, 0.95, 1.0)
        add_v_blade(bm, col_layer, uv_layer, (bx, by, -0.03), (d2.x, d2.y),
                    h, w, arch, twist, segs, w * 0.36, rc, mc, tc, droop=droop)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    set_smooth(mesh)
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def build_ocean_kelp_cluster(name, seed, mat):
    """Graceful oceanic Laminaria / sea-kelp cluster: holdfast + 7 slender ruffled translucent ribbons."""
    rng = random.Random(seed)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    col_layer = bm.loops.layers.color.new("Col")

    # Root holdfast
    add_basal_sheath_mound(bm, col_layer, uv_layer, 0.22, 0.12, -0.06,
                           (0.45, 0.15, 0.25, 1.0), (0.55, 0.30, 0.45, 1.0), segs=8)

    for i in range(7):
        ang = (i / 7.0) * math.tau + rng.uniform(-0.28, 0.28)
        rad = rng.uniform(0.03, 0.14)
        bx, by = math.cos(ang) * rad, math.sin(ang) * rad
        d2 = (Vector((math.cos(ang), math.sin(ang))) * 0.5 + Vector((0.85, 0.25)) * 0.5).normalized()
        h = rng.uniform(1.15, 2.05)
        w = rng.uniform(0.055, 0.095)
        arch = rng.uniform(0.32, 0.68)
        twist = rng.uniform(-1.1, 1.1)
        age = rng.uniform(0.45, 0.92)
        add_v_blade(bm, col_layer, uv_layer, (bx, by, -0.02), (d2.x, d2.y),
                    h, w, arch, twist, 9, w * 0.25,
                    (age * 0.7, 0.18, 0.40, 1.0),
                    (age, 0.65, 0.75, 1.0),
                    (min(1.0, age * 1.1), 1.0, 0.95, 1.0),
                    droop=h * 0.12, ribbon_wave=0.042, phase=rng.uniform(0.0, math.tau))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    set_smooth(mesh)
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def build_brain_coral_dome(name, seed, rx, ry, rz, lobes, mat):
    """Organic sculpted Diploria/Goniastrea brain coral dome with smooth continuous topology & flat embedded base."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1.0)
    off = Vector((seed * 4.13, seed * 2.89, seed * 6.07))

    for v in bm.verts:
        p = v.co.copy()
        # Hemispherical coral dome profile (slightly bulbous sides, rounded top, grounded flat base)
        if p.z < -0.18:
            p.z = -0.18 + (p.z + 0.18) * 0.18
        # Macro biological lobing (gentle hemispherical bumps like real massive reef corals)
        lobe = 1.0 + 0.12 * noise.noise(p * lobes + off) + 0.055 * noise.noise(p * (lobes * 2.2) + off * 1.7)
        # Subtle micro-meander surface undulation complementing 3D procedural brain-coral shader!
        warp = Vector((noise.noise(p * 3.1 + off), noise.noise(p * 3.1 + off + Vector((5, 2, 1))), noise.noise(p * 3.1 + off + Vector((1, 7, 3)))))
        q = p * 9.5 + warp * 2.2
        meander = math.sin(q.x + math.cos(q.y * 1.15) + math.sin(q.z * 0.95))
        groove = 0.022 * meander * max(0.0, min(1.0, (p.z + 0.12) * 3.0))
        rad_mul = lobe + groove
        v.co = Vector((p.x * rx * rad_mul, p.y * ry * rad_mul, (p.z + 0.18) * rz * rad_mul - 0.04))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    uv_layer = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        for lp in f.loops:
            co = lp.vert.co
            lp[uv_layer].uv = (co.x * 0.5 + 0.5, co.y * 0.5 + 0.5)

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    set_smooth(mesh)
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def build_plate_coral_shelf(name, seed, mat):
    """Tiered encrusting Montipora/Turbinaria plate coral colony (3 overlapping ruffled calcareous shelves)."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    tiers = [
        ((0.0, 0.0, 0.06), 0.56, 0.44, 0.06, 0.0),
        ((0.18, -0.14, 0.19), 0.42, 0.34, 0.05, 1.2),
        ((-0.16, 0.12, 0.28), 0.30, 0.25, 0.045, 2.7),
    ]
    for tidx, (center, rx, ry, thick, yaw) in enumerate(tiers):
        rings_r = 4
        segs = 20
        rot = Matrix.Rotation(yaw, 4, 'Z')
        # Top & bottom concentric grids
        top_rings, bot_rings = [], []
        for r_i in range(1, rings_r + 1):
            frac = r_i / float(rings_r)
            tr, br = [], []
            for s in range(segs):
                a = (s / float(segs)) * math.tau
                ruffle = 1.0 + 0.14 * math.sin(a * 5.0 + tidx * 1.7) + 0.08 * math.cos(a * 8.0 - tidx)
                x = math.cos(a) * rx * frac * ruffle
                y = math.sin(a) * ry * frac * ruffle
                cup = 0.075 * (frac * frac) + 0.025 * math.sin(a * 5.0 + tidx) * (frac * frac)
                t_loc = thick * (1.0 - 0.58 * frac)
                pt_top = (rot @ Vector((x, y, cup + t_loc * 0.5))) + Vector(center)
                pt_bot = (rot @ Vector((x, y, cup - t_loc * 0.5))) + Vector(center)
                tr.append(bm.verts.new(pt_top))
                br.append(bm.verts.new(pt_bot))
            top_rings.append(tr)
            bot_rings.append(br)
        vc_top = bm.verts.new(Vector(center) + Vector((0, 0, thick * 0.5)))
        vc_bot = bm.verts.new(Vector(center) + Vector((0, 0, -thick * 0.6)))
        # Center fans
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((vc_top, top_rings[0][s], top_rings[0][sn]))
            bm.faces.new((vc_bot, bot_rings[0][sn], bot_rings[0][s]))
        # Annular quads
        for r_i in range(rings_r - 1):
            for s in range(segs):
                sn = (s + 1) % segs
                bm.faces.new((top_rings[r_i][s], top_rings[r_i + 1][s], top_rings[r_i + 1][sn], top_rings[r_i][sn]))
                bm.faces.new((bot_rings[r_i][sn], bot_rings[r_i + 1][sn], bot_rings[r_i + 1][s], bot_rings[r_i][s]))
        # Rim join
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((top_rings[-1][s], bot_rings[-1][s], bot_rings[-1][sn], top_rings[-1][sn]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        for lp in f.loops:
            lp[uv_layer].uv = (lp.vert.co.x * 0.8 + 0.5, lp.vert.co.y * 0.8 + 0.5)

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    set_smooth(mesh)
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def export_glb(path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_vertex_color="MATERIAL",
        export_materials="EXPORT",
    )
    size_kb = os.path.getsize(path) / 1024.0
    print(f"EXPORTED {path} ({size_kb:.1f} KiB)")


def build_coast_pack():
    clear_scene()
    flora_mat = make_vc_material("CoastFloraA02", roughness=0.76)
    rock_mat = make_simple_material("CoastRockA02", color=(0.56, 0.54, 0.49, 1.0), roughness=0.90)
    wood_mat = make_simple_material("CoastDriftwoodA02", color=(0.58, 0.53, 0.45, 1.0), roughness=0.88)

    # 1. Tall Coastal Marram / Dune Grass (Mediterranean olive-green + sunlit straw tips)
    build_coast_grass_object(
        "CoastMarramGrass_Tall", seed=20261, blade_count=17,
        h_range=(0.42, 0.74), w_range=(0.015, 0.024), arch_range=(0.14, 0.34), spread_r=0.17,
        root_c=(0.13, 0.17, 0.08, 1.0),
        mid_c=(0.24, 0.33, 0.15, 1.0),
        tip_c=(0.40, 0.45, 0.22, 1.0),
        aged_tip_c=(0.64, 0.56, 0.32, 1.0),
        mat=flora_mat, segs=5
    )

    # 2. Pillowy Coastal Fescue Tussock (softer lawn-to-sand transition)
    build_coast_grass_object(
        "CoastFescue_Tuft", seed=20262, blade_count=20,
        h_range=(0.22, 0.42), w_range=(0.012, 0.019), arch_range=(0.10, 0.24), spread_r=0.19,
        root_c=(0.11, 0.18, 0.07, 1.0),
        mid_c=(0.22, 0.34, 0.13, 1.0),
        tip_c=(0.38, 0.48, 0.20, 1.0),
        aged_tip_c=(0.58, 0.54, 0.28, 1.0),
        mat=flora_mat, segs=4
    )

    # 3. Woody Mediterranean Coastal Scrub (Rosemary / Sage)
    build_rosemary_scrub("CoastRosemaryScrub", seed=20263, mat=flora_mat)

    # 4. Coastal Sea Thrift (compact green tussock + subtle dusty-rose/cream blooms)
    build_sea_thrift("CoastSeaThrift", seed=20264, mat=flora_mat)

    # 5. Stratified Weathered Limestone Coastal Outcrops (replaces uniform potato rocks!)
    build_stratified_rock("CoastLimestone_OutcropA", seed=21, scale_xyz=(1.35, 0.98, 0.78),
                          strata_freq=7.2, strata_amp=0.11, crag_amp=0.22, flat_bottom=True, mat=rock_mat, subdivs=3)
    build_stratified_rock("CoastLimestone_OutcropB", seed=37, scale_xyz=(1.72, 1.12, 0.62),
                          strata_freq=8.8, strata_amp=0.14, crag_amp=0.20, flat_bottom=True, mat=rock_mat, subdivs=3)

    # 6. Nested Sea-Rounded Tidal Cobbles
    build_cobble_cluster("CoastCobble_Cluster", seed=49, mat=rock_mat)

    # 7. Sun-Bleached Coastal Driftwood
    build_driftwood_log("CoastDriftwood_Log", seed=61, mat=wood_mat)

    export_glb(TOWN_GLB)


def build_reef_pack():
    clear_scene()
    sg_mat = make_vc_material("ReefSeagrassA02", roughness=0.58)
    coral_mat = make_simple_material("ReefBrainCoralA02", color=(0.68, 0.56, 0.36, 1.0), roughness=0.84)
    plate_mat = make_simple_material("ReefPlateCoralA02", color=(0.66, 0.44, 0.34, 1.0), roughness=0.82)
    ledge_mat = make_simple_material("ReefLimestoneA02", color=(0.52, 0.50, 0.45, 1.0), roughness=0.90)

    # 1-3. Botanical Coastal Seagrass Meadow Clump Variants (Zostera / Posidonia)
    build_seagrass_clump("Seagrass_CoreTall", seed=30301, blade_count=16,
                         h_range=(0.48, 0.78), w_range=(0.015, 0.024), arch_range=(0.16, 0.34),
                         spread_r=0.20, lean_dir=(0.82, 0.32), mat=sg_mat, segs=7)
    build_seagrass_clump("Seagrass_MidCluster", seed=30302, blade_count=13,
                         h_range=(0.34, 0.58), w_range=(0.013, 0.021), arch_range=(0.12, 0.26),
                         spread_r=0.17, lean_dir=(0.75, 0.45), mat=sg_mat, segs=6)
    build_seagrass_clump("Seagrass_EdgeShoots", seed=30303, blade_count=9,
                         h_range=(0.20, 0.38), w_range=(0.011, 0.017), arch_range=(0.08, 0.18),
                         spread_r=0.13, lean_dir=(0.78, 0.38), mat=sg_mat, segs=5)

    # 4. True Oceanic Kelp Frond Cluster (replaces terrestrial banana/corn-stalk mesh!)
    build_ocean_kelp_cluster("Kelp_OceanFrond", seed=30304, mat=sg_mat)

    # 5-6. Sculpted Seamless Brain/Boulder Coral Heads (paired with 3D labyrinthine shader)
    build_brain_coral_dome("BrainCoral_DomeA", seed=71, rx=0.62, ry=0.55, rz=0.52, lobes=2.1, mat=coral_mat)
    build_brain_coral_dome("BrainCoral_DomeB", seed=83, rx=0.72, ry=0.64, rz=0.40, lobes=2.6, mat=coral_mat)

    # 7. Tiered Encrusting Plate Coral Shelf
    build_plate_coral_shelf("PlateCoral_Shelf", seed=97, mat=plate_mat)

    # 8. Stratified Marine Limestone Micro-Ledge (grounds reef rock toes naturally!)
    build_stratified_rock("ReefStratified_Ledge", seed=109, scale_xyz=(1.45, 1.05, 0.56),
                          strata_freq=9.5, strata_amp=0.13, crag_amp=0.22, flat_bottom=True, mat=ledge_mat, subdivs=3)

    export_glb(REEF_GLB)


if __name__ == "__main__":
    build_coast_pack()
    build_reef_pack()
    print("A02_BLENDER_ASSETS_OK")
