"""Export two assembly definitions, shared components and local Cycles sky samples."""
import argparse
import json
import math
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bake_a4 import measure, receivers
from te01_kit import ASSETS, B, OUT, ROOT, catalog, props, shell, to_blender

WORLDS = ROOT / 'web/worlds'
CONFIG = ROOT / 'web/engine/environment-presets.json'


def write(path, data):
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2)+'\n')


def mesh_children(g):
    return [o for o in g.children_recursive if o.type=='MESH']


def merge_module(g):
    # Apply bevels first and join only equivalent slots inside each independently
    # editable module. Parent-space values and category metadata survive export.
    buckets={}
    for o in mesh_children(g):
        if len(o.data.materials)!=1:
            continue
        buckets.setdefault((o.data.materials[0],o['materialClass']),[]).append(o)
    for members in buckets.values():
        if len(members)<2:
            continue
        bpy.ops.object.select_all(action='DESELECT')
        for o in members:
            o.select_set(True)
            B.view_layer.objects.active=o
            for m in list(o.modifiers):
                bpy.ops.object.modifier_apply(modifier=m.name)
        B.view_layer.objects.active=members[0]
        bpy.ops.object.join()


def export(pack):
    bpy.ops.object.select_all(action='DESELECT')
    for name,entry in catalog.items():
        if entry['pack']!=pack:
            continue
        g=B.scene.objects[name]
        for o in [g,*g.children_recursive]:
            o.select_set(True)
        B.view_layer.update()
        bounds=[o.matrix_world @ Vector(v) for o in mesh_children(g) for v in o.bound_box]
        dims=[round(max(v[k] for v in bounds)-min(v[k] for v in bounds),3) for k in (0,2,1)]
        entry.update(file=f'/assets/te01/{pack}.glb',size=dims,revision='TE01.1',units='m',up='+Y',
                     origin='floor-centre',representation='GLB 2.0')
    bpy.ops.export_scene.gltf(filepath=str(OUT/f'{pack}.glb'),export_format='GLB',use_selection=True,
                             export_apply=True,export_extras=True,export_lights=False,export_cameras=False)
    for o in list(B.scene.objects):
        if o.type=='MESH':o.hide_render=True


