"""Fit the A8 coastal assets in Blender and export a compact instanced layer."""
import argparse
from collections import defaultdict
import json
import math
from pathlib import Path
import random
from statistics import median
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.kdtree import KDTree

sys.path.insert(0,str(Path(__file__).resolve().parent))
from coast import shore, surface_z, trail
from groundlight_a8 import bake_ground_visibility

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT/'web/assets'
OUT = ASSETS/'outdoors-a8'
VEG = ROOT/'art/inputs/coast/veg'
CONVERTED = ROOT/'web/conversion/a8-decoded'
BASIS = Matrix.Rotation(-math.pi/2,4,'X')
rng = random.Random(91728)


def stage_mesh(name,mesh):
    o = bpy.data.objects.new('A8 '+name,mesh)
    bpy.context.scene.collection.objects.link(o)
    return o


def reduce_mesh(o, target):
    if len(o.data.polygons) <= target:
        return o.data.copy()
    modifier = o.modifiers.new('A8 silhouette budget','DECIMATE')
    modifier.ratio = target/len(o.data.polygons)
    bpy.context.view_layer.update()
    result = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    o.modifiers.remove(modifier)
    return result


def import_mesh(path, label, selection=None, budget=None, center=True):
    existing = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    imported = set(bpy.data.objects)-existing
    meshes = sorted((o for o in imported if o.type=='MESH' and (not selection or o.name.startswith(selection))),
                    key=lambda o:o.name)
    if len(meshes)>1 and label.startswith('olive-'):
        bpy.ops.object.select_all(action='DESELECT')
        for part in meshes:
            part.select_set(True)
        bpy.context.view_layer.objects.active=meshes[0]
        bpy.ops.object.join()
        meshes=[bpy.context.view_layer.objects.active]
        imported = set(bpy.data.objects)-existing
    if len(meshes)!=1:
        raise ValueError((str(path),[o.name for o in meshes]))
    o, = meshes
    bpy.context.view_layer.update()
    mesh = reduce_mesh(o,budget) if budget else o.data.copy()
    mesh.transform(o.matrix_world)
    for o in imported:
        bpy.data.objects.remove(o,do_unlink=True)
    for mat in mesh.materials:
        mat.use_backface_culling = False
        principled = mat.node_tree.nodes.get('Principled BSDF')
        if principled.inputs['Alpha'].is_linked:
            mat.alpha_threshold = .42
        if label.startswith(('grass','low-shrub','olive-')):
            # The runtime botanical shader uses diffuse plus cutout.
            keep={'Base Color','Alpha'}
            for link in list(mat.node_tree.links):
                if (link.to_node==principled and link.to_socket.name not in keep) or link.to_node.type=='GROUP':
                    mat.node_tree.links.remove(link)
            for image in {link.from_node.image for link in mat.node_tree.links if link.from_node.type=='TEX_IMAGE'}:
                resolution=768 if label=='olive-near' and 'leaves' not in mat.name else 512
                if max(image.size)>resolution:
                    image.scale(resolution,resolution)
                    image.pack()
    if center:
        lo = Vector([min(v.co[i] for v in mesh.vertices) for i in range(3)])
        hi = Vector([max(v.co[i] for v in mesh.vertices) for i in range(3)])
        xy = ((lo.x+hi.x)*.5,(lo.y+hi.y)*.5)
        if label.startswith('olive-'):
            collar=[v.co for v in mesh.vertices if v.co.z<lo.z+.18]
            xy=tuple(median(v[i] for v in collar) for i in range(2))
        mesh.transform(Matrix.Translation((-xy[0],-xy[1],-lo.z)))
    return stage_mesh(label,mesh)


def night_compatible_dummy(name):
    # The runtime uses the already loaded glTF material, including its maps.
    key = 'A8 reuse '+name
    return bpy.data.materials.get(key) or bpy.data.materials.new(key)


