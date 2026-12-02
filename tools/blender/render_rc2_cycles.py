"""Render Cycles 32-bit linear EXR reference for TE-RC2 Cafe with dynamic formal luminaires.

Uses the exact same luminaires.glb & luminaires.json contract as WebGL runtime.
"""
import json
import math
import sys
import time
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import bake_te02 as b2

ROOT = HERE.parents[1]


def mount_dynamic_luminaires(scene, lum_contract, placements):
    objs = []
    lights = []
    for p in placements:
        aid = p['assetId']
        spec = lum_contract['luminaires'][aid]
        # Mount GLB mesh via bake_te02.mount (reusing ALL_PACKS including luminaires.glb!)
        inst = {'asset': aid, 'at': p['at'], 'yaw': p.get('yaw', 0.0)}
        m_objs = b2.mount(scene, [inst], {'at': [0, 0, 0], 'yaw': 0, 'scale': 1.0})
        objs.extend(m_objs)
        # Hide shade/emitter from shadow rays matching runtime
        hints = set(spec.get('emissiveMeshHints', []))
        shade_hint = spec.get('shade', {}).get('shadeMeshHint')
        for o in m_objs:
            if o.type == 'MESH' and (o.name.split('.')[0] in hints or (shade_hint and o.name.split('.')[0] == shade_hint)):
                o.visible_shadow = False

        # Add matching Cycles physical light from declarative contract
        if not p.get('enabled', True):
            continue
        anchor_web = Vector(spec['localEmitterAnchor'])
        yaw = p.get('yaw', 0.0)
        rot_y = Matrix.Rotation(yaw, 4, 'Y')
        world_anchor_web = Vector(p['at']) + (rot_y @ anchor_web)
        world_dir_web = (rot_y @ Vector(spec['localDirection'])).normalized()

        loc_bl = Vector(b2.web(world_anchor_web))
        dir_bl = Vector(b2.web(world_dir_web)).normalized()
        scale = p.get('intensityScale', 1.0)
        energy = 4.0 * math.pi * spec['intensity'] * scale
        col = b2.color(spec['color'])

        if spec['lightType'] == 'candle-omni':
            ld = bpy.data.lights.new(p['id'], 'POINT')
            ld.energy = energy
            ld.color = col
            ld.shadow_soft_size = spec['physicalRadiusM']
            lo = bpy.data.objects.new(ld.name, ld)
            scene.collection.objects.link(lo)
            lo.location = loc_bl
            lights.append(lo)
        else:
            up_ratio = spec['beam'].get('upwardFillRatio', 0.0)
            primary_share = (1.0 - up_ratio * 0.36) if up_ratio > 0.01 else 1.0
            ld = bpy.data.lights.new(p['id'] + '_primary', 'SPOT')
            ld.energy = energy * primary_share
            ld.color = col
            ld.spot_size = 2.0 * spec['beam']['angle']
            ld.spot_blend = spec['beam']['penumbra']
            ld.shadow_soft_size = spec['physicalRadiusM']
            lo = bpy.data.objects.new(ld.name, ld)
            scene.collection.objects.link(lo)
            lo.location = loc_bl
            lo.rotation_euler = dir_bl.to_track_quat('-Z', 'Y').to_euler()
            lights.append(lo)
            if up_ratio > 0.01:
                # Upward shade opening cone matching runtime luminaires.js (F1-3)
                fd = bpy.data.lights.new(p['id'] + '_up', 'SPOT')
                fd.energy = energy * up_ratio * 0.62
                fd.color = b2.color(spec['shade'].get('translucencyTint', spec['color']))
                fd.spot_size = 2.0 * 1.38
                fd.spot_blend = 0.90
                fd.shadow_soft_size = spec['physicalRadiusM']
                fo = bpy.data.objects.new(fd.name, fd)
                scene.collection.objects.link(fo)
                fo.location = loc_bl + Vector((0, 0, 0.14 if spec['lightType'] == 'shaded-floor' else 0.10))
                fo.rotation_euler = Vector((0, 0, 1)).to_track_quat('-Z', 'Y').to_euler()
                lights.append(fo)
    return objs, lights


def main():
    out_dir = Path('/tmp/rc2-cycles')
    out_dir.mkdir(parents=True, exist_ok=True)
    lum_contract = json.loads((ROOT / 'web/assets/rc2/luminaires.json').read_text())

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.diffuse_bounces = 5
    scene.cycles.transmission_bounces = 6

    archive = bpy.data.collections.new('Detached GLBs')
    b2.setup_geometry(archive)
    entries = {(e[0], e[1]): e for e in b2.plans()}
    cafe = entries[('coastal_cafe_01', 'default')]
    identifier, key, file, world, items, fixed, transform, transport = cafe

    placements = [
        {'id': 'demo-table', 'assetId': 'shared_coastal_table_lamp', 'at': [1.55, 0.76, -1.03], 'yaw': 0.3},
        {'id': 'demo-floor', 'assetId': 'shared_coastal_floor_lamp', 'at': [2.90, 0.0, -1.80], 'yaw': -0.6},
        {'id': 'demo-candle', 'assetId': 'shared_coastal_candlestick', 'at': [-0.59, 0.76, -1.37], 'yaw': 0.2},
        {'id': 'demo-torch', 'assetId': 'shared_coastal_flashlight', 'at': [-2.18, 1.056, -0.30], 'yaw': 1.45},
    ]

    mode = b2.ENV['modes']['night']
    model = b2.mount(scene, items, transform)
    model += b2.add_reference_shapes(transform, False)
    b2.reference_materials(model, mode)
    b2.set_sky(scene, 'night', visible=True)
    # Fixed pendants OFF so we directly validate our dynamic movable luminaires + real-time bounce vs Cycles!
    dyn_objs, dyn_lights = mount_dynamic_luminaires(scene, lum_contract, placements)

    cam_data = bpy.data.cameras.new('RC2-cafe-dyn-night')
    cam_obj = bpy.data.objects.new(cam_data.name, cam_data)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj
    cam_obj.location = Vector(b2.web([-0.2, 1.52, 2.05]))
    target = Vector(b2.web([0.9, 1.05, -1.35]))
    cam_obj.rotation_euler = (target - cam_obj.location).to_track_quat('-Z', 'Y').to_euler()
    cam_data.sensor_fit = 'VERTICAL'
    cam_data.angle_y = math.radians(58)
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.cycles.samples = 64
    scene.cycles.use_denoising = False
    scene.render.image_settings.file_format = 'OPEN_EXR'
    scene.render.image_settings.color_mode = 'RGBA'
    scene.render.image_settings.color_depth = '32'
    scene.render.image_settings.exr_codec = 'ZIP'
    out_exr = out_dir / 'cycles-rc2-cafe-dyn-night.exr'
    scene.render.filepath = str(out_exr)
    t0 = time.perf_counter()
    bpy.ops.render.render(write_still=True)
    print(f"Rendered {out_exr} in {time.perf_counter() - t0:.2f}s", flush=True)


if __name__ == '__main__':
    main()
