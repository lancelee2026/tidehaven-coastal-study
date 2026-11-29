"""Render photographic plant meshes into compact crossed-card middle-distance foliage."""
import bpy,math
from mathutils import Vector
from pathlib import Path
root=Path(__file__).resolve().parents[2]
folder=root/'art/herbarium';folder.mkdir(exist_ok=True)
for name in ['grass_medium_02','grass_bermuda_01','grass_medium_01','flower_gazania','flower_heliophila','dandelion_01']:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    path=next((root/'art/inputs/coast/veg'/name).glob('*.gltf'))
    bpy.ops.import_scene.gltf(filepath=str(path))
    parts=sorted([o for o in bpy.context.scene.objects if o.type=='MESH'],key=lambda o:o.name)
    obj=parts[0]
    for o in parts[1:]:o.hide_render=True
    pts=[obj.matrix_world@Vector(v) for v in obj.bound_box]
    lo=Vector([min(v[i] for v in pts) for i in range(3)]);hi=Vector([max(v[i] for v in pts) for i in range(3)])
    c=(lo+hi)*.5;extent=max((hi-lo).x,(hi-lo).y,(hi-lo).z)
    scene=bpy.context.scene;cam=bpy.data.cameras.new('Plant portrait');ob=bpy.data.objects.new('Plant portrait',cam);scene.collection.objects.link(ob)
    ob.location=c+Vector((.36,-1,.18))*extent*3;ob.rotation_euler=(c-ob.location).to_track_quat('-Z','Y').to_euler()
    cam.type='ORTHO';cam.ortho_scale=extent*1.12;cam.clip_start=.001;scene.camera=ob
    scene.world=bpy.data.worlds.new('Neutral overcast');scene.world.use_nodes=True;scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.9,.94,1,1);scene.world.node_tree.nodes['Background'].inputs[1].default_value=.95
    light=bpy.data.lights.new('Side sunlight','SUN');o=bpy.data.objects.new('Side sunlight',light);scene.collection.objects.link(o);o.rotation_euler=(.6,-.7,-.4);light.energy=1.4;light.angle=.22
    scene.render.engine='CYCLES';scene.cycles.samples=6;scene.cycles.use_denoising=False;scene.render.film_transparent=True
    scene.render.resolution_x=scene.render.resolution_y=384;scene.render.resolution_percentage=100
    scene.render.image_settings.color_mode='RGBA';scene.render.filepath=str(folder/(name+'.png'));bpy.ops.render.render(write_still=True)