def cleaned_tree(template, label):
    mesh = template.data.copy()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    leaves = next(i for i,m in enumerate(mesh.materials) if m.name.endswith('_leaves'))
    wood = {v for f in bm.faces if f.material_index!=leaves for v in f.verts}
    kd = KDTree(len(wood))
    for i,v in enumerate(wood):
        kd.insert(v.co,i)
    kd.balance()
    pending = {f for f in bm.faces if f.material_index==leaves}
    rejected = []
    while pending:
        seed = pending.pop()
        group = [seed]
        for face in group:
            for v in face.verts:
                for adjacent in v.link_faces:
                    if adjacent in pending:
                        pending.remove(adjacent)
                        group.append(adjacent)
        # Isolated fragments from collapsed leaf cards can sit well away
        # from supporting twigs. Keep full leaf clusters and trim the outliers.
        if len(group)<=5:
            nearest = min(kd.find(v.co)[2] for f in group for v in f.verts)
            if nearest>.16:
                rejected.extend(group)
    discarded = [tuple(round(v,6) for v in BASIS.to_3x3()@f.calc_center_median()) for f in rejected]
    bmesh.ops.delete(bm,geom=rejected,context='FACES')
    bm.to_mesh(mesh)
    bm.free()
    print(label,'removed detached small foliage faces:',len(rejected),flush=True)
    return stage_mesh(label,mesh),discarded


def cut_stems(template, label, center, radius=.37):
    mesh = template.data.copy()
    bm=bmesh.new()
    bm.from_mesh(mesh)
    faces = [f for f in bm.faces if (f.calc_center_median()-Vector((*center,0))).xy.length>radius]
    bmesh.ops.delete(bm,geom=faces,context='FACES')
    for v in bm.verts:
        # Stems converge inside the existing narrow vase opening.
        taper = max(.09,min(1.,(v.co.z-.065)*4.2))
        v.co.x=(v.co.x-center[0])*taper
        v.co.y=(v.co.y-center[1])*taper
    bm.to_mesh(mesh)
    bm.free()
    return stage_mesh(label,mesh)


def duplicate_scan(label, source, budget):
    template=next(o for o in bpy.context.scene.objects if o.type=='MESH' and o.name.startswith(source))
    o = stage_mesh(label,reduce_mesh(template,budget))
    # Existing runtime scans are normalized source meshes. Carry their shape
    # and UVs without making copies of the large texture maps.
    lo=Vector([min(v.co[i] for v in o.data.vertices) for i in range(3)])
    hi=Vector([max(v.co[i] for v in o.data.vertices) for i in range(3)])
    o.data.transform(Matrix.Translation((-(lo.x+hi.x)*.5,-(lo.y+hi.y)*.5,-lo.z)))
    return o,hi-lo


def ground(x,y):
    return float(surface_z(x,y))