def assembly(cafe):
    name='coastal_cafe_01' if cafe else 'rendering_lab_01'
    half=3.6 if cafe else 2.4
    centers=(-2.4,0,2.4) if cafe else (-1.2,1.2)
    scene={'id':name,'label':'海边咖啡馆' if cafe else 'Rendering Lab',
           'root':{'at':[0,0,0],'yaw':0},'spawn':[4.4 if cafe else -3.95,1.64,8.7],
           'lookAt':[.05,1.48,0],'probe':f'/assets/te01/{name}-probes.json',
           'metrics':{'walkBounds':[-15,15,-5.5,13], 'floorHeight':0},
           'region':{'min':[-half,-.42,-2.4],'max':[half,3.31,2.4],'sampleMin':[-half+.7,.5,-1.70],'sampleMax':[half-.7,2.35,1.70],
                     'occluder':[[-half,-2.4],[half,2.4],4.08]},'instances':[],'fixtures':[],'colliders':[]}
    if cafe:scene['variants']={'rotated':{'at':[7.7,0,4.2],'yaw':.97,'scale':1.06}}
    def place(asset,xyz,angle=0,kind=None,ident=None,skin=None,scale=1.,far=None):
        item={'asset':asset,'at':list(xyz)}
        if angle:item['yaw']=angle
        if kind:item['purpose']=kind
        if ident:item['id']=ident
        if skin:item['color']=skin
        if scale!=1:item['scale']=scale
        if far:item['lod']={'asset':far,'distance':18}
        scene['instances'].append(item)
    def hit(x0,x1,z0,z1):scene['colliders'].append([x0,x1,z0,z1])
    doorway=2.4 if cafe else -1.2
    scene['region']['portal']=[doorway,.62]
    for x in centers:
        front='coastal_entry_bay' if x==doorway else ('coastal_window_bay' if x>-.5 else 'coastal_lime_wall')
        place(front,(x,0,2.4),kind='architecture')
        if x==doorway:
            hit(x-1.20,x-.556,2.30,2.52)
            hit(x+.556,x+1.20,2.30,2.52)
            hit(x-.65,x-.49,1.29,2.38)
        else:hit(x-1.2,x+1.2,2.3,2.53)
        place('coastal_window_bay' if x>=0 or cafe else 'coastal_lime_wall',(x,0,-2.4),math.pi,'architecture')
        hit(x-1.20,x+1.20,-2.53,-2.29)
        for z in (-1.2,1.2):place('coastal_oak_floor',(x,0,z),kind='architecture')
        place('coastal_roof_bay',(x,0,0),kind='architecture')
    for side in (-1,1):
        x=side*half
        for z in (-1.2,1.2):
            place('coastal_window_bay' if side==1 and z<0 else 'coastal_lime_wall',(x,0,z),side*math.pi/2,'architecture')
        hit(x-.132,x+.132,-2.4,2.4)
        place('coastal_pitched_gable',(x,0,0),kind='architecture')

    for x in ([0,2.4] if cafe else [-1.2,1.2]):
        place('coastal_stone_paving',(x,0,3.50))
    for x in ([2.4] if cafe else [-1.2]):
        place('coastal_porch_shade',(x,0,2.78),kind='canopy')
        scene['region']['canopy']=[[x-1.20,2.44],[x+1.20,4.08],2.91]
        for end in (-1,1):hit(x+end*1.13-.12,x+end*1.13+.12,3.66,3.90)
    place('coastal_gravel_terrain',(0,-.015,5.0),scale=[30,.8,21])
    scene['instances'][-1]['uvRepeat']=[27,19]
    # These archived asset IDs are used in both worlds, with independent placement.
    place('shared_cove_olive_near',(-half-1.72,-.085,3.65),-.56,ident='olive',far='shared_cove_olive_mid')
    place('shared_cove_olive_near',(-7.5,-.09,-.65),2.22,far='shared_cove_olive_mid',scale=.84)
    place('shared_coastal_rock',(-half-.75,-.11,4.18),.34,ident='rock')
    place('shared_coastal_rock',(half+2,-.13,-4.45),-.94,scale=.56)
    for i in range(18):
        x=(-1 if i%2==0 else 1)*(half+1.7)+math.sin(i*2.3)*1.31
        z=4.45+(i%7)*.56+math.cos(i*1.1)*.48
        place('shared_cove_grass',(x,-.025,z),i*.75,scale=.76+(i%4)*.18)
    place('shared_cove_aspidistra',(doorway+.84,.003,3.91),.60,ident='pot')
    place('shared_cove_aspidistra',(-.3,.004,-1.39),1.32,scale=1.24)
    place('shared_cove_chair',(doorway-.43,0,3.29),1.43,ident='chair')
    for x,z,iy in ([(1.55,-1.03,0),(-.59,-1.37,1)] if cafe else [(1.15,.07,0)]):
        place('cafe_bistro_table',(x,0,z))
        hit(x-.29,x+.29,z-.29,z+.29)
        place('shared_cove_chair',(x+.56,0,z+.08),math.pi*.49)
        place('shared_cove_chair',(x-.50,0,z+.30),-math.pi*.41)
        place('shared_cove_stoneware',(x+.075,.761,z-.07),.25)
        if iy==0 and not cafe:
            place('shared_cove_linen',(x,.744,z-.19),-.75,ident='linen',scale=.63)
    place('cafe_window_bench',(half-.36,0,-1.20),-math.pi/2)
    if cafe:
        place('cafe_service_counter',(-2.32,0,-.48),-math.pi/2,ident='counter')
        hit(-2.73,-1.85,-1.71,.75)
        place('shared_cove_stoneware',(-2.15,1.056,-.75),-.45)
        place('shared_cove_stoneware',(-2.44,1.056,-.56),1.07)
    lights=[(-2.1,2.67,-.68),(1.1,2.72,-.68)] if cafe else [(1.11,2.68,-.04)]
    for i,at in enumerate(lights):
        place('coastal_opal_pendant',at,ident=f'pendant-{i}')
        scene['fixtures'].append({'id':f'pendant-{i}','type':'spot','at':at,'target':[at[0]+.12,.76,at[2]],'intensity':32 if cafe else 27,
                                  'color':'#ffdab2','angle':.95,'shadow':True})
    if not cafe:
        scene['stations']=[[1.28,0,-.93],[-1.21,0,2.42],[-.7,0,3.61],[1.43,0,5.03]]
    return scene


def configure_cycles():
    s=B.scene
    s.render.engine='CYCLES'
    s.cycles.samples=32
    s.cycles.use_denoising=True
    s.cycles.diffuse_bounces=4
    s.render.resolution_x=1200
    s.render.resolution_y=750
    s.render.resolution_percentage=75
    s.render.image_settings.file_format='JPEG'
    s.view_settings.view_transform='AgX'


def color(code):
    s=[int(code[i:i+2],16)/255 for i in (1,3,5)]
    return tuple(v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4 for v in s)


