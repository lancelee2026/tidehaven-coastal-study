"""Bake white diffuse probes from the A3 Cycles scene for the A4 living room."""
from pathlib import Path
import argparse
import json
import math
import sys
from tempfile import TemporaryDirectory

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from plan import depth, floor, ridge, wall
from render_a3 import ROOT

OUTPUT = ROOT / 'web/assets/lighting-a4'
GRID = (10, 8, 7)  # X, plan Y, fraction between floor and roof at plan Y.
X = (-8.86, -.28)
Y = (.29, 6.38)
BOTTOM = floor + .09
ROOF_CLEARANCE = .19
AXES = ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))
FIXED = ('Structure |', 'Joinery | roof', 'Sash |', 'Chimney and eaves',
         'Pergola |', 'Hearth |')


def set_stage(scene):
    # Work on an unsaved derivative of A3. Preserve the linked fixed shell,
    # its authored bounce colors, the porch occluders and the benchmark lights.
    # Movable furniture and glass are removed from the irradiance stage.
    include = ('Cabinet | blue inset fronts', 'Cabinet | open racks and brackets',
               'A3 | range fillers', 'A3 | worktops fitted')
    for collection in scene.collection.children:
        for obj in list(collection.objects):
            if obj.type != 'MESH':
                continue
            glass = any(m and m.name == 'Casement glass' for m in obj.data.materials)
            if not obj.name.startswith(FIXED + include) or glass:
                collection.objects.unlink(obj)
    for obj in list(scene.collection.objects):
        if obj.type == 'MESH':
            scene.collection.objects.unlink(obj)

    # Neutralizing the visible environment is unnecessary for diffuse paths.
    # A simple ground plane supplies the exterior ground bounce at the openings.
    bpy.ops.mesh.primitive_plane_add(size=100, location=(-5, 4, 2.10))
    mat = bpy.data.materials.new('Exterior bounce ground')
    mat.use_nodes = True
    mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.25, .27, .19, 1)
    bpy.context.object.data.materials.append(mat)
    bpy.context.view_layer.update()
    if not any(o.name.startswith('Structure | roof and gables') for o in scene.objects):
        raise RuntimeError('A3 linked structure did not load')


def samples():
    for z in np.linspace(0, 1, GRID[2]):
        for y in np.linspace(*Y, GRID[1]):
            roof = floor + ridge - (ridge - wall) * abs(2 * y / depth - 1)
            for x in np.linspace(*X, GRID[0]):
                yield Vector((x, y, BOTTOM + z * (roof - ROOF_CLEARANCE - BOTTOM)))


