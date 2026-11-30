"""Render the A2.1 daylight benchmark from the original housing scene."""
from pathlib import Path
import argparse
import json
import math
import sys

import bpy
from mathutils import Quaternion, Vector

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / 'web/assets'
SCENE_SOURCE = ROOT / 'art/lighting-a21/Cycles sunny benchmark.blend'
SUN_DIRECTION = (12.5, -16.0, 15.0)  # Three.js light position minus target, Z-up.
SKY_LIMIT = 12.0


def locked_camera(scene):
    camera = bpy.data.objects.new('01 livingroom ocean | player view', bpy.data.cameras.new('Player 59° vertical'))
    scene.collection.objects.link(camera)
    pose_file = ROOT / 'tools/visual/a2-cameras.json'
    pose = next(p for p in json.loads(pose_file.read_text())['cameras'] if p['file'] == '01_livingroom_ocean.jpg')
    x, height, depth = pose['position']
    qx, qy, qz, qw = pose['quaternionXYZW']
    three_to_blender = Quaternion((1, 0, 0), math.pi / 2)
    camera.location = (x, -depth, height)
    camera.rotation_mode = 'QUATERNION'
    camera.rotation_quaternion = three_to_blender @ Quaternion((qw, qx, qy, qz))
    camera.data.sensor_fit = 'VERTICAL'
    camera.data.lens = camera.data.sensor_height / (2 * math.tan(math.radians(pose['verticalFovDeg']) / 2))
    camera.data.clip_start, camera.data.clip_end = pose['near'], pose['far']
    scene.camera = camera


def daylight(scene):
    for obj in list(scene.objects):
        if obj.type == 'LIGHT':
            bpy.data.objects.remove(obj, do_unlink=True)
    light = bpy.data.lights.new('Single sun | browser direction', 'SUN')
    light.energy = 3.5
    light.color = (1, .89, .75)
    light.angle = math.radians(1.05)
    obj = bpy.data.objects.new(light.name, light)
    scene.collection.objects.link(obj)
    obj.rotation_euler = (-Vector(SUN_DIRECTION)).to_track_quat('-Z', 'Y').to_euler()

    world = bpy.data.worlds.new('Kloofendal | HDR for transport, coast sky for camera')
    world.use_nodes = True
    nodes, links = world.node_tree.nodes, world.node_tree.links
    hdr = nodes.new('ShaderNodeTexEnvironment')
    hdr.image = bpy.data.images.load(str(ASSETS / 'lighting-a2/kloofendal.hdr'), check_existing=True)
    visible = nodes.new('ShaderNodeTexEnvironment')
    visible.image = bpy.data.images.load(str(ASSETS / 'clouds.jpg'), check_existing=True)
    luminance = nodes.new('ShaderNodeVectorMath')
    luminance.operation = 'DOT_PRODUCT'
    luminance.inputs[1].default_value = (.2126, .7152, .0722)
    links.new(hdr.outputs['Color'], luminance.inputs[0])
    cap, ratio = nodes.new('ShaderNodeMath'), nodes.new('ShaderNodeMath')
    cap.operation, ratio.operation = 'MAXIMUM', 'DIVIDE'
    cap.inputs[1].default_value = ratio.inputs[0].default_value = SKY_LIMIT
    links.new(luminance.outputs['Value'], cap.inputs[0])
    links.new(cap.outputs[0], ratio.inputs[1])
    scale = nodes.new('ShaderNodeVectorMath')
    scale.operation = 'SCALE'
    links.new(hdr.outputs['Color'], scale.inputs[0])
    links.new(ratio.outputs[0], scale.inputs['Scale'])
    sky = nodes.get('Background')
    sky.inputs['Strength'].default_value = 1.85
    links.new(scale.outputs['Vector'], sky.inputs['Color'])
    background = nodes.new('ShaderNodeBackground')
    background.inputs['Strength'].default_value = 1.18
    links.new(visible.outputs['Color'], background.inputs['Color'])
    path = nodes.new('ShaderNodeLightPath')
    mix = nodes.new('ShaderNodeMixShader')
    links.new(path.outputs['Is Camera Ray'], mix.inputs[0])
    links.new(sky.outputs[0], mix.inputs[1])
    links.new(background.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], nodes.get('World Output').inputs['Surface'])
    scene.world = world


    # Broad overcast-sky component at the actual openings. The areas sit
    # outside the shell, so frames, walls and the existing cloth still occlude
    # them. Their cool-neutral light takes on the wood color after bouncing.
    for opening in json.loads((ASSETS / 'lighting-a21/apertures.json').read_text()):
        area = bpy.data.lights.new(opening['name']+' | sky aperture', 'AREA')
        area.shape = 'RECTANGLE'
        width, height = opening['width'], opening['height']
        area.size, area.size_y = width, height
        area.energy = width * height * 3.5
        area.color = (.93, .97, 1.)
        area.specular_factor = .4
        aperture = bpy.data.objects.new(area.name, area)
        scene.collection.objects.link(aperture)
        aperture.location = opening['center']
        # Preserve the vertical up vector so the aperture follows the frame.
        aperture.rotation_euler = Vector(opening['normal']).to_track_quat('-Z', 'Y').to_euler()


