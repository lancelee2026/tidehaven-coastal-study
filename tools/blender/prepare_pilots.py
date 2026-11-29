"""Prepare editable and GLB versions of the sourced models. Originals remain untouched."""
import bmesh,bpy,math,sys
from collections import defaultdict
from pathlib import Path
from mathutils import Matrix,Vector

root=Path(__file__).resolve().parents[2]
library=root/'art/library'
source=library/'sources'
def empty():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0

def points(objects):
    return [o.matrix_world@v.co for o in objects for v in o.data.vertices]

def write_asset(folder,name,objects):
    out=library/folder/'v1';out.mkdir(parents=True,exist_ok=True)
    if (out/'asset.blend').exists():
        raise FileExistsError(f'{folder} v1 exists. Create a new asset version for revisions.')
    collection=bpy.data.collections.new(name);bpy.context.scene.collection.children.link(collection);collection.asset_mark()
    for obj in objects:
        mat=obj.matrix_world.copy()
        for c in list(obj.users_collection):c.objects.unlink(obj)
        collection.objects.link(obj);obj.parent=None;obj.matrix_world=mat
    for obj in list(bpy.data.objects):
        if obj not in objects:bpy.data.objects.remove(obj,do_unlink=True)
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'asset.blend'),compress=True)
    bpy.ops.export_scene.gltf(filepath=str(out/'asset.glb'),export_format='GLB',export_apply=True,export_extras=True)

def import_meshes(path):
    bpy.ops.import_scene.gltf(filepath=str(path))
    bpy.context.view_layer.update()
    return [o for o in bpy.context.scene.objects if o.type=='MESH']

def select_subset(obj,keep):
    bm=bmesh.new();bm.from_mesh(obj.data);bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if not keep(v.index)],context='VERTS')
    bm.to_mesh(obj.data);bm.free();obj.data.update()

def welded_components(data):
    # Weld only conceptually, so imported UV and normal splits remain intact.
    parent=list(range(len(data.vertices)))
    def root_of(index):
        while parent[index]!=index:
            parent[index]=parent[parent[index]];index=parent[index]
        return index
    def join(a,b):
        parent[root_of(b)]=root_of(a)
    positions={}
    for vert in data.vertices:
        key=tuple(round(x,5) for x in vert.co)
        if key in positions:join(positions[key],vert.index)
        else:positions[key]=vert.index
    for edge in data.edges:join(*edge.vertices)
    groups=defaultdict(list)
    for vert in data.vertices:groups[root_of(vert.index)].append(vert.index)
    return groups.values()

def rigid(objects,rotation=None,anchor=None):
    parents={obj:obj.matrix_world.copy() for obj in objects}
    for obj,world in parents.items():
        obj.data.transform((rotation or Matrix.Identity(4))@world)
        obj.parent=None;obj.matrix_world=Matrix.Identity(4)
    bpy.context.view_layer.update()
    if anchor is None:
        vs=points(objects)
        anchor=Vector(((min(p.x for p in vs)+max(p.x for p in vs))*.5,
                       (min(p.y for p in vs)+max(p.y for p in vs))*.5,min(p.z for p in vs)))
    for obj in objects:
        obj.data.transform(Matrix.Translation(-anchor));obj.data.update()

def chair():
    empty()
    name='painted-wooden-chair-01';objects=import_meshes(source/name/'painted_wooden_chair_01.gltf')
    vs=points(objects);top=max(v.z for v in vs)
    back=[v.y for v in vs if v.z>top*.83]
    mid=(min(v.y for v in vs)+max(v.y for v in vs))*.5
    yaw=math.pi if sum(back)/len(back)<mid else 0
    rigid(objects,Matrix.Rotation(yaw,4,'Z'))
    write_asset(name,'Painted farmhouse chair',objects)

def door():
    empty()
    objects=import_meshes(source/'grab3d-door-handle/door-handle.glb')
    body=next(o for o in objects if o.name.endswith('_body'))
    kept=set()
    for group in welded_components(body.data):
        coords=[body.matrix_world@body.data.vertices[i].co for i in group]
        if min(v.x for v in coords)>.06 and min(v.z for v in coords)>.22:kept.update(group)
    if len(kept)<1000:raise ValueError('Incomplete donor set: expected backplates, bosses, keyholes and latch')
    select_subset(body,kept.__contains__)
    rigid(objects,anchor=Vector((.095,0,.42)))
    # Re-seat the two plates for the cottage's 73 mm leaf without stretching the levers.
    half=.073/2;source_half=.022
    for obj in objects:
        for vertex in obj.data.vertices:
            y=vertex.co.y
            if abs(y)>=.019:
                vertex.co.y=y+math.copysign(half-source_half,y)
            else:
                vertex.co.y=y*half/source_half
        obj.data.update()
    write_asset('grab3d-door-handle','Double-sided aged brass lever and latch',objects)

def rocks():
    for name,filename,title in [('coast-rocks-05','coast_rocks_05','Scanned intertidal limestone ledge'),
                                ('namaqualand-boulder-04','namaqualand_boulder_04','Scanned weathered boulder')]:
        empty();objects=import_meshes(source/name/(filename+'.gltf'));rigid(objects)
        write_asset(name,title,objects)

def archive(baseline):
    for name,title,prefix in [
        ('legacy-spindlebacks','Archived spindleback dining set','Furniture | spindleback chairs'),
        ('legacy-porch-pull','Archived front door pull','Sash | Porch elevation · Brass'),
        ('legacy-shore-rocks','Archived intertidal rock group','Rock garden | tide -7.6')]:
        empty()
        with bpy.data.libraries.load(str(baseline),link=False) as (data_from,data_to):
            data_to.objects=[n for n in data_from.objects if n.startswith(prefix)]
        objects=[o for o in data_to.objects if o is not None]
        assert objects,prefix
        for obj in objects:bpy.context.scene.collection.objects.link(obj)
        bpy.context.view_layer.update()
        if name=='legacy-porch-pull':
            select_subset(objects[0],lambda i: objects[0].data.vertices[i].co.z<4.16)
        rigid(objects)
        write_asset(name,title,objects)

if __name__=='__main__':
    args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
    if args:archive(Path(args[0]).resolve())
    else:
        chair();door();rocks()