def receivers(points=None):
    # Each 8 px tile holds one 4 x 4 px quad. All tiles are disjoint, with
    # two unused texels on every edge. They are only an offline measurement grid.
    tile, columns = 8, 64
    points = list(samples() if points is None else points)
    count = len(points) * len(AXES)
    width, height = columns * tile, math.ceil(count / columns) * tile
    vertices, faces, cells = [], [], []
    for point in points:
        for axis in AXES:
            cell = len(faces)
            cells.append(((cell % columns) * tile, (cell // columns) * tile))
            n = Vector(axis)
            u = n.cross(Vector((0, 1, 0) if n.z else (0, 0, 1))) * .013
            v = n.cross(u)
            origin = point + n * .027
            start = len(vertices)
            vertices.extend((origin-u-v, origin+u-v, origin+u+v, origin-u+v))
            faces.append(tuple(range(start, start+4)))

    mesh = bpy.data.meshes.new('A4 oriented diffuse receivers')
    mesh.from_pydata(vertices, [], faces)
    uv = mesh.uv_layers.new(name='Probe measurements')
    for poly, (x, y) in zip(mesh.polygons, cells):
        for loop, (u, v) in zip(poly.loop_indices, ((2, 2), (6, 2), (6, 6), (2, 6))):
            uv.data[loop].uv = ((x+u)/width, (y+v)/height)
    obj = bpy.data.objects.new('A4 | probe measurement faces', mesh)
    bpy.context.scene.collection.objects.link(obj)

    # Measure a white Lambert response. Transport rays pass through the
    # synthetic receivers to sample the existing architecture.
    image = bpy.data.images.new('A4 linear probe bake', width, height, float_buffer=True)
    image.colorspace_settings.name = 'Non-Color'
    mat = bpy.data.materials.new('White Lambert probes')
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    nodes.clear()
    diffuse = nodes.new('ShaderNodeBsdfDiffuse')
    diffuse.inputs['Color'].default_value = (1, 1, 1, 1)
    diffuse.inputs['Roughness'].default_value = 0
    transparent = nodes.new('ShaderNodeBsdfTransparent')
    ray = nodes.new('ShaderNodeLightPath')
    mix = nodes.new('ShaderNodeMixShader')
    links.new(ray.outputs['Is Camera Ray'], mix.inputs[0])
    links.new(transparent.outputs[0], mix.inputs[1])
    links.new(diffuse.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], nodes.new('ShaderNodeOutputMaterial').inputs['Surface'])
    target = nodes.new('ShaderNodeTexImage')
    target.image = image
    nodes.active = target
    mesh.materials.append(mat)
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    return obj, image, cells


def measure(scene, image, cells, *, indirect, min_peak=.03):
    bake = scene.render.bake
    bake.use_pass_color = False
    bake.use_pass_direct = not indirect
    bake.use_pass_indirect = indirect
    bake.margin = 0
    bpy.ops.object.bake(type='DIFFUSE', uv_layer='Probe measurements')
    width, height = image.size
    pixels = np.empty((height, width, 4), dtype=np.float32)
    image.pixels.foreach_get(pixels.reshape(-1))
    values = np.array([pixels[y+2:y+6, x+2:x+6, :3].mean(axis=(0, 1)) for x, y in cells])
    if not np.isfinite(values).all() or np.max(values) < min_peak:
        raise RuntimeError('Expected finite, nonzero linear irradiance')
    print('Linear Lambert response p05/50/95/100:', np.percentile(values, [5, 50, 95, 100]), flush=True)
    return values


def write_probes(indirect, sky):
    # Direct sun is excluded. Diffuse radiance for white is E/pi; store that
    # directly and restore pi on the GPU before Three's Lambert term.
    nx, ny, nz = GRID
    color = (indirect + sky).reshape(nz, ny, nx, len(AXES), 3)
    packed = np.ones((len(AXES), nz, ny, nx, 4), dtype='<f2')
    packed[..., :3] = color.transpose(3, 0, 1, 2, 4).clip(0, None)
    OUTPUT.mkdir(parents=True, exist_ok=True)
    packed.tofile(OUTPUT / 'daylight.rgba16f')
    (OUTPUT / 'probes.json').write_text(json.dumps({
        'grid': GRID, 'x': X, 'planY': Y, 'floor': floor, 'bottom': BOTTOM,
        'depth': depth, 'wall': wall, 'ridge': ridge, 'clearance': ROOF_CLEARANCE,
        'directions': ['+X', '-X', '+planY', '-planY', '+up', '-up'],
        'encoding': 'little-endian linear RGB half float with alpha 1, X fastest',
    }, indent=2) + '\n')


def bake_reflections(scene, output=OUTPUT / 'kitchen.rgba16f', size=(256, 128), min_peak=1,
                     position=(-4.68, 6.06, 4.06)):
    # A single broad reflection capture near the sink, shared by the nearby
    # metals and ceramics. The centre looks along Three's +X; image right is
    # Three's +Z and image up is Three's +Y.
    camera = bpy.data.cameras.new('A4 kitchen reflection')
    camera.type = 'PANO'
    camera.panorama_type = 'EQUIRECTANGULAR'
    obj = bpy.data.objects.new(camera.name, camera)
    scene.collection.objects.link(obj)
    obj.location = position
    obj.rotation_euler = Vector((1, 0, 0)).to_track_quat('-Z', 'Y').to_euler()
    scene.camera = obj
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    width, height = size
    scene.render.resolution_x, scene.render.resolution_y = width, height
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'OPEN_EXR'
    scene.render.image_settings.color_mode = 'RGBA'
    scene.render.image_settings.color_depth = '16'
    with TemporaryDirectory(prefix='tidehaven-a4-') as directory:
        scene.render.filepath = str(Path(directory) / 'reflection.exr')
        bpy.ops.render.render(write_still=True)
        image = bpy.data.images.load(scene.render.filepath)
        image.colorspace_settings.name = 'Linear Rec.709'
        pixels = np.empty((height, width, 4), dtype=np.float32)
        image.pixels.foreach_get(pixels.reshape(-1))
        if not np.isfinite(pixels).all() or pixels[..., :3].max() < min_peak:
            raise RuntimeError('Reflection panorama must preserve linear HDR highlights')
        pixels[..., 3] = 1
        pixels.clip(0, None).astype('<f2').tofile(output)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--samples', type=int, default=96)
    args = parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    scene = bpy.context.scene
    set_stage(scene)
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = args.samples
    scene.cycles.use_adaptive_sampling = False
    scene.cycles.use_denoising = False
    obj, image, cells = receivers()
    sun = next(o for o in scene.objects if o.type == 'LIGHT' and o.data.type == 'SUN')
    indirect = measure(scene, image, cells, indirect=True)
    sun.hide_render = True
    bpy.context.view_layer.update()
    sky = measure(scene, image, cells, indirect=False)
    write_probes(indirect, sky)
    bpy.data.objects.remove(obj, do_unlink=True)
    sun.hide_render = False
    bake_reflections(scene)


if __name__ == '__main__':
    main()
