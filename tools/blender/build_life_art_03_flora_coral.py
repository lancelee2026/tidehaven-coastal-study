#!/usr/bin/env python3
"""
TE-LIFE-ART-03 · Deterministic CC0-1.0 Blender 5.3 Marine Flora & Coral Builder.
Generates a single compact, self-contained GLB pack WITHOUT modifying SEA-ART-A02 assets
(preserving --no-life-art-03 exact rollback to 3215def3):
  godot/assets/reef/reef_flora_coral_la03_cc0.glb
    - LA03_Seagrass_Core      (loose organic Zostera/Posidonia eelgrass multi-shoot ribbon clump)
    - LA03_Seagrass_Mid       (mid-meadow flowing eelgrass shoots, varied lean & height)
    - LA03_Seagrass_Edge      (delicate sandy-edge marine eelgrass shoots)
    - LA03_Kelp_Laminaria     (shallow/midwater Laminaria oarweed: holdfast + stipes + ruffled fronds)
    - LA03_Kelp_GiantDropoff  (deep drop-off Macrocystis giant kelp: holdfast + sinuous stipe + gas bladders + spiral ruffled blades)
    - LA03_BrainCoral_DomeA   (organic lobed Diploria/Goniastrea brain coral colony dome)
    - LA03_BrainCoral_DomeB   (broad terraced boulder brain coral colony)
    - LA03_PlateCoral_Shelf   (organic multi-tier Montipora ruffled plate coral whorls)

Vertex Color Convention (Col):
  - Seagrass: R = blade age/warmth (0.15..0.95), G = normalized height along blade t (0.0..1.0), B = per-blade phase seed (0.0..1.0)
  - Kelp:     R = tissue part (0.0..0.35 blade/frond, 0.55 stipe/holdfast, 0.90 pneumatocyst gas bladder),
              G = normalized flex/height weight (0.0 at holdfast .. 1.0 at frond tip),
              B = per-frond phase seed (0.0..1.0)

License: CC0-1.0 (100% project-original procedural geometry, inspired by BlueTime 72c124f ecology.ts architecture).
Usage:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/blender/build_life_art_03_flora_coral.py
"""

import math
import os
import random
import bpy
import bmesh
from mathutils import Vector, Matrix, noise

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_GLB = os.path.join(REPO_ROOT, "godot", "assets", "reef", "reef_flora_coral_la03_cc0.glb")


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_smooth(mesh):
    for poly in mesh.polygons:
        poly.use_smooth = True


