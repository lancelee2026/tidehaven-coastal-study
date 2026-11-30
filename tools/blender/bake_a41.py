"""Bake the full residence from the linked A3 Cycles staging scene."""
import argparse
import json
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bake_a4 import AXES, GRID, ROOF_CLEARANCE, X, Y, bake_reflections, measure, receivers, set_stage
from plan import (bed_door, bedroom_front, depth, door_height, door_width, door_x,
                  east, elevations, floor, north, partition_x, ridge, south, wall, west)
from render_a3 import ROOT

OUTPUT = ROOT / 'web/assets/lighting-a41'
BOTTOM = floor + .09
BED_TOP = floor + 2.76
BED_DOOR_TOP = floor + 2.13
ENVELOPE = [west, east, south, north]
# Positions in Three world metres. The first and third lights stay dynamic
# and have no contribution in the baked night field.
NIGHT_LIGHTS = [
    {'position': [-3.42, 3.39, -4.045], 'intensity': 2.5, 'color': 0xffad60, 'bake': False},
    {'position': [-6.30, 4.86, -4.64], 'intensity': 10.5, 'color': 0xffd3a6, 'bake': True},
    {'position': [-8.33, 3.18, -5.82], 'intensity': 10, 'color': 0xffad60, 'bake': False},
    {'position': [-5.00, 4.78, 1.55], 'intensity': 7.4, 'color': 0xffceaa, 'bake': True},
    {'position': [-12.28, 3.76, -6.27], 'intensity': 6.5, 'color': 0xffd6aa, 'bake': True},
    {'position': [-10.22, 3.90, -.51], 'intensity': 5.8, 'color': 0xffd5aa, 'bake': True},
    {'position': [-.71, 4.12, -5.80], 'intensity': 7.4, 'color': 0xffd3a6, 'bake': True},
]


def axis(base, extra):
    return sorted({round(float(x), 5) for x in (*base, *extra)})


def layout():
    # Keep the A4 lattice in the main room. Additional slices cover the
    # alcove, high roof, kitchen back wall and the open door thresholds.
    main = {
        'x': axis(np.linspace(*X, GRID[0]),
                  (-12.59, -11.74, -10.86, -9.96, -9.37, -9.12, -6.48)),
        'planY': axis(np.linspace(*Y, GRID[1]),
                      (-.40, -.14, .105, 1.96, 2.39, 3.47, 3.95, 7.06)),
        'height': axis(np.linspace(0, 1, GRID[2]), (.89,)),
    }
    bedroom = {
        'x': axis(np.linspace(west+.25, partition_x-.28, 6), ()),
        'planY': axis(np.linspace(bedroom_front+.24, north-.28, 8), (3.43, 3.97)),
        'height': axis(np.linspace(BOTTOM, BED_TOP-.14, 6), ()),
    }
    nx, ny = max(len(main['x']), len(bedroom['x'])), max(len(main['planY']), len(bedroom['planY']))
    return {
        'main': main, 'bedroom': bedroom,
        'size': (nx, ny, len(AXES)*(len(main['height'])+len(bedroom['height']))),
        'envelope': ENVELOPE, 'floor': floor, 'bottom': BOTTOM, 'depth': depth,
        'wall': wall, 'ridge': ridge, 'clearance': ROOF_CLEARANCE,
        'partition': {'x': partition_x, 'front': bedroom_front, 'ceiling': BED_TOP,
                      'door': [*bed_door, BED_DOOR_TOP]},
        'frontDoor': {'x': door_x, 'width': door_width, 'top': floor+door_height},
        'dayGain': 1.48,
        'nightGain': .76, 'nightLights': NIGHT_LIGHTS,
        'wallOpenings': wall_openings(),
        'directions': ['+X', '-X', '+planY', '-planY', '+up', '-up'],
        'encoding': 'little-endian linear RGBA half float; alpha is validity; X fastest',
    }


def wall_openings():
    openings = {}
    for _, (x, y), (dx, _), _, cuts, (ox, oy) in elevations:
        key = 'west' if ox < 0 else 'east' if ox > 0 else 'south' if oy < 0 else 'north'
        origin = x if dx else y
        openings[key] = [[origin+lo, origin+hi, floor+bottom, floor+top, door]
                         for lo, hi, bottom, top, door in cuts]
    return openings


