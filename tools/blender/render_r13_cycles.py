"""Render Cycles 32-bit linear EXR references for R13 pre-registered coastal_grocery_01 views.

Independent R13 verification script: imports unmodified helpers from frozen bake_te02.py
without modifying a single byte of bake_te02.py.
"""
import argparse
import json
import math
import sys
import time
from pathlib import Path

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import bake_te02 as b2

ROOT = HERE.parents[1]


def render_view(scene, entry, cam_spec, weather, out_dir):
    identifier, key, file, world, items, fixed, transform, transport = entry
    mode = b2.ENV['modes'][weather]
    model = b2.mount(scene, items, transform)
    model += b2.add_reference_shapes(transform, False)
    b2.reference_materials(model, mode)
    b2.set_sky(scene, weather, visible=True)
    lights = b2.lighting(scene, world, transform, sun_normal=mode['sunNormal'], fixture=mode['fixture'])

    cam_data = bpy.data.cameras.new(f"R13-{cam_spec['id']}-{weather}")
    cam_obj = bpy.data.objects.new(cam_data.name, cam_data)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    matrix = b2.root_matrix(transform)
    cam_obj.location = matrix @ Vector(b2.web(cam_spec['pos']))
    target = matrix @ Vector(b2.web(cam_spec['lookAt']))
    cam_obj.rotation_euler = (target - cam_obj.location).to_track_quat('-Z', 'Y').to_euler()
    cam_data.sensor_fit = 'VERTICAL'
    cam_data.angle_y = math.radians(cam_spec.get('fov', 58))
    cam_data.clip_start = 0.055
    cam_data.clip_end = 380.0

    scene.render.resolution_x = cam_spec.get('width', 1280)
    scene.render.resolution_y = cam_spec.get('height', 720)
    scene.render.resolution_percentage = 100
    scene.cycles.samples = cam_spec.get('cyclesSamples', 64)
    scene.cycles.use_denoising = False
    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.exposure = 0.0
    scene.render.image_settings.file_format = 'OPEN_EXR'
    scene.render.image_settings.color_mode = 'RGBA'
    scene.render.image_settings.color_depth = '32'
    scene.render.image_settings.exr_codec = 'ZIP'

    out_path = out_dir / f"cycles-{cam_spec['id']}-{weather}.exr"
    scene.render.filepath = str(out_path)
    t0 = time.perf_counter()
    bpy.ops.render.render(write_still=True)
    dt = time.perf_counter() - t0
    print(f"Rendered {out_path.name} ({scene.cycles.samples} spp) in {dt:.2f}s", flush=True)

    b2.dispose([cam_obj, *lights])
    b2.dispose(model)
    return dt


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--output', type=Path, default=Path('/tmp/r13-cycles'))
    parser.add_argument('--samples', type=int, default=None)
    parser.add_argument('--only', nargs='*')
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else [])

    prereg = json.loads((ROOT / 'docs/engine/R13-PREREGISTRATION.json').read_text())
    args.output.mkdir(parents=True, exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.diffuse_bounces = 5
    scene.cycles.transmission_bounces = 6

    archive = bpy.data.collections.new('Detached source GLBs')
    b2.setup_geometry(archive)
    entries = {(e[0], e[1]): e for e in b2.plans()}

    timings = {}
    t_total = time.perf_counter()
    for cam in prereg['cameras']:
        entry = entries[('coastal_grocery_01', cam['layout'])]
        if args.samples is not None:
            cam = dict(cam, cyclesSamples=args.samples)
        for weather in cam['weathers']:
            tag = f"{cam['id']}-{weather}"
            if args.only and tag not in args.only:
                continue
            timings[tag] = render_view(scene, entry, cam, weather, args.output)

    total = time.perf_counter() - t_total
    meta = {'totalSeconds': total, 'views': timings}
    (args.output / 'cycles-manifest.json').write_text(json.dumps(meta, indent=2) + '\n')
    print(f"ALL R13 CYCLES REFERENCES COMPLETE in {total:.2f}s", flush=True)


if __name__ == '__main__':
    main()
