"""Extract the original editable living-room rug from a historical scene."""
import bpy,sys
from pathlib import Path
from mathutils import Vector
argv=sys.argv[sys.argv.index('--')+1:]
source, output=map(Path,argv[:2])
kind=argv[2]
bpy.ops.wm.read_factory_settings(use_empty=True)
with bpy.data.libraries.load(str(source),link=False) as (src,dst):
    if kind=='oushak':
        dst.objects=[n for n in src.objects if n.startswith('Cabinet | reading cupboard') and n.endswith(' · Tapestry')]
    else:
        dst.objects=[n for n in src.objects if n.startswith('Furniture | blue flatwoven rug')]
assert dst.objects,'Rug meshes not found'
points=[]
for obj in dst.objects:
    bpy.context.scene.collection.objects.link(obj);points.extend(obj.matrix_world@Vector(c) for c in obj.bound_box)
origin=Vector(((min(p.x for p in points)+max(p.x for p in points))/2,
               (min(p.y for p in points)+max(p.y for p in points))/2,min(p.z for p in points)))
collection=bpy.data.collections.new('Oushak rug' if kind=='oushak' else 'Tidal stripe rug')
bpy.context.scene.collection.children.link(collection);collection.asset_mark()
for obj in dst.objects:
    collection.objects.link(obj);bpy.context.scene.collection.objects.unlink(obj);obj.location-=origin
bpy.ops.file.pack_all()
output.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=str(output/'asset.blend'),compress=True)
bpy.ops.export_scene.gltf(filepath=str(output/'asset.glb'),export_format='GLB',export_apply=True)
