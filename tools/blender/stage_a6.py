"""Stage A6 textiles in the actual A5 house and bake small glass reflections."""
import argparse
import json
import math
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bake_a4 import bake_reflections
from bake_a41 import add_west_apertures, night_stage
from bake_a5 import storm_apertures
from plan import elevations, floor
from prepare_pilots import welded_components
from render_a3 import ROOT, locked_camera
from stage_a5 import ASSETS, COLLECTION, EDITABLE

OUT = ASSETS/'windows-a6'
PROBES = {
    'main': {'position': (-3.35, 3.72, 4.34), 'box': [[-12.72,2.68,-7.22],[-.12,6.62,-.12]]},
    'bedroom': {'position': (-10.93, 4.38, 4.05), 'box': [[-12.72,2.68,-7.22],[-9.20,5.43,-2.25]]},
}
PILLOWS = 'A5 | bed | pillows'
TOWEL = 'Cabinet | kitchen work wall · Channel quilt'


def compose(scene):
    info = json.loads((ASSETS/'a5-interior.json').read_text())
    removed = set(info['removeNodes'])
    original = {o.name:o for o in scene.objects if o.type=='MESH'}
    for name in removed:
        obj = original.pop(name)
        for collection in list(obj.users_collection):
            if collection.library is None:
                collection.objects.unlink(obj)
    with bpy.data.libraries.load(str(EDITABLE), link=True) as (source, target):
        target.collections = [COLLECTION]
    scene.collection.children.link(target.collections[0])
    bpy.context.view_layer.update()
    original.update((o.name,o) for o in target.collections[0].objects)
    return original


