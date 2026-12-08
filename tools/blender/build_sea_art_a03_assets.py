"""
SEA-ART-A03 · CC0-1.0 Blender 5.3.0 Asset Generator for Point Reyes Wreck Curved Hold & Dinghy Bow Trim.
Generates `godot/assets/reef/wreck_assets_a03_cc0.glb` (100% original procedural geometry, CC0-1.0):
  1. WreckCurvedRib_Port     : Curved adzed oak ship-hull rib/frame sweeping from bilge keel to tumblehome gunwale.
  2. WreckCurvedRib_Stbd     : Mirrored curved starboard hull rib (also used for sheared breach stumps).
  3. WreckBrokenStrake_A     : Curved weathered hull strake plank with organic jagged storm-splintered break end.
  4. WreckBrokenStrake_B     : Alternate jagged broken strake plank for varied silhouettes.
  5. WreckBrokenBeam_Curved  : Cambered overhead deck cross-beam with splintered ends & chamfered edges.
  6. WreckSiltDrift_Port     : Organic seabed sand/silt accumulation mound hugging port bilge & floorboards.
  7. WreckSiltDrift_Stbd     : Organic seabed sand/silt accumulation mound hugging starboard breach sill & corner.
  8. WreckHelmWheel_Sculpt   : Refined weathered wooden ship's helm wheel (beveled octagonal-turned rim, hub, 8 turned spokes).
  9. DinghyBowStemTrim       : Subtle curved marine-oak bow stem cap closing the visual bow tip seam on the moored dinghy.

Run:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/blender/build_sea_art_a03_assets.py
"""
import math
import os
import random
import bpy
import bmesh
from mathutils import Vector, Matrix


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_smooth_and_uv(obj, uv_scale=1.0):
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        f.smooth = True
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * uv_scale, co.y * uv_scale
            elif ax >= ay:
                u, v = co.y * uv_scale, co.z * uv_scale
            else:
                u, v = co.x * uv_scale, co.z * uv_scale
            loop[uv_layer].uv = (u, v)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()


def add_vcol(obj, color_fn):
    mesh = obj.data
    vcol = mesh.color_attributes.new(name="Color", type="BYTE_COLOR", domain="CORNER")
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            v = mesh.vertices[mesh.loops[li].vertex_index].co
            c = color_fn(v)
            vcol.data[li].color = (c[0], c[1], c[2], 1.0)


def make_swept_beam(name, spine_pts, half_w_fn, half_t_fn, rng_seed=11, twist_fn=None, color_fn=None):
    """Builds a beveled, organic slightly weathered timber rib/beam along a 3D curve (Godot Y-up -> Blender Z-up)."""
    rng = random.Random(rng_seed)
    bm = bmesh.new()
    # 8-sided chamfered rectangular cross section (looks like adzed aged oak timber, not raw 4-face cube)
    profile_2d = [
        (-0.82, -1.00), (0.82, -1.00),
        (1.00, -0.78), (1.00, 0.78),
        (0.82, 1.00), (-0.82, 1.00),
        (-1.00, 0.78), (-1.00, -0.78),
    ]
    n_prof = len(profile_2d)
    rings = []
    n_pts = len(spine_pts)

    for i, p in enumerate(spine_pts):
        u = i / max(1, n_pts - 1)
        if i == 0:
            tan = (spine_pts[1] - spine_pts[0]).normalized()
        elif i == n_pts - 1:
            tan = (spine_pts[-1] - spine_pts[-2]).normalized()
        else:
            tan = (spine_pts[i + 1] - spine_pts[i - 1]).normalized()

        # Construct stable frame around tangent
        ref = Vector((1.0, 0.0, 0.0)) if abs(tan.x) < 0.85 else Vector((0.0, 1.0, 0.0))
        side = tan.cross(ref).normalized()
        up = side.cross(tan).normalized()
        if twist_fn is not None:
            ang = twist_fn(u)
            ca, sa = math.cos(ang), math.sin(ang)
            side, up = side * ca + up * sa, -side * sa + up * ca

        hw = half_w_fn(u)
        ht = half_t_fn(u)
        ring = []
        for px, py in profile_2d:
            # Subtle organic adze wear / timber warp
            wob = 1.0 + rng.uniform(-0.045, 0.045)
            pt = p + side * (px * hw * wob) + up * (py * ht * wob)
            ring.append(bm.verts.new(pt))
        rings.append(ring)

    bm.verts.ensure_lookup_table()
    for i in range(n_pts - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        for k in range(n_prof):
            kn = (k + 1) % n_prof
            bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
    # End caps
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])

    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    set_smooth_and_uv(obj, 0.9)
    if color_fn is not None:
        add_vcol(obj, color_fn)
    return obj