def planting(placements, obstacles):
    def put(name,x,y,s,a=None,z=None):
        yaw = rng.uniform(-math.pi,math.pi) if a is None else a
        inset=.009 if name=='grass-mat' else .038
        add(placements,name,(x,y,ground(x,y)-inset if z is None else z),yaw,(s,s,s))

    def clear(x,y):
        if -13.3<x<.50 and -.46<y<7.85 or -8.4<x<-3.62 and -3.34<y<.2:
            return False
        if x>shore(y)-1.6 or trail(x,y)<.64:
            return False
        return not any(abs(x-px)<rx+.19 and abs(y-py)<ry+.19 for px,py,rx,ry in obstacles)

    # Hydrangeas sit above the splash zone under the landward porch.
    for x,y,s in [(-4.31,-3.48,.79),(-4.05,-3.89,.53),(-7.67,-3.55,.77),
                  (-7.90,-3.91,.51),(-3.50,-.91,.75),(-1.98,-.59,.63)]:
        put('hydrangea',x,y,s)
    for x,y,s in [(-3.9,-4.33,.78),(-3.55,-4.64,.58),(-7.80,-4.50,.76),
                  (-1.8,-6.25,.71),(-1.48,-6.60,.59),(-8.48,-3.84,.57)]:
        put('lavender',x,y,s)
    for x,y,s in [(-4.00,-3.18,.77),(-3.98,-4.11,.74),(-7.57,-3.82,.81),
                  (-1.53,-5.95,.74),(-.28,-7.39,.63),(.65,-7.80,.91),
                  (1.65,-9.77,.80),(-8.35,-4.53,.77),(1.1,1.0,.77)]:
        put('daisies',x,y,s)
    for x,y in [(-3.82,-2.8),(-2.30,-.48),(-7.93,-3.12),(.50,.50)]:
        put('daisies',x,y,.39,z=ground(x,y)+.268)

    # Drift the fine grasses between larger groupings. Leave the trail
    # shoulder, tide wash and steps clear, and keep the grass low in wind.
    for _ in range(660):
        x,y=rng.uniform(-17,10),rng.uniform(-25,30)
        if not clear(x,y):
            continue
        cover=.46+.27*math.sin(x*.67+y*.53)+.19*math.sin(y*.95-x*.49)
        if rng.random()<cover:
            for _ in range(rng.randint(2,5)):
                px,py=x+rng.uniform(-.42,.42),y+rng.uniform(-.46,.46)
                if clear(px,py):
                    put(rng.choice(('grass-a','grass-a','grass-b')),px,py,rng.uniform(.56,1.24))
    for _ in range(3400):
        x,y=rng.uniform(-15,16),rng.uniform(-24,30)
        coverage=.54+.26*math.cos(x*.81+y*.56)+.17*math.sin(y*.96-x*.39)
        if clear(x,y) and rng.random()<coverage:
            put('grass-mat',x,y,rng.uniform(1.34,2.46))
    for y0 in range(-25,29,3):
        for _ in range(5):
            y=y0+rng.uniform(-.9,.9)
            x=float(shore(y))-rng.uniform(2.45,6.5)
            if clear(x,y):
                put('grass-b',x,y,rng.uniform(.87,1.32))
    for cx,cy in [(-4.2,-3.44),(-4.0,-4.55),(-7.8,-3.68),(-8.25,-4.21)]:
        for _ in range(27):
            x,y=cx+rng.uniform(-.52,.52),cy+rng.uniform(-.48,.48)
            if clear(x,y):
                put(rng.choice(('grass-a','grass-b')),x,y,rng.uniform(.58,.88))

    for cx,cy in [(-10.1,-4.8),(-3.6,-9.5),(-.8,-13.4),(.8,6.9),(2.9,15.5),(-10.8,11.4)]:
        for _ in range(4):
            x,y=cx+rng.uniform(-.85,.85),cy+rng.uniform(-.8,.8)
            if clear(x,y):
                put('low-shrub',x,y,rng.uniform(.85,1.45))

    # Ivy surfaces follow the outside of the post, then the tops of the
    # adjacent joists. Ground foliage covers the rooted end.
    for x in (-8.00,-4.10):
        for k in range(4):
            s=.58+.03*k
            add(placements,'ivy',(x,-3.031,3.11+k*.58),0,(.23,s,s),pitch=math.pi/2)
        put('low-shrub',x,-3.0,.56)
    for x in (-8.03,-7.53,-6.98,-4.11,-4.61):
        add(placements,'ivy',(x,-2.94,5.512),rng.uniform(-.05,.05),(.59,.28,.65))
    for x in (-8.13,-4.026):
        for y in (-2.69,-2.16,-1.67):
            add(placements,'ivy',(x,y,5.604),0,(.20,.58,.65))

    for x,y,z in [(-2.89,3.93,3.35),(-5,-1.53,3.64)]:
        add(placements,'cut-white',(x-.006,y,z),.75,(.51,.51,.81))
        add(placements,'cut-blue',(x+.012,y-.005,z+.004),-1.4,(.44,.44,.38))
        add(placements,'cut-lavender',(x-.018,y+.001,z+.005),2.2,(.28,.28,.49))


def matrix(position,yaw,size,pitch=0,aligned=None):
    rotation=Quaternion((0,0,1),yaw)
    if aligned is not None:
        rotation=aligned@rotation
    return (Matrix.Translation(Vector(position))@rotation.to_matrix().to_4x4()
            @Matrix.Rotation(pitch,4,'X')@Matrix.Diagonal((*size,1)))


def add(placements,name,position,yaw,size,pitch=0,aligned=None):
    placements[name].append(matrix(position,yaw,size,pitch,aligned))