def make_vc_material(name, roughness=0.62):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = 0.0
    attr = nt.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Col"
    nt.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def make_simple_material(name, color=(0.55, 0.48, 0.34, 1.0), roughness=0.86):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def add_eelgrass_ribbon(bm, col_layer, uv_layer, base_pos, lean_ang, height, half_w, bend, twist,
                        segs, age_r, blade_phase, camber_ratio=0.14):
    """
    True marine Zostera/Posidonia eelgrass ribbon blade (inspired by BlueTime ecology.ts meadowGeometry):
    - Narrow strap width that stays ribbon-like along 80% of length and tapers to a soft rounded marine tip
      (eliminating terrestrial pointy lawn-grass dagger look!).
    - Gentle current-swept arc: shift = bend * t^1.75, riser = height * (t - 0.24 * t^3).
    - Soft shallow camber (NOT sharp folded-paper V-crease).
    - Vertex Color: R = age_r, G = t (normalized 0..1 height for shader), B = blade_phase (unique per blade!).
    """
    rings = []
    # Base buried slightly (-0.035) in sand so root never lifts during current sway
    bx, by, bz = base_pos
    for s in range(segs + 1):
        t = s / float(segs)
        # BlueTime-style marine strap taper: broad ribbon through middle, rounded tip at t > 0.85
        tip_round = max(0.14, 1.0 - pow(max(0.0, (t - 0.84) / 0.16), 1.75) * 0.86)
        strap = (0.68 + 0.32 * math.sin(math.pi * t * 0.86)) * tip_round
        w = half_w * strap

        axis = lean_ang + twist * t + 0.14 * math.sin(t * 5.2 + blade_phase * math.tau)
        shift = bend * pow(t, 1.72)
        # Gentle lateral S-meander along ribbon length
        lat_meander = 0.032 * height * math.sin(t * 4.4 + blade_phase * math.tau) * t
        riser = height * (t - 0.23 * (t ** 3)) + 0.018 * math.sin(math.pi * t)

        cx = bx + math.cos(lean_ang) * shift - math.sin(lean_ang) * lat_meander
        cy = by + math.sin(lean_ang) * shift + math.cos(lean_ang) * lat_meander
        cz = bz + riser

        side_x, side_y = -math.sin(axis), math.cos(axis)
        norm_x, norm_y = math.cos(axis), math.sin(axis)
        # Subtle organic ribbon camber (soft concave cup, not a hard crease)
        camber = w * camber_ratio * (1.0 - 0.55 * t)
        edge_ripple = 0.004 * math.sin(t * 14.0 + blade_phase * math.tau) * strap

        v_l = bm.verts.new((cx - side_x * w + norm_x * (camber + edge_ripple),
                            cy - side_y * w + norm_y * (camber + edge_ripple),
                            cz))
        v_m = bm.verts.new((cx - norm_x * (camber * 0.35),
                            cy - norm_y * (camber * 0.35),
                            cz))
        v_r = bm.verts.new((cx + side_x * w + norm_x * (camber - edge_ripple),
                            cy + side_y * w + norm_y * (camber - edge_ripple),
                            cz))
        col_val = (age_r, t, blade_phase, 1.0)
        rings.append((v_l, v_m, v_r, t, col_val))

    for s in range(segs):
        l0, m0, r0, t0, c0 = rings[s]
        l1, m1, r1, t1, c1 = rings[s + 1]
        for verts, us, vs in [
            ((l0, m0, m1, l1), (0.0, 0.5, 0.5, 0.0), (t0, t0, t1, t1)),
            ((m0, r0, r1, m1), (0.5, 1.0, 1.0, 0.5), (t0, t0, t1, t1)),
        ]:
            try:
                f = bm.faces.new(verts)
                for idx, lp in enumerate(f.loops):
                    lp[uv_layer].uv = (us[idx], vs[idx])
                    lp[col_layer] = c0 if idx < 2 else c1
            except ValueError:
                pass


def add_sheath_collar(bm, col_layer, uv_layer, center_xy, radius, height, phase_seed):
    """Low organic basal leaf-sheath collar emerging from sand (no spiky cone mound!)."""
    segs = 6
    cx, cy = center_xy
    r_bot = []
    r_top = []
    for i in range(segs):
        a = (i / float(segs)) * math.tau
        rr = radius * (0.85 + 0.25 * math.sin(a * 2.0 + phase_seed * 6.28))
        r_bot.append(bm.verts.new((cx + math.cos(a) * rr, cy + math.sin(a) * rr, -0.045)))
        r_top.append(bm.verts.new((cx + math.cos(a) * rr * 0.52, cy + math.sin(a) * rr * 0.52, height)))
    c_bot = (0.35, 0.0, phase_seed, 1.0)
    c_top = (0.40, 0.10, phase_seed, 1.0)
    for i in range(segs):
        j = (i + 1) % segs
        try:
            f = bm.faces.new((r_bot[i], r_bot[j], r_top[j], r_top[i]))
            for idx, lp in enumerate(f.loops):
                lp[uv_layer].uv = (i / float(segs), 0.0 if idx < 2 else 0.08)
                lp[col_layer] = c_bot if idx < 2 else c_top
        except ValueError:
            pass