def build_curved_hull_rib(name, port_sign=1.0, seed=101):
    """
    Blender coordinates: X = ship fore/aft (+X stern), Y = -Godot_Z, Z = Godot_Y (height).
    Wait: glTF exporter converts Blender (X, Y, Z) -> Godot (X, Z, -Y)!
    So for Godot port (+Z_godot) we place points at -Y_blender * port_sign, and height along +Z_blender.
    """
    pts = []
    steps = 11
    for i in range(steps):
        u = i / (steps - 1)
        # Sweep from bilge keel (y_godot=0.05, z_godot=0.72) outward along hull curve to mid-bilge (1.55) and slight tumblehome (1.44 at top 2.74)
        z_g = 0.06 + u * 2.68
        # Classic wooden fishing trawler/schooner curved rib section
        y_g_mag = 0.88 + 0.68 * math.sin(u * math.pi * 0.72) + 0.14 * math.sin(u * math.pi)
        # Slight bilge knee curvature near bottom
        if u < 0.25:
            y_g_mag = 0.55 + (y_g_mag - 0.55) * (u / 0.25) ** 0.72
        y_bl = -y_g_mag * port_sign
        x_bl = 0.015 * math.sin(u * math.pi * 1.5)
        pts.append(Vector((x_bl, y_bl, z_g)))

    def hw(u):
        # X-width of rib (0.082 m half-width -> 16.4 cm stout oak frame, tapering gently near top)
        return 0.088 - 0.016 * u

    def ht(u):
        # Radial thickness (stout bilge knee at bottom, tapering slightly toward gunwale)
        return 0.095 - 0.022 * u

    def col(v):
        # Slightly darker bilge AO near seabed (z < 0.55), weathered silver-oak higher up
        h = max(0.0, min(1.0, v.z / 2.6))
        ao = 0.58 + 0.34 * (h ** 0.65)
        return (ao * 0.94, ao * 0.91, ao * 0.85)

    return make_swept_beam(name, pts, hw, ht, rng_seed=seed, color_fn=col)


def build_broken_strake(name, length=3.2, height=0.25, thick=0.075, curve_bow=0.08, seed=201):
    """
    Curved wooden hull strake plank along X (-length/2 .. +length/2) with organic jagged
    storm-splintered end at +X and subtle longitudinal hull curvature + surface bevel.
    """
    rng = random.Random(seed)
    bm = bmesh.new()
    segs_x = 12
    segs_z = 5  # 5 height bands so the splintered +X end can have genuine ragged timber teeth!
    rings = []

    # Pre-generate jagged splinter offsets for each vertical strip at the +X broken end
    splinter_ext = [rng.uniform(-0.34, 0.22) for _ in range(segs_z + 1)]
    splinter_ext[0] = rng.uniform(-0.28, -0.04)
    splinter_ext[-1] = rng.uniform(-0.32, 0.06)

    for ix in range(segs_x + 1):
        ux = ix / segs_x
        strip_front = []
        strip_back = []
        for iz in range(segs_z + 1):
            uz = iz / segs_z
            # Base X with jagged tooth extension concentrating toward ux -> 1.0
            tooth = splinter_ext[iz] * (ux ** 2.6)
            x = -length * 0.5 + ux * length + tooth
            # Slight hull curve along Y (Blender Y = -Godot Z)
            hull_y = curve_bow * (1.0 - (2.0 * ux - 1.0) ** 2)
            # Subtle aged warp
            warp_y = 0.014 * math.sin(ux * 5.2 + seed) * (uz - 0.5)
            z = (uz - 0.5) * height + 0.008 * math.sin(ux * 4.1 + seed)
            # Slight bevel/taper at splintered tip so ends look fractured, not flat saw-cut!
            t_local = thick * (0.45 if ix == segs_x else (0.78 if ix == segs_x - 1 else 1.0))
            if iz == 0 or iz == segs_z:
                t_local *= 0.82
            vf = bm.verts.new(Vector((x, hull_y + warp_y - t_local * 0.5, z)))
            vb = bm.verts.new(Vector((x, hull_y + warp_y + t_local * 0.5, z)))
            strip_front.append(vf)
            strip_back.append(vb)
        rings.append((strip_front, strip_back))

    bm.verts.ensure_lookup_table()
    # Front and back plank faces
    for ix in range(segs_x):
        f0, b0 = rings[ix]
        f1, b1 = rings[ix + 1]
        for iz in range(segs_z):
            bm.faces.new((f0[iz], f1[iz], f1[iz + 1], f0[iz + 1]))
            bm.faces.new((b0[iz], b0[iz + 1], b1[iz + 1], b1[iz]))
        # Top and bottom plank edges
        bm.faces.new((f0[0], b0[0], b1[0], f1[0]))
        bm.faces.new((f0[-1], f1[-1], b1[-1], b0[-1]))
    # Left (-X) and jagged right (+X) caps
    for iz in range(segs_z):
        f0, b0 = rings[0]
        bm.faces.new((b0[iz], f0[iz], f0[iz + 1], b0[iz + 1]))
        fe, be = rings[-1]
        bm.faces.new((fe[iz], be[iz], be[iz + 1], fe[iz + 1]))

    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    set_smooth_and_uv(obj, 0.85)

    def col(v):
        # Slightly darker weathered grain near broken tip & edges
        u = (v.x + length * 0.5) / max(0.2, length)
        shade = 0.88 - 0.14 * max(0.0, u - 0.65)
        return (shade * 0.92, shade * 0.89, shade * 0.83)

    add_vcol(obj, col)
    return obj