def rocky_shore(placements, obstacles, scans):
    first_scan=next(i for i,o in enumerate(obstacles) if abs(o[0]-4.02)<1e-5 and abs(o[1]+7.99)<1e-5)
    fitted=[]
    for i,(x,y,rx,ry) in enumerate(obstacles[:first_scan]):
        name='ledge' if i%5==0 else 'weathered'
        template,dims=scans[name]
        yaw=rng.uniform(-math.pi,math.pi)
        size=(2.22*rx/dims.x,2.22*ry/dims.y,max(.34,(rx+ry)*.62)/dims.z)
        tilt=Vector((0,0,1)).rotation_difference(Vector((
            max(-.22,min(.22,(ground(x-.19,y)-ground(x+.19,y))/.38)),
            max(-.22,min(.22,(ground(x,y-.19)-ground(x,y+.19))/.38)),1)).normalized())
        t=matrix((x,y,0),yaw,size,aligned=tilt)
        skirt=[t@v.co for v in template.data.vertices if v.co.z<dims.z*.15]
        z=median(ground(q.x,q.y)-q.z for q in skirt)-min(.19,.09+(rx+ry)*.051)
        t.translation.z=z
        placements[name].append(t)
        center_height=ground(x,y)+.16
        collar=[q for v in template.data.vertices if (q:=t@v.co).z>center_height]
        if collar:
            width=np.quantile([abs(q.x-x) for q in collar],.88)
            length=np.quantile([abs(q.y-y) for q in collar],.88)
            fitted.append([x,y,float(np.clip(width,rx*.72,rx*1.06)),float(np.clip(length,ry*.72,ry*1.06))])
    return fitted+obstacles[first_scan:]


def encoded_transform(m):
    transformed=BASIS@m@BASIS.inverted()
    return [round(transformed[r][c],6) for c in range(4) for r in range(4)]


def olive_grove():
    # Seat the new trunks at the old measured collar/collision centers.
    sites=[('Coastal trees | island_tree_02',-11.20,-3.23,.88,.25),
           ('Coastal trees | island_tree_02.001',-1.23,-14.72,.74,-1.38)]
    return {label:matrix((x,y,ground(x,y)-.13),yaw,(s,s,s)) for label,x,y,s,yaw in sites}


