import bpy
from pathlib import Path
root=Path(__file__).resolve().parents[2]
bpy.ops.wm.read_factory_settings(use_empty=True)
for i,(name,col,rough) in enumerate([('Chalk',(0.8,.72,.62),.87),('Oak',(.46,.25,.12),.62),('Linen',(.38,.52,.55),.94),('Granite',(.26,.28,.25),.81),('Leaf',(.19,.34,.10),.71),('Sea',(.025,.37,.48),.25)]):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32,ring_count=20,radius=.55,location=(i%3*1.4-1.4,i//3*1.4,.55))
    obj=bpy.context.object
    mat=bpy.data.materials.new(name);mat.use_nodes=True
    bs=mat.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*col,1);bs.inputs['Roughness'].default_value=rough
    obj.data.materials.append(mat)
    for p in obj.data.polygons:p.use_smooth=True
bpy.ops.wm.save_as_mainfile(filepath=str(root/'art/Material study.blend'))
bpy.ops.export_scene.gltf(filepath=str(root/'web/assets/study.glb'),export_format='GLB')