def build_eelgrass_clump(name, seed, shoot_count, blades_per_shoot, h_range, w_range, bend_range,
                         spread_r, current_dir, mat, segs=7):
    """
    Organic multi-shoot marine eelgrass patch (replaces tight circular lawn bouquet):
    - Golden-angle scattered root shoots across spread_r, each with 2-3 flowing strap blades.
    - Strong cohesive current drift blended with subtle organic splay so meadow flows naturally.
    """
    rng = random.Random(seed)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    col_layer = bm.loops.layers.color.new("Col")

    curr_ang = math.atan2(current_dir[1], current_dir[0])
    for i in range(shoot_count):
        root_ang = i * 2.399963 + rng.uniform(-0.35, 0.35)
        rad = spread_r * math.sqrt(rng.uniform(0.06, 1.0))
        sx = math.cos(root_ang) * rad
        sy = math.sin(root_ang) * rad * 0.84
        shoot_phase = rng.random()
        # Subtle low sandy-olive sheath around base of shoot
        add_sheath_collar(bm, col_layer, uv_layer, (sx, sy), rng.uniform(0.024, 0.036), rng.uniform(0.030, 0.052), shoot_phase)

        n_b = blades_per_shoot[0] if (i % 3 != 0) else blades_per_shoot[1]
        base_h = rng.uniform(*h_range)
        for j in range(n_b):
            # Cohesive ocean current lean + natural shoot splay (never uniform starburst!)
            splay = (j - (n_b - 1) * 0.5) * 0.42 + rng.uniform(-0.48, 0.48)
            lean_ang = curr_ang + splay
            h = base_h * rng.uniform(0.72, 1.12)
            hw = rng.uniform(*w_range)
            bend = rng.uniform(*bend_range) * (h / max(h_range[1], 0.1))
            twist = rng.uniform(-1.55, 1.55)
            age_r = rng.uniform(0.58, 0.94) if (rng.random() < 0.30) else rng.uniform(0.16, 0.56)
            blade_phase = rng.random()
            bx = sx + rng.uniform(-0.012, 0.012)
            by = sy + rng.uniform(-0.012, 0.012)
            add_eelgrass_ribbon(bm, col_layer, uv_layer, (bx, by, -0.035), lean_ang, h, hw, bend,
                                twist, segs, age_r, blade_phase)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    set_smooth(mesh)
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def add_tube(bm, col_layer, uv_layer, pts, radii, sides, part_r, phase_b, height_scale):
    """Builds a smooth tubular stipe or holdfast tendril along 3D polyline pts."""
    rings = []
    n = len(pts)
    for idx, p in enumerate(pts):
        t = idx / float(max(1, n - 1))
        if idx == 0:
            tan = (pts[1] - pts[0]).normalized()
        elif idx == n - 1:
            tan = (pts[-1] - pts[-2]).normalized()
        else:
            tan = (pts[idx + 1] - pts[idx - 1]).normalized()
        ref = Vector((1.0, 0.0, 0.0)) if abs(tan.x) < 0.8 else Vector((0.0, 1.0, 0.0))
        u_ax = tan.cross(ref).normalized()
        v_ax = tan.cross(u_ax).normalized()
        r = radii[idx]
        ring = []
        for k in range(sides):
            a = (k / float(sides)) * math.tau
            v = bm.verts.new(p + (u_ax * math.cos(a) + v_ax * math.sin(a)) * r)
            ring.append(v)
        g_flex = max(0.0, min(1.0, p.z / max(height_scale, 0.1)))
        rings.append((ring, t, (part_r, g_flex, phase_b, 1.0)))

    for idx in range(n - 1):
        r0, t0, c0 = rings[idx]
        r1, t1, c1 = rings[idx + 1]
        for k in range(sides):
            kn = (k + 1) % sides
            try:
                f = bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
                u0, u1 = k / float(sides), (k + 1) / float(sides)
                for li, lp in enumerate(f.loops):
                    lp[uv_layer].uv = (u0 if li in (0, 3) else u1, t0 if li < 2 else t1)
                    lp[col_layer] = c0 if li < 2 else c1
            except ValueError:
                pass


