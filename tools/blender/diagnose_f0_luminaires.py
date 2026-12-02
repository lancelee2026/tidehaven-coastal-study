"""TE-RC2-FINAL Phase F0.3: Cycles Solo Luminaire Audit (all 5) + Colored Wall / Occlusion Reference.

Renders:
  1. Each of the 5 luminaires SOLO in coastal_cafe_01 night (identical camera & 6 ROIs to WebGL F0.3):
     - pendant_only (fixed world fixtures)
     - table_lamp_only
     - floor_lamp_only
     - flashlight_only
     - candlestick_only
  2. Neutral wall bounce test under White (#dcdcdc), Dark (#1f1f1f), and Red (#b83228) bounce wall + furniture occluder.
"""
import json
import math
import sys
import time
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import bake_te02 as b2
import render_rc2_cycles as rc2c
import diagnose_f0_lighting as f0l

ROOT = HERE.parents[1]
OUT = Path('/tmp/rc2-final-f0')
PREREG = json.loads((ROOT / 'docs/engine/RC2-FINAL-PREREGISTRATION.json').read_text())
NIGHT_CAM = PREREG['f0Experiments']['F0_3_singleLuminaireAndDynamicBounce']['camera']

NIGHT_ROIS = [
    {'id': 'table_lamp_floor_pool', 'normBox': [0.55, 0.65, 0.72, 0.85]},
    {'id': 'floor_lamp_bench_wall', 'normBox': [0.76, 0.35, 0.94, 0.62]},
    {'id': 'candlestick_left_table', 'normBox': [0.22, 0.56, 0.38, 0.72]},
    {'id': 'left_wall_indirect', 'normBox': [0.04, 0.32, 0.18, 0.60]},
    {'id': 'center_floor_bounce', 'normBox': [0.36, 0.74, 0.56, 0.92]},
    {'id': 'upper_wall_bounce', 'normBox': [0.32, 0.12, 0.62, 0.28]},
]


def render_night_passes(scene, tag, cam_spec, rois, samples=48):
    cam_data = bpy.data.cameras.new(f'cam_{tag}')
    cam_obj = bpy.data.objects.new(cam_data.name, cam_data)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj
    cam_obj.location = Vector(b2.web(cam_spec['at']))
    target = Vector(b2.web(cam_spec['look']))
    cam_obj.rotation_euler = (target - cam_obj.location).to_track_quat('-Z', 'Y').to_euler()
    cam_data.sensor_fit = 'VERTICAL'
    cam_data.angle_y = math.radians(cam_spec['fovYDeg'])

    scene.render.resolution_x = 640
    scene.render.resolution_y = 360
    scene.render.resolution_percentage = 100
    scene.cycles.samples = samples
    scene.cycles.use_denoising = False
    scene.frame_set(1)

    scene.render.image_settings.file_format = 'OPEN_EXR'
    scene.render.image_settings.color_mode = 'RGBA'
    scene.render.image_settings.color_depth = '32'
    scene.render.image_settings.exr_codec = 'ZIP'
    beauty_exr = OUT / f'{tag}_beauty.exr'
    scene.render.filepath = str(beauty_exr)
    f0l.setup_pass_compositor(scene, OUT, tag)
    bpy.ops.render.render(write_still=True)
    scene.compositing_node_group = None

    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.exposure = 0.0
    img = bpy.data.images.load(str(beauty_exr), check_existing=False)
    img.colorspace_settings.name = 'Linear Rec.709'
    scene.render.image_settings.file_format = 'JPEG'
    scene.render.image_settings.quality = 88
    img.save_render(str(OUT / f'{tag}_beauty.jpg'), scene=scene)
    bpy.data.images.remove(img)

    dd_files = sorted(OUT.glob(f'{tag}_direct_diffuse*.exr'))
    id_files = sorted(OUT.glob(f'{tag}_indirect_diffuse*.exr'))
    beauty_rgb = f0l.read_exr_linear(beauty_exr)
    dd_rgb = f0l.read_exr_linear(dd_files[-1]) if dd_files else np.zeros_like(beauty_rgb)
    id_rgb = f0l.read_exr_linear(id_files[-1]) if id_files else np.zeros_like(beauty_rgb)

    b2.dispose([cam_obj])
    return {
        'beauty': f0l.sample_rois(beauty_rgb, rois),
        'directDiffuse': f0l.sample_rois(dd_rgb, rois),
        'indirectDiffuse': f0l.sample_rois(id_rgb, rois),
    }


