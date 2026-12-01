"""Bake transferable six-normal light transport from the published TE01 GLBs."""
import argparse
from hashlib import sha256
from itertools import product
import json
import math
import re
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0,str(Path(__file__).resolve().parent))
from bake_a4 import receivers, measure
from stage_te01 import color

ROOT=Path(__file__).resolve().parents[2]/'web'
OUT=ROOT/'assets/te02'
ENV=json.loads((ROOT/'engine/environment-presets.json').read_text())
DEFS=json.loads((ROOT/'worlds/transport.json').read_text())
PACKS=[ROOT/'assets/te01'/f'{name}.glb' for name in ('kit','props')]
AXIS_ORDER=(0,1,4,5,3,2)  # A4 Blender axes -> web +X,-X,+Y,-Y,+Z,-Z.
WORLD_IDS={'lab':'rendering_lab_01','cafe':'coastal_cafe_01'}
GEOMETRIC_STATES={}
WET_MAP={}
ASSET_GROUPS={}


def web(v): return (v[0],-v[2],v[1])


def plans():
    for identifier,transport in DEFS.items():
        world=json.loads((ROOT/'worlds'/f'{identifier}.json').read_text())
        for key,layout in transport['layouts'].items():
            items=list(world['instances'])
            for edit in layout.get('replace',[]):
                index,= [i for i,x in enumerate(items) if x['at']==edit['at'] and x['asset']==edit['from']]
                items[index]=dict(items[index],asset=edit['to'])
            transform=layout.get('transform',world['root'] if key=='default' else world.get('variants',{}).get(key))
            if transform is None: raise RuntimeError('Layout transform missing: '+key)
            fixed=[i for i in items if i.get('purpose') in ('architecture','canopy','terrain') or i.get('id') in transport['fixed']]
            yield identifier,key,layout['file'],world,items,fixed,transform,transport


def categories(o):
    return [m.get('materialClass',o.get('materialClass','opaque')) for m in o.data.materials if m]


def glass_for_transport(material):
    if material in GEOMETRIC_STATES:return GEOMETRIC_STATES[material]
    m=material.copy()
    m.name+=' · thin direct transport'
    nodes=m.node_tree.nodes
    links=m.node_tree.links
    output=next(n for n in nodes if n.type=='OUTPUT_MATERIAL')
    source=output.inputs['Surface'].links[0].from_socket
    path=nodes.new('ShaderNodeLightPath')
    mix=nodes.new('ShaderNodeMixShader')
    links.new(path.outputs['Is Shadow Ray'],mix.inputs[0])
    links.new(source,mix.inputs[1])
    links.new(nodes.new('ShaderNodeBsdfTransparent').outputs[0],mix.inputs[2])
    links.new(mix.outputs[0],output.inputs['Surface'])
    GEOMETRIC_STATES[material]=m
    return m


def preset_uv(material,scale):
    key=(material,*scale)
    if key in WET_MAP:return WET_MAP[key]
    result=material.copy()
    nt=result.node_tree
    uv=nt.nodes.new('ShaderNodeTexCoord')
    mul=nt.nodes.new('ShaderNodeVectorMath');mul.operation='MULTIPLY'
    mul.inputs[1].default_value=(*scale,1)
    nt.links.new(uv.outputs['UV'],mul.inputs[0])
    for tex in nt.nodes:
        if tex.type=='TEX_IMAGE' and not tex.inputs['Vector'].is_linked:
            nt.links.new(mul.outputs[0],tex.inputs['Vector'])
    WET_MAP[key]=result
    return result


def setup_geometry(collection):
    for file in PACKS:
        before=set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(file))
        imported=set(bpy.data.objects)-before
        for o in imported:
            if 'assetId' in o: ASSET_GROUPS[o['assetId']]=o
            for c in list(o.users_collection):c.objects.unlink(o)
            collection.objects.link(o)


def root_matrix(transform):
    scale=transform.get('scale',1)
    return Matrix.Translation(web(transform['at'])) @ Matrix.Rotation(transform['yaw'],4,'Z') @ Matrix.Scale(scale,4)


