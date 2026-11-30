"""Build the isolated A2 Cycles scene and bake linear diffuse indirect light."""
from pathlib import Path
import json
import math
import sys

import bpy
import numpy as np
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).parent))
from plan import partition_x, east, south, north, floor, wall_t

ASSETS = ROOT / 'web/assets/lighting-a2'
SOURCE = ROOT / 'art/lighting-a2'
TILE, PAD = 256, 8
SIZE = (3 * TILE, 2 * TILE)
X = (partition_x + .065, east - wall_t / 2 + .025)
Y = (south + wall_t / 2 - .025, north - wall_t / 2 + .025)
Z = (floor, floor + 4.72)
MID = (south + north) / 2
AXES = ((0, 1), (0, 2), (0, 2), (1, 2), (0, 1), (0, 1))
DOMAINS = ((X, Y), (X, Z), (X, Z), (Y, Z), (X, (Y[0], MID)), (X, (MID, Y[1])))
LIMIT = 12.0


def clip(poly, axis, edge, sign):
    output = []
    for a, b in zip(poly, poly[1:] + poly[:1]):
        da, db = (a[axis] - edge) * sign, (b[axis] - edge) * sign
        if da >= 0:
            output.append(a)
        if (da < 0) != (db < 0):
            output.append(a.lerp(b, da / (da - db)))
    return output


