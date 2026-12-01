"""Render Cycles 32-bit EXR references for the N02 unseen shadow verification matrix."""
import argparse
import json
import math
from pathlib import Path
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from calibrate_te03 import axes, add_object, add_light

CASES_FILE = Path(__file__).resolve().parents[1] / 'visual/n02-shadow-cases.json'


def render_case(spec, key, output, samples):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = samples
    scene.cycles.use_denoising = False
    scene.cycles.use_adaptive_sampling = False
    scene.cycles.max_bounces = 1
    scene.cycles.diffuse_bounces = 0
    scene.cycles.glossy_bounces = 0
    scene.cycles.transmission_bounces = 0
    scene.cycles.filter_width = .5
    scene.render.threads_mode = 'FIXED'
    scene.render.threads = 8
    scene.render.resolution_x, scene.render.resolution_y = spec['resolution']
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = 'Standard'
    scene.view_settings.exposure = 0
    scene.view_settings.gamma = 1
    scene.world = bpy.data.worlds.new('N02 dark')
    scene.world.use_nodes = True
    scene.world.node_tree.nodes.get('Background').inputs['Color'].default_value = (0, 0, 0, 1)
    scene.render.film_transparent = True

    for obj_spec in spec['objects']:
        add_object(obj_spec, obj_spec['color'], output)
    for light_spec in spec['cases'][key]:
        add_light(scene, light_spec)

    cam = spec['camera']
    bpy.ops.object.camera_add(location=axes(cam['at']))
    camera = bpy.context.object
    camera.rotation_euler = (Vector(axes(cam['target'])) - camera.location).to_track_quat('-Z', 'Y').to_euler()
    camera.data.sensor_fit = 'VERTICAL'
    camera.data.angle_y = math.radians(cam['fov'])
    scene.camera = camera

    scene.render.image_settings.file_format = 'OPEN_EXR'
    scene.render.image_settings.color_depth = '32'
    scene.render.image_settings.color_mode = 'RGBA'
    scene.render.image_settings.exr_codec = 'ZIP'
    scene.render.filepath = str(output / f'cycles-{key}.exr')
    bpy.ops.render.render(write_still=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out', required=True, type=Path)
    parser.add_argument('--samples', default=64, type=int)
    args = parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    spec = json.loads(CASES_FILE.read_text())
    for key in spec['cases']:
        render_case(spec, key, out, args.samples)


if __name__ == '__main__':
    main()