def add_ruffled_kelp_blade(bm, col_layer, uv_layer, origin, dir_xy, length, max_w, bend_up, droop_down,
                           roll, ruffle_phase, segs, part_r, base_flex, frond_phase):
    """
    Ruffled marine kelp lamina (BlueTime ecology.ts inspired):
    - Narrow stipe attachment -> broad undulating ruffled blade -> tapered graceful tip.
    - 5-vertex cross-section (left edge, left mid, midrib, right mid, right edge) so ruffled margins catch
      underwater sunlight and caustics without sharp cardboard folds!
    """
    dx, dy = dir_xy
    d_len = math.hypot(dx, dy)
    if d_len < 1e-5:
        dx, dy = 1.0, 0.0
    else:
        dx, dy = dx / d_len, dy / d_len

    cols = 5 # v in [-1, -0.5, 0, 0.5, 1]
    rings = []
    for s in range(segs + 1):
        t = s / float(segs)
        # Smooth organic blade width envelope (narrow petiole -> full lamina -> soft tapered tip)
        env = max(0.04, (min(1.0, t / 0.24) ** 0.85) * math.sqrt(max(0.02, 1.0 - max(0.0, (t - 0.58) / 0.42) ** 1.35)))
        edge_scallop = 1.0 + 0.14 * math.sin(t * 20.0 + ruffle_phase) + 0.05 * math.sin(t * 38.0 + ruffle_phase * 1.3)
        twist = roll + t * 0.85 + 0.24 * math.sin(t * 4.5 + ruffle_phase)
        arm = length * t * (0.88 + 0.06 * math.sin(t * 3.0 + ruffle_phase))
        z_arch = length * (bend_up * t + 0.24 * math.sin(math.pi * t) - droop_down * (t ** 2.15))

        ring = []
        for ci in range(cols):
            v = (ci / float(cols - 1)) * 2.0 - 1.0 # -1 .. +1
            span = v * max_w * env * edge_scallop
            # Ruffled margin wave concentrated near blade edges (|v|^1.8) + subtle thickened midrib
            ripple = (0.048 * math.sin(t * 19.0 + ruffle_phase + 2.1 * v) + 0.016 * math.sin(t * 35.0 - 2.6 * v)) * (abs(v) ** 1.8) * env
            midrib = 0.022 * ((1.0 - abs(v)) ** 2.6) * env
            across = span * math.cos(twist) - (ripple + midrib) * math.sin(twist) + 0.10 * t * t * math.sin(ruffle_phase)
            dz = span * math.sin(twist) + (ripple + midrib) * math.cos(twist)

            px = origin.x + dx * arm - dy * across
            py = origin.y + dy * arm + dx * across
            pz = origin.z + z_arch + dz
            ring.append(bm.verts.new((px, py, pz)))

        # Normalized flex/height: base_flex at attachment, smoothly increasing along blade
        g_flex = min(1.0, base_flex + (1.0 - base_flex) * (t ** 1.25))
        rings.append((ring, t, (part_r, g_flex, frond_phase, 1.0)))

    for s in range(segs):
        r0, t0, c0 = rings[s]
        r1, t1, c1 = rings[s + 1]
        for ci in range(cols - 1):
            u0 = ci / float(cols - 1)
            u1 = (ci + 1) / float(cols - 1)
            try:
                f = bm.faces.new((r0[ci], r0[ci + 1], r1[ci + 1], r1[ci]))
                for li, lp in enumerate(f.loops):
                    lp[uv_layer].uv = (u0 if li in (0, 3) else u1, t0 if li < 2 else t1)
                    lp[col_layer] = c0 if li < 2 else c1
            except ValueError:
                pass


def add_pneumatocyst(bm, col_layer, uv_layer, origin, dir_xy, length, radius, base_flex, frond_phase):
    """Tapered teardrop Macrocystis gas bladder (pneumatocyst) at blade-stipe junction (BlueTime ecology.ts)."""
    dx, dy = dir_xy
    d_len = math.hypot(dx, dy)
    dx, dy = (dx / d_len, dy / d_len) if d_len > 1e-5 else (1.0, 0.0)
    segs = 5
    sides = 6
    rings = []
    for s in range(segs + 1):
        t = s / float(segs)
        rr = max(0.008, (math.sin(math.pi * t) ** 0.72) * radius * (0.75 + 0.35 * t))
        along = 0.015 + t * length
        cz = origin.z + t * 0.035 + 0.008 * math.sin(math.pi * t)
        ring = []
        for k in range(sides):
            a = (k / float(sides)) * math.tau
            ca, sa = math.cos(a), math.sin(a)
            px = origin.x + dx * along - dy * (ca * rr)
            py = origin.y + dy * along + dx * (ca * rr)
            pz = cz + sa * rr * 0.80
            ring.append(bm.verts.new((px, py, pz)))
        rings.append((ring, t))

    col_bladder = (0.90, base_flex, frond_phase, 1.0) # R=0.90 -> golden gas bladder tint in shader!
    for s in range(segs):
        r0, t0 = rings[s]
        r1, t1 = rings[s + 1]
        for k in range(sides):
            kn = (k + 1) % sides
            try:
                f = bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
                for li, lp in enumerate(f.loops):
                    lp[uv_layer].uv = (k / float(sides), t0 if li < 2 else t1)
                    lp[col_layer] = col_bladder
            except ValueError:
                pass


