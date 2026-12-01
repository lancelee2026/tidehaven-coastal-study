"""Stage A8.5 from the fitted A3/A5 house, export, and bake its rainy light."""
import argparse
import json
import math
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0,str(Path(__file__).resolve().parent))
from architecture_a85 import chimney, pocket_door, shutters
from bake_a4 import bake_reflections, measure, receivers
from bake_a41 import layout, night_stage, pack_volume, samples
from bake_a5 import storm_apertures
from detail_a85 import Details
from props_a85 import hearth, pottery, range_details, readable_books
from stage_a6 import PROBES, clear_legacy, compose, main_windows, pillow_patch, curtains, towel_patch

ROOT=Path(__file__).resolve().parents[2]
ASSETS=ROOT/'web/assets'
OUT=ASSETS/'details-a85'


def fixtures(d):
    brass=d.material('aged reading lamp brass',(.262,.165,.083),.41,.71)
    enamel=d.material('green reading shade',(.081,.150,.130),.39,.24)
    lining=d.material('satin lamp interior',(.36,.314,.241),.62)
    task=d.material('task fixture bronze',(.108,.083,.055),.52,.68)
    def emitter(label,finish):
        mat=d.material('light '+label,finish,.39)
        bs=mat.node_tree.nodes.get('Principled BSDF')
        bs.inputs['Emission Color'].default_value=(*finish,1)
        return mat
    bulb=emitter('reading',(.93,.74,.44))
    bulb2=emitter('task',(.92,.82,.63))
    # Wall section to the right of the south window starts at x=-1.34.
    d.radial('reading wall plate',brass,(-1.176,.134,4.21),[(0,.089),(.024,.088),(.033,.072)],36,(0,1,0),cap=True)
    d.rod('reading swing arm',brass,(-1.176,.167,4.24),(-1.176,.445,4.24),.016)
    d.rod('reading swing arm',brass,(-1.176,.445,4.24),(-1.59,.62,4.204),.014)
    d.radial('reading swivel',brass,(-1.59,.62,4.13),[(0,.026),(.106,.026)],22,cap=True)
    d.radial('reading enamel shade',enamel,(-1.59,.62,4.045),
             [(0,.143),(.014,.145),(.107,.066),(.139,.045),(.143,.041)],44)
    d.radial('reading shade inner reflector',lining,(-1.59,.62,4.050),
             [(.131,.039),(.100,.058),(.005,.131),(0,.140)],44)
    d.radial('reading opal bulb',bulb,(-1.59,.62,4.046),[(0,.009),(.014,.028),(.040,.027),(.066,.014),(.068,0)],32,cap=True)

    # One rail above the sink and a small matching rail under the prep
    # shelf. Both light apertures sit just below the wood, with a warm diffuser.
    for label,pos,length in [('sink task',(-5.18,7.04,5.055),1.13),('prep task',(-1.67,6.97,4.095),.67)]:
        if label=='sink task':
            # The channel attaches to the underside of the oak top reveal.
            for x in (-5.67,-4.69):
                d.box(label+' sleeve',task,(x,7.045,5.137),(.043,.044,.107))
        d.box(label+' bronze channel',task,(pos[0],pos[1],pos[2]+.039),(length,.066,.033))
        d.box(label+' frosted strip',bulb2,(pos[0],pos[1],pos[2]+.021),(length-.045,.045,.009))
    # The old bulb meshes are large luminous discs on both pendants.
    # Preserve the shells and install smaller visible frosted bulbs.
    for label,x,y,z,delta in [('dining',-6.30,4.64,5.059,.043),('porch',-5.,-1.55,4.786,.039)]:
        d.retired.update(n for n in d.original if n.startswith('A5 | '+label+' pendant | pendant_lamp_'))
        mat=emitter(label,(.95,.77,.49))
        d.radial(label+' frosted bulb',mat,(x,y,z),[(0,.011),(.007,delta),(.025,delta),(.054,delta*.62),(.082,.014)],40,cap=True)
        d.radial(label+' socket collar',task,(x,y,z+.072),[(0,.019),(.015,.024),(.043,.024)],28,cap=True)