def sheet(collection, name, material, nx, ny, sample, uv):
    vertices = [sample(i/nx,j/ny) for j in range(ny+1) for i in range(nx+1)]
    rows = nx+1
    faces = [(j*rows+i,j*rows+i+1,(j+1)*rows+i+1,(j+1)*rows+i)
             for j in range(ny) for i in range(nx)]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    layer = mesh.uv_layers.new()
    for polygon in mesh.polygons:
        polygon.use_smooth = True
        for loop in polygon.loop_indices:
            v = mesh.loops[loop].vertex_index
            layer.data[loop].uv = uv((v%rows)/nx, (v//rows)/ny)
    mesh.materials.append(material)
    mesh.update()
    obj = bpy.data.objects.new(name,mesh)
    collection.objects.link(obj)
    return obj


def main_windows():
    result = []
    labels = {
        'Porch elevation': ['front-alcove','front-living'],
        'Sea elevation': ['sea'],
        'Kitchen elevation': ['bedroom-north','kitchen'],
        'Garden elevation': ['bedroom-west'],
    }
    for label,(x,y),axis,_,openings,out in elevations:
        ids = iter(labels[label])
        for lo,hi,bottom,top,door in openings:
            if door:
                continue
            window_id = next(ids)
            panes = []
            mid = (lo+hi)/2
            for a,b in ((lo+.073,mid-.032),(mid+.032,hi-.073)):
                for lower,upper in ((bottom+.055,top-.552),(top-.49,top-.055)):
                    center = (a+b)/2
                    panes.append({'center':[x+axis[0]*center+out[0]*.008,
                        floor+(lower+upper)/2,-(y+axis[1]*center+out[1]*.008)],
                        'size':[b-a,upper-lower]})
            result.append(dict(id=window_id,label=label,base=(x,y),axis=axis,out=out,
                range=(lo,hi,bottom,top),normal=[out[0],0,-out[1]],closed=True,
                room='bedroom' if window_id.startswith('bedroom-') else 'main',panes=panes))
    return result


def curtains(collection, windows, original, patches):
    displaced = set()
    for n,w in enumerate(windows):
        if w['id']=='sea':
            continue
        lo,hi,bottom,top=w['range']
        x,y=w['base']
        ax,ay=w['axis']
        ox,oy=w['out']
        linen = 'Linen' if w['id'] in ('front-alcove','bedroom-west') else 'Linen lining'
        old = 'Curtains | '+w['label']+' · '+linen
        material = original[old].data.materials[0]
        displaced.add(old)
        edge = 'Curtains | '+w['label']+' · Cushion piping'
        if edge in original:
            displaced.add(edge)
        small = linen=='Linen'
        for k,(jamb,sign) in enumerate(((lo,1),(hi,-1))):
            phase=.53+n*.93+k*1.25
            def contour(u,v):
                t=1-v
                # Irregular soft folds, gathered high and a little fuller at
                # the hem. Keep the rod and its original fixings in place.
                nominal = .29 if small else (.27 if w['id'] in ('kitchen','bedroom-north') else .34)
                span=nominal + (.20 if small else .16)*t*t + .035*math.sin(math.pi*t)
                pull=(-.14 if small else -.207) + (.065 if w['id']=='kitchen' else .13)*t*t
                across=jamb+sign*(u*span+pull+.025*math.sin(math.pi*t)*math.sin(phase+3*u))
                freq=(5.3+.2*k)*math.pi*u + .35*math.sin(math.pi*u+phase)
                fold=(.024+.010*t)*math.sin(freq+.22*t+.16*phase)+.009*math.sin(9.7*math.pi*u+phase)
                push=(.31 if small else .323)+.035*t+.018*math.sin(math.pi*t)+fold
                low=floor+bottom+(.10 if small else .054)
                high=floor+top+(.189 if small else .168)
                hem=(.012*math.sin(2.6*math.pi*u+phase)+.005*math.sin(7*math.pi*u))*(t**5)
                return (x+ax*across-ox*push,y+ay*across-oy*push,low+(high-low)*v+hem)
            name=f'A6 | cotton {w["id"]} {k+1}'
            sheet(collection,name,material,22,30,contour,lambda u,v:(u*1.15,v*2.38))
            patches[name]={'materialFrom':old,'kind':'cotton'}
    return displaced


def pillow_patch(collection, original, patches):
    pillow=original[PILLOWS]
    parts=sorted(welded_components(pillow.data),
                 key=lambda g:sum(pillow.data.vertices[i].co.x for i in g)/len(g))
    if len(parts)!=2:
        raise RuntimeError('Expected two pillows')
    # Keep the right pillow and fit a second copy of its relaxed cushion
    # profile. This avoids the folded, pinched corner on the original left.
    right=set(parts[1])
    original_mesh=pillow.data
    vertices=[v.co.copy() for v in original_mesh.vertices]
    faces=[]
    corners=[]
    for face in original_mesh.polygons:
        if all(i in right for i in face.vertices):
            faces.append(tuple(face.vertices))
            corners.append([original_mesh.uv_layers.active.data[i].uv.copy() for i in face.loop_indices])
    keep=sorted(right)
    remap={i:j for j,i in enumerate(keep)}
    right_verts=[vertices[i] for i in keep]
    mid=sum(right_verts,Vector())/len(right_verts)
    rotation=Matrix.Rotation(-.13,3,'Z')
    left=[rotation@(v-mid)+mid+Vector((-.76,.115,0)) for v in right_verts]
    bedsheet=original['A5 | bed | sheet']
    world=pillow.matrix_world
    surface=BVHTree.FromPolygons([bedsheet.matrix_world@v.co for v in bedsheet.data.vertices],
                                 [f.vertices[:] for f in bedsheet.data.polygons])
    contacts=[]
    for v in sorted(left,key=lambda p:p.z)[:36]:
        p=world@v
        hit=surface.ray_cast(p+Vector((0,0,.22)),(0,0,-1),.5)[0]
        if hit is not None:
            contacts.append(p.z-hit.z)
    if not contacts:
        raise RuntimeError('Pillow does not meet the authored bedsheet')
    z_shift=(sorted(contacts)[len(contacts)//2]+.004)/world.to_scale().z
    for v in left:
        v.z-=z_shift
    new = bpy.data.meshes.new('A6 settled pillows')
    indices=[tuple(remap[i] for i in face) for face in faces]
    new.from_pydata(right_verts+left,[],indices+[tuple(i+len(keep) for i in face) for face in indices])
    uv=new.uv_layers.new()
    for f,values in zip(new.polygons,corners+corners):
        f.use_smooth=True
        for loop,coord in zip(f.loop_indices,values):
            uv.data[loop].uv=coord
    new.materials.append(original_mesh.materials[0])
    new.update()
    obj=bpy.data.objects.new('A6 | settled pillows',new)
    collection.objects.link(obj)
    obj.matrix_world=world
    patches[obj.name]={'materialFrom':PILLOWS}
    print('Left pillow settling (m)',round(z_shift*world.to_scale().z,4),flush=True)


def towel_patch(collection, original, patches):
    x0,x1=-4.36,-4.04
    y,z=6.375,3.465
    def cloth(u,v):
        wave=.014*math.sin(u*5.1*math.pi+.3)
        # Cloth wraps the top of the rail before falling down its front.
        if v<.115:
            angle=math.pi*(v/.115)
            return (x0+(x1-x0)*u,y+.018*math.cos(angle)+wave*.16,z+.018*math.sin(angle))
        t=(v-.115)/.885
        return (x0+(x1-x0)*u+.006*t*math.sin(4*u),y-.018+wave*t**.64-.018*t,
                z-.31*t+.010*math.sin(u*7.2)*t**3)
    name='A6 | rail towel'
    sheet(collection,name,original[TOWEL].data.materials[0],26,26,cloth,lambda u,v:(u*.55,v*.62))
    patches[name]={'materialFrom':TOWEL}
    brass='Cabinet | kitchen work wall · Weathered brass'
    def rod(label, a, b, radius):
        start,end=Vector(a),Vector(b)
        bpy.ops.mesh.primitive_cylinder_add(vertices=12,radius=radius,depth=(end-start).length,
                                          location=(start+end)/2)
        obj=bpy.context.object
        obj.rotation_euler=(end-start).to_track_quat('Z','Y').to_euler()
        obj.name='A6 | towel '+label
        collection.objects.link(obj)
        for current in list(obj.users_collection):
            if current!=collection:
                current.objects.unlink(obj)
        obj.data.materials.append(original[brass].data.materials[0])
        patches[obj.name]={'materialFrom':brass}
    rod('rail',(x0-.042,y,z),(x1+.042,y,z),.011)
    for k,x in enumerate((x0-.031,x1+.031)):
        rod('mount '+str(k+1),(x,y,z),(x,6.505,z),.012)


def geometry(scene, original, windows):
    collection=bpy.data.collections.new('A6 | local textile corrections')
    scene.collection.children.link(collection)
    patches={}
    retired=curtains(collection,windows,original,patches)
    pillow_patch(collection,original,patches)
    towel_patch(collection,original,patches)
    retired.update((PILLOWS,TOWEL))
    # Geometry-only GLB. Preserve source textures/materials via exact names
    # at runtime. The composed Cycles scene keeps the authored materials.
    materials={o:list(o.data.materials) for o in collection.objects}
    for obj in collection.objects:
        obj.data.materials.clear()
    bpy.ops.object.select_all(action='DESELECT')
    for obj in collection.objects:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/'textiles.glb'),export_format='GLB',
        use_selection=True,export_apply=True,export_materials='NONE',export_cameras=False,export_lights=False)
    for obj,slots in materials.items():
        for material in slots:
            obj.data.materials.append(material)
    return retired,patches


def pack_windows():
    return [{k:w[k] for k in ('id','label','normal','closed','room','panes')} for w in main_windows()]


def clear_legacy(scene, retired):
    # Linked A5 collection cannot be edited in place. A view-layer exclusion
    # keeps only its requested object set in a local proxy collection.
    old=scene.collection.children.get(COLLECTION)
    if old:
        carry=bpy.data.collections.new('A5 | retained for A6 Cycles')
        scene.collection.children.link(carry)
        for obj in old.objects:
            if obj.name not in retired:
                carry.objects.link(obj)
        scene.collection.children.unlink(old)
    for collection in list(scene.collection.children):
        for obj in list(collection.objects):
            if obj.name in retired or obj.name.endswith(' · Casement glass'):
                collection.objects.unlink(obj)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--preview',type=Path)
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    scene=bpy.context.scene
    original=compose(scene)
    OUT.mkdir(parents=True,exist_ok=True)
    retired,patches=geometry(scene,original,main_windows())
    clear_legacy(scene,retired)
    # Reflection captures exclude the legacy translucent glass and use the
    # actual A5 furniture/fixtures. Camera placement matches runtime boxes.
    add_west_apertures(scene,bedroom_scale=1.32)
    for room,probe in PROBES.items():
        bake_reflections(scene,OUT/(room+'-day.rgba16f'),(128,64),.03,probe['position'])
    calibration=json.loads((ASSETS/'lighting-a5/calibration.json').read_text())
    night_stage(scene,calibration['nightLights'])
    storm_apertures(scene)
    for room,probe in PROBES.items():
        bake_reflections(scene,OUT/(room+'-storm.rgba16f'),(128,64),.008,probe['position'])
    probes={room:{'position':[p['position'][0],p['position'][2],-p['position'][1]],'box':p['box']}
            for room,p in PROBES.items()}
    (OUT/'layout.json').write_text(json.dumps(dict(windows=pack_windows(),probes=probes,
        retire=sorted(retired),patches=patches),indent=2,ensure_ascii=False)+'\n')
    if args.preview:
        args.preview.mkdir(parents=True,exist_ok=True)
        scene.render.image_settings.file_format='JPEG'
        scene.render.image_settings.color_mode='RGB'
        scene.render.resolution_x,scene.render.resolution_y=1920,1080
        scene.render.resolution_percentage=40
        scene.cycles.samples=16
        locked_camera(scene,'10_bedroom_storm')
        scene.render.filepath=str((args.preview/'bedroom-storm.jpg').resolve())
        bpy.ops.render.render(write_still=True)


if __name__=='__main__':
    main()