def small_prop_fits():
    base=Vector((-.197,5.26,3.418))
    # The jar's narrower foot stays inside the 187 mm oak liner; the rim
    # clears the sash. The dish and its small contents move together.
    jar=Matrix.Translation(base+Vector((-.049,0,0)))@Matrix.Scale(.83,4)@Matrix.Translation(-base)
    dish=Matrix.Translation((0,.18,0))
    return {'Furniture | sea sill objects · Celadon':jar,
            'Furniture | living table tray · Celadon':dish,
            'Furniture | living table tray · Brushed glass':dish}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--preview',type=Path)
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    scene=bpy.context.scene
    original=list(scene.objects)
    survey=json.loads((ASSETS/'survey.json').read_text())
    terrain_obstacles=survey['obstacles']
    templates={}
    for name,slug in [('daisies','wildflower-patch'),('lavender','lavender-clump'),('hydrangea','blue-hydrangea'),('ivy','creeping-ivy')]:
        templates[name]=import_mesh(CONVERTED/(slug+'.glb'),name,center=name!='ivy')
    for name,slug,node,budget in [('grass-a','grass_medium_02','grass_medium_02_a',510),
                                  ('grass-b','grass_medium_02','grass_medium_02_c',730),
                                  ('grass-mat','grass_medium_01','grass_medium_01_tiny_a',79),
                                  ('low-shrub','searsia_lucida','searsia_lucida_f',1800)]:
        templates[name]=import_mesh(next((VEG/slug).glob('*.gltf')),name,node,budget)
    for name,slug in [('olive-near','olive-tree'),('olive-mid','olive-tree-lod1')]:
        templates[name]=import_mesh(CONVERTED/(slug+'.glb'),name)
    templates['cut-white']=cut_stems(templates['daisies'],'cut-white',(.065,.06),.31)
    templates['cut-blue']=cut_stems(templates['hydrangea'],'cut-blue',(-.12,0),.37)
    templates['cut-lavender']=cut_stems(templates['lavender'],'cut-lavender',(0,0),.31)
    scans={'ledge':duplicate_scan('ledge','Rock garden | scan limestone ledge',1800),
           'weathered':duplicate_scan('weathered','Rock garden | scan weathered boulder',1500)}
    for name,(o,_) in scans.items():
        templates[name]=o
    stepping=next(o for o in original if o.name.startswith('Land | winding stone steps'))
    steps=stage_mesh('steps',stepping.data.copy())
    bevel=steps.modifiers.new('Weathered step edges','BEVEL')
    bevel.width=.021
    bevel.segments=3
    bevel.affect='EDGES'
    bevel.limit_method='ANGLE'
    templates['steps']=steps
    olives=olive_grove()
    forest={}
    trees={}
    for original_tree in original:
        if original_tree.get('range_variant')!='near' or original_tree.name in olives:
            continue
        label=original_tree.name
        forest[label],trees[label]=cleaned_tree(original_tree,label)

    placements=defaultdict(list)
    planting(placements,terrain_obstacles)
    obstacles=rocky_shore(placements,terrain_obstacles,scans)
    placements['steps'].append(Matrix.Identity(4))
    props=small_prop_fits()

    # Export shared geometry/materials once. Keep ready-to-edit originals
    # and placement matrices reproducible from this staging script.
    old_materials={}
    for key in ('ledge','weathered','steps'):
        mesh=templates[key].data
        old_materials[key]=list(mesh.materials)
        for i,m in enumerate(old_materials[key]):
            mesh.materials[i]=night_compatible_dummy(m.name)
    bpy.ops.object.select_all(action='DESELECT')
    for o in templates.values():
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/'plants.glb'),export_format='GLB',use_selection=True,
        export_apply=True,export_vertex_color='ACTIVE',export_extras=False,export_cameras=False,
        export_lights=False,export_image_format='AUTO',export_all_vertex_colors=False)

    (OUT/'layer.json').write_text(json.dumps({
        'purpose':'Shared editable Blender prototypes and world placement matrices, Three.js y-up',
        'instances':{k:[encoded_transform(m) for m in v] for k,v in placements.items()},
        'trees':trees,
        'oliveReplacements':{k:encoded_transform(v) for k,v in olives.items()},
        'propFits':{k:encoded_transform(v) for k,v in props.items()},
        'obstacles':[[round(v,5) for v in item] for item in obstacles],
    },separators=(',',':'))+'\n')
    print('A8 instance counts',[(k,len(v)) for k,v in placements.items()],flush=True)
    bake_ground_visibility(original,templates,placements,olives,forest,OUT)

    if args.preview:
        from render_a3 import configure, daylight, locked_camera
        args.preview.mkdir(parents=True,exist_ok=True)
        for obj in original:
            if obj.name in props:
                obj.matrix_world=props[obj.name]@obj.matrix_world
            if obj.name in olives or obj.name.startswith(('Hydrangeas |','Furniture | cut flowers','Meadow |','Garden | ribbon','Roses |','Rock garden | tide ','Headland | tidal ledges','Land | winding stone steps')) or obj.name in {'Garden pots · Petal','Garden pots · Meadow'}:
                obj.hide_render=True
        for transform in olives.values():
            item=stage_mesh('placement olive',templates['olive-near'].data)
            item.matrix_world=transform
        for k,items in placements.items():
            mesh=templates[k].data
            if k in old_materials:
                for i,m in enumerate(old_materials[k]):
                    mesh.materials[i]=m
            for m in items:
                item=stage_mesh('placement '+k,mesh)
                item.matrix_world=m
        for obj in [*templates.values(),*forest.values()]:
            obj.hide_render=True
        configure(scene)
        daylight(scene)
        scene.cycles.samples=14
        scene.render.resolution_percentage=40
        for camera in ('15_garden_close','18_bouquet_close'):
            locked_camera(scene,camera)
            scene.render.filepath=str(args.preview/(camera+'.jpg'))
            bpy.ops.render.render(write_still=True)


if __name__=='__main__':
    main()