def profiles():
    previous=json.loads((ASSETS/'lighting-a5/calibration.json').read_text())['nightLights']
    names=('table','dining','hearth','porch','bedside','hall','floor')
    lights=[dict(p,id=name) for name,p in zip(names,previous,strict=True)]
    changes={
        'table':dict(intensity=.82),
        'dining':dict(intensity=8.2,position=[-6.30,5.079,-4.64]),
        'hearth':dict(intensity=1.35,position=[-8.73,3.15,-5.82]),
        'porch':dict(intensity=5.9,position=[-5,4.837,1.55]),
        'floor':dict(intensity=5.45),
    }
    for light in lights:
        light.update(changes.get(light['id'],{}))
    lights.extend([
        dict(id='reading',position=[-1.59,4.022,-.62],intensity=8.1,color=0xffdda9,bake=True,radius=.10,
             reflect=.46, aim=[-.49,-.73,-.48], nearLimit=.55),
        dict(id='sink-task',position=[-5.18,5.046,-7.04],intensity=3.9,color=0xffe5c7,bake=True,radius=.14,
             reflect=.20, aim=[.10,-.94,.33]),
        dict(id='prep-task',position=[-1.67,4.070,-6.97],intensity=1.75,color=0xffe4c2,bake=True,radius=.13,
             reflect=.18, aim=[-.14,-.81,.57]),
    ])
    return lights


def geometry(scene, original):
    d=Details(scene,original)
    shutters(d)
    chimney(d)
    pocket_door(d)
    hearth(d)
    fixtures(d)
    pottery(d)
    readable_books(d)
    range_details(d)
    d.finish()
    beveled=('shutters','pocket','chimney cap','chimney drip','bronze channel','lead upstand','oven raised','brushed border')
    for o in d.collection.objects:
        if any(term in o.name for term in beveled):
            mod=o.modifiers.new('Soft fitted edges','BEVEL')
            mod.width=.003 if 'chimney' not in o.name else .008
            mod.segments=2
            mod.limit_method='ANGLE'
    missing=d.retired-set(original)
    if missing:
        raise RuntimeError('Unknown A8 replacement nodes: '+str(sorted(missing)))
    return d


def export(d):
    mats={}
    for o in d.collection.objects:
        for i,material in enumerate(o.data.materials):
            if material not in d.reused:
                continue
            if material not in mats:
                mats[material]=bpy.data.materials.new('A85 reuse '+material.name)
            o.data.materials[i]=mats[material]
    bpy.ops.object.select_all(action='DESELECT')
    for o in d.collection.objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/'details.glb'),export_format='GLB',use_selection=True,
        export_apply=True,export_vertex_color='ACTIVE',export_all_vertex_colors=False,export_extras=False,
        export_cameras=False,export_lights=False,export_image_format='AUTO')
    restored={mat:source for source,mat in mats.items()}
    for o in d.collection.objects:
        for i,mat in enumerate(o.data.materials):
            if mat in restored:
                o.data.materials[i]=restored[mat]
    (OUT/'layout.json').write_text(json.dumps({'removeNodes':sorted(d.retired)},ensure_ascii=False,indent=2)+'\n')


def use_bed_albedo(d):
    targets={'A5 | bed | frame':'bed-frame.jpg','A5 | bed | sheet':'bed-sheet.jpg'}
    for label,file in targets.items():
        old=d.original[label]
        mesh=old.data.copy()
        mat=mesh.materials[0].copy()
        bs=mat.node_tree.nodes.get('Principled BSDF')
        original=bs.inputs['Base Color'].links[0].from_node
        original.image=bpy.data.images.load(str(OUT/file),check_existing=True)
        mesh.materials[0]=mat
        new=d.object('Cycles '+label,mesh)
        new.matrix_world=old.matrix_world
    return set(targets)