def run_colored_wall_test(scene, lum_contract):
    """Minimal neutral Cornell-corner test: flashlight aimed at colored wall (white/dark/red),
    measuring indirect RGB received on perpendicular neutral gray (#888888) wall, with and without furniture occluder."""
    def make_box(name, loc_web, size_web, hex_col):
        bpy.ops.mesh.primitive_cube_add(size=1)
        o = bpy.context.object
        o.name = name
        o.location = Vector(b2.web(loc_web))
        o.scale = (size_web[0], size_web[2], size_web[1])
        m = bpy.data.materials.new(name + '_mat')
        m.use_nodes = True
        bs = m.node_tree.nodes['Principled BSDF']
        bs.inputs['Base Color'].default_value = (*b2.color(hex_col), 1.0)
        bs.inputs['Roughness'].default_value = 0.85
        o.data.materials.append(m)
        return o

    b2.set_sky(scene, None)
    # Build closed room: floor y=0, ceiling y=3, target bounce wall at z=-2, neutral receiver wall at x=-2
    room_objs = [
        make_box('cw_floor', [0, -0.05, 0], [5, 0.1, 5], '#666666'),
        make_box('cw_ceil', [0, 3.05, 0], [5, 0.1, 5], '#666666'),
        make_box('cw_neutral_left', [-2.05, 1.5, 0], [0.1, 3.2, 5], '#888888'),
        make_box('cw_right', [2.05, 1.5, 0], [0.1, 3.2, 5], '#666666'),
        make_box('cw_front', [0, 1.5, 2.05], [5, 3.2, 0.1], '#666666'),
    ]
    target_wall = make_box('cw_target_back', [0, 1.5, -2.05], [5, 3.2, 0.1], '#dcdcdc')
    room_objs.append(target_wall)

    # Mount flashlight aimed straight at target back wall (-Z)
    torch_spec = {'id': 'cw-torch', 'assetId': 'shared_coastal_flashlight', 'at': [-0.6, 1.2, 0.2], 'yaw': math.pi}
    dyn_objs, dyn_lights = rc2c.mount_dynamic_luminaires(scene, lum_contract, [torch_spec])

    cam_spec = {'at': [0.8, 1.35, 1.4], 'look': [-2.0, 1.25, -0.6], 'fovYDeg': 55}
    neutral_rois = [
        {'id': 'neutral_wall_center', 'normBox': [0.25, 0.30, 0.65, 0.65]},
    ]

    results = {}
    for variant, hex_col, use_occ in [
        ('white_wall', '#dcdcdc', False),
        ('dark_wall', '#1f1f1f', False),
        ('red_wall', '#b83228', False),
        ('white_wall_with_furniture_occluder', '#dcdcdc', True),
    ]:
        bs = target_wall.data.materials[0].node_tree.nodes['Principled BSDF']
        bs.inputs['Base Color'].default_value = (*b2.color(hex_col), 1.0)
        occ = None
        if use_occ:
            # Place tall cabinet/partition between the hit spot on back wall and the neutral left wall
            occ = make_box('cw_furniture_occ', [-1.15, 1.1, -1.1], [0.25, 2.2, 1.4], '#33443e')
        res = render_night_passes(scene, f'cycles-cw-{variant}', cam_spec, neutral_rois, samples=48)
        results[variant] = {
            'beauty': res['beauty']['neutral_wall_center'],
            'indirectDiffuse': res['indirectDiffuse']['neutral_wall_center'],
        }
        print(f'COLORED_WALL {variant}: indirect={res["indirectDiffuse"]["neutral_wall_center"]}', flush=True)
        if occ:
            b2.dispose([occ])

    b2.dispose(dyn_lights)
    b2.dispose(dyn_objs)
    b2.dispose(room_objs)
    return results


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    lum_contract = json.loads((ROOT / 'web/assets/rc2/luminaires.json').read_text())

    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.diffuse_bounces = 5
    s.cycles.transmission_bounces = 6

    archive = bpy.data.collections.new('Detached GLBs')
    b2.setup_geometry(archive)
    entries = {(e[0], e[1]): e for e in b2.plans()}
    cafe = entries[('coastal_cafe_01', 'default')]
    identifier, key, file, world, items, fixed, transform, transport = cafe
    mode = b2.ENV['modes']['night']

    solo_cases = [
        ('pendant_only', True, []),
        ('table_lamp_only', False, [{'id': 'solo-table', 'assetId': 'shared_coastal_table_lamp', 'at': [1.55, 0.76, -1.03], 'yaw': 0.3}]),
        ('floor_lamp_only', False, [{'id': 'solo-floor', 'assetId': 'shared_coastal_floor_lamp', 'at': [2.90, 0.0, -1.80], 'yaw': -0.6}]),
        ('flashlight_only', False, [{'id': 'solo-torch', 'assetId': 'shared_coastal_flashlight', 'at': [-2.18, 1.056, -0.30], 'yaw': 1.45}]),
        ('candlestick_only', False, [{'id': 'solo-candle', 'assetId': 'shared_coastal_candlestick', 'at': [-0.59, 0.76, -1.37], 'yaw': 0.2}]),
    ]

    report = {'soloLuminaires': {}, 'coloredWallBounce': {}}
    for cid, use_fixed, placements in solo_cases:
        model = b2.mount(s, items, transform)
        model += b2.add_reference_shapes(transform, False)
        b2.reference_materials(model, {'fixture': 1 if use_fixed else 0})
        b2.set_sky(s, 'night', visible=True)
        fixed_lights = b2.lighting(s, world, transform, fixture=1 if use_fixed else 0)
        dyn_objs, dyn_lights = rc2c.mount_dynamic_luminaires(s, lum_contract, placements)
        res = render_night_passes(s, f'cycles-night-{cid}', NIGHT_CAM, NIGHT_ROIS, samples=48)
        report['soloLuminaires'][cid] = res
        print(f'SOLO {cid}: wholeFrame={res["beauty"]["_wholeFrame"]} left_wall={res["beauty"]["left_wall_indirect"]["meanY"]} upper={res["beauty"]["upper_wall_bounce"]["meanY"]}', flush=True)
        b2.dispose(fixed_lights)
        b2.dispose(dyn_lights)
        b2.dispose(dyn_objs)
        b2.dispose(model)

    report['coloredWallBounce'] = run_colored_wall_test(s, lum_contract)

    out_json = OUT / 'f0-cycles-luminaires.json'
    out_json.write_text(json.dumps(report, indent=2) + '\n')
    print('SAVED ->', out_json, flush=True)


if __name__ == '__main__':
    main()
