"""Cycles lighting and water-look reference for the existing A7 coast camera."""
import argparse
import json
import math
from pathlib import Path
import sys

import bpy
from mathutils import Vector

sys.path.insert(0,str(Path(__file__).resolve().parent))
from render_a3 import configure, locked_camera, offline_water

ROOT = Path(__file__).resolve().parents[2]
SKIES = ROOT/'web/assets/coast-a7'


def conditions(scene, profile, direction, water, storm):
    world = bpy.data.worlds.new('A7 coastal weather | '+profile['sky'])
    world.use_nodes = True
    nodes, links = world.node_tree.nodes, world.node_tree.links
    pano = nodes.new('ShaderNodeTexEnvironment')
    pano.image = bpy.data.images.load(str(SKIES/profile['sky']), check_existing=True)
    links.new(pano.outputs['Color'],nodes['Background'].inputs['Color'])
    scene.world = world

    sun = bpy.data.lights.new('A7 registered sun','SUN')
    sun.energy = 0 if storm else 2.98
    sun.angle = math.radians(1.05)
    sun.color = (1,.89,.75)
    source = bpy.data.objects.new(sun.name,sun)
    scene.collection.objects.link(source)
    x,y,z = direction
    source.rotation_euler = (-Vector((x,-z,y))).to_track_quat('-Z','Y').to_euler()

    inputs = water.data.materials[0].node_tree.nodes.get('Principled BSDF').inputs
    inputs['Base Color'].default_value = ((.009,.023,.032,1) if storm else (.018,.109,.137,1))
    inputs['Roughness'].default_value = profile['roughness']
    inputs['Specular IOR Level'].default_value = .50
    inputs['Metallic'].default_value = 0
    inputs['Transmission Weight'].default_value = .18


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('out', type=Path)
    parser.add_argument('weather', choices=['day','storm'])
    args = parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    args.out.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    configure(scene)
    scene.cycles.samples = 18
    scene.render.resolution_percentage = 42
    scene.view_settings.exposure = math.log2(1.04)
    for obj in list(scene.objects):
        if obj.type=='LIGHT':
            bpy.data.objects.remove(obj, do_unlink=True)
    offline_water()
    water = bpy.context.object
    profiles = json.loads((SKIES/'weather.json').read_text())
    conditions(scene,profiles[args.weather],profiles['sunDirection'],water,args.weather=='storm')
    locked_camera(scene,'14_coast_'+args.weather)
    scene.render.filepath = str(args.out.resolve()/('a7-cycles-'+args.weather+'.jpg'))
    bpy.ops.render.render(write_still=True)


if __name__=='__main__':
    main()