def prepare_cycles(scene, original, d, lights):
    # Keep the fitted A6 curtain and pillow geometry in the reference room.
    fabric=bpy.data.collections.new('A85 A6 fabrics for bake')
    scene.collection.children.link(fabric)
    patches={}
    retired=curtains(fabric,main_windows(),original,patches)
    pillow_patch(fabric,original,patches)
    towel_patch(fabric,original,patches)
    clear_legacy(scene,set(retired)|{'A5 | bed | pillows','Cabinet | kitchen work wall · Channel quilt'} |
                 d.retired |use_bed_albedo(d))
    bpy.context.view_layer.update()
    # Diffuse probes use fixed architecture. Keep fitted built-ins and
    # luminaires as real occluders, with movable furniture for reflections only.
    fixed=('Structure','Sash','Joinery','Chimney','Pergola','Cabinet | blue inset',
           'Cabinet | open racks','A5 | worktop','A85 | shutters','A85 | chimney',
           'A85 | fireplace','A85 | firebrick','A85 | ash','A85 | charcoal','A85 | continuous',
           'A85 | hearth flag','A85 | reading','A85 | sink task','A85 | prep task','A85 | retained',
           'A85 | pocket','A85 | recessed door')
    hidden=[]
    for o in list(scene.objects):
        if o.type!='MESH' or o.name.startswith(fixed):
            continue
        # Unlink locally linked objects from their mutable scene collections
        # for the probe sampling tree. Re-link for reflection captures.
        parents=[c for c in o.users_collection if c.library is None]
        if parents:
            hidden.append((o,parents))
            for c in parents:
                c.objects.unlink(o)
    bpy.context.view_layer.update()
    baked=night_stage(scene,lights)
    for o,p in zip(baked,[p for p in lights if p['bake']],strict=True):
        if 'aim' in p:
            x,y,z=p['aim']
            o.data.type='SPOT'
            o.data.spot_size=math.radians(153)
            o.data.spot_blend=.55
            o.data.energy*=.68
            o.rotation_euler=Vector((x,-z,y)).to_track_quat('-Z','Y').to_euler()
    world_env=next(n for n in scene.world.node_tree.nodes if n.type=='TEX_ENVIRONMENT')
    world_env.image=bpy.data.images.load(str(ASSETS/'coast-a7/storm.jpg'),check_existing=True)
    storm_apertures(scene)
    return hidden,baked


def bake(scene, original, d, samples_per_probe, preview):
    lights=profiles()
    hidden,baked=prepare_cycles(scene,original,d,lights)
    scene.render.engine='CYCLES'
    scene.cycles.samples=samples_per_probe
    scene.cycles.use_adaptive_sampling=False
    scene.cycles.device='CPU'
    scene.cycles.use_denoising=False
    layout_data=layout()
    cells,points=samples(scene,layout_data)
    receiver,image,tiles=receivers(points)
    bounced=measure(scene,image,tiles,indirect=True)
    for lamp in baked:
        lamp.hide_render=True
    bpy.context.view_layer.update()
    sky=measure(scene,image,tiles,indirect=False,min_peak=.006)
    pack_volume(layout_data,cells,bounced+sky*3.5).tofile(OUT/'night.rgba16f')
    bpy.data.objects.remove(receiver,do_unlink=True)
    for lamp in baked:
        lamp.hide_render=False
    for o,parents in hidden:
        for c in parents:
            c.objects.link(o)
    bpy.context.view_layer.update()
    for mat in bpy.data.materials:
        if mat.name.startswith('A85 light '):
            mat.node_tree.nodes.get('Principled BSDF').inputs['Emission Strength'].default_value=.46
    for room,probe in PROBES.items():
        bake_reflections(scene,OUT/(room+'-storm.rgba16f'),(128,64),.008,probe['position'])
    bake_reflections(scene,OUT/'kitchen-night.rgba16f',(128,64),.012)
    (OUT/'calibration.json').write_text(json.dumps({'nightGain':.69,'nightLights':lights},indent=2)+'\n')
    if preview:
        from render_a3 import locked_camera
        preview.mkdir(parents=True,exist_ok=True)
        locked_camera(scene,'19_whole_house_storm')
        scene.render.resolution_x=1920
        scene.render.resolution_y=1080
        scene.render.resolution_percentage=38
        scene.cycles.samples=22
        scene.render.image_settings.file_format='JPEG'
        scene.render.image_settings.color_mode='RGB'
        scene.render.filepath=str(preview/'whole-house-storm.jpg')
        bpy.ops.render.render(write_still=True)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--geometry-only',action='store_true')
    parser.add_argument('--samples',type=int,default=48)
    parser.add_argument('--preview',type=Path)
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    scene=bpy.context.scene
    original=compose(scene)
    d=geometry(scene,original)
    export(d)
    if not args.geometry_only:
        bake(scene,original,d,args.samples,args.preview)


if __name__=='__main__':
    main()
