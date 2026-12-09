"""
TE-G29-BICYCLE-TRANSIT · CC0-1.0 Blender 5.3.0 Articulated Coastal Cruiser Bicycle Asset Generator.
Generates `godot/assets/town/coastal_bicycle_g29_cc0.glb` (100% project-original procedural geometry, CC0-1.0):
  - Real metric 26-inch coastal town cruiser dimensions (Godot +Z forward, +Y up):
    * Wheel radius = 0.33 m (66 cm OD), wheelbase = 1.08 m (rear axle Z=-0.54, front axle Z=+0.54)
    * Total length ~1.74 m, handlebar width = 0.58 m, handlebar height = 1.02 m, saddle height = 0.87 m
  - Clean multi-node hierarchy for genuine runtime animation in Godot:
    * BikeFrame        : Step-through coastal mixte steel tubes (sea-sage enamel), rear mudguard,
                         rear oak-slat rack, contoured brown leather saddle & seatpost, chain guard.
    * BikeForkSteering : Pivots at head-tube origin (Godot (0, 0.72, 0.40)), holding tapered fork blades,
                         chrome quill stem, swept-back coastal handlebars, stitched leather grips,
                         brass bell, vintage headlamp, front fender & hand-woven front rattan basket.
    * BikeFrontWheel   : Child of BikeForkSteering, centered at front axle (spins around local X).
    * BikeRearWheel    : Centered at rear axle (Godot (0, 0.33, -0.54), spins around local X).
    * BikeCrankset     : Centered at bottom bracket (Godot (0, 0.28, -0.10), spins around local X).
    * BikeKickstand    : Pivots at bottom bracket left side (rotates down when parked, folds up riding).

Blender -> glTF (+Y up) coordinate mapping:
  Godot (x, y, z) corresponds to Blender (x, -z, y)!
  So Godot +Z (forward) == Blender -Y, Godot +Y (up) == Blender +Z, Godot +X (right) == Blender +X.

Run:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/blender/build_g29_bicycle_asset.py
"""
import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def g2b(x, y, z):
    """Convert Godot metric (x=right, y=up, z=forward) to Blender (x, -z, y)."""
    return Vector((x, -z, y))


def make_material(name, base_color, metallic=0.0, roughness=0.55):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = (base_color[0], base_color[1], base_color[2], 1.0)
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
    return mat


def create_mesh_obj(name, bm, mat=None, parent=None, location=(0, 0, 0)):
    mesh = bpy.data.meshes.new(name)
    for f in bm.faces:
        f.smooth = True
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = Vector(location)
    if parent is not None:
        obj.parent = parent
    if mat is not None:
        obj.data.materials.append(mat)
    return obj


def add_tube(bm, p0, p1, r0, r1=None, segs=12, cap=True):
    if r1 is None:
        r1 = r0
    d = p1 - p0
    length = d.length
    if length < 1e-5:
        return
    z_axis = d.normalized()
    ref = Vector((1, 0, 0)) if abs(z_axis.x) < 0.85 else Vector((0, 0, 1))
    x_axis = ref.cross(z_axis).normalized()
    y_axis = z_axis.cross(x_axis).normalized()

    ring0 = []
    ring1 = []
    for i in range(segs):
        a = (i / segs) * math.tau
        ca, sa = math.cos(a), math.sin(a)
        off = x_axis * ca + y_axis * sa
        ring0.append(bm.verts.new(p0 + off * r0))
        ring1.append(bm.verts.new(p1 + off * r1))
    for i in range(segs):
        inext = (i + 1) % segs
        bm.faces.new((ring0[i], ring0[inext], ring1[inext], ring1[i]))
    if cap:
        bm.faces.new(list(reversed(ring0)))
        bm.faces.new(ring1)


def add_curved_tube(bm, pts, radius, segs=10, cap=True):
    rings = []
    n = len(pts)
    for i, p in enumerate(pts):
        if i == 0:
            tan = (pts[1] - pts[0]).normalized()
        elif i == n - 1:
            tan = (pts[-1] - pts[-2]).normalized()
        else:
            tan = (pts[i + 1] - pts[i - 1]).normalized()
        ref = Vector((0, 0, 1)) if abs(tan.z) < 0.85 else Vector((1, 0, 0))
        side = tan.cross(ref).normalized()
        up = side.cross(tan).normalized()
        r_i = radius(i / max(1, n - 1)) if callable(radius) else radius
        ring = []
        for k in range(segs):
            a = (k / segs) * math.tau
            ring.append(bm.verts.new(p + (side * math.cos(a) + up * math.sin(a)) * r_i))
        rings.append(ring)
    for i in range(n - 1):
        for k in range(segs):
            kn = (k + 1) % segs
            bm.faces.new((rings[i][k], rings[i][kn], rings[i + 1][kn], rings[i + 1][k]))
    if cap:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])