def mount(s,items,transform):
    root=bpy.data.objects.new('Transport assembly',None);s.collection.objects.link(root)
    root.matrix_world=root_matrix(transform)
    result=[root]
    for i in items:
        source=ASSET_GROUPS[i['asset']]
        pivot=bpy.data.objects.new(i['asset']+' instance',None)
        s.collection.objects.link(pivot);pivot.parent=root
        pivot.location=web(i['at']);pivot.rotation_euler.z=i.get('yaw',0)
        scale=i.get('scale',1)
        pivot.scale=(scale,)*3 if isinstance(scale,(float,int)) else (scale[0],scale[2],scale[1])
        copies={source:pivot};result.append(pivot)
        for old in source.children_recursive:
            obj=old.copy();s.collection.objects.link(obj)
            obj.parent=copies[old.parent]
            copies[old]=obj;result.append(obj)
            if obj.type!='MESH':continue
            for j,(slot,kind) in enumerate(zip(obj.material_slots,categories(old))):
                source_material=slot.material
                if kind=='glass':
                    slot.link='OBJECT';slot.material=glass_for_transport(source_material)
                elif 'uvRepeat' in i:
                    slot.link='OBJECT';slot.material=preset_uv(source_material,i['uvRepeat'])
    bpy.context.view_layer.update()
    return result


def dispose(items):
    for o in reversed(items):bpy.data.objects.remove(o,do_unlink=True)


def set_sky(scene,mode=None,visible=False):
    scene.world=scene.world or bpy.data.worlds.new('TE02 sky')
    scene.world.use_nodes=True
    nt=scene.world.node_tree
    nt.nodes.clear()
    output=nt.nodes.new('ShaderNodeOutputWorld')
    out=nt.nodes.new('ShaderNodeBackground')
    if mode is None:
        out.inputs['Strength'].default_value=0
        nt.links.new(out.outputs[0],output.inputs[0]);return
    sky=nt.nodes.new('ShaderNodeTexEnvironment')
    sky.image=bpy.data.images.load(str(ROOT/'assets/coast-a7'/mode['sky']),check_existing=True)
    photo=nt.nodes.new('ShaderNodeVectorMath');photo.operation='SCALE'
    photo.inputs['Scale'].default_value=mode['environment']
    nt.links.new(sky.outputs['Color'],photo.inputs[0])
    geom=nt.nodes.new('ShaderNodeNewGeometry')
    split=nt.nodes.new('ShaderNodeSeparateXYZ')
    nt.links.new(geom.outputs['Incoming'],split.inputs[0])
    ramp=nt.nodes.new('ShaderNodeMapRange')
    ramp.inputs['From Min'].default_value=-.28;ramp.inputs['From Max'].default_value=.28
    ramp.inputs['To Min'].default_value=0;ramp.inputs['To Max'].default_value=1
    nt.links.new(split.outputs['Z'],ramp.inputs[0])
    hemi=nt.nodes.new('ShaderNodeMixRGB')
    nt.links.new(ramp.outputs[0],hemi.inputs[0])
    gain=mode['hemisphere']/math.pi
    for index,key in ((1,'skyColor'),(2,'groundColor')):
        hemi.inputs[index].default_value=(*(gain*v for v in color(mode[key])),1)
    combine=nt.nodes.new('ShaderNodeVectorMath');combine.operation='ADD'
    nt.links.new(photo.outputs[0],combine.inputs[0]);nt.links.new(hemi.outputs[0],combine.inputs[1])
    nt.links.new(combine.outputs[0],out.inputs['Color'])
    if visible:
        view=nt.nodes.new('ShaderNodeBackground');view.inputs['Strength'].default_value=mode['skyDisplay']
        nt.links.new(sky.outputs['Color'],view.inputs['Color'])
        path=nt.nodes.new('ShaderNodeLightPath')
        mix=nt.nodes.new('ShaderNodeMixShader')
        nt.links.new(path.outputs['Is Camera Ray'],mix.inputs[0]);nt.links.new(out.outputs[0],mix.inputs[1]);nt.links.new(view.outputs[0],mix.inputs[2])
        nt.links.new(mix.outputs[0],output.inputs[0])
    else:nt.links.new(out.outputs[0],output.inputs[0])