def project(chart, point):
    uv = [(point[axis] - lo) / (hi - lo)
          for axis, (lo, hi) in zip(AXES[chart], DOMAINS[chart])]
    return tuple((tile * TILE + PAD + coord * (TILE - 2 * PAD)) / size
                 for tile, coord, size in zip((chart % 3, chart // 3), uv, SIZE))


def set_sky(scene):
    source = bpy.data.images.load(str(ASSETS / 'kloofendal.hdr'))
    w, h = source.size
    data = np.empty(w * h * 4, dtype='f')
    source.pixels.foreach_get(data)
    data = data.reshape(h, w, 4)
    luminance = data[:, :, :3] @ np.array([.2126, .7152, .0722], dtype='f')
    print('SOURCE RGBE LUMINANCE', np.percentile(luminance, [1, 50, 99, 100]), flush=True)
    if luminance.max() < 16:
        raise RuntimeError('Source is not scene-referred HDR')
    source.pack()
    source.filepath = '//kloofendal.hdr'
    scene.world = bpy.data.worlds.new('Kloofendal daylight scatter')
    scene.world.use_nodes = True
    nodes = scene.world.node_tree.nodes
    links = scene.world.node_tree.links
    env = nodes.new('ShaderNodeTexEnvironment')
    env.image = source

    # Preserve the linear sky. Limit the solar disc, already supplied by the
    # shadow-casting directional light, before it can add a second sun.
    level = nodes.new('ShaderNodeVectorMath')
    level.operation = 'DOT_PRODUCT'
    level.inputs[1].default_value = (.2126, .7152, .0722)
    links.new(env.outputs['Color'], level.inputs[0])
    peak = nodes.new('ShaderNodeMath')
    peak.operation = 'MAXIMUM'
    peak.inputs[1].default_value = LIMIT
    links.new(level.outputs['Value'], peak.inputs[0])
    factor = nodes.new('ShaderNodeMath')
    factor.operation = 'DIVIDE'
    factor.inputs[0].default_value = LIMIT
    links.new(peak.outputs[0], factor.inputs[1])
    limited = nodes.new('ShaderNodeVectorMath')
    limited.operation = 'SCALE'
    links.new(factor.outputs[0], limited.inputs['Scale'])
    links.new(env.outputs['Color'], limited.inputs[0])
    links.new(limited.outputs['Vector'], nodes['Background'].inputs['Color'])
    nodes['Background'].inputs['Strength'].default_value = .50


def chart_faces():
    pairs = []
    a, b = X
    s, n = Y
    pairs.append((0, [Vector((x, y, floor + .002)) for x, y in ((a,s),(b,s),(b,n),(a,n))]))
    dg = bpy.context.evaluated_depsgraph_get()
    for ob in bpy.context.scene.objects:
        name = ob.name
        if not name.startswith('Structure |'):
            continue
        o = ob.evaluated_get(dg)
        mesh = o.to_mesh()
        matrix = ob.matrix_world
        for p in mesh.polygons:
            material = mesh.materials[p.material_index].name
            normal = (matrix.to_3x3() @ p.normal).normalized()
            if material == 'Interior lime':
                if 'Porch elevation' in name and normal.y > .99: chart = 1
                elif 'Kitchen elevation' in name and normal.y < -.99: chart = 2
                elif 'Sea elevation' in name and normal.x < -.99: chart = 3
                else: continue
            elif material == 'Roof lining' and normal.z < -.8 and abs(normal.y) > .25:
                chart = 4 if normal.y > 0 else 5
            else:
                continue
            points = [matrix @ mesh.vertices[i].co for i in p.vertices]
            for axis, (lo, hi) in zip(AXES[chart], DOMAINS[chart]):
                points = clip(clip(points, axis, lo, 1), axis, hi, -1)
            if len(points) >= 3:
                pairs.append((chart, [v + normal * .0015 for v in points]))
        o.to_mesh_clear()
    if {c for c, _ in pairs} != set(range(6)):
        raise RuntimeError(f'Missing receiver surface: {sorted({c for c, _ in pairs})}')
    return pairs


def create_receivers(image, pairs):
    vertices, faces = [], []
    for chart, polygon in pairs:
        faces.append(tuple(range(len(vertices), len(vertices) + len(polygon))))
        vertices.extend(polygon)
    mesh = bpy.data.meshes.new('Six architectural charts')
    mesh.from_pydata(vertices, [], faces)
    uv = mesh.uv_layers.new(name='A2_Indirect_Atlas')
    for polygon, (chart, _) in zip(mesh.polygons, pairs):
        for i in polygon.loop_indices:
            uv.data[i].uv = project(chart, vertices[mesh.loops[i].vertex_index])
    mesh.update()
    obj = bpy.data.objects.new('A2 | daylight receivers', mesh)
    bpy.context.collection.objects.link(obj)
    # Original surfaces retain the source PBR. A pure-white proxy measures
    # illumination without carrying its own wood grain, tint, or AO.
    material = bpy.data.materials.new('Indirect-only bake receiver')
    material.use_nodes = True
    nodes = material.node_tree.nodes
    nodes.clear()
    diffuse = nodes.new('ShaderNodeBsdfDiffuse')
    diffuse.inputs['Color'].default_value = (1, 1, 1, 1)
    # Camera/bake rays see the white receiver. Scatter rays pass through to
    # the authored surface just behind it, preserving realistic bounce color.
    lightpath = nodes.new('ShaderNodeLightPath')
    mix = nodes.new('ShaderNodeMixShader')
    transparent = nodes.new('ShaderNodeBsdfTransparent')
    output = nodes.new('ShaderNodeOutputMaterial')
    links = material.node_tree.links
    links.new(lightpath.outputs['Is Camera Ray'], mix.inputs[0])
    links.new(transparent.outputs[0], mix.inputs[1])
    links.new(diffuse.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], output.inputs[0])
    target = nodes.new('ShaderNodeTexImage')
    target.image = image
    nodes.active = target
    mesh.materials.append(material)
    return obj


def prepare():
    scene = bpy.context.scene
    for ob in list(scene.objects):
        if ob.type != 'MESH' or not ob.name.startswith(('Structure |', 'Sash |', 'Joinery | roof', 'Chimney', 'Pergola')):
            bpy.data.objects.remove(ob, do_unlink=True)
        elif any(m.name == 'Casement glass' for m in ob.data.materials):
            bpy.data.objects.remove(ob, do_unlink=True)
    bpy.data.orphans_purge(do_recursive=True)
    set_sky(scene)
    sun = bpy.data.lights.new('Browser sun | direct, participates in bounce', 'SUN')
    sun.energy = 2.98
    sun.color = (1, .855, .665)
    sun.angle = math.radians(.55)
    ob = bpy.data.objects.new(sun.name, sun)
    bpy.context.collection.objects.link(ob)
    ob.rotation_euler = Vector((-12.5, 16, -15)).to_track_quat('-Z', 'Y').to_euler()
    # Coarse neutral ground outside the windows gives the sky a bounce surface.
    bpy.ops.mesh.primitive_plane_add(size=100, location=(-5, 4, 2.10))
    ground = bpy.context.object
    ground.name = 'A2 | simplified exterior ground for bounce'
    mat = bpy.data.materials.new('Coastal ground bounce')
    mat.use_nodes = True
    mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.31, .32, .22, 1)
    mat.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = .9
    ground.data.materials.append(mat)
    image = bpy.data.images.new('A2 linear daylight atlas', *SIZE, alpha=False, float_buffer=True)
    image.colorspace_settings.name = 'Non-Color'
    obj = create_receivers(image, chart_faces())
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 36
    scene.cycles.max_bounces = 8
    scene.cycles.diffuse_bounces = 5
    scene.cycles.transparent_max_bounces = 12
    scene.cycles.use_adaptive_sampling = False
    scene.render.bake.use_pass_direct = False
    scene.render.bake.use_pass_color = False
    scene.render.bake.use_pass_indirect = True
    scene.render.bake.margin = 5
    scene.render.bake.margin_type = 'EXTEND'
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE / 'Cycles indirect daylight.blend'), compress=True)
    return image


def bake(image):
    bpy.ops.object.bake(type='DIFFUSE', uv_layer='A2_Indirect_Atlas')
    data = np.empty(SIZE[0] * SIZE[1] * 4, dtype='f')
    image.pixels.foreach_get(data)
    data = data.reshape(SIZE[1], SIZE[0], 4)
    assert np.isfinite(data).all() and np.max(data[:, :, :3]) > .03
    print('ATLAS', [np.percentile(data[j//3*TILE:(j//3+1)*TILE, j%3*TILE:(j%3+1)*TILE,:3], [50, 90, 99]).round(4).tolist() for j in range(6)], flush=True)
    data[:, :, 3] = 1
    data.clip(0, 64).astype('<f2').tofile(ASSETS / 'daylight.rgba16f')
    (ASSETS / 'charts.json').write_text(json.dumps(dict(tile=TILE, padding=PAD, size=SIZE, domains=DOMAINS, axes=AXES), indent=2)+'\n')


atlas = bpy.data.images.get('A2 linear daylight atlas')
bake(atlas or prepare())