def build_cambered_deck_beam(name, span_z=2.92, seed=301):
    """Slightly arched overhead ship deck cross-beam running across Godot Z (Blender Y)."""
    pts = []
    steps = 11
    for i in range(steps):
        u = i / (steps - 1)
        y_bl = (u - 0.5) * span_z
        # Authentic naval deck camber (+0.11 m gentle crown in center)
        camber = 0.11 * (1.0 - (2.0 * u - 1.0) ** 2)
        x_bl = 0.015 * math.sin(u * math.pi * 2.0)
        pts.append(Vector((x_bl, y_bl, camber)))

    return make_swept_beam(
        name,
        pts,
        lambda u: 0.095 - 0.012 * abs(2.0 * u - 1.0),
        lambda u: 0.088 - 0.010 * abs(2.0 * u - 1.0),
        rng_seed=seed,
        color_fn=lambda v: (0.86, 0.83, 0.77),
    )


def build_silt_drift(name, length_x=3.9, width_z=1.15, max_h=0.34, slope_sign=1.0, seed=401):
    """Organic seabed sand/silt bank drifting softly against the curved hull bilge & over outer floorboards."""
    rng = random.Random(seed)
    bm = bmesh.new()
    nx, ny = 18, 10
    grid = []
    for ix in range(nx + 1):
        ux = ix / nx
        row = []
        for iy in range(ny + 1):
            uy = iy / ny
            x = (ux - 0.5) * length_x
            # Blender Y = -Godot Z
            y = (uy - 0.5) * width_z
            # Bank rises gently toward the hull wall side (uy -> 1 if slope_sign > 0 else uy -> 0) and tapers smoothly to 0 along edges
            wall_t = uy if slope_sign > 0 else (1.0 - uy)
            end_fade = math.sin(ux * math.pi) ** 0.55
            # Soft sand ripple undulations
            rip = 0.028 * math.sin(x * 3.1 + y * 2.4 + seed) + 0.016 * math.cos(x * 6.4 - y * 4.2)
            # Keep perimeter vertices grounded below seabed (-0.06) so zero floating edges!
            if ix == 0 or ix == nx or iy == 0 or iy == ny:
                z = -0.06
            else:
                z = max(-0.04, (max_h * (wall_t ** 1.45) * end_fade) + rip * end_fade)
            row.append(bm.verts.new(Vector((x, y, z))))
        grid.append(row)

    bm.verts.ensure_lookup_table()
    for ix in range(nx):
        for iy in range(ny):
            bm.faces.new((grid[ix][iy], grid[ix + 1][iy], grid[ix + 1][iy + 1], grid[ix][iy + 1]))

    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    set_smooth_and_uv(obj, 0.7)
    add_vcol(obj, lambda v: (0.64, 0.62, 0.54))
    return obj