def add_west_apertures(scene, bedroom_scale=1.):
    requested = {'Porch elevation': .78, 'Kitchen elevation': .76*bedroom_scale,
                 'Garden elevation': .79*bedroom_scale}
    for name, (x, y), (dx, dy), _, openings, (ox, oy) in elevations:
        if name not in requested:
            continue
        # The two long walls list the western windows first. The other
        # openings already have their A4 source or are the open front door.
        lo, hi, bottom, top, _ = openings[0]
        span = (lo+hi)/2
        light = bpy.data.lights.new('West rooms | '+name, 'AREA')
        light.shape = 'RECTANGLE'
        light.size = hi-lo-.17
        light.size_y = top-bottom-.15
        light.energy = light.size*light.size_y*5.5*requested[name]
        light.color = (.93, .97, 1.)
        obj = bpy.data.objects.new(light.name, light)
        scene.collection.objects.link(obj)
        obj.location = (x+dx*span+ox*.28, y+dy*span+oy*.28, floor+(bottom+top)/2)
        obj.rotation_euler = Vector((-ox, -oy, 0)).to_track_quat('-Z', 'Y').to_euler()


def fixed_surface_tree(scene):
    vertices, faces = [], []
    for obj in scene.objects:
        if obj.type != 'MESH':
            continue
        start = len(vertices)
        vertices.extend(obj.matrix_world @ v.co for v in obj.data.vertices)
        faces.extend(tuple(start+i for i in p.vertices) for p in obj.data.polygons)
    return BVHTree.FromPolygons(vertices, faces)


def main_space(x, y, z):
    through_front = abs(x-door_x) < door_width/2-.13 and z < floor+door_height-.10
    if y < .18 and not through_front:
        return False
    through_bed = (x > partition_x-.20 and bed_door[0]+.13 < y < bed_door[1]-.13
                   and z < BED_DOOR_TOP-.12)
    return not (x < partition_x+.09 and y > bedroom_front-.085 and z < BED_TOP+.17 and not through_bed)


def main_sample(x, y, height):
    roof = floor + ridge - (ridge-wall)*abs(2*y/depth - 1)
    z = BOTTOM + height*(roof-ROOF_CLEARANCE-BOTTOM)
    return Vector((x, y, z)) if main_space(x, y, z) else None


def visible_receiver(tree, point, room):
    # Relocate receivers that land in a beam or a cupboard to the nearest
    # clear air in the same volume. Never substitute a sample from across
    # the bedroom walls or from outside the roof.
    x, y, z = point
    if room == 'main' and -6.58 < x < -1.34 and y > 6.44 and z < floor+1.07:
        point.y = 6.39
    moves = ((0, 0, 0), (0, -.11, 0), (0, .11, 0), (-.11, 0, 0), (.11, 0, 0),
             (0, 0, -.12), (0, 0, .12), (0, -.25, 0), (0, 0, -.24))
    for move in moves:
        p = point + Vector(move)
        x, y, z = p
        if not west+.16 < x < east-.16 or z < floor+.055 or not -.445 < y < north-.17:
            continue
        if room == 'main':
            roof = floor+ridge-(ridge-wall)*abs(2*y/depth-1)
            if not main_space(x, y, z) or z > roof-.067:
                continue
        elif x >= partition_x-.14 or y <= bedroom_front+.14 or z >= BED_TOP-.075:
            continue
        if tree.find_nearest(p, .046)[0] is None:
            return p
    return None


def samples(scene, data):
    tree = fixed_surface_tree(scene)
    cells, points = [], []
    offset = 0
    for room in ('main', 'bedroom'):
        field = data[room]
        shape = len(field['height'])
        for k, height in enumerate(field['height']):
            for j, y in enumerate(field['planY']):
                for i, x in enumerate(field['x']):
                    point = main_sample(x, y, height) if room == 'main' else Vector((x, y, height))
                    if point is None:
                        continue
                    point = visible_receiver(tree, point, room)
                    if point is None:
                        continue
                    cells.append((offset, shape, k, j, i))
                    points.append(point)
        offset += shape * len(AXES)
    print('Valid directional probe locations:', len(points), flush=True)
    return cells, points