def build_laminaria_kelp(name, seed, mat):
    """
    Shallow/midwater Laminaria / Saccharina (Oarweed / Sugar Kelp):
    - NO inappropriate gas bladders (biologically accurate for Laminaria!).
    - Branched gripping haptera holdfast tendrils + 5 flexible short stipes expanding into
      ruffled undulating olive-amber kelp fronds (~1.25 - 1.95 m tall).
    """
    rng = random.Random(seed)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    col_layer = bm.loops.layers.color.new("Col")

    # Gripping root holdfast tendrils anchoring tightly into rock/sand
    for h_i in range(6):
        ang = (h_i / 6.0) * math.tau + rng.uniform(-0.25, 0.25)
        r_out = rng.uniform(0.14, 0.22)
        pts = [
            Vector((0.0, 0.0, 0.06)),
            Vector((math.cos(ang) * r_out * 0.55, math.sin(ang) * r_out * 0.55, 0.01)),
            Vector((math.cos(ang) * r_out, math.sin(ang) * r_out, -0.07)),
        ]
        add_tube(bm, col_layer, uv_layer, pts, [0.026, 0.018, 0.010], 5, 0.58, 0.1, 1.8)

    # 5 Laminaria fronds rising from holdfast with short flexible stipes
    for i in range(5):
        ang = i * 2.399963 + rng.uniform(-0.3, 0.3)
        # Cohesive current bias
        dx = math.cos(ang) * 0.45 + 0.85 * 0.55
        dy = math.sin(ang) * 0.45 + 0.25 * 0.55
        d_len = math.hypot(dx, dy)
        dx, dy = dx / d_len, dy / d_len
        stipe_h = rng.uniform(0.22, 0.42)
        p0 = Vector((math.cos(ang) * 0.03, math.sin(ang) * 0.03, -0.02))
        p1 = Vector((p0.x + dx * 0.06, p0.y + dy * 0.06, stipe_h * 0.55))
        p2 = Vector((p0.x + dx * 0.14, p0.y + dy * 0.14, stipe_h))
        frond_phase = rng.random()
        add_tube(bm, col_layer, uv_layer, [p0, p1, p2], [0.018, 0.014, 0.010], 5, 0.58, frond_phase, 1.85)
        length = rng.uniform(1.05, 1.65)
        max_w = rng.uniform(0.085, 0.135)
        add_ruffled_kelp_blade(
            bm, col_layer, uv_layer, p2, (dx, dy),
            length=length, max_w=max_w, bend_up=rng.uniform(0.72, 0.92), droop_down=rng.uniform(0.26, 0.42),
            roll=rng.uniform(-0.75, 0.75), ruffle_phase=rng.uniform(0.0, math.tau),
            segs=9, part_r=rng.uniform(0.08, 0.32), base_flex=0.18, frond_phase=frond_phase
        )

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    set_smooth(mesh)
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def build_giant_dropoff_kelp(name, seed, mat):
    """
    Deep Drop-Off Giant Kelp (Macrocystis pyrifera, directly ported from BlueTime ecology.ts kelpGeometry):
    - Built specifically for deep 7-11 m G26 DropoffKelp wall (~4.6 m tall so fronds rise into view from reef edge
      while staying >= 1.5 m safely below the water surface!).
    - Rooted haptera holdfast + sinuous tubular stipe + 10 spirally-arranged ruffled blades, EACH anchored
      by a tapered golden pneumatocyst gas bladder!
    """
    rng = random.Random(seed)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    col_layer = bm.loops.layers.color.new("Col")

    total_h = 4.45
    # Holdfast tendrils
    for h_i in range(6):
        ang = (h_i / 6.0) * math.tau + rng.uniform(-0.2, 0.2)
        r_out = rng.uniform(0.24, 0.34)
        pts = [
            Vector((0.0, 0.0, 0.10)),
            Vector((math.cos(ang) * r_out * 0.55, math.sin(ang) * r_out * 0.55, 0.02)),
            Vector((math.cos(ang) * r_out, math.sin(ang) * r_out, -0.10)),
        ]
        add_tube(bm, col_layer, uv_layer, pts, [0.042, 0.028, 0.014], 5, 0.58, 0.15, total_h)

    # Sinuous curving central stipe
    stipe_segs = 16
    stipe_pts = []
    stipe_r = []
    for s in range(stipe_segs + 1):
        t = s / float(stipe_segs)
        sx = 0.20 * math.sin(t * 3.6 + 0.3) + 0.14 * t
        sy = 0.16 * math.cos(t * 3.0 - 0.5) - 0.16 + 0.10 * t
        sz = -0.06 + total_h * t
        stipe_pts.append(Vector((sx, sy, sz)))
        stipe_r.append(0.032 * (1.0 - 0.52 * t))
    add_tube(bm, col_layer, uv_layer, stipe_pts, stipe_r, 6, 0.58, 0.25, total_h)

    # 12 spirally arranged golden-angle smooth ruffled fronds with tapered gas bladders along the stipe
    for i in range(12):
        frac = 0.16 + i * 0.071
        idx_f = frac * stipe_segs
        i0 = min(stipe_segs - 1, int(idx_f))
        rem = idx_f - i0
        origin = stipe_pts[i0].lerp(stipe_pts[i0 + 1], rem)
        ang = i * 2.399963 + rng.uniform(-0.30, 0.30)
        dx, dy = math.cos(ang), math.sin(ang)
        frond_phase = rng.random()
        base_flex = min(0.86, frac * 0.92)
        bl_len = 0.135
        add_pneumatocyst(bm, col_layer, uv_layer, origin, (dx, dy), bl_len, 0.038, base_flex, frond_phase)
        blade_orig = origin + Vector((dx * bl_len, dy * bl_len, 0.030))
        # Upper fronds gently arch & stream horizontally in the ocean swell (11 segs = silky curves, zero sharp bends!)
        length = rng.uniform(0.92, 1.48) * (0.86 + 0.22 * math.sin(frac * math.pi))
        max_w = rng.uniform(0.11, 0.165)
        add_ruffled_kelp_blade(
            bm, col_layer, uv_layer, blade_orig, (dx, dy),
            length=length, max_w=max_w, bend_up=rng.uniform(0.20, 0.38), droop_down=rng.uniform(0.18, 0.30),
            roll=rng.uniform(-0.65, 0.65), ruffle_phase=rng.uniform(0.0, math.tau),
            segs=11, part_r=rng.uniform(0.05, 0.30), base_flex=base_flex, frond_phase=frond_phase
        )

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
    """Organic sculpted Diploria/Goniastrea brain coral colony with biological multi-lobe silhouette & seated skirt."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1.0)
    off = Vector((seed * 4.13, seed * 2.89, seed * 6.07))

    for v in bm.verts:
        p = v.co.copy()
        # Rounded calcareous dome with natural overhanging basal skirt so it hugs curved reef rock cleanly
        if p.z < -0.22:
            p.z = -0.22 + (p.z + 0.22) * 0.24
        # Biological colony sub-lobes (asymmetric growth mounds, not a smooth egg!)
        n1 = noise.noise(p * lobes + off)
        n2 = noise.noise(p * (lobes * 2.15) + off * 1.63)
        n3 = noise.noise(p * (lobes * 4.4) + off * 2.41)
        lobe = 1.0 + 0.14 * n1 + 0.065 * n2 + 0.022 * n3
        # Gentle isotropic gyroid micro-undulation matching the LA03 shader meander scale
        q = p * 10.5 + Vector((n1, n2, n3)) * 1.4
        gyr = math.sin(q.x) * math.cos(q.y) + math.sin(q.y) * math.cos(q.z) + math.sin(q.z) * math.cos(q.x)
        groove = 0.018 * abs(gyr) * max(0.0, min(1.0, (p.z + 0.16) * 2.8))
        rad_mul = lobe + groove
        v.co = Vector((p.x * rx * rad_mul, p.y * ry * rad_mul, (p.z + 0.20) * rz * rad_mul - 0.06))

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
    """
    Organic tiered Montipora/Turbinaria plate coral colony:
    - Encodes per-tier radial growth fraction in UV.x (0=center -> 1=growing rim) so shader renders true
      concentric growth rings & subtle growing margins on EVERY offset tier without broken radial distance!
    - Smooth 24-segment organically ruffled calcareous whorls with sturdy rock-hugging pedestal base.
    """
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    tiers = [
        ((0.0, 0.0, 0.04), 0.50, 0.42, 0.055, 0.2),
        ((0.16, -0.11, 0.14), 0.38, 0.32, 0.048, 1.5),
        ((-0.14, 0.10, 0.22), 0.27, 0.23, 0.042, 3.1),
    ]
    for tidx, (center, rx, ry, thick, yaw) in enumerate(tiers):
        rings_r = 4
        segs = 24
        rot = Matrix.Rotation(yaw, 4, 'Z')
        top_rings, bot_rings = [], []
        for r_i in range(1, rings_r + 1):
            frac = r_i / float(rings_r)
            tr, br = [], []
            for s in range(segs):
                a = (s / float(segs)) * math.tau
                ruffle = 1.0 + 0.15 * math.sin(a * 5.0 + tidx * 1.9) + 0.09 * math.cos(a * 9.0 - tidx * 1.3)
                x = math.cos(a) * rx * frac * ruffle
                y = math.sin(a) * ry * frac * ruffle
                # Natural upward-cupped coral lamina with organic wavy rim
                cup = 0.085 * (frac ** 1.8) + 0.032 * math.sin(a * 5.0 + tidx * 1.4) * (frac * frac)
                t_loc = thick * (1.0 - 0.56 * frac)
                pt_top = (rot @ Vector((x, y, cup + t_loc * 0.5))) + Vector(center)
                pt_bot = (rot @ Vector((x, y, cup - t_loc * 0.5))) + Vector(center)
                tr.append((bm.verts.new(pt_top), frac, a / math.tau))
                br.append((bm.verts.new(pt_bot), frac, a / math.tau))
            top_rings.append(tr)
            bot_rings.append(br)
        vc_top = bm.verts.new(Vector(center) + Vector((0, 0, thick * 0.5)))
        vc_bot = bm.verts.new(Vector(center) + Vector((0, 0, -thick * 0.9)))
        for s in range(segs):
            sn = (s + 1) % segs
            f1 = bm.faces.new((vc_top, top_rings[0][s][0], top_rings[0][sn][0]))
            f1.loops[0][uv_layer].uv = (0.0, 0.0)
            f1.loops[1][uv_layer].uv = (top_rings[0][s][1], top_rings[0][s][2])
            f1.loops[2][uv_layer].uv = (top_rings[0][sn][1], top_rings[0][sn][2])
            f2 = bm.faces.new((vc_bot, bot_rings[0][sn][0], bot_rings[0][s][0]))
            f2.loops[0][uv_layer].uv = (0.0, 0.0)
            f2.loops[1][uv_layer].uv = (bot_rings[0][sn][1], bot_rings[0][sn][2])
            f2.loops[2][uv_layer].uv = (bot_rings[0][s][1], bot_rings[0][s][2])
        for r_i in range(rings_r - 1):
            for s in range(segs):
                sn = (s + 1) % segs
                ft = bm.faces.new((top_rings[r_i][s][0], top_rings[r_i + 1][s][0], top_rings[r_i + 1][sn][0], top_rings[r_i][sn][0]))
                for lp, rec in zip(ft.loops, [top_rings[r_i][s], top_rings[r_i + 1][s], top_rings[r_i + 1][sn], top_rings[r_i][sn]]):
                    lp[uv_layer].uv = (rec[1], rec[2])
                fb = bm.faces.new((bot_rings[r_i][sn][0], bot_rings[r_i + 1][sn][0], bot_rings[r_i + 1][s][0], bot_rings[r_i][s][0]))
                for lp, rec in zip(fb.loops, [bot_rings[r_i][sn], bot_rings[r_i + 1][sn], bot_rings[r_i + 1][s], bot_rings[r_i][s]]):
                    lp[uv_layer].uv = (rec[1], rec[2])
        for s in range(segs):
            sn = (s + 1) % segs
            fr = bm.faces.new((top_rings[-1][s][0], bot_rings[-1][s][0], bot_rings[-1][sn][0], top_rings[-1][sn][0]))
            for lp in fr.loops:
                lp[uv_layer].uv = (1.0, s / float(segs))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    set_smooth(mesh)
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def main():
    clear_scene()
    sg_mat = make_vc_material("LA03_MarineFlora", roughness=0.58)
    brain_mat = make_simple_material("LA03_BrainCoral", color=(0.56, 0.46, 0.30, 1.0), roughness=0.88)
    plate_mat = make_simple_material("LA03_PlateCoral", color=(0.48, 0.31, 0.22, 1.0), roughness=0.86)

    # 1-3. Multi-shoot marine eelgrass (Zostera/Posidonia) replacing stiff terrestrial grass clumps
    build_eelgrass_clump(
        "LA03_Seagrass_Core", seed=40301, shoot_count=7, blades_per_shoot=(2, 3),
        h_range=(0.48, 0.80), w_range=(0.009, 0.0145), bend_range=(0.24, 0.48),
        spread_r=0.42, current_dir=(0.86, 0.30), mat=sg_mat, segs=7
    )
    build_eelgrass_clump(
        "LA03_Seagrass_Mid", seed=40302, shoot_count=6, blades_per_shoot=(2, 3),
        h_range=(0.34, 0.60), w_range=(0.0085, 0.0135), bend_range=(0.18, 0.38),
        spread_r=0.38, current_dir=(0.80, 0.42), mat=sg_mat, segs=6
    )
    build_eelgrass_clump(
        "LA03_Seagrass_Edge", seed=40303, shoot_count=4, blades_per_shoot=(2, 3),
        h_range=(0.20, 0.38), w_range=(0.0075, 0.012), bend_range=(0.12, 0.26),
        spread_r=0.30, current_dir=(0.82, 0.36), mat=sg_mat, segs=5
    )

    # 4. Shallow/Midwater Laminaria Oarweed Kelp (no gas bladders)
    build_laminaria_kelp("LA03_Kelp_Laminaria", seed=40304, mat=sg_mat)

    # 5. Deep Drop-Off Giant Kelp Macrocystis (holdfast + stipe + tapered gas bladders + spiral ruffled blades)
    build_giant_dropoff_kelp("LA03_Kelp_GiantDropoff", seed=40305, mat=sg_mat)

    # 6-7. Organic Lobed Brain Corals
    build_brain_coral_dome("LA03_BrainCoral_DomeA", seed=171, rx=0.60, ry=0.54, rz=0.48, lobes=2.3, mat=brain_mat)
    build_brain_coral_dome("LA03_BrainCoral_DomeB", seed=183, rx=0.68, ry=0.60, rz=0.38, lobes=2.7, mat=brain_mat)

    # 8. Organic Multi-Tier Montipora Plate Coral
    build_plate_coral_shelf("LA03_PlateCoral_Shelf", seed=197, mat=plate_mat)

    for obj in bpy.data.objects:
        if obj.type == "MESH":
            m = obj.data
            tris = sum(len(p.vertices) - 2 for p in m.polygons)
            zs = [v.co.z for v in m.vertices]
            print(f"  MESH {obj.name:24s} verts={len(m.vertices):4d} tris={tris:4d} Z=[{min(zs):.2f}, {max(zs):.2f}]")

    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_vertex_color="MATERIAL",
        export_materials="EXPORT",
    )
    print(f"EXPORTED {OUT_GLB} ({os.path.getsize(OUT_GLB) / 1024.0:.2f} KiB)")


if __name__ == "__main__":
    main()
