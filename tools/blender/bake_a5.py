"""Re-use the A4.1 field for A5's bedroom aperture and fixed-lamp updates."""
from pathlib import Path
import argparse
import json
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bake_a4 import bake_reflections, measure, receivers, set_stage
from bake_a41 import NIGHT_LIGHTS, add_west_apertures, layout, night_stage, pack_volume, samples
from stage_a5 import ASSETS, EDITABLE

OUTPUT=ASSETS/'lighting-a5'


def fixed_a5(scene, include_lamps):
    replaced=set(json.loads((ASSETS/'a5-interior.json').read_text())['removeNodes'])
    for collection in scene.collection.children:
        for obj in list(collection.objects):
            if obj.name in replaced:
                collection.objects.unlink(obj)
    fixed=('A5 | worktop ',)
    if include_lamps:
        fixed+=('A5 | dining pendant', 'A5 | porch pendant', 'A5 | bedside lamp')
    with bpy.data.libraries.load(str(EDITABLE),link=True) as (source, dest):
        dest.objects=[n for n in source.objects if n.startswith(fixed) and not (
            n.endswith('bulb') or 'pendant_lamp_light' in n or 'pendant_lamp_bulb' in n
        )]
    for obj in dest.objects:
        scene.collection.objects.link(obj)
    bpy.context.view_layer.update()


def profiles(fixtures):
    lights=[dict(p) for p in NIGHT_LIGHTS]
    values=(
        (1.48,0xffb878),(8.6,0xffe2c1),(7.6,0xffbd86),(6.2,0xffe5c6),
        (5.1,0xffe4c7),(4.9,0xffe6c9),(6.1,0xffe4c6),
    )
    for p,(strength,color) in zip(lights,values):
        p.update(intensity=strength,color=color)
    for index,label in ((1,'dining'),(3,'porch'),(4,'bedside')):
        lights[index]['position']=fixtures[label]
        lights[index]['radius']=.055 if index==4 else .045
    return lights


def select_points(scene, data, bedroom_only):
    cells, points=samples(scene,data)
    if bedroom_only:
        tail=[(cell,point) for cell,point in zip(cells,points) if cell[0]>0]
        return list(zip(*tail))
    return cells,points


def storm_apertures(scene):
    # The cloud HDR image supplies a distant background. Retain dim cool
    # window light in the diffuse pass using the existing surveyed apertures.
    add_west_apertures(scene)
    for obj in scene.objects:
        if obj.type=='LIGHT' and obj.data.type=='AREA':
            obj.data.energy *= .17/5.5
            obj.data.color=(.60,.77,1.)
            obj.hide_render=False
    bpy.context.view_layer.update()


def bake(scene, weather, data, profiles):
    is_day=weather=='day'
    fixed_a5(scene, include_lamps=not is_day)
    cells,points=select_points(scene,data,bedroom_only=is_day)
    receiver,image,tiles=receivers(points)
    lamps=night_stage(scene,profiles) if not is_day else [
        o for o in scene.objects if o.type=='LIGHT' and o.data.type=='SUN'
    ]
    if is_day:
        add_west_apertures(scene,bedroom_scale=1.32)
    else:
        storm_apertures(scene)
    indirect=measure(scene,image,tiles,indirect=True)
    for lamp in lamps:
        lamp.hide_render=True
    bpy.context.view_layer.update()
    sky=measure(scene,image,tiles,indirect=False,min_peak=.006)
    packed=pack_volume(data,cells,indirect+sky*(1 if is_day else 3.5))
    if is_day:
        offset=len(data['main']['height'])*len(data['directions'])
        packed[offset:].tofile(OUTPUT/'bedroom-day.rgba16f')
        return
    packed.tofile(OUTPUT/'night.rgba16f')
    bpy.data.objects.remove(receiver,do_unlink=True)
    for lamp in lamps:
        lamp.hide_render=False
    bake_reflections(scene,OUTPUT/'kitchen-night.rgba16f',(128,64),min_peak=.03)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('weather',choices=('day','night'))
    parser.add_argument('--samples',type=int,default=72)
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    scene=bpy.context.scene
    set_stage(scene)
    scene.render.engine='CYCLES'
    scene.cycles.device='CPU'
    scene.cycles.samples=args.samples
    scene.cycles.use_adaptive_sampling=False
    scene.cycles.use_denoising=False
    data=layout()
    lamps=profiles(json.loads((ASSETS/'a5-interior.json').read_text())['fixtures'])
    OUTPUT.mkdir(parents=True,exist_ok=True)
    bake(scene,args.weather,data,lamps)
    (OUTPUT/'calibration.json').write_text(json.dumps({'nightGain':.69,'nightLights':lamps},indent=2)+'\n')


if __name__=='__main__':
    main()
