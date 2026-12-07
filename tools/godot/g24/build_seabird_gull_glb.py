#!/usr/bin/env python3
"""Build a project-original CC0 articulated coastal gull GLB for TE-G24-COAST-LIFE.

Run via:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/godot/g24/build_seabird_gull_glb.py

Blender space (+Y forward, +Z up, +X right) exports via glTF 2.0 (+Y up) to Godot space
(-Z forward, +Y up, +X right), so Node3D.look_at() points the gull naturally forward.
"""

import hashlib
import json
import math
import os
import bmesh
import bpy
from mathutils import Vector

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
OUT_GLB = os.path.join(REPO_ROOT, "godot", "assets", "glb", "seabird_gull.glb")
OUT_MANIFEST = os.path.join(REPO_ROOT, "godot", "assets", "glb", "seabird_gull_license.json")


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, base_color, roughness=0.68, specular=0.35):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular
    return mat


def make_loft_mesh(name, rings, closed_ends=True, mat_fn=None, materials=None):
    """Build a smooth closed-ring lofted mesh from rings: list of list[(x, y, z)]."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bm_rings = []
    for ring in rings:
        bm_rings.append([bm.verts.new(Vector(p)) for p in ring])
    bm.verts.ensure_lookup_table()

    n_seg = len(bm_rings[0])
    for r_idx in range(len(bm_rings) - 1):
        r0 = bm_rings[r_idx]
        r1 = bm_rings[r_idx + 1]
        for j in range(n_seg):
            jn = (j + 1) % n_seg
            try:
                f = bm.faces.new((r0[j], r0[jn], r1[jn], r1[j]))
                f.smooth = True
                if mat_fn is not None:
                    f.material_index = mat_fn(r_idx, j, n_seg, len(bm_rings) - 1)
            except ValueError:
                pass

    if closed_ends:
        for end_ring, flip in [(bm_rings[0], True), (bm_rings[-1], False)]:
            center = sum((v.co for v in end_ring), Vector((0, 0, 0))) / len(end_ring)
            cv = bm.verts.new(center)
            for j in range(n_seg):
                jn = (j + 1) % n_seg
                verts = (end_ring[jn], end_ring[j], cv) if flip else (end_ring[j], end_ring[jn], cv)
                try:
                    f = bm.faces.new(verts)
                    f.smooth = True
                    if mat_fn is not None:
                        r_i = 0 if flip else len(bm_rings) - 2
                        f.material_index = mat_fn(r_i, j, n_seg, len(bm_rings) - 1)
                except ValueError:
                    pass

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for m in (materials or []):
        obj.data.materials.append(m)
    return obj


def make_body(mats):
    # Loft from rump (y = -0.22) to chest/neck base (y = +0.16)
    # Profile tuples: (y, rx, rz_top, rz_bot, z_center)
    profile = [
        (-0.22, 0.012, 0.010, 0.008,  0.015),
        (-0.16, 0.036, 0.026, 0.022,  0.010),
        (-0.08, 0.062, 0.048, 0.046,  0.004),
        ( 0.00, 0.074, 0.056, 0.058,  0.002),
        ( 0.07, 0.068, 0.050, 0.054,  0.006),
        ( 0.13, 0.046, 0.040, 0.038,  0.018),
        ( 0.17, 0.032, 0.030, 0.028,  0.028),
    ]
    n_seg = 14
    rings = []
    for y, rx, rzt, rzb, zc in profile:
        ring = []
        for j in range(n_seg):
            ang = 2.0 * math.pi * j / n_seg
            cx = math.cos(ang) * rx
            s = math.sin(ang)
            cz = zc + (s * rzt if s >= 0 else s * rzb)
            ring.append((cx, y, cz))
        rings.append(ring)

    # Top saddle (mantle) gets soft gull gray; breast/belly gets crisp coastal white
    def body_mat(r_idx, j, n, total):
        ang = 2.0 * math.pi * (j + 0.5) / n
        if 1 <= r_idx <= 4 and math.sin(ang) > 0.35:
            return 1  # mantle gray
        return 0  # white plumage

    return make_loft_mesh("Body", rings, closed_ends=True, mat_fn=body_mat, materials=mats)


def make_head_assembly(root, mats):
    head_pivot = bpy.data.objects.new("HeadPivot", None)
    head_pivot.location = (0.0, 0.155, 0.026)
    bpy.context.collection.objects.link(head_pivot)
    head_pivot.parent = root

    # Neck + head loft in HeadPivot local space
    profile = [
        (-0.01, 0.032, 0.030, 0.028,  0.000),
        ( 0.03, 0.036, 0.035, 0.030,  0.012),
        ( 0.07, 0.034, 0.036, 0.028,  0.018),
        ( 0.10, 0.024, 0.024, 0.020,  0.015),
        ( 0.12, 0.010, 0.010, 0.009,  0.011),
    ]
    n_seg = 12
    rings = []
    for y, rx, rzt, rzb, zc in profile:
        ring = []
        for j in range(n_seg):
            ang = 2.0 * math.pi * j / n_seg
            s = math.sin(ang)
            ring.append((math.cos(ang) * rx, y, zc + (s * rzt if s >= 0 else s * rzb)))
        rings.append(ring)
    head = make_loft_mesh("Head", rings, closed_ends=True, mat_fn=lambda *_: 0, materials=mats)
    head.parent = head_pivot

    # Hooked yellow coastal gull bill
    bill_profile = [
        (0.105, 0.011, 0.011, 0.010,  0.010),
        (0.140, 0.008, 0.009, 0.008,  0.008),
        (0.168, 0.005, 0.007, 0.005,  0.004),
        (0.184, 0.002, 0.003, 0.002, -0.003),
    ]
    b_rings = []
    for y, rx, rzt, rzb, zc in bill_profile:
        ring = []
        for j in range(8):
            ang = 2.0 * math.pi * j / 8
            s = math.sin(ang)
            ring.append((math.cos(ang) * rx, y, zc + (s * rzt if s >= 0 else s * rzb)))
        b_rings.append(ring)

    def bill_mat(r_idx, j, n, total):
        ang = 2.0 * math.pi * (j + 0.5) / n
        if r_idx == 1 and math.sin(ang) < -0.25:
            return 4  # subtle red gonys spot on lower mandible
        return 3  # golden yellow bill

    bill = make_loft_mesh("Bill", b_rings, closed_ends=True, mat_fn=bill_mat, materials=mats)
    bill.parent = head_pivot

    # Glossy dark eyes
    for side, nm in [(-1.0, "EyeL"), (1.0, "EyeR")]:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=6, radius=0.0065, location=(side * 0.025, 0.074, 0.022))
        eye = bpy.context.active_object
        eye.name = nm
        eye.data.materials.append(mats[2])  # dark charcoal/black
        eye.parent = head_pivot


def make_tail(root, mats):
    tail_pivot = bpy.data.objects.new("TailPivot", None)
    tail_pivot.location = (0.0, -0.195, 0.015)
    bpy.context.collection.objects.link(tail_pivot)
    tail_pivot.parent = root

    # Fanned flat white tail wedge
    profile = [
        ( 0.00, 0.028, 0.007, 0.006, 0.000),
        (-0.07, 0.064, 0.006, 0.005, 0.002),
        (-0.14, 0.095, 0.004, 0.004, 0.004),
    ]
    n_seg = 10
    rings = []
    for y, rx, rzt, rzb, zc in profile:
        ring = []
        for j in range(n_seg):
            ang = 2.0 * math.pi * j / n_seg
            s = math.sin(ang)
            ring.append((math.cos(ang) * rx, y, zc + (s * rzt if s >= 0 else s * rzb)))
        rings.append(ring)
    tail = make_loft_mesh("Tail", rings, closed_ends=True, mat_fn=lambda *_: 0, materials=mats)
    tail.parent = tail_pivot


def make_airfoil_ring(x, y_lead, chord, thickness, camber, z_offset, n_seg=12):
    """Create a cambered airfoil cross-section ring at span station x."""
    pts = []
    for j in range(n_seg):
        # Go around airfoil from leading edge -> upper surface -> trailing edge -> lower surface
        t = j / n_seg
        if t <= 0.5:
            u = t * 2.0  # 0 at leading edge -> 1 at trailing edge
            yc = y_lead - u * chord
            thick = thickness * math.sin(math.pi * math.pow(max(0.0, u), 0.72))
            z = z_offset + camber * math.sin(math.pi * u) + 0.55 * thick
        else:
            u = (1.0 - t) * 2.0  # 1 at trailing edge -> 0 at leading edge
            yc = y_lead - u * chord
            thick = thickness * math.sin(math.pi * math.pow(max(0.0, u), 0.72))
            z = z_offset + camber * math.sin(math.pi * u) - 0.35 * thick
        pts.append((x, yc, z))
    return pts


def make_wings(root, mats):
    for side, prefix in [(-1.0, "Left"), (1.0, "Right")]:
        inner_pivot = bpy.data.objects.new(f"{prefix}InnerWing", None)
        inner_pivot.location = (side * 0.056, 0.035, 0.026)
        bpy.context.collection.objects.link(inner_pivot)
        inner_pivot.parent = root

        # Inner wing (shoulder -> wrist), span = 0.28 m, gentle upward camber
        inner_stations = [
            (0.00, 0.065, 0.165, 0.024, 0.012, 0.000),
            (0.09, 0.072, 0.160, 0.022, 0.014, 0.012),
            (0.19, 0.078, 0.148, 0.018, 0.013, 0.020),
            (0.28, 0.082, 0.132, 0.014, 0.010, 0.024),
        ]
        rings = [make_airfoil_ring(side * s[0], s[1], s[2], s[3], s[4], s[5]) for s in inner_stations]
        if side < 0:
            rings = [list(reversed(r)) for r in rings]

        def inner_mat(r_idx, j, n, total, flip=(side < 0)):
            # Upper wing coverts pale gray, trailing edge & underwing crisp white
            u_idx = (n - 1 - j) if flip else j
            if u_idx < n // 2:
                return 1 if u_idx < (n // 2 - 1) else 0
            return 0

        inner_mesh = make_loft_mesh(f"{prefix}InnerWingMesh", rings, closed_ends=True, mat_fn=inner_mat, materials=mats)
        inner_mesh.parent = inner_pivot

        # Outer wing (wrist -> slender swept primary tip), span = 0.34 m
        outer_pivot = bpy.data.objects.new(f"{prefix}OuterWing", None)
        outer_pivot.location = (side * 0.275, 0.015, 0.024)
        bpy.context.collection.objects.link(outer_pivot)
        outer_pivot.parent = inner_pivot

        outer_stations = [
            (0.00, 0.066, 0.130, 0.013, 0.009,  0.000),
            (0.11, 0.044, 0.112, 0.010, 0.007, -0.004),
            (0.22, 0.005, 0.084, 0.007, 0.004, -0.010),
            (0.30, -0.042, 0.050, 0.005, 0.002, -0.016),
            (0.35, -0.078, 0.018, 0.003, 0.000, -0.020),
        ]
        o_rings = [make_airfoil_ring(side * s[0], s[1], s[2], s[3], s[4], s[5]) for s in outer_stations]
        if side < 0:
            o_rings = [list(reversed(r)) for r in o_rings]

        def outer_mat(r_idx, j, n, total, flip=(side < 0)):
            u_idx = (n - 1 - j) if flip else j
            # Classic coastal gull black primary tips with white mirror at very tip
            if r_idx >= 2:
                return 0 if r_idx == total - 1 and u_idx in (0, 1, n - 1) else 2  # charcoal black tip
            if u_idx < n // 2:
                return 1  # pale mantle gray
            return 0  # white underwing

        outer_mesh = make_loft_mesh(f"{prefix}OuterWingMesh", o_rings, closed_ends=True, mat_fn=outer_mat, materials=mats)
        outer_mesh.parent = outer_pivot


def make_legs(root, mats):
    # Subtle tucked orange-yellow feet underneath rump
    for side, nm in [(-1.0, "FootL"), (1.0, "FootR")]:
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(side * 0.024, -0.105, -0.036))
        foot = bpy.context.active_object
        foot.name = nm
        foot.scale = (0.010, 0.042, 0.007)
        foot.data.materials.append(mats[3])
        foot.parent = root


def main():
    clear_scene()
    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)

    # Coastal gull palette (linear-friendly PBR base colors)
    m_white = make_mat("GullWhitePlumage", (0.90, 0.90, 0.88), roughness=0.72, specular=0.28)
    m_gray  = make_mat("GullMantleGray",   (0.54, 0.59, 0.63), roughness=0.70, specular=0.30)
    m_black = make_mat("GullPrimaryTip",   (0.08, 0.09, 0.11), roughness=0.52, specular=0.45)
    m_bill  = make_mat("GullBillYellow",   (0.86, 0.62, 0.14), roughness=0.46, specular=0.48)
    m_spot  = make_mat("GullGonysRed",     (0.76, 0.16, 0.11), roughness=0.48, specular=0.45)
    mats = [m_white, m_gray, m_black, m_bill, m_spot]

    root = bpy.data.objects.new("GullRoot", None)
    bpy.context.collection.objects.link(root)

    body = make_body(mats)
    body.parent = root
    make_head_assembly(root, mats)
    make_tail(root, mats)
    make_wings(root, mats)
    make_legs(root, mats)

    # Export clean glTF 2.0 binary
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        export_yup=True,
        export_apply=False,
        export_materials="EXPORT",
    )

    with open(OUT_GLB, "rb") as f:
        data = f.read()
    sha = hashlib.sha256(data).hexdigest()

    tri_count = 0
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            tri_count += sum(len(p.vertices) - 2 for p in obj.data.polygons)

    manifest = {
        "schemaVersion": "1.0.0",
        "stage": "TE-G24-COAST-LIFE",
        "asset": "godot/assets/glb/seabird_gull.glb",
        "generator": "tools/godot/g24/build_seabird_gull_glb.py",
        "license": "CC0-1.0",
        "origin": "Project-original procedural Blender mesh (no third-party source asset)",
        "wingspanM": 1.36,
        "bodyLengthM": 0.52,
        "triangles": tri_count,
        "bytes": len(data),
        "sha256": sha,
        "articulatedPivots": [
            "HeadPivot",
            "TailPivot",
            "LeftInnerWing",
            "LeftOuterWing",
            "RightInnerWing",
            "RightOuterWing",
        ],
    }
    with open(OUT_MANIFEST, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2, ensure_ascii=False)
        f.write("\n")
    print("BUILT_SEABIRD_GLB", json.dumps(manifest))


if __name__ == "__main__":
    main()