def lighting(s,world,transform,sun=0,suncolor=(1,1,1),fixture=0):
    lights=[]
    if sun:
        data=bpy.data.lights.new('World sun','SUN');data.energy=sun;data.color=suncolor
        data.angle=.00918
        o=bpy.data.objects.new(data.name,data);s.collection.objects.link(o)
        o.rotation_euler=(-Vector(web(ENV['sunDirection']))).to_track_quat('-Z','Y').to_euler()
        lights.append(o)
    matrix=root_matrix(transform)
    scale=transform.get('scale',1)
    for spec in world['fixtures'] if fixture else ():
        if spec['type']!='spot':raise ValueError(spec['type'])
        data=bpy.data.lights.new(spec['id'],'SPOT')
        data.energy=4*math.pi*spec['intensity']*scale*scale*fixture
        data.color=color(spec['color']);data.spot_size=2*spec['angle']
        data.spot_blend=.49;data.shadow_soft_size=.015*scale
        o=bpy.data.objects.new(data.name,data);s.collection.objects.link(o)
        o.location=matrix@Vector(web(spec['at']))
        o.rotation_euler=(matrix@Vector(web(spec['target']))-o.location).to_track_quat('-Z','Y').to_euler()
        lights.append(o)
    return lights


def bvh(s,model):
    deps=bpy.context.evaluated_depsgraph_get()
    vertices=[];polygons=[]
    for o in model:
        if o.type!='MESH' or 'glass' in categories(o):continue
        evaluated=o.evaluated_get(deps)
        mesh=evaluated.to_mesh()
        a=len(vertices)
        vertices.extend(o.matrix_world@v.co for v in mesh.vertices)
        polygons.extend(tuple(a+i for i in p.vertices) for p in mesh.polygons)
        evaluated.to_mesh_clear()
    return BVHTree.FromPolygons(vertices,polygons)


def lattice(s,model,world,transform,transport):
    nx,ny,nz=transport['grid']
    lo=transport['sampleMin'];hi=transport['sampleMax']
    roof,slope=transport['roof']
    matrix=root_matrix(transform)
    # Place receivers in building space, with their faces rotated with the building.
    tree=bvh(s,model)
    points=[];indices=[]
    for k,j,i in product(range(nz),range(ny),range(nx)):
        p=tuple(lo[a]+(hi[a]-lo[a])*b/(c-1) for a,(b,c) in enumerate(zip((i,j,k),(nx,ny,nz))))
        if p[1]>roof-slope*abs(p[2])-.08:continue
        loc=matrix@Vector(web(p))
        near=tree.find_nearest(loc,.062)
        if near[0] is not None:continue
        points.append(Vector(web(p)));indices.append((k,j,i))
    probes,image,cells=receivers(points)
    probes.matrix_world=matrix
    return lo,hi,points,indices,probes,image,cells


def pass_values(scene,image,cells,*,indirect):
    return measure(scene,image,cells,indirect=indirect,min_peak=.00005)


def calibrate(scene):
    """Use an unobstructed axial receiver to check pre-BRDF transport units."""
    scene.cycles.samples=96
    receiver,image,tiles=receivers([Vector((0,0,0))])
    set_sky(scene)
    for kind,energy,expected in [('SUN',3.,3./math.pi),('SPOT',4*math.pi*25.,25./(4*math.pi))]:
        data=bpy.data.lights.new(kind,kind)
        data.energy=energy
        lamp=bpy.data.objects.new(kind,data);scene.collection.objects.link(lamp)
        lamp.location.z=2.027
        if kind=='SPOT':
            data.spot_size=1.90
            data.spot_blend=.49
            data.shadow_soft_size=.02
        actual=float(measure(scene,image,tiles,indirect=False,min_peak=.01)[4,0])
        print(f'{kind}: measured {actual:.6f}, target {expected:.6f}',flush=True)
        if not math.isclose(actual,expected,rel_tol=.01):
            raise RuntimeError('Axial calibration differs from the Lambert reference')
        dispose([lamp])
    dispose([receiver])