def set_sky(s,mode):
    s.world = s.world or bpy.data.worlds.new('Tidehaven diffuse sky')
    s.world.use_nodes=True
    bg=s.world.node_tree.nodes.get('Background')
    bg.inputs[0].default_value=(*color(mode['skyColor']),1)
    bg.inputs[1].default_value=mode['hemisphere']*.72


def mount(config, architecture_only):
    result=[]
    for inst in config['instances']:
        if architecture_only and inst.get('purpose')!='architecture':
            continue
        source=B.scene.objects[inst['asset']]
        parent=bpy.data.objects.new(config['id']+' assembly',None)
        B.scene.collection.objects.link(parent)
        parent.location=to_blender(inst['at'])
        parent.rotation_euler.z=inst.get('yaw',0)
        scale=inst.get('scale',1)
        parent.scale=(scale,)*3 if isinstance(scale,(int,float)) else to_blender([scale[0],scale[1],-scale[2]])
        result.append(parent)
        relatives={source:parent}
        for old in source.children_recursive:
            ob=old.copy()
            B.scene.collection.objects.link(ob)
            ob.parent=relatives[old.parent]
            ob.hide_render=False
            relatives[old]=ob
            result.append(ob)
    B.view_layer.update()
    return result


def dispose(objects):
    for o in reversed(objects):
        bpy.data.objects.remove(o,do_unlink=True)


def bake(config,modes):
    from itertools import product
    import numpy as np
    s=B.scene
    model=mount(config,True)
    bounds=config['region']
    points=[Vector(to_blender(p)) for p in product(*zip(bounds['sampleMin'],bounds['sampleMax'],strict=True))]
    probes,image,cells=receivers(points)
    s.cycles.samples=44
    s.cycles.use_denoising=False
    pack={'version':1,'source':'Cycles sky direct and bounce, no sun or fixture light','order':'x outer, z inner, two samples per axis','modes':{}}
    for name,mode in modes.items():
        set_sky(s,mode)
        bounce=measure(s,image,cells,indirect=True,min_peak=.00001)
        sky=measure(s,image,cells,indirect=False,min_peak=.00001)
        pack['modes'][name]=np.round((sky+bounce).reshape(8,6,3).mean(axis=1),5).tolist()
    write(OUT/(config['id']+'-probes.json'),pack)
    dispose([probes])
    dispose(model)


def preview(config, modes, sun_direction, directory):
    s=B.scene
    model=mount(config,False)
    for key in ('day','night'):
        mode=modes[key]
        set_sky(s,mode)
        lights=[]
        if key=='day':
            light=bpy.data.lights.new('Sun','SUN')
            light.energy=mode['sun']
            sun=bpy.data.objects.new(light.name,light)
            B.scene.collection.objects.link(sun)
            sun.rotation_euler=(-Vector(to_blender(sun_direction))).to_track_quat('-Z','Y').to_euler()
            lights.append(sun)
        else:
            for fixture in config['fixtures']:
                light=bpy.data.lights.new(fixture['id'],'POINT')
                light.color=color(fixture['color'])
                light.energy=fixture['intensity']*7
                light.shadow_soft_size=.065
                obj=bpy.data.objects.new(light.name,light)
                B.scene.collection.objects.link(obj)
                obj.location=to_blender(fixture['at'])
                lights.append(obj)
        camera=bpy.data.objects.new('Source view',bpy.data.cameras.new('Source view'))
        B.scene.collection.objects.link(camera)
        camera.location=to_blender(config['spawn'])
        camera.rotation_euler=(Vector(to_blender(config['lookAt']))-camera.location).to_track_quat('-Z','Y').to_euler()
        camera.data.lens=26
        s.camera=camera
        s.cycles.samples=24
        s.cycles.use_denoising=True
        s.render.filepath=str(directory/f'{config["id"]}-{key}.jpg')
        bpy.ops.render.render(write_still=True)
        dispose(lights+[camera])
    dispose(model)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--preview',type=Path)
    parser.add_argument('--no-bake',action='store_true')
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    configure_cycles()
    OUT.mkdir(parents=True,exist_ok=True)
    WORLDS.mkdir(parents=True,exist_ok=True)
    modules=shell()
    for name in modules:merge_module(B.scene.objects[name])
    export('kit')
    props();export('props')
    write(OUT/'catalog.json',catalog)
    env=json.loads(CONFIG.read_text())
    modes=env['modes']
    for cafe in (False,True):
        config=assembly(cafe)
        write(WORLDS/(config['id']+'.json'),config)
        if not args.no_bake:
            bake(config,modes)
        if args.preview:
            args.preview.mkdir(parents=True,exist_ok=True)
            preview(config,modes,env['sunDirection'],args.preview)


if __name__=='__main__':
    main()