def build_helm_wheel(name):
    """Weathered wooden mariner's ship helm wheel (beveled rim, central hub, 8 turned spokes with handles)."""
    bm = bmesh.new()
    rim_r = 0.34
    tube_r = 0.028
    segs_ring = 28
    segs_tube = 8

    # Outer rim torus in XZ plane (facing Blender Y)
    ring_verts = []
    for i in range(segs_ring):
        a = (i / segs_ring) * math.tau
        ca, sa = math.cos(a), math.sin(a)
        center = Vector((ca * rim_r, 0.0, sa * rim_r))
        rad_dir = Vector((ca, 0.0, sa))
        side_dir = Vector((0.0, 1.0, 0.0))
        sec = []
        for j in range(segs_tube):
            b = (j / segs_tube) * math.tau
            pt = center + rad_dir * (math.cos(b) * tube_r * 1.15) + side_dir * (math.sin(b) * tube_r * 0.85)
            sec.append(bm.verts.new(pt))
        ring_verts.append(sec)

    for i in range(segs_ring):
        s0 = ring_verts[i]
        s1 = ring_verts[(i + 1) % segs_ring]
        for j in range(segs_tube):
            jn = (j + 1) % segs_tube
            bm.faces.new((s0[j], s1[j], s1[jn], s0[jn]))

    # Central hub barrel
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=14,
        radius1=0.072,
        radius2=0.068,
        depth=0.11,
        matrix=Matrix.Rotation(math.pi * 0.5, 4, "X"),
    )

    # 8 turned spokes protruding past the rim as handles (with 1 broken spoke for wreck realism!)
    for si in range(8):
        ang = (si / 8.0) * math.tau
        is_broken = (si == 2)
        spoke_len = 0.28 if is_broken else 0.46
        mat = (
            Matrix.Rotation(ang, 4, "Y")
            @ Matrix.Translation(Vector((0.0, 0.0, spoke_len * 0.5 + 0.04)))
        )
        bmesh.ops.create_cone(
            bm,
            cap_ends=True,
            cap_tris=False,
            segments=8,
            radius1=0.019,
            radius2=0.013,
            depth=spoke_len,
            matrix=mat,
        )
        if not is_broken:
            # Handle pommel knob beyond the rim
            mat_knob = (
                Matrix.Rotation(ang, 4, "Y")
                @ Matrix.Translation(Vector((0.0, 0.0, 0.44)))
            )
            bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.021, matrix=mat_knob)

    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    set_smooth_and_uv(obj, 1.4)
    add_vcol(obj, lambda v: (0.84, 0.79, 0.71))
    return obj


def build_dinghy_bow_stem_trim(name):
    """
    Subtle curved marine-oak bow stem cap & breast-hook collar fitting neatly around the
    forward stem tip of G08's 4.74 x 1.90 m clinker dinghy (local bow is around Z=+2.28 in Godot -> Y=-2.28 in Blender).
    Zero physics collider — purely closes the visual bow-tip slit and frames the gunwale nose.
    """
    bm = bmesh.new()
    # Curved vertical stem timber post running from waterline up to gunwale nose (+Z_bl = Godot Y)
    pts = [
        Vector((0.0, -2.14, -0.05)),
        Vector((0.0, -2.23, 0.14)),
        Vector((0.0, -2.30, 0.34)),
        Vector((0.0, -2.34, 0.50)),
        Vector((0.0, -2.33, 0.58)),
    ]
    obj = make_swept_beam(
        name,
        pts,
        lambda u: 0.068 - 0.012 * u,
        lambda u: 0.065 - 0.008 * u,
        rng_seed=501,
        color_fn=lambda v: (0.62, 0.42, 0.25),
    )
    return obj


def main():
    clear_scene()
    build_curved_hull_rib("WreckCurvedRib_Port", port_sign=1.0, seed=101)
    build_curved_hull_rib("WreckCurvedRib_Stbd", port_sign=-1.0, seed=102)
    build_broken_strake("WreckBrokenStrake_A", length=3.45, height=0.26, thick=0.08, curve_bow=0.09, seed=201)
    build_broken_strake("WreckBrokenStrake_B", length=2.45, height=0.25, thick=0.08, curve_bow=0.06, seed=202)
    build_cambered_deck_beam("WreckBrokenBeam_Curved", span_z=2.92, seed=301)
    build_silt_drift("WreckSiltDrift_Port", length_x=4.05, width_z=1.18, max_h=0.34, slope_sign=-1.0, seed=401)
    build_silt_drift("WreckSiltDrift_Stbd", length_x=3.55, width_z=1.08, max_h=0.28, slope_sign=1.0, seed=402)
    build_helm_wheel("WreckHelmWheel_Sculpt")
    build_dinghy_bow_stem_trim("DinghyBowStemTrim")

    out_path = os.path.abspath("godot/assets/reef/wreck_assets_a03_cc0.glb")
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=False,
        export_normals=True,
        export_texcoords=True,
        export_vertex_color="ACTIVE",
        export_materials="NONE",
        export_yup=True,
    )
    sz = os.path.getsize(out_path)
    print(f"A03_BLENDER_EXPORT_OK path={out_path} bytes={sz}")


if __name__ == "__main__":
    main()