def bake(s,entry,samples,out=OUT):
    identifier,key,file,world,items,fixed,transform,transport=entry
    model=mount(s,fixed,transform)
    lo,hi,points,indices,obj,img,tiles=lattice(s,model,world,transform,transport)
    nx,ny,nz=transport['grid']
    s.cycles.samples=samples
    s.cycles.use_denoising=False
    pack=np.zeros((5,6,nz,ny,nx,4),dtype='<f2')
    def pack_values(channel,linear):
        faces=linear.reshape(len(points),6,3)[:,AXIS_ORDER,:]
        for idx,(k,j,i) in enumerate(indices):
            pack[channel,:,k,j,i,:3]=faces[idx].clip(0,None)
            pack[channel,:,k,j,i,3]=1.
        print(file,channel,'white-Lambert mean and max',float(faces.mean()),float(faces.max()),flush=True)
    for m,(key_mode,mode) in enumerate(ENV['modes'].items()):
        set_sky(s,mode)
        diffuse=pass_values(s,img,tiles,indirect=False)
        pack_values(m,diffuse+pass_values(s,img,tiles,indirect=True))
    set_sky(s)
    lights=lighting(s,world,transform,sun=1)
    pack_values(3,pass_values(s,img,tiles,indirect=True));dispose(lights)
    lights=lighting(s,world,transform,fixture=1)
    pack_values(4,pass_values(s,img,tiles,indirect=True));dispose(lights)
    path=out/f'{file}.rgba16f'
    pack.tofile(path)
    index={'version':2,'encoding':'white-lambert-linear-srgb-rgba16f-le',
           'grid':[nx,ny,nz],'min':lo,'max':hi,'roof':transport['roof'],'validProbes':len(points),
           'components':['day','overcast','night','sun','fixtures'],'file':path.name,
           'portalHeight':transport['portalHeight'],
           'transform':transform,'fixed':fixed,'region':world['region'],'fixtures':world['fixtures'],'sunDirection':ENV['sunDirection'],
           'environment':ENV['modes'],'assetsSHA256':{p.name:sha256(p.read_bytes()).hexdigest() for p in PACKS},
           'skiesSHA256':{name:sha256((ROOT/'assets/coast-a7'/name).read_bytes()).hexdigest()
                          for name in {m['sky'] for m in ENV['modes'].values()}},
           'samples':samples,'transport':'sky including direct sky; white unit sun indirect; static group indirect; thin clear shadows'}
    (out/f'{file}.json').write_text(json.dumps(index,ensure_ascii=False,indent=2)+'\n')
    dispose([obj]);dispose(model)


def reference_materials(objects,mode):
    for o in objects:
        if o.type!='MESH':continue
        for slot,kind in zip(o.material_slots,categories(o)):
            if kind!='emissive':continue
            # The published opal cover surrounds the analytic light origin.
            # Match the runtime emitter shadow policy and keep its visible bulb.
            o.visible_shadow=False
            o.visible_diffuse=False
            source=slot.material
            slot.link='OBJECT'
            m=source.copy()
            slot.material=m
            bs=m.node_tree.nodes.get('Principled BSDF')
            bs.inputs['Emission Color'].default_value=(*color('#ffdcb4'),1)
            bs.inputs['Emission Strength'].default_value=mode['fixture']*.63


