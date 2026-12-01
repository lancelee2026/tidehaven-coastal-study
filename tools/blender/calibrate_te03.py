"""Render TE03 standard fixtures to scene-linear OpenEXR with Blender/Cycles."""
import argparse
from hashlib import sha256
from itertools import product
import json
import math
from pathlib import Path
import struct
import sys
import zlib

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from physical_sky import setup_sky
from bake_a4 import receivers, measure
from bake_te02 import AXIS_ORDER, bvh

FIXTURES = Path(__file__).resolve().parents[2] / 'web/lab/calibration/scenes.json'


def axes(p):
    return (p[0], -p[2], p[1])


def png_chunk(kind, data):
    return struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind + data))


def load_texel(spec, output):
    image_file = output / ('texel-' + spec['id'] + '.png')
    header = struct.pack('>IIBBBBB', 1, 1, 8, 2, 0, 0, 0)
    image_file.write_bytes(b'\x89PNG\r\n\x1a\n'
                           + png_chunk(b'IHDR', header)
                           + png_chunk(b'IDAT', zlib.compress(bytes([0, *spec['texel']])))
                           + png_chunk(b'IEND', b''))
    image = bpy.data.images.load(str(image_file))
    image.colorspace_settings.name = 'sRGB' if spec['textureSpace'] == 'srgb' else 'Non-Color'
    return image


def add_object(spec, color, output):
    if spec['shape'] == 'box':
        bpy.ops.mesh.primitive_cube_add(size=1, location=axes(spec['at']))
        bpy.context.object.scale = (spec['size'][0], spec['size'][2], spec['size'][1])
    elif spec['shape'] == 'sphere':
        bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=48, radius=spec['radius'], location=axes(spec['at']))
        bpy.ops.object.shade_smooth()
    else:
        bpy.ops.mesh.primitive_plane_add(size=1, location=axes(spec['at']), rotation=(math.pi / 2, 0, 0))
        bpy.context.object.scale = (*spec['size'], 1)
    obj = bpy.context.object
    obj.name = spec['id']
    obj.rotation_euler.z = spec.get('yaw', 0)
    mat = bpy.data.materials.new(spec['id'])
    mat.use_nodes = True
    graph = mat.node_tree
    graph.nodes.clear()
    surface = graph.nodes.new('ShaderNodeOutputMaterial')
    if spec.get('constant'):
        shader = graph.nodes.new('ShaderNodeEmission')
        color_input = shader.inputs['Color']
    elif spec.get('lambert'):
        shader = graph.nodes.new('ShaderNodeBsdfDiffuse')
        color_input = shader.inputs['Color']
        shader.inputs['Roughness'].default_value = 0
    else:
        shader = graph.nodes.new('ShaderNodeBsdfPrincipled')
        color_input = shader.inputs['Base Color']
        shader.inputs['Roughness'].default_value = spec.get('roughness', .8)
        shader.inputs['Metallic'].default_value = spec.get('metalness', 0)
        shader.inputs['IOR'].default_value = spec.get('ior', 1.5)
        shader.inputs['Transmission Weight'].default_value = spec.get('transmission', 0)
        shader.inputs['Coat Weight'].default_value = spec.get('coat', 0)
        shader.inputs['Coat Roughness'].default_value = spec.get('coatRoughness', 0)
    color_input.default_value = (*color, 1)
    if 'texel' in spec:
        tex = graph.nodes.new('ShaderNodeTexImage')
        tex.image = load_texel(spec, output)
        graph.links.new(tex.outputs['Color'], color_input)
    graph.links.new(shader.outputs[0], surface.inputs['Surface'])
    obj.data.materials.append(mat)


