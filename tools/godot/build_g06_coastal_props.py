# TE-G06 Blender 5.3 Procedural Sculpted Coastal Foraging & Cozy Seaside Grocery Props Builder
# License: CC0-1.0 (100% original procedural geometry & PBR materials).
# Output: godot/assets/glb/coastal_forage_props.glb

import bpy, bmesh, math, os
from mathutils import Vector, Matrix

OUT_GLB = "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G06/godot/assets/glb/coastal_forage_props.glb"

bpy.ops.wm.read_factory_settings(use_empty=True)

def make_mat(name, color, roughness=0.5, metallic=0.0, alpha=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if alpha < 0.99:
        bsdf.inputs["Alpha"].default_value = alpha
        m.blend_method = 'BLEND' if hasattr(m, 'blend_method') else None
    return m

def ground_obj(obj):
    bpy.context.view_layer.update()
    bbox = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    min_z = min(v.z for v in bbox)
    obj.location.z -= min_z

def set_smooth(obj):
    for p in obj.data.polygons:
        p.use_smooth = True

# Materials
m_scallop = make_mat("ScallopShell", (0.91, 0.81, 0.71), roughness=0.32, metallic=0.03)
m_conch = make_mat("SpiralConch", (0.84, 0.63, 0.50), roughness=0.36, metallic=0.02)
m_seaglass = make_mat("FrostedSeaGlass", (0.31, 0.76, 0.74), roughness=0.22, metallic=0.0, alpha=0.84)
m_wood_shelf = make_mat("DriftwoodShelf", (0.44, 0.34, 0.24), roughness=0.78)
m_wood_crate = make_mat("CedarCrate", (0.52, 0.39, 0.26), roughness=0.82)
m_basket = make_mat("SeagrassBasket", (0.64, 0.54, 0.38), roughness=0.88)
m_linen_blue = make_mat("CoastalLinenBlue", (0.34, 0.50, 0.56), roughness=0.90)
m_linen_cream = make_mat("CoastalLinenCream", (0.86, 0.82, 0.74), roughness=0.88)
m_stoneware = make_mat("GlazedStoneware", (0.76, 0.73, 0.67), roughness=0.35)
m_stoneware_teal = make_mat("TealStoneware", (0.24, 0.48, 0.50), roughness=0.28)
m_glass_amber = make_mat("AmberGlass", (0.58, 0.34, 0.14), roughness=0.14, alpha=0.78)
m_glass_clear = make_mat("JarGlass", (0.82, 0.90, 0.89), roughness=0.12, alpha=0.58)
m_cork = make_mat("JarCork", (0.56, 0.42, 0.28), roughness=0.92)
m_salt = make_mat("SeaSaltFill", (0.93, 0.92, 0.88), roughness=0.85)

# 1. Sculpted 11-rib Fluted Coastal Scallop Shell (~13cm wide)
def build_scallop():
    bm = bmesh.new()
    rings = 14
    segs = 44
    verts_grid = []
    for r_i in range(rings):
        t = r_i / (rings - 1)
        row = []
        for s_i in range(segs):
            u = s_i / (segs - 1) # 0..1 across fan (-68 deg to +68 deg)
            ang = math.radians(-68.0 + 136.0 * u)
            # Fluted radial ribs (11 pronounced scallop ridges!)
            flute = 0.0045 * math.sin(u * 11.0 * math.pi * 2.0) * math.sin(t * math.pi)
            rad = (0.008 + 0.068 * t) * (1.0 + 0.04 * math.cos(u * 11.0 * math.pi * 2.0) * t)
            x = rad * math.sin(ang)
            y = rad * math.cos(ang) - 0.036
            dome = 0.024 * math.sin(t * math.pi) * (0.45 + 0.55 * math.cos(ang * 0.9)) + flute
            row.append(bm.verts.new((x, y, max(0.0, dome))))
        verts_grid.append(row)
    for r_i in range(rings - 1):
        for s_i in range(segs - 1):
            bm.faces.new((verts_grid[r_i][s_i], verts_grid[r_i+1][s_i], verts_grid[r_i+1][s_i+1], verts_grid[r_i][s_i+1]))
    # Give slight thickness via solidify
    me = bpy.data.meshes.new("forage_scallop_shell")
    bm.to_mesh(me); bm.free()
    obj = bpy.data.objects.new("forage_scallop_shell", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(m_scallop)
    mod = obj.modifiers.new("Solid", 'SOLIDIFY')
    mod.thickness = 0.0035
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier="Solid")
    set_smooth(obj)
    ground_obj(obj)
    return obj

# 2. Logarithmic Spiral Sea Conch (~15cm long)
def build_conch():
    bm = bmesh.new()
    steps = 72
    tube_segs = 14
    rings = []
    for i in range(steps):
        t = i / (steps - 1) # 0 = pointed tip, 1 = wide flared lip
        theta = t * 4.2 * math.pi * 2.0
        # Axis progresses along X from tip to aperture
        ax = -0.072 + 0.145 * (t ** 1.15)
        helix_r = 0.004 + 0.024 * (t ** 1.45)
        tube_r = 0.003 + 0.030 * (t ** 1.35) * (1.0 + 0.12 * math.sin(theta * 3.0))
        cy = helix_r * math.cos(theta)
        cz = helix_r * math.sin(theta)
        ring = []
        for j in range(tube_segs):
            phi = j / tube_segs * math.pi * 2.0
            # Ribbed ridges along spiral shell
            rib = 1.0 + 0.08 * math.cos(phi * 5.0)
            px = ax + tube_r * 0.42 * math.cos(phi)
            py = cy + tube_r * rib * math.cos(phi + theta)
            pz = cz + tube_r * rib * math.sin(phi + theta)
            ring.append(bm.verts.new((px, py, pz)))
        rings.append(ring)
    for i in range(steps - 1):
        for j in range(tube_segs):
            jn = (j + 1) % tube_segs
            bm.faces.new((rings[i][j], rings[i+1][j], rings[i+1][jn], rings[i][jn]))
    # Cap tip and aperture
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    me = bpy.data.meshes.new("forage_spiral_conch")
    bm.to_mesh(me); bm.free()
    obj = bpy.data.objects.new("forage_spiral_conch", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(m_conch)
    set_smooth(obj)
    ground_obj(obj)
    return obj

# 3. Organic Tumbled Beach Sea-Glass Pebble (~8cm)
def build_seaglass():
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=0.044)
    obj = bpy.context.active_object
    obj.name = "forage_sea_glass_pebble"
    for v in obj.data.vertices:
        p = v.co
        # Smooth organic wave-worn faceted pebble shape
        wobble = 1.0 + 0.14 * math.sin(p.x * 42.0 + p.y * 29.0) + 0.09 * math.cos(p.z * 55.0 - p.x * 24.0)
        p.x *= 1.24 * wobble
        p.y *= 0.94 * wobble
        p.z *= 0.46 * (1.0 + 0.10 * math.sin(p.x * 30.0))
    obj.data.materials.append(m_seaglass)
    set_smooth(obj)
    ground_obj(obj)
    return obj

def add_box(parent, name, size, loc, mat, rot=(0,0,0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    o.data.materials.append(mat)
    o.parent = parent
    return o

def add_cyl(parent, name, r, h, loc, mat, segs=18, rot=(0,0,0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=r, depth=h, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(mat)
    set_smooth(o)
    o.parent = parent
    return o

# 4. Cozy 3-Tier Seaside Grocery Display Shelf (stocked with coastal goods!)
def build_grocery_shelf():
    root = bpy.data.objects.new("grocery_display_shelf", None)
    bpy.context.collection.objects.link(root)
    # 4 vertical posts
    for sx in (-0.56, 0.56):
        for sy in (-0.19, 0.19):
            add_box(root, f"post_{sx}_{sy}", (0.045, 0.045, 1.56), (sx, sy, 0.78), m_wood_shelf)
    # 4 shelves
    for sz in (0.14, 0.56, 0.98, 1.40):
        add_box(root, f"shelf_{sz}", (1.16, 0.40, 0.032), (0, 0, sz), m_wood_shelf)
    # Back slats
    for bx in (-0.36, 0.0, 0.36):
        add_box(root, f"back_{bx}", (0.08, 0.015, 1.44), (bx, -0.20, 0.78), m_wood_crate)
    # Stocked goods on shelves!
    # Shelf 1 (bottom): folded linen stacks & baskets
    add_box(root, "linen_stack_1", (0.30, 0.24, 0.09), (-0.32, 0.0, 0.20), m_linen_blue)
    add_box(root, "linen_stack_2", (0.28, 0.22, 0.08), (-0.32, 0.0, 0.285), m_linen_cream)
    add_cyl(root, "bot_basket", 0.16, 0.22, (0.28, 0.0, 0.265), m_basket, 20)
    # Shelf 2 (mid-low): glazed stoneware pitchers & bowls
    add_cyl(root, "pitcher_1", 0.075, 0.22, (-0.36, 0.02, 0.685), m_stoneware, 20)
    add_cyl(root, "pitcher_2", 0.068, 0.19, (-0.16, -0.02, 0.67), m_stoneware_teal, 20)
    add_cyl(root, "bowl_1", 0.10, 0.07, (0.14, 0.02, 0.61), m_stoneware, 20)
    add_cyl(root, "bowl_2", 0.09, 0.065, (0.14, 0.02, 0.665), m_stoneware_teal, 20)
    add_box(root, "linen_roll", (0.24, 0.18, 0.10), (0.38, 0.0, 0.625), m_linen_cream)
    # Shelf 3 (mid-high): amber glass bottles & apothecary jars
    for idx, bx in enumerate((-0.42, -0.28, -0.14, 0.05, 0.22, 0.38)):
        mat = m_glass_amber if idx % 2 == 0 else m_glass_clear
        h = 0.21 if idx % 3 != 0 else 0.16
        add_cyl(root, f"bottle_{idx}", 0.044, h, (bx, 0.0, 0.996 + h * 0.5), mat, 16)
        add_cyl(root, f"cork_{idx}", 0.026, 0.032, (bx, 0.0, 0.996 + h + 0.014), m_cork, 12)
    # Top shelf: linen bolts + teal vase
    add_cyl(root, "top_vase", 0.085, 0.26, (-0.28, 0.0, 1.545), m_stoneware_teal, 20)
    add_box(root, "top_linen_a", (0.32, 0.24, 0.08), (0.22, 0.0, 1.456), m_linen_cream)
    add_box(root, "top_linen_b", (0.28, 0.22, 0.07), (0.22, 0.0, 1.53), m_linen_blue)
    return root

# 5. Slatted Coastal Wooden Crate
def build_crate():
    root = bpy.data.objects.new("grocery_wooden_crate", None)
    bpy.context.collection.objects.link(root)
    add_box(root, "crate_bottom", (0.50, 0.36, 0.024), (0, 0, 0.012), m_wood_crate)
    for sx in (-0.23, 0.23):
        for sy in (-0.16, 0.16):
            add_box(root, f"cp_{sx}_{sy}", (0.035, 0.035, 0.32), (sx, sy, 0.16), m_wood_shelf)
    for sz in (0.07, 0.17, 0.27):
        add_box(root, f"slat_f_{sz}", (0.52, 0.018, 0.07), (0, 0.18, sz), m_wood_crate)
        add_box(root, f"slat_b_{sz}", (0.52, 0.018, 0.07), (0, -0.18, sz), m_wood_crate)
        add_box(root, f"slat_l_{sz}", (0.018, 0.36, 0.07), (-0.25, 0, sz), m_wood_crate)
        add_box(root, f"slat_r_{sz}", (0.018, 0.36, 0.07), (0.25, 0, sz), m_wood_crate)
    # Rolled coastal textiles inside crate
    add_cyl(root, "crate_roll_1", 0.065, 0.30, (-0.10, 0.0, 0.14), m_linen_blue, 16, (math.pi*0.5, 0, 0.15))
    add_cyl(root, "crate_roll_2", 0.065, 0.30, (0.08, 0.0, 0.14), m_linen_cream, 16, (math.pi*0.5, 0, -0.12))
    return root

# 6. Woven Coastal Seagrass Basket
def build_basket():
    root = bpy.data.objects.new("grocery_woven_basket", None)
    bpy.context.collection.objects.link(root)
    for i in range(6):
        r = 0.16 + 0.025 * (i / 5.0)
        add_cyl(root, f"ring_{i}", r, 0.055, (0, 0, 0.028 + i * 0.052), m_basket, 22)
    return root

# 7. Counter Glass Jar Trio
def build_jar_trio():
    root = bpy.data.objects.new("grocery_jar_trio", None)
    bpy.context.collection.objects.link(root)
    specs = [(-0.11, 0.0, 0.044, 0.15, m_glass_clear, m_salt), (0.0, 0.04, 0.048, 0.18, m_glass_amber, m_salt), (0.11, -0.02, 0.040, 0.13, m_glass_clear, m_conch)]
    for i, (x, y, r, h, gm, fm) in enumerate(specs):
        add_cyl(root, f"jar_{i}", r, h, (x, y, h * 0.5), gm, 16)
        add_cyl(root, f"fill_{i}", r * 0.84, h * 0.62, (x, y, h * 0.32), fm, 14)
        add_cyl(root, f"cork_{i}", r * 0.72, 0.032, (x, y, h + 0.012), m_cork, 14)
    return root

build_scallop()
build_conch()
build_seaglass()
build_grocery_shelf()
build_crate()
build_basket()
build_jar_trio()

os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format='GLB', export_apply=True)
print("EXPORTED:", OUT_GLB, os.path.getsize(OUT_GLB), "bytes")