def add_reference_shapes(transform,lab):
    matrix=root_matrix(transform)
    result=[]
    if lab:
        shapes=json.loads((OUT/'lab-rig.json').read_text())
        shapes+= [
          dict(id='Neutral base',shape='box',at=[.95,.065,3.38],size=[.85,.13,.51],color='#747875',roughness=.82,metalness=0),
          dict(id='Diffuse sphere',shape='sphere',at=[.75,.28,3.38],radius=.15,color='#818181',roughness=.63,metalness=0),
          dict(id='Metal sphere',shape='sphere',at=[1.15,.28,3.38],radius=.15,color='#bcbcbc',roughness=.23,metalness=.93),
        ]
    else: shapes=[]
    shapes+=[dict(id='Coastal water plane',shape='box',at=[0,-.29,-110],size=[310,.02,210],color='#246c79',roughness=.28,metalness=.32)]
    for item in shapes:
        if item['shape']=='box':
            bpy.ops.mesh.primitive_cube_add(size=1)
            bpy.context.object.scale=(item['size'][0],item['size'][2],item['size'][1])
        else:
            bpy.ops.mesh.primitive_uv_sphere_add(segments=32,ring_count=24,radius=item['radius'])
            bpy.ops.object.shade_smooth()
        o=bpy.context.object
        o.name=item['id']
        o.location=web(item['at'])
        o.matrix_world=matrix@Matrix.Translation(web(item['at']))@Matrix.Diagonal((*o.scale,1))
        m=bpy.data.materials.new(item['id']);m.use_nodes=True
        bs=m.node_tree.nodes.get('Principled BSDF')
        bs.inputs['Base Color'].default_value=(*color(item['color']),1)
        bs.inputs['Roughness'].default_value=item['roughness']
        bs.inputs['Metallic'].default_value=item['metalness']
        o.data.materials.append(m)
        result.append(o)
    return result


def component_view(scene,component):
    if component not in ('direct','indirect'): return
    scene.render.compositor_device='CPU'
    scene.render.compositor_denoise_device='CPU'
    layer=scene.view_layers[0]
    for channel in ('diffuse','glossy'):
        for pass_name in ('direct','indirect','color'):
            setattr(layer,f'use_pass_{channel}_{pass_name}',True)
    graph=bpy.data.node_groups.new('TE02 physical component','CompositorNodeTree')
    scene.compositing_node_group=graph
    graph.interface.new_socket(name='Image',in_out='OUTPUT',socket_type='NodeSocketColor')
    ret=graph.nodes.new('NodeGroupOutput')
    passes=graph.nodes.new('CompositorNodeRLayers')
    passes.scene=scene
    passes.layer=layer.name
    add=graph.nodes.new('ShaderNodeMixRGB');add.blend_type='ADD';add.inputs[0].default_value=1
    for index,channel in enumerate(('Diffuse','Glossy'),1):
        mult=graph.nodes.new('ShaderNodeMixRGB');mult.blend_type='MULTIPLY';mult.inputs[0].default_value=1
        graph.links.new(passes.outputs[f'{channel} {component.title()}'],mult.inputs[1])
        graph.links.new(passes.outputs[f'{channel} Color'],mult.inputs[2])
        graph.links.new(mult.outputs[0],add.inputs[index])
    graph.links.new(add.outputs[0],ret.inputs[0])