def pack_volume(data, cells, values):
    nx, ny, nz = data['size']
    packed = np.zeros((nz, ny, nx, 4), dtype='<f2')
    values = values.reshape(len(cells), len(AXES), 3)
    for (offset, count, k, j, i), rgb in zip(cells, values):
        packed[offset+k:offset+count*len(AXES):count, j, i, :3] = rgb.clip(0, None)
        packed[offset+k:offset+count*len(AXES):count, j, i, 3] = 1
    return packed


def write_volume(file, data, cells, values):
    OUTPUT.mkdir(parents=True, exist_ok=True)
    pack_volume(data, cells, values).tofile(OUTPUT / file)


def night_stage(scene, profiles=NIGHT_LIGHTS):
    for obj in scene.objects:
        if obj.type == 'LIGHT':
            obj.hide_render = True
    world = bpy.data.worlds.new('A4.1 | linear storm sky')
    world.use_nodes = True
    nodes, links = world.node_tree.nodes, world.node_tree.links
    hdr = nodes.new('ShaderNodeTexEnvironment')
    hdr.image = bpy.data.images.load(str(ROOT/'web/assets/squall.jpg'), check_existing=True)
    background = nodes.get('Background')
    links.new(hdr.outputs['Color'], background.inputs['Color'])
    background.inputs['Strength'].default_value = .55
    scene.world = world

    def linear(srgb):
        v = srgb/255
        return ((v+.055)/1.055)**2.4 if v > .04045 else v/12.92

    baked_lights = []
    for i, profile in enumerate(profiles):
        if not profile['bake']:
            continue
        light = bpy.data.lights.new('A4.1 fixed luminaire '+str(i), 'POINT')
        light.energy = profile['intensity']*4*np.pi
        light.shadow_soft_size = profile.get('radius', .12)
        light.color = tuple(linear((profile['color'] >> n) & 255) for n in (16, 8, 0))
        obj = bpy.data.objects.new(light.name, light)
        scene.collection.objects.link(obj)
        x, z, minus_y = profile['position']
        obj.location = (x, -minus_y, z)
        baked_lights.append(obj)
    bpy.context.view_layer.update()
    return baked_lights


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--samples', type=int, default=96)
    parser.add_argument('--weather', choices=('day', 'night', 'both'), default='both')
    args = parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    scene = bpy.context.scene
    set_stage(scene)
    add_west_apertures(scene)
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = args.samples
    scene.cycles.use_adaptive_sampling = False
    scene.cycles.use_denoising = False
    data = layout()
    cells, points = samples(scene, data)
    receiver, image, tiles = receivers(points)
    if args.weather in ('day', 'both'):
        sun = next(o for o in scene.objects if o.type == 'LIGHT' and o.data.type == 'SUN')
        indirect = measure(scene, image, tiles, indirect=True)
        sun.hide_render = True
        bpy.context.view_layer.update()
        sky = measure(scene, image, tiles, indirect=False)
        write_volume('day.rgba16f', data, cells, indirect+sky)
    if args.weather in ('night', 'both'):
        lamps = night_stage(scene)
        indirect = measure(scene, image, tiles, indirect=True)
        for lamp in lamps:
            lamp.hide_render = True
        bpy.context.view_layer.update()
        sky = measure(scene, image, tiles, indirect=False, min_peak=.006)
        # Preserve a little of the cool open-sky contribution near the glazing
        # against the fixed lamps' stronger warm bounce.
        write_volume('night.rgba16f', data, cells, indirect+2.2*sky)
        bpy.data.objects.remove(receiver, do_unlink=True)
        for lamp in lamps:
            lamp.hide_render = False
        bake_reflections(scene, OUTPUT/'kitchen-night.rgba16f', (128, 64), min_peak=.03)
    (OUTPUT/'probes.json').write_text(json.dumps(data, indent=2) + '\n')


if __name__ == '__main__':
    main()