def add_light(scene, spec):
    kind = {'sun': 'SUN', 'point': 'POINT', 'spot': 'SPOT'}[spec['kind']]
    data = bpy.data.lights.new(kind, type=kind)
    data.color = spec.get('color', (1, 1, 1))
    data.energy = spec['strength'] * (1 if kind == 'SUN' else 4 * math.pi)
    if kind == 'SUN':
        data.angle = spec.get('angularDiameter', 0)
    else:
        data.shadow_soft_size = spec.get('radius', 0)
        if kind == 'SPOT':
            data.spot_size = 2 * spec['angle']
            outer = math.cos(spec['angle'])
            inner = math.cos(spec['angle']*(1-spec.get('penumbra', .49)))
            data.spot_blend = (inner-outer)/(1-outer)
    obj = bpy.data.objects.new(kind, data)
    scene.collection.objects.link(obj)
    obj.location = axes(spec['at'])
    obj.rotation_euler = (Vector(axes(spec.get('target', (0, 0, 0)))) - obj.location).to_track_quat('-Z','Y').to_euler()


def bake_transport(scene, definition, name, condition):
    transport = definition['transport']
    nx, ny, nz = transport['grid']
    dimensions = np.array([nx-1, ny-1, nz-1])
    zones = transport.get('zones') or [{'sampleMin':transport['min'], 'sampleMax':transport['max']}]
    bpy.context.view_layer.update()
    objects = [obj for obj in scene.objects if obj.type == 'MESH']
    inverse = [obj.matrix_world.inverted() for obj in objects]
    surface = bvh(scene, objects)
    locations, indices = [], []
    for zone_id,zone in enumerate(zones):
        lo, hi = np.array(zone['sampleMin']), np.array(zone['sampleMax'])
        for k, j, i in product(range(nz),range(ny),range(nx)):
            point = Vector(axes(lo+(hi-lo)*np.array([i,j,k])/dimensions))
            if any(max(abs(v) for v in m@point)<.53 for m in inverse) or surface.find_nearest(point,.058)[0] is not None:
                continue
            locations.append(point)
            indices.append((zone_id,k,j,i))
    _, target, cells = receivers(locations)
    scene.cycles.samples = 96
    zoned = bool(transport.get('zones'))
    diffuse_sky = definition.get('skyCases',{}).get(condition,{}).get('environment',False)
    values = np.zeros((len(zones),5,6,nz,ny,nx,4),dtype='<f2')
    def store_channel(ch, linear):
        faces = linear.reshape(len(locations),6,3)[:,AXIS_ORDER,:]
        for row,(zone,k,j,i) in enumerate(indices):
            values[zone,:,:,k,j,i,3] = 1
            values[zone,ch,:,k,j,i,:3] = np.maximum(faces[row],0)
    if diffuse_sky:
        for ch, mode in enumerate(('day', 'overcast', 'night')):
            setup_sky(scene.world, FIXTURES.parent, mode, True)
            mp = .00001 if mode == 'night' else .001
            c_dir = measure(scene, target, cells, indirect=False, min_peak=mp)
            c_ind = measure(scene, target, cells, indirect=True, min_peak=mp)
            store_channel(ch, c_dir + c_ind)
        sun_spec = setup_sky(scene.world, FIXTURES.parent, 'day', False)
        if sun_spec:
            before = set(scene.objects)
            add_light(scene, dict(sun_spec, strength=1.0, color=[1.0, 1.0, 1.0]))
            added = list(set(scene.objects) - before)
            c_sun = measure(scene, target, cells, indirect=True, min_peak=.0001)
            store_channel(3, c_sun)
            for obj in added:
                bpy.data.objects.remove(obj, do_unlink=True)
    else:
        colors = measure(scene,target,cells,indirect=True,min_peak=.001)
        store_channel(4, colors)
    folder = FIXTURES.parent
    stem = f'{name}-{condition}' if zoned else name
    binary = folder/f'{stem}-field.rgba16f'
    binary.write_bytes(values.tobytes())
    metadata = {'version':1,'samples':scene.cycles.samples,'grid':transport['grid'],
                'sha256':sha256(binary.read_bytes()).hexdigest(),
                'fixtureSHA256':sha256(FIXTURES.read_bytes()).hexdigest(),
                'skySHA256':sha256((folder/'sky-index.json').read_bytes()).hexdigest() if diffuse_sky else None,
                'validProbes':len(indices)}
    (folder/f'{stem}-field.json').write_text(json.dumps(metadata,indent=2)+'\n')