def reference(s,entry,view,dest,linear=False):
    identifier,key,file,world,items,fixed,transform,transport=entry
    mode=ENV['modes'][view['weather']]
    if world.get('stations'):
        station=world['stations'][0]
        offsets=((-0.31,0,.34),(.34,.008,.07),(.66,-.11,.22),(-.26,.456,.31))
        ops={name:(i,off) for i,(name,off) in enumerate(zip(('chair','pot','rock','linen'),offsets))}
        items=[dict(d,at=[a+b for a,b in zip(station,ops[d['id']][1])],yaw=2.4 if d['id']=='chair' else .41*ops[d['id']][0])
               if d.get('id') in ops else d for d in items]
    model=mount(s,items,transform)
    model+=add_reference_shapes(transform, bool(world.get('stations')))
    reference_materials(model,mode)
    set_sky(s,mode,visible=True)
    lights=lighting(s,world,transform,sun=mode['sun'],suncolor=color(mode['sunColor']),fixture=mode['fixture'])
    camera=bpy.data.objects.new('TE02 locked reference',bpy.data.cameras.new('TE02 locked reference'))
    s.collection.objects.link(camera);s.camera=camera
    matrix=root_matrix(transform)
    camera.location=matrix@Vector(web(view['at']))
    camera.rotation_euler=(matrix@Vector(web(view['look']))-camera.location).to_track_quat('-Z','Y').to_euler()
    camera.data.sensor_fit='VERTICAL';camera.data.angle_y=math.radians(58)
    s.render.resolution_x=960;s.render.resolution_y=540;s.render.resolution_percentage=100
    s.cycles.samples=24;s.cycles.use_denoising=True
    s.view_settings.view_transform='AgX';s.view_settings.exposure=0
    if linear:
        s.render.image_settings.file_format='OPEN_EXR'
        s.render.image_settings.color_depth='32'
        s.render.image_settings.exr_codec='ZIP'
        s.render.filepath=str(dest/f"cycles-{view['id']}.exr")
    else:
        s.render.image_settings.file_format='JPEG';s.render.image_settings.quality=90
        s.render.filepath=str(dest/f"cycles-{view['id']}.jpg")
    component_view(s,view.get('mode'))
    bpy.ops.render.render(write_still=True)
    s.compositing_node_group=None
    dispose([camera,*lights]);dispose(model)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--only',nargs='*')
    parser.add_argument('--samples',type=int,default=96)
    parser.add_argument('--output',type=Path,default=OUT)
    parser.add_argument('--validate-only',action='store_true')
    parser.add_argument('--references',type=Path)
    parser.add_argument('--linear-references',action='store_true')
    parser.add_argument('--views',nargs='*')
    parser.add_argument('--skip-bake',action='store_true')
    parser.add_argument('--calibrate',action='store_true')
    options=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s=bpy.context.scene
    s.render.engine='CYCLES';s.cycles.diffuse_bounces=5
    s.cycles.transmission_bounces=6
    if options.calibrate:
        calibrate(s)
        return
    archive=bpy.data.collections.new('Detached source GLBs')
    setup_geometry(archive)
    entries=list(plans())
    available = {entry[2] for entry in entries}
    selected = set(options.only) if options.only is not None else available
    if not selected or not selected <= available:
        raise ValueError('Unknown or empty transport layout: ' + ', '.join(sorted(selected - available)))
    for _,key,file,world,instances,_,transform,layout in entries:
        if file not in selected:
            continue
        if not re.fullmatch('[a-z0-9-]+',file):
            raise ValueError('Invalid pack name: ' + file)
        if len(layout['grid']) != 3 or any(type(v) is not int or v < 2 or v > 64 for v in layout['grid']):
            raise ValueError('Invalid grid dimensions: ' + file)
        if len(transform['at']) != 3 or not all(math.isfinite(v) for v in (*transform['at'],transform['yaw'],transform.get('scale',1))) or transform.get('scale',1) <= 0:
            raise ValueError('Invalid building transform: ' + file)
        ids = [fixture['id'] for fixture in world['fixtures']]
        if len(ids) != len(set(ids)):
            raise ValueError('Duplicate fixture ID: ' + file)
        for fixture in world['fixtures']:
            if fixture['type'] != 'spot' or not 0 < fixture['angle'] < math.pi/2 or fixture['intensity'] < 0 or fixture['at']==fixture['target']:
                raise ValueError('Invalid fixture ' + fixture['id'] + ': ' + file)
        for i in instances:
            if i['asset'] not in ASSET_GROUPS:
                raise ValueError('Unknown asset ' + i['asset'] + ': ' + file)
        print('Validated layout',file,'with',len(instances),'instances and',len(ids),'fixtures',flush=True)
    if options.validate_only:
        return
    options.output.mkdir(parents=True,exist_ok=True)
    for entry in entries:
        if not options.skip_bake and entry[2] in selected:
            bake(s,entry,options.samples,options.output)
    if options.references:
        options.references.mkdir(parents=True,exist_ok=True)
        for view in json.loads((OUT/'views.json').read_text()):
            if options.views is not None and view['id'] not in options.views:continue
            entry=next(e for e in entries if e[:2]==(WORLD_IDS[view['world']],view.get('layout','default')))
            reference(s,entry,view,options.references,options.linear_references)


if __name__=='__main__':main()