def offline_water():
    # The packed house has no runtime ShaderMaterial sea. Provide a native
    # surface only for the benchmark, at the browser waterline.
    bpy.ops.mesh.primitive_plane_add(size=2, location=(210, 0, .034))
    water = bpy.context.object
    water.name = 'Benchmark only | sea at runtime waterline'
    water.scale = (250, 300, 1)
    mat = bpy.data.materials.new('Benchmark only | coastal water')
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    water.data.materials.append(mat)
    surface = nodes.get('Principled BSDF')
    surface.inputs['Base Color'].default_value = (.013, .18, .30, 1)
    surface.inputs['Roughness'].default_value = .25
    surface.inputs['IOR'].default_value = 1.333
    surface.inputs['Specular IOR Level'].default_value = .38
    surface.inputs['Metallic'].default_value = .16
    waves = nodes.new('ShaderNodeTexImage')
    waves.image = bpy.data.images.load(str(ASSETS / 'wind-waves.png'), check_existing=True)
    waves.image.colorspace_settings.name = 'Non-Color'
    coord = nodes.new('ShaderNodeTexCoord')
    mapping = nodes.new('ShaderNodeVectorMath')
    mapping.operation = 'MULTIPLY'
    mapping.inputs[1].default_value = (54, 53, 1)
    links.new(coord.outputs['UV'], mapping.inputs[0])
    links.new(mapping.outputs[0], waves.inputs['Vector'])
    channels = nodes.new('ShaderNodeSeparateColor')
    links.new(waves.outputs['Color'], channels.inputs[0])
    bump = nodes.new('ShaderNodeBump')
    bump.inputs['Strength'].default_value = .31
    bump.inputs['Distance'].default_value = .30
    links.new(channels.outputs['Blue'], bump.inputs['Height'])
    links.new(bump.outputs[0], surface.inputs['Normal'])


def configure(scene):
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 56
    scene.cycles.adaptive_threshold = .034
    scene.cycles.max_bounces = 10
    scene.cycles.diffuse_bounces = 5
    scene.cycles.glossy_bounces = 4
    scene.cycles.transparent_max_bounces = 14
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = 1920, 1080
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'JPEG'
    scene.render.image_settings.color_mode = 'RGB'
    scene.render.image_settings.quality = 90
    scene.render.film_transparent = False
    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.look = 'None'
    scene.view_settings.exposure = math.log2(1.04)
    scene.view_settings.gamma = 1.0
    scene.use_nodes = False
    bpy.context.preferences.filepaths.save_version = 0


def main():
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument('output', type=Path)
    args.add_argument('--preview', action='store_true')
    args = args.parse_args(sys.argv[sys.argv.index('--') + 1:])
    scene = bpy.context.scene
    if not scene.objects.get('01 livingroom ocean | player view'):
        locked_camera(scene)
        daylight(scene)
        offline_water()
        configure(scene)
        if not args.preview:
            bpy.ops.file.pack_all()
            bpy.ops.wm.save_as_mainfile(filepath=str(SCENE_SOURCE), compress=True)
    if args.preview:
        scene.render.resolution_percentage = 42
        scene.cycles.samples = 14
    scene.render.filepath = str(args.output.resolve())
    scene.render.use_file_extension = True
    bpy.ops.render.render(write_still=True)


main()
