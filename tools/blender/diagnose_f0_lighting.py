"""TE-RC2-FINAL Phase F0.1 & F0.2: Cycles 3-State Glass + Daytime Indirect Transport Audit.

Measures on coastal_cafe_01 (day, locked 0 EV, identical camera & ROIs):
  - State A_rc2_glass: exact bake_te02.py glass_for_transport (Is Shadow Ray only) + kit.glb Window_glazing
  - State A_raw_solid_glass: unpatched solid kit.glb Window_glazing (diagnostic check)
  - State B_ideal_clear_glass: thin architectural colorless glass (Shadow+Diffuse transparent, crisp Fresnel glossy on camera/glossy)
  - State C_no_glass: Window_glazing meshes completely removed (frames/openings intact)

Outputs:
  - /tmp/rc2-final-f0/f0-cycles-glass-day.json (linear float ROI stats + probe bake stats for A/B/C)
  - /tmp/rc2-final-f0/cafe-probe-{A,B,C}.rgba16f (temp rebaked probe fields for WebGL A/B/C comparison)
  - /tmp/rc2-final-f0/cycles-day-{A,B,C}.exr and .jpg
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

ROOT = HERE.parents[1]
OUT = Path('/tmp/rc2-final-f0')
PREREG = json.loads((ROOT / 'docs/engine/RC2-FINAL-PREREGISTRATION.json').read_text())
ROIS = PREREG['f0Experiments']['F0_1_glassThreeState']['rois']
CAM_SPEC = PREREG['f0Experiments']['F0_1_glassThreeState']['camera']
OUT_CAM = PREREG['f0Experiments']['F0_1_glassThreeState']['outdoorCheckCamera']


def make_ideal_clear_glass(base_mat):
    m = base_mat.copy()
    m.name = base_mat.name + ' · F0 ideal clear thin'
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputMaterial')
    lp = nt.nodes.new('ShaderNodeLightPath')
    transp = nt.nodes.new('ShaderNodeBsdfTransparent')
    transp.inputs['Color'].default_value = (1.0, 1.0, 1.0, 1.0)
    glossy = nt.nodes.new('ShaderNodeBsdfGlossy')
    glossy.inputs['Color'].default_value = (1.0, 1.0, 1.0, 1.0)
    glossy.inputs['Roughness'].default_value = 0.01
    fres = nt.nodes.new('ShaderNodeFresnel')
    fres.inputs['IOR'].default_value = 1.47
    mix_cam = nt.nodes.new('ShaderNodeMixShader')
    nt.links.new(fres.outputs['Fac'], mix_cam.inputs[0])
    nt.links.new(transp.outputs[0], mix_cam.inputs[1])
    nt.links.new(glossy.outputs[0], mix_cam.inputs[2])

    # Transparent to shadow, diffuse, and transmission rays; crisp Fresnel reflection to camera/glossy
    add1 = nt.nodes.new('ShaderNodeMath'); add1.operation = 'MAXIMUM'
    nt.links.new(lp.outputs['Is Shadow Ray'], add1.inputs[0])
    nt.links.new(lp.outputs['Is Diffuse Ray'], add1.inputs[1])
    mix_final = nt.nodes.new('ShaderNodeMixShader')
    nt.links.new(add1.outputs[0], mix_final.inputs[0])
    nt.links.new(mix_cam.outputs[0], mix_final.inputs[1])
    nt.links.new(transp.outputs[0], mix_final.inputs[2])
    nt.links.new(mix_final.outputs[0], out.inputs['Surface'])
    return m


def make_raw_solid_glass(base_mat):
    # Copy unmodified material straight from kit.glb (strip bake_te02 Is Shadow Ray patch)
    m = base_mat.copy()
    m.name = base_mat.name + ' · F0 raw solid'
    nt = m.node_tree
    out = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL')
    bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    nt.links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])
    return m


def configure_glass_state(model, state_name):
    cache = {}
    for o in model:
        if o.type != 'MESH':
            continue
        if 'glass' not in b2.categories(o):
            continue
        if state_name == 'C_no_glass':
            o.hide_render = True
            o.visible_diffuse = False
            o.visible_glossy = False
            o.visible_shadow = False
            o.visible_camera = False
            continue
        o.hide_render = False
        o.visible_diffuse = True
        o.visible_glossy = True
        o.visible_shadow = True
        o.visible_camera = True
        for slot in o.material_slots:
            src = slot.material
            if src is None:
                continue
            key = (state_name, src.name)
            if key not in cache:
                if state_name == 'A_rc2_glass':
                    cache[key] = src  # mount() already applied glass_for_transport
                elif state_name == 'A_raw_solid_glass':
                    cache[key] = make_raw_solid_glass(src)
                elif state_name == 'B_ideal_clear_glass':
                    cache[key] = make_ideal_clear_glass(src)
            slot.link = 'OBJECT'
            slot.material = cache[key]


def read_exr_linear(path):
    img = bpy.data.images.load(str(path), check_existing=False)
    img.colorspace_settings.name = 'Linear Rec.709'
    w, h = img.size
    arr = np.empty((h, w, 4), dtype=np.float32)
    img.pixels.foreach_get(arr.reshape(-1))
    bpy.data.images.remove(img)
    # Blender pixels are bottom-up; flip vertically to match top-down normBox [x0, y0, x1, y1]
    return arr[::-1, :, :3].copy()


def sample_rois(img_rgb, rois):
    h, w, _ = img_rgb.shape
    out = {}
    for r in rois:
        x0, y0, x1, y1 = r['normBox']
        ix0, ix1 = max(0, int(round(x0 * w))), min(w, int(round(x1 * w)))
        iy0, iy1 = max(0, int(round(y0 * h))), min(h, int(round(y1 * h)))
        patch = img_rgb[iy0:iy1, ix0:ix1, :]
        y = patch[..., 0] * 0.2126 + patch[..., 1] * 0.7152 + patch[..., 2] * 0.0722
        out[r['id']] = {
            'meanY': round(float(y.mean()), 6),
            'p50Y': round(float(np.median(y)), 6),
            'rgbMean': [round(float(patch[..., c].mean()), 6) for c in range(3)],
        }
    y_all = img_rgb[..., 0] * 0.2126 + img_rgb[..., 1] * 0.7152 + img_rgb[..., 2] * 0.0722
    out['_wholeFrame'] = {
        'meanY': round(float(y_all.mean()), 6),
        'p50Y': round(float(np.median(y_all)), 6),
        'p95Y': round(float(np.percentile(y_all, 95)), 6),
    }
    return out


def setup_pass_compositor(scene, out_dir, tag):
    """Save beauty, direct_diffuse, and indirect_diffuse as separate 32-bit EXRs in one render."""
    scene.render.compositor_device = 'CPU'
    layer = scene.view_layers[0]
    layer.use_pass_diffuse_direct = True
    layer.use_pass_diffuse_indirect = True
    layer.use_pass_diffuse_color = True
    layer.use_pass_glossy_direct = True
    layer.use_pass_glossy_indirect = True
    layer.use_pass_glossy_color = True

    graph = bpy.data.node_groups.new(f'F0_passes_{tag}', 'CompositorNodeTree')
    scene.compositing_node_group = graph
    graph.interface.new_socket(name='Image', in_out='OUTPUT', socket_type='NodeSocketColor')
    ret = graph.nodes.new('NodeGroupOutput')
    rl = graph.nodes.new('CompositorNodeRLayers')
    rl.scene = scene
    rl.layer = layer.name
    graph.links.new(rl.outputs['Image'], ret.inputs[0])

    # File outputs for direct-diffuse and indirect-diffuse (albedo * lighting)
    for pass_key, socket_name in [('direct_diffuse', 'Diffuse Direct'), ('indirect_diffuse', 'Diffuse Indirect')]:
        mul = graph.nodes.new('ShaderNodeMixRGB')
        mul.blend_type = 'MULTIPLY'
        mul.inputs[0].default_value = 1.0
        graph.links.new(rl.outputs[socket_name], mul.inputs[1])
        graph.links.new(rl.outputs['Diffuse Color'], mul.inputs[2])
        fo = graph.nodes.new('CompositorNodeOutputFile')
        fo.directory = str(out_dir)
        fo.file_name = f'{tag}_{pass_key}'
        fo.format.media_type = 'IMAGE'
        fo.format.file_format = 'OPEN_EXR'
        fo.format.color_mode = 'RGBA'
        fo.format.color_depth = '32'
        fo.format.exr_codec = 'ZIP'
        fo.file_output_items.clear()
        fo.file_output_items.new('RGBA', '')
        graph.links.new(mul.outputs[0], fo.inputs[0])


def render_state_passes(scene, tag, cam_spec, samples=48):
    cam_data = bpy.data.cameras.new(f'cam_{tag}')
    cam_obj = bpy.data.objects.new(cam_data.name, cam_data)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj
    cam_obj.location = Vector(b2.web(cam_spec['at']))
    target = Vector(b2.web(cam_spec['look']))
    cam_obj.rotation_euler = (target - cam_obj.location).to_track_quat('-Z', 'Y').to_euler()
    cam_data.sensor_fit = 'VERTICAL'
    cam_data.angle_y = math.radians(cam_spec['fovYDeg'])

    scene.render.resolution_x = 960
    scene.render.resolution_y = 540
    scene.render.resolution_percentage = 100
    scene.cycles.samples = samples
    scene.cycles.use_denoising = False
    scene.frame_set(1)

    # Render beauty + passes to EXR
    scene.render.image_settings.file_format = 'OPEN_EXR'
    scene.render.image_settings.color_mode = 'RGBA'
    scene.render.image_settings.color_depth = '32'
    scene.render.image_settings.exr_codec = 'ZIP'
    beauty_exr = OUT / f'{tag}_beauty.exr'
    scene.render.filepath = str(beauty_exr)
    setup_pass_compositor(scene, OUT, tag)
    t0 = time.perf_counter()
    bpy.ops.render.render(write_still=True)
    dt = time.perf_counter() - t0
    scene.compositing_node_group = None

    # Save display JPEG from linear beauty EXR using Blender AgX 0 EV
    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.exposure = 0.0
    img = bpy.data.images.load(str(beauty_exr), check_existing=False)
    img.colorspace_settings.name = 'Linear Rec.709'
    scene.render.image_settings.file_format = 'JPEG'
    scene.render.image_settings.quality = 90
    jpg_path = OUT / f'{tag}_beauty.jpg'
    img.save_render(str(jpg_path), scene=scene)
    bpy.data.images.remove(img)

    # Locate compositor output files (Blender appends frame number 0001)
    dd_files = sorted(OUT.glob(f'{tag}_direct_diffuse*.exr'))
    id_files = sorted(OUT.glob(f'{tag}_indirect_diffuse*.exr'))
    beauty_rgb = read_exr_linear(beauty_exr)
    dd_rgb = read_exr_linear(dd_files[-1]) if dd_files else np.zeros_like(beauty_rgb)
    id_rgb = read_exr_linear(id_files[-1]) if id_files else np.zeros_like(beauty_rgb)

    b2.dispose([cam_obj])
    return {
        'renderSec': round(dt, 2),
        'beauty': sample_rois(beauty_rgb, ROIS),
        'directDiffuse': sample_rois(dd_rgb, ROIS),
        'indirectDiffuse': sample_rois(id_rgb, ROIS),
    }


def bake_temp_day_probes(scene, entry, state_name, samples=32):
    identifier, key, file, world, items, fixed, transform, transport = entry
    model = b2.mount(scene, fixed, transform)
    configure_glass_state(model, state_name)
    nx, ny, nz = transport['grid']
    scene.cycles.samples = samples
    scene.cycles.use_denoising = False
    lo, hi, points, indices, obj, img, tiles = b2.lattice(scene, model, world, transform, transport)

    stats = {}
    def summarize(arr):
        y = arr[:, 0] * 0.2126 + arr[:, 1] * 0.7152 + arr[:, 2] * 0.0722
        return {
            'meanY': round(float(y.mean()), 6),
            'p50Y': round(float(np.median(y)), 6),
            'p95Y': round(float(np.percentile(y, 95)), 6),
            'maxY': round(float(y.max()), 6),
        }

    # 1. Day sky direct & indirect separately
    b2.set_sky(scene, 'day')
    sky_dir = b2.pass_values(scene, img, tiles, indirect=False, min_peak=0.00001)
    sky_ind = b2.pass_values(scene, img, tiles, indirect=True, min_peak=0.00001)
    sky_tot = sky_dir + sky_ind
    stats['sky_direct'] = summarize(sky_dir)
    stats['sky_indirect'] = summarize(sky_ind)
    stats['sky_total'] = summarize(sky_tot)

    # 2. Sun indirect (unit white sun)
    b2.set_sky(scene)
    lights = b2.lighting(scene, world, transform, sun_normal=(1.0, 1.0, 1.0))
    sun_ind = b2.pass_values(scene, img, tiles, indirect=True, min_peak=0.00001)
    b2.dispose(lights)
    stats['sun_indirect_unit'] = summarize(sun_ind)

    sun_rgb = np.array(b2.ENV['modes']['day']['sunNormal'], dtype=np.float32)
    combined = sky_tot + sun_ind * sun_rgb
    stats['day_plus_sun_indirect'] = summarize(combined)

    # Write a full 5-component rgba16f pack (copying overcast/night/fixtures from existing cafe.rgba16f)
    orig_pack = np.fromfile(ROOT / 'web/assets/te02/cafe.rgba16f', dtype='<f2').reshape(5, 6, nz, ny, nx, 4).copy()
    for ch, lin in [(0, sky_tot), (3, sun_ind)]:
        faces = lin.reshape(len(points), 6, 3)[:, b2.AXIS_ORDER, :]
        for idx, (k, j, i) in enumerate(indices):
            orig_pack[ch, :, k, j, i, :3] = faces[idx].clip(0, None)
            orig_pack[ch, :, k, j, i, 3] = 1.0
    out_pack = OUT / f'cafe-probe-{state_name}.rgba16f'
    orig_pack.tofile(out_pack)
    stats['probePackPath'] = str(out_pack)
    stats['validProbes'] = len(points)

    b2.dispose([obj])
    b2.dispose(model)
    return stats


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.diffuse_bounces = 5
    s.cycles.transmission_bounces = 6
    s.cycles.transparent_max_bounces = 8

    archive = bpy.data.collections.new('Detached GLBs')
    b2.setup_geometry(archive)
    entries = {(e[0], e[1]): e for e in b2.plans()}
    cafe = entries[('coastal_cafe_01', 'default')]
    identifier, key, file, world, items, fixed, transform, transport = cafe
    mode = b2.ENV['modes']['day']

    results = {
        'timestamp': time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime()),
        'scene': 'coastal_cafe_01',
        'weather': 'day',
        'cyclesSettings': {
            'diffuse_bounces': s.cycles.diffuse_bounces,
            'transmission_bounces': s.cycles.transmission_bounces,
            'caustics_reflective': s.cycles.caustics_reflective,
            'caustics_refractive': s.cycles.caustics_refractive,
            'sample_clamp_direct': s.cycles.sample_clamp_direct,
            'sample_clamp_indirect': s.cycles.sample_clamp_indirect,
        },
        'renderStates': {},
        'probeBakes': {},
    }

    # 1. Render Cycles daytime full scene for all 4 glass diagnostic states
    for st in ['A_rc2_glass', 'A_raw_solid_glass', 'B_ideal_clear_glass', 'C_no_glass']:
        model = b2.mount(s, items, transform)
        model += b2.add_reference_shapes(transform, False)
        b2.reference_materials(model, mode)
        configure_glass_state(model, st)
        b2.set_sky(s, 'day', visible=True)
        lights = b2.lighting(s, world, transform, sun_normal=mode['sunNormal'], fixture=0)
        res = render_state_passes(s, f'cycles-day-{st}', CAM_SPEC, samples=48)
        results['renderStates'][st] = res
        print(f'RENDER {st}: beauty wholeFrame={res["beauty"]["_wholeFrame"]} far_wall={res["beauty"]["far_wall_left"]["meanY"]} indirect_far={res["indirectDiffuse"]["far_wall_left"]["meanY"]} window_view={res["beauty"]["window_view_sea_sky"]["meanY"]}', flush=True)
        if st == 'A_rc2_glass':
            out_res = render_state_passes(s, 'cycles-day-outdoor-ref', OUT_CAM, samples=32)
            results['outdoorPlasterRef'] = out_res['beauty']['_wholeFrame']
        b2.dispose(lights)
        b2.dispose(model)

    # 2. Rebake temporary cafe daytime probes for A, B, C to isolate offline glass transport loss!
    for st in ['A_rc2_glass', 'B_ideal_clear_glass', 'C_no_glass']:
        pstats = bake_temp_day_probes(s, cafe, st, samples=32)
        results['probeBakes'][st] = pstats
        print(f'PROBES {st}: sky_dir={pstats["sky_direct"]["meanY"]} sky_ind={pstats["sky_indirect"]["meanY"]} sky_tot={pstats["sky_total"]["meanY"]} sun_ind={pstats["sun_indirect_unit"]["meanY"]} day+sun={pstats["day_plus_sun_indirect"]["meanY"]}', flush=True)

    out_json = OUT / 'f0-cycles-glass-day.json'
    out_json.write_text(json.dumps(results, indent=2) + '\n')
    print('SAVED ->', out_json, flush=True)


if __name__ == '__main__':
    main()