def add_box(bm, center, size_vec, rot_euler=(0, 0, 0)):
    mat = Matrix.Translation(center) @ Matrix.Rotation(rot_euler[2], 4, "Z") @ Matrix.Rotation(rot_euler[1], 4, "Y") @ Matrix.Rotation(rot_euler[0], 4, "X")
    mat = mat @ Matrix.Diagonal((size_vec.x, size_vec.y, size_vec.z, 1.0))
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat)


def add_fender(bm, axle_center, radius, start_deg, end_deg, width=0.056, thick=0.008, steps=18):
    """Curved metal mudguard arch in Blender YZ plane (Godot ZY plane)."""
    rings = []
    for i in range(steps + 1):
        u = i / steps
        ang = math.radians(start_deg + (end_deg - start_deg) * u)
        # Angle 0 = +Z (up), positive toward -Y (Godot +Z forward)
        cy = -math.sin(ang) * radius
        cz = math.cos(ang) * radius
        rad_dir = Vector((0.0, -math.sin(ang), math.cos(ang)))
        center = axle_center + Vector((0.0, cy, cz))
        # Curved U-arch cross section across X
        prof = [(-0.50, -0.012), (-0.36, 0.003), (0.0, 0.008), (0.36, 0.003), (0.50, -0.012)]
        ring = []
        for px, pr in prof:
            ring.append(bm.verts.new(center + Vector((px * width, 0.0, 0.0)) + rad_dir * pr))
        rings.append(ring)
    for i in range(steps):
        for k in range(len(rings[0]) - 1):
            bm.faces.new((rings[i][k], rings[i + 1][k], rings[i + 1][k + 1], rings[i][k + 1]))


def build_wheel(name, mat_tire, mat_chrome, parent=None, location=(0, 0, 0)):
    """Builds a believable spoked 26" cruiser wheel centered at local (0,0,0) spinning around X."""
    # Tire torus in Blender YZ plane
    bm_tire = bmesh.new()
    tire_r = 0.308
    tube_r = 0.024
    segs_ring = 36
    segs_tube = 10
    ring_verts = []
    for i in range(segs_ring):
        a = (i / segs_ring) * math.tau
        ca, sa = math.cos(a), math.sin(a)
        c = Vector((0.0, ca * tire_r, sa * tire_r))
        rad = Vector((0.0, ca, sa))
        sec = []
        for j in range(segs_tube):
            b = (j / segs_tube) * math.tau
            sec.append(bm_tire.verts.new(c + rad * (math.cos(b) * tube_r * 0.96) + Vector((math.sin(b) * tube_r * 1.04, 0.0, 0.0))))
        ring_verts.append(sec)
    for i in range(segs_ring):
        s0, s1 = ring_verts[i], ring_verts[(i + 1) % segs_ring]
        for j in range(segs_tube):
            jn = (j + 1) % segs_tube
            bm_tire.faces.new((s0[j], s1[j], s1[jn], s0[jn]))

    # Metallic rim, hub & 16 radial spokes
    bm_metal = bmesh.new()
    rim_r = 0.285
    rim_t = 0.010
    rim_verts = []
    for i in range(segs_ring):
        a = (i / segs_ring) * math.tau
        ca, sa = math.cos(a), math.sin(a)
        c = Vector((0.0, ca * rim_r, sa * rim_r))
        rad = Vector((0.0, ca, sa))
        sec = []
        for j in range(6):
            b = (j / 6) * math.tau
            sec.append(bm_metal.verts.new(c + rad * (math.cos(b) * rim_t) + Vector((math.sin(b) * 0.014, 0.0, 0.0))))
        rim_verts.append(sec)
    for i in range(segs_ring):
        s0, s1 = rim_verts[i], rim_verts[(i + 1) % segs_ring]
        for j in range(6):
            jn = (j + 1) % 6
            bm_metal.faces.new((s0[j], s1[j], s1[jn], s0[jn]))

    # Hub barrel + flanges
    add_tube(bm_metal, Vector((-0.048, 0, 0)), Vector((0.048, 0, 0)), 0.015, 0.015, segs=12)
    add_tube(bm_metal, Vector((-0.032, 0, 0)), Vector((-0.025, 0, 0)), 0.028, 0.028, segs=14)
    add_tube(bm_metal, Vector((0.025, 0, 0)), Vector((0.032, 0, 0)), 0.028, 0.028, segs=14)

    # 16 alternating cross-laced spokes
    for si in range(16):
        a = (si / 16.0) * math.tau
        side = 0.028 if (si % 2 == 0) else -0.028
        a_rim = a + (0.14 if (si % 2 == 0) else -0.14)
        p_hub = Vector((side, math.cos(a) * 0.024, math.sin(a) * 0.024))
        p_rim = Vector((0.0, math.cos(a_rim) * (rim_r - 0.004), math.sin(a_rim) * (rim_r - 0.004)))
        add_tube(bm_metal, p_hub, p_rim, 0.0024, 0.0022, segs=5, cap=False)

    root_wheel = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(root_wheel)
    root_wheel.location = Vector(location)
    if parent is not None:
        root_wheel.parent = parent
    create_mesh_obj(name + "_Tire", bm_tire, mat_tire, parent=root_wheel)
    create_mesh_obj(name + "_RimSpokes", bm_metal, mat_chrome, parent=root_wheel)
    return root_wheel