def render(config, name, definition, condition, output, samples, transport_only=False):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = samples
    scene.cycles.use_denoising = False
    scene.cycles.use_adaptive_sampling = False
    scene.cycles.max_bounces = definition.get('bounces', 1)
    scene.cycles.diffuse_bounces = definition.get('bounces', 0)
    scene.cycles.glossy_bounces = definition.get('bounces', 0)
    scene.cycles.transmission_bounces = definition.get('bounces', 0)
    scene.cycles.filter_width = .5
    scene.render.threads_mode = 'FIXED'
    scene.render.threads = 8
    scene.render.resolution_x, scene.render.resolution_y = config['resolution']
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = 'Standard'
    scene.view_settings.exposure = 0
    scene.view_settings.gamma = 1
    scene.world = bpy.data.worlds.new('TE03 controlled environment')
    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes.get('Background')
    background.inputs['Color'].default_value = (*definition.get('environment', [0,0,0]), 1)
    sky_case = definition.get('skyCases', {}).get(condition)
    sun = None
    if sky_case:
        background.inputs['Color'].default_value = (0,0,0,1)
        sun = setup_sky(scene.world, FIXTURES.parent, sky_case['weather'],
                        sky_case.get('environment', False) or sky_case.get('visible', False))
    scene.render.film_transparent = not (sky_case and sky_case.get('visible'))

    overrides = definition.get('caseColors', {}).get(condition, {})
    for spec in definition['objects']:
        if 'only' not in spec or condition in spec['only']:
            add_object(spec, overrides.get(spec['id'], spec['color']), output)
    for spec in definition['cases'][condition]:
        add_light(scene, spec)
    if sun and sky_case.get('sun'):
        add_light(scene,sun)
    if transport_only:
        bake_transport(scene, definition, name, condition)
        return
    placement = definition.get('cameraCases', {}).get(condition, definition['camera'])
    bpy.ops.object.camera_add(location=axes(placement['at']))
    camera = bpy.context.object
    camera.rotation_euler = (Vector(axes(placement['target'])) - camera.location).to_track_quat('-Z','Y').to_euler()
    camera.data.sensor_fit = 'VERTICAL'
    camera.data.angle_y = math.radians(placement['fov'])
    scene.camera = camera

    scene.render.image_settings.file_format = 'OPEN_EXR'
    scene.render.image_settings.color_depth = '32'
    scene.render.image_settings.color_mode = 'RGBA'
    scene.render.image_settings.exr_codec = 'ZIP'
    stem = f'cycles-{name}-{condition}'
    scene.render.filepath = str(output / (stem + '.exr'))
    bpy.ops.render.render(write_still=True)

    if (name, condition) in {('cornell','on'), ('matrix','furnace'), ('transmission','normal'), ('analytic','normal')}:
        scene.render.image_settings.media_type = 'MULTI_LAYER_IMAGE'
        scene.render.image_settings.file_format = 'OPEN_EXR_MULTILAYER'
        scene.render.image_settings.color_depth = '32'
        passes = scene.view_layers[0]
        for channel in ('diffuse','glossy','transmission'):
            for component in ('color','direct','indirect'):
                setattr(passes, f'use_pass_{channel}_{component}', True)
        scene.render.filepath = str(output / (stem + '-passes.exr'))
        bpy.ops.render.render(write_still=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out', required=True, type=Path)
    parser.add_argument('--samples', default=48, type=int)
    parser.add_argument('--scenes', nargs='+')
    parser.add_argument('--cases', nargs='+')
    parser.add_argument('--transport-only', action='store_true')
    args = parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    output = args.out.resolve()
    output.mkdir(parents=True, exist_ok=True)
    config = json.loads(FIXTURES.read_text())
    for name in args.scenes or config['scenes']:
        entry = config['scenes'][name]
        if args.transport_only:
            if 'transport' in entry:
                transport = entry['transport']
                cases = transport['bakeCases'] if 'bakeCases' in transport else [transport['bakeCase']]
                for case in cases:
                    render(config,name,entry,case,output,args.samples,True)
        else:
            for condition in entry['cases']:
                if args.cases and condition not in args.cases:
                    continue
                render(config, name, entry, condition, output, args.samples)


if __name__ == '__main__':
    main()