def main():
    clear_scene()

    # Materials harmonized with Tidehaven coastal palette (sea-sage enamel, brushed steel, warm leather, woven rattan, oak)
    mat_paint = make_material("BikeSageEnamel", (0.18, 0.37, 0.34), metallic=0.18, roughness=0.34)
    mat_chrome = make_material("BikeBrushedSteel", (0.76, 0.78, 0.79), metallic=0.88, roughness=0.26)
    mat_dark_metal = make_material("BikeDarkAlloy", (0.16, 0.17, 0.18), metallic=0.55, roughness=0.46)
    mat_tire = make_material("BikeRubberTire", (0.09, 0.095, 0.10), metallic=0.0, roughness=0.82)
    mat_leather = make_material("BikeWarmLeather", (0.34, 0.19, 0.10), metallic=0.0, roughness=0.58)
    mat_rattan = make_material("BikeWovenRattan", (0.58, 0.43, 0.25), metallic=0.0, roughness=0.80)
    mat_oak = make_material("BikeRackOak", (0.48, 0.34, 0.20), metallic=0.0, roughness=0.72)
    mat_brass = make_material("BikeBrassBell", (0.76, 0.58, 0.24), metallic=0.86, roughness=0.28)
    mat_lamp = make_material("BikeLampLens", (0.96, 0.90, 0.74), metallic=0.0, roughness=0.18)

    root = bpy.data.objects.new("CoastalBicycleRoot", None)
    bpy.context.collection.objects.link(root)

    # Key metric anchors in Godot coords -> g2b()
    p_rear_axle = g2b(0.0, 0.33, -0.54)
    p_bb = g2b(0.0, 0.28, -0.10)
    p_seat_top = g2b(0.0, 0.73, -0.25)
    p_head_bot = g2b(0.0, 0.63, 0.41)
    p_head_top = g2b(0.0, 0.78, 0.36)
    p_head_mid = g2b(0.0, 0.71, 0.385)

    # 1. BikeFrame (painted steel step-through coastal cruiser frame + mudguard + rack + saddle)
    frame_root = bpy.data.objects.new("BikeFrame", None)
    bpy.context.collection.objects.link(frame_root)
    frame_root.parent = root

    bm_paint = bmesh.new()
    # Head tube
    add_tube(bm_paint, p_head_bot, p_head_top, 0.022, 0.022, segs=14)
    # Seat tube (bottom bracket to seat clamp)
    add_tube(bm_paint, p_bb, p_seat_top, 0.018, 0.017, segs=12)
    # Bottom bracket shell
    add_tube(bm_paint, p_bb + Vector((-0.042, 0, 0)), p_bb + Vector((0.042, 0, 0)), 0.024, 0.024, segs=14)
    # Curved step-through down tube (classic graceful coastal cruiser arc!)
    down_pts = [
        p_head_bot + g2b(0, 0.02, -0.01),
        g2b(0.0, 0.48, 0.26),
        g2b(0.0, 0.36, 0.08),
        p_bb,
    ]
    add_curved_tube(bm_paint, down_pts, 0.0185, segs=12)
    # Upper curved mixte stay tube (head top -> mid seat tube)
    top_pts = [
        p_head_top + g2b(0, -0.02, -0.01),
        g2b(0.0, 0.64, 0.16),
        g2b(0.0, 0.56, -0.04),
        g2b(0.0, 0.54, -0.18),
    ]
    add_curved_tube(bm_paint, top_pts, 0.0145, segs=10)
    # Twin chainstays & seatstays to rear dropouts
    for sgn in (-1.0, 1.0):
        add_tube(bm_paint, p_bb + Vector((sgn * 0.028, 0, 0)), p_rear_axle + Vector((sgn * 0.064, 0, 0)), 0.011, 0.0085, segs=8)
        add_tube(bm_paint, p_seat_top + Vector((sgn * 0.015, 0, -0.04)), p_rear_axle + Vector((sgn * 0.064, 0, 0)), 0.0095, 0.008, segs=8)
    # Rear painted fender arch
    add_fender(bm_paint, p_rear_axle, 0.348, -110.0, 62.0, width=0.058)
    # Vintage curved chain guard (right side)
    add_tube(bm_paint, p_bb + Vector((0.056, 0, 0.01)), p_rear_axle + Vector((0.052, 0, 0.01)), 0.032, 0.018, segs=10)
    create_mesh_obj("FramePaintedSteel", bm_paint, mat_paint, parent=frame_root)

    # Chrome seatpost, fender stays & rear luggage rack frame
    bm_fchrome = bmesh.new()
    p_saddle_base = g2b(0.0, 0.85, -0.29)
    add_tube(bm_fchrome, p_seat_top, p_saddle_base, 0.013, 0.013, segs=10)
    # Rear luggage rack side rails & support legs
    for sgn in (-1.0, 1.0):
        p_rk_f = g2b(sgn * 0.072, 0.72, -0.32)
        p_rk_b = g2b(sgn * 0.072, 0.72, -0.74)
        add_tube(bm_fchrome, p_rk_f, p_rk_b, 0.0065, 0.0065, segs=8)
        add_tube(bm_fchrome, p_rk_b, p_rear_axle + Vector((sgn * 0.068, 0, 0)), 0.0055, 0.0055, segs=6)
        add_tube(bm_fchrome, p_rk_f, p_seat_top + Vector((sgn * 0.018, 0, -0.04)), 0.0055, 0.0055, segs=6)
        # Rear fender wire stays
        add_tube(bm_fchrome, p_rear_axle + Vector((sgn * 0.064, 0, 0)), p_rear_axle + g2b(sgn * 0.025, 0.08, -0.34), 0.0032, 0.0032, segs=5)
    add_tube(bm_fchrome, g2b(-0.072, 0.72, -0.74), g2b(0.072, 0.72, -0.74), 0.0065, 0.0065, segs=8)
    add_tube(bm_fchrome, g2b(-0.072, 0.72, -0.32), g2b(0.072, 0.72, -0.32), 0.0065, 0.0065, segs=8)
    create_mesh_obj("FrameChromeHardware", bm_fchrome, mat_chrome, parent=frame_root)

    # Oak wooden slats atop rear coastal luggage rack
    bm_oak = bmesh.new()
    for sx in (-0.048, 0.0, 0.048):
        add_box(bm_oak, g2b(sx, 0.732, -0.53), Vector((0.036, 0.40, 0.011)))
    create_mesh_obj("RearRackOakSlats", bm_oak, mat_oak, parent=frame_root)

    # Contoured touring leather saddle (broad rear, tapered nose + twin coil springs)
    bm_saddle = bmesh.new()
    saddle_pts = [
        g2b(0.0, 0.875, -0.38),
        g2b(0.0, 0.868, -0.31),
        g2b(0.0, 0.866, -0.23),
        g2b(0.0, 0.870, -0.15),
    ]
    # Sculpt contoured saddle profile
    widths = [0.095, 0.088, 0.048, 0.024]
    thick_s = [0.026, 0.024, 0.020, 0.014]
    s_rings = []
    for i, sp in enumerate(saddle_pts):
        w, h = widths[i], thick_s[i]
        ring = []
        for k in range(10):
            a = (k / 10.0) * math.tau
            ring.append(bm_saddle.verts.new(sp + Vector((math.cos(a) * w, 0.0, math.sin(a) * h))))
        s_rings.append(ring)
    for i in range(len(s_rings) - 1):
        for k in range(10):
            kn = (k + 1) % 10
            bm_saddle.faces.new((s_rings[i][k], s_rings[i][kn], s_rings[i + 1][kn], s_rings[i + 1][k]))
    bm_saddle.faces.new(list(reversed(s_rings[0])))
    bm_saddle.faces.new(s_rings[-1])
    create_mesh_obj("TouringSaddle", bm_saddle, mat_leather, parent=frame_root)

    # 2. BikeForkSteering (pivots cleanly at head tube midpoint!)
    fork_pivot = bpy.data.objects.new("BikeForkSteering", None)
    bpy.context.collection.objects.link(fork_pivot)
    fork_pivot.location = p_head_mid
    fork_pivot.parent = root

    def fl(gx, gy, gz):
        return g2b(gx, gy, gz) - p_head_mid

    # Fork blades + front painted fender
    bm_fpaint = bmesh.new()
    for sgn in (-1.0, 1.0):
        f_pts = [
            fl(sgn * 0.026, 0.63, 0.41),
            fl(sgn * 0.048, 0.50, 0.46),
            fl(sgn * 0.056, 0.33, 0.54),
        ]
        add_curved_tube(bm_fpaint, f_pts, lambda u: 0.0125 - 0.004 * u, segs=8)
    add_tube(bm_fpaint, fl(-0.044, 0.625, 0.415), fl(0.044, 0.625, 0.415), 0.015, 0.015, segs=10)
    add_fender(bm_fpaint, fl(0.0, 0.33, 0.54), 0.348, -42.0, 92.0, width=0.058)
    create_mesh_obj("ForkAndFrontFender", bm_fpaint, mat_paint, parent=fork_pivot)

    # Chrome quill stem + swept-back coastal cruiser handlebars + basket struts
    bm_hb = bmesh.new()
    add_tube(bm_hb, fl(0.0, 0.78, 0.36), fl(0.0, 0.99, 0.30), 0.013, 0.012, segs=10)
    add_tube(bm_hb, fl(0.0, 0.99, 0.30), fl(0.0, 1.01, 0.35), 0.013, 0.012, segs=10)
    # Left and right swept-back handlebars (very visible & comfortable in first-person!)
    for sgn in (-1.0, 1.0):
        hb_pts = [
            fl(0.0, 1.01, 0.35),
            fl(sgn * 0.11, 1.02, 0.35),
            fl(sgn * 0.21, 1.015, 0.29),
            fl(sgn * 0.275, 1.005, 0.20),
        ]
        add_curved_tube(bm_hb, hb_pts, 0.0115, segs=10)
        # Brake lever
        add_tube(bm_hb, fl(sgn * 0.19, 1.00, 0.30), fl(sgn * 0.245, 0.975, 0.34), 0.0055, 0.004, segs=6)
        # Front basket metal struts down to fork axle
        add_tube(bm_hb, fl(sgn * 0.095, 0.76, 0.48), fl(sgn * 0.058, 0.34, 0.54), 0.0045, 0.0045, segs=6)
    create_mesh_obj("StemAndHandlebars", bm_hb, mat_chrome, parent=fork_pivot)

    # Warm stitched leather handlebar grips
    bm_grips = bmesh.new()
    for sgn in (-1.0, 1.0):
        add_tube(bm_grips, fl(sgn * 0.225, 1.013, 0.275), fl(sgn * 0.285, 1.003, 0.185), 0.0165, 0.0165, segs=12)
    create_mesh_obj("HandlebarGrips", bm_grips, mat_leather, parent=fork_pivot)

    # Brass handlebar bell (right inner bar, visible in first-person!) + vintage brass headlamp
    bm_brass = bmesh.new()
    bmesh.ops.create_uvsphere(bm_brass, u_segments=12, v_segments=8, radius=0.026, matrix=Matrix.Translation(fl(0.145, 1.042, 0.335)) @ Matrix.Diagonal((1.0, 1.0, 0.78, 1.0)))
    # Headlamp housing mounted above front fender
    add_tube(bm_brass, fl(0.0, 0.70, 0.43), fl(0.0, 0.70, 0.51), 0.024, 0.032, segs=14)
    create_mesh_obj("BrassBellAndLampBody", bm_brass, mat_brass, parent=fork_pivot)

    bm_lens = bmesh.new()
    bmesh.ops.create_uvsphere(bm_lens, u_segments=12, v_segments=8, radius=0.029, matrix=Matrix.Translation(fl(0.0, 0.70, 0.512)) @ Matrix.Diagonal((1.0, 0.45, 1.0, 1.0)))
    create_mesh_obj("FrontLampLens", bm_lens, mat_lamp, parent=fork_pivot)

    # Hand-woven coastal front rattan basket (tapered open basket with top rim — iconic cozy coastal feel!)
    bm_basket = bmesh.new()
    # Bottom floor panel
    add_box(bm_basket, fl(0.0, 0.765, 0.49), Vector((0.26, 0.19, 0.016)))
    # Horizontal woven rattan bands tapering smoothly upward (open top!)
    for bi in range(6):
        u = bi / 5.0
        by = 0.78 + u * 0.175
        bw = 0.135 + u * 0.032
        bd = 0.095 + u * 0.024
        r_b = 0.010 if bi == 5 else 0.0075
        c_pts = [
            fl(-bw, by, 0.49 - bd),
            fl(bw, by, 0.49 - bd),
            fl(bw, by, 0.49 + bd),
            fl(-bw, by, 0.49 + bd),
            fl(-bw, by, 0.49 - bd),
        ]
        for ci in range(4):
            add_tube(bm_basket, c_pts[ci], c_pts[ci + 1], r_b, r_b, segs=6)
    # Vertical corner & wall ribs
    for sx in (-1.0, -0.35, 0.35, 1.0):
        for sz in (-1.0, 1.0):
            p0 = fl(sx * 0.135, 0.77, 0.49 + sz * 0.095)
            p1 = fl(sx * 0.167, 0.955, 0.49 + sz * 0.119)
            add_tube(bm_basket, p0, p1, 0.0065, 0.0065, segs=5)
    create_mesh_obj("FrontRattanBasket", bm_basket, mat_rattan, parent=fork_pivot)

    # 3. BikeFrontWheel (child of BikeForkSteering, centered at front axle)
    build_wheel("BikeFrontWheel", mat_tire, mat_chrome, parent=fork_pivot, location=fl(0.0, 0.33, 0.54))

    # 4. BikeRearWheel (centered at rear axle)
    build_wheel("BikeRearWheel", mat_tire, mat_chrome, parent=root, location=p_rear_axle)

    # 5. BikeCrankset (centered at bottom bracket, spins with pedaling!)
    crank_root = bpy.data.objects.new("BikeCrankset", None)
    bpy.context.collection.objects.link(crank_root)
    crank_root.location = p_bb
    crank_root.parent = root

    bm_crank = bmesh.new()
    # Chainring disc on right side (+X)
    add_tube(bm_crank, Vector((0.044, 0, 0)), Vector((0.052, 0, 0)), 0.088, 0.088, segs=24)
    # Right & left opposing crank arms (16.5 cm)
    add_tube(bm_crank, Vector((0.056, 0, 0)), Vector((0.068, -0.165, 0.0)), 0.011, 0.009, segs=8)
    add_tube(bm_crank, Vector((-0.056, 0, 0)), Vector((-0.068, 0.165, 0.0)), 0.011, 0.009, segs=8)
    create_mesh_obj("CrankArmsAndRing", bm_crank, mat_chrome, parent=crank_root)

    bm_pedals = bmesh.new()
    add_box(bm_pedals, Vector((0.112, -0.165, 0.0)), Vector((0.088, 0.068, 0.022)))
    add_box(bm_pedals, Vector((-0.112, 0.165, 0.0)), Vector((0.088, 0.068, 0.022)))
    create_mesh_obj("Pedals", bm_pedals, mat_dark_metal, parent=crank_root)

    # 6. BikeKickstand (pivots near bottom bracket left side)
    ks_root = bpy.data.objects.new("BikeKickstand", None)
    bpy.context.collection.objects.link(ks_root)
    ks_root.location = g2b(-0.045, 0.27, -0.16)
    ks_root.parent = root
    bm_ks = bmesh.new()
    add_tube(bm_ks, Vector((0, 0, 0)), g2b(-0.08, -0.26, -0.06), 0.007, 0.006, segs=8)
    add_box(bm_ks, g2b(-0.082, -0.262, -0.062), Vector((0.028, 0.024, 0.012)))
    create_mesh_obj("KickstandLeg", bm_ks, mat_dark_metal, parent=ks_root)

    out_path = os.path.abspath("godot/assets/town/coastal_bicycle_g29_cc0.glb")
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=False,
        export_normals=True,
        export_texcoords=True,
        export_materials="EXPORT",
        export_yup=True,
    )
    sz = os.path.getsize(out_path)
    print(f"G29_BICYCLE_EXPORT_OK path={out_path} bytes={sz}")


if __name__ == "__main__":
    main()
