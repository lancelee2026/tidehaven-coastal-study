import json
import math
from pathlib import Path

import addon_utils
import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Matrix, Vector

root = Path(__file__).resolve().parent
assets = root / "system-subset"
if not addon_utils.enable("bl_ext.user_default.mpfb", default_set=True, persistent=True):
    raise RuntimeError("MPFB extension unavailable")
from bl_ext.user_default.mpfb.services import HumanService

scene = bpy.context.scene
scene.unit_settings.system = "METRIC"
arm = next(o for o in scene.objects if o.type == 'ARMATURE')
body = next(o for o in scene.objects if o.type == 'MESH')
body.name = "MPFB_Base"

def move_bone(pb, rotation):
    pivot = pb.head.copy()
    pb.matrix = (Matrix.Translation(pivot) @ rotation.to_matrix().to_4x4() @
                 Matrix.Translation(-pivot) @ pb.matrix)
    bpy.context.view_layer.update()

def aim(pb, direction, target):
    move_bone(pb, direction.normalized().rotation_difference(target))

for side, sign in (("l", 1), ("r", -1)):
    outward = Vector((sign, 0, 0))
    for name in ("upperarm", "lowerarm"):
        pb = arm.pose.bones[f"{name}_{side}"]
        aim(pb, pb.tail - pb.head, outward)
    wrist = arm.pose.bones[f"hand_{side}"]
    tip = arm.pose.bones[f"middle_03_{side}"]
    aim(wrist, tip.tail - wrist.head, outward)
    foot = arm.pose.bones[f"foot_{side}"]
    heading = arm.pose.bones[f"ball_{side}"].tail - foot.head
    heading.z = 0
    aim(foot, heading, Vector((0,-1,0)))

def body_geometry():
    mesh = body.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    return [body.matrix_world @ v.co for v in mesh.vertices]

def bounds(points):
    return [[min(p[i] for p in points), max(p[i] for p in points)] for i in range(3)]

naked = body_geometry()
naked_bounds = bounds(naked)
factor = 1.73 / (naked_bounds[2][1] - naked_bounds[2][0])
arm.scale = (factor,) * 3
arm.location.z -= naked_bounds[2][0] * factor
bpy.context.view_layer.update()
naked = body_geometry()
naked_bounds = bounds(naked)

joints = {}
for name in ("head", "neck_01", "pelvis", "upperarm_l", "lowerarm_l", "hand_l", "middle_03_l",
             "thigh_l", "calf_l", "foot_l", "ball_l", "upperarm_r", "lowerarm_r",
             "hand_r", "middle_03_r", "thigh_r", "calf_r", "foot_r", "ball_r"):
    pb = arm.pose.bones[name]
    joints[name] = {"head": list(arm.matrix_world @ pb.head), "tail": list(arm.matrix_world @ pb.tail)}
height = naked_bounds[2][1] - naked_bounds[2][0]
span = naked_bounds[0][1] - naked_bounds[0][0]
# The protruding jaw centre is marked separately by a reviewer on the frontal render.
report = {"naked_bounds_m": naked_bounds, "naked_height_m": height, "arm_span_m": span,
          "arm_span_height_ratio": span / height, "uniform_scale_factor": factor,
          "body_vertices_visible": len(naked), "bones": len(arm.data.bones), "joints_m": joints}
for side in ("l", "r"):
    start, middle, end = (Vector(joints[f"{part}_{side}"]["head"]) for part in ("upperarm","lowerarm","hand"))
    report[f"elbow_opening_deg_{side}"] = 180.0 - math.degrees((middle-start).angle(end-middle))
    report[f"wrist_shoulder_z_delta_m_{side}"] = end.z-start.z
    report[f"wrist_shoulder_depth_delta_m_{side}"] = end.y-start.y
    hip = joints[f"thigh_{side}"]["head"][2] - naked_bounds[2][0]
    report[f"hip_height_m_{side}"] = hip
    report[f"upper_lower_split_by_hip_{side}"] = [(height-hip)/height, hip/height]
assert 0.97 <= span / height <= 1.06
assert all(abs(report[f"wrist_shoulder_z_delta_m_{s}"]) < 0.003 for s in ("l", "r"))
assert all(report[f"elbow_opening_deg_{s}"] > 179.8 for s in ("l", "r"))

def garment(rel, kind="Clothes", material_type="MAKESKIN"):
    return HumanService.add_mhclo_asset(str(assets / rel), body, asset_type=kind,
                                       subdiv_levels=0, material_type=material_type)

HumanService.set_character_skin(str(assets / "skins/middleage_asian_male/middleage_asian_male.mhmat"),
                                body, skin_type="MAKESKIN")
outfit = garment("clothes/male_worksuit01/male_worksuit01.mhclo")
shoes = garment("clothes/shoes05/shoes05.mhclo")
hair = garment("hair/short03/short03.mhclo", "Hair")
eye = garment("eyes/low-poly/low-poly.mhclo", "Eyes", "NONE")
eye_mat = bpy.data.materials.new("Brown eyes")
eye_mat.use_nodes = True
tex = eye_mat.node_tree.nodes.new("ShaderNodeTexImage")
tex.image = bpy.data.images.load(str(assets / "eyes/materials/brown_eye.png"))
eye_mat.node_tree.links.new(tex.outputs["Color"], eye_mat.node_tree.nodes.get("Principled BSDF").inputs["Base Color"])
eye.data.materials.clear()
eye.data.materials.append(eye_mat)
bpy.context.view_layer.update()

surfaces = [body, outfit, shoes, hair, eye]
bpy.ops.object.select_all(action="DESELECT")
for obj in surfaces:
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    # Bake visibility masks and the temporary pose while leaving the mesh's skin weights in place.
    if obj.data.shape_keys:
        bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
    for mod in list(obj.modifiers):
        if mod.type == "MASK":
            obj.modifiers.move(obj.modifiers.find(mod.name), 0)
            bpy.ops.object.modifier_apply(modifier=mod.name)
    for mod in list(obj.modifiers):
        if mod.type == "ARMATURE":
            bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.select_set(False)

bpy.context.view_layer.objects.active = arm
arm.select_set(True)
bpy.ops.object.mode_set(mode="POSE")
bpy.ops.pose.armature_apply(selected=False)
bpy.ops.object.mode_set(mode="OBJECT")
for obj in surfaces:
    mod = obj.modifiers.new("Character skin", "ARMATURE")
    mod.object = arm
    obj.select_set(True)
bpy.context.view_layer.update()
for bone in arm.pose.bones:
    bone.custom_shape = None
for obj in list(scene.objects):
    if obj.type == "MESH" and obj not in surfaces:
        bpy.data.objects.remove(obj, do_unlink=True)

scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 10
scene.cycles.use_denoising = True
scene.render.resolution_x = scene.render.resolution_y = 640
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGB"
scene.render.film_transparent = False
scene.world.color = (0.22,0.22,0.22)
scene.world.use_nodes = True
background = scene.world.node_tree.nodes["Background"]
background.inputs["Color"].default_value = (0.15,0.15,0.15,1)
background.inputs["Strength"].default_value = 0.8

def evaluate_mesh(obj):
    mesh = obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    return [obj.matrix_world @ v.co for v in mesh.vertices]

geometry = [p for obj in surfaces for p in evaluate_mesh(obj)]
box = bounds(geometry)
report["dressed_bounds_m"] = box
report["meshes"] = {o.name: {"vertices": len(o.data.vertices), "polygons": len(o.data.polygons),
                            "weight_groups": len(o.vertex_groups), "uv_layers": len(o.data.uv_layers)}
                    for o in surfaces}
center = Vector((0,0,sum(box[2])/2))
cameras = {}
report["views"] = {}
for name,direction in {"front":(0,-1,0), "back":(0,1,0), "left":(1,0,0), "right":(-1,0,0)}.items():
    data = bpy.data.cameras.new(f"orthographic_{name}")
    cam = bpy.data.objects.new(data.name, data)
    scene.collection.objects.link(cam)
    cam.location = center + Vector(direction)*4
    cam.rotation_euler = (center - cam.location).to_track_quat("-Z","Y").to_euler()
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 2.1
    cameras[name] = cam
    bpy.context.view_layer.update()
    normalized = [world_to_camera_view(scene,cam,p) for p in geometry]
    frame = bounds(normalized)
    assert frame[1][1] - frame[1][0] > 0.80
    assert all(0.03 < f[0] < f[1] < 0.97 for f in frame[:2])
    report["views"][name] = {"location_xyz": list(cam.location), "ortho_scale_m": 2.1,
                             "projected_bounds_normalized_lower_left": frame[:2]}

def area(name, pos, energy, size):
    light = bpy.data.lights.new(name, "AREA")
    light.energy, light.shape, light.size = energy, "DISK", size
    obj = bpy.data.objects.new(name, light)
    scene.collection.objects.link(obj)
    obj.location = pos
    obj.rotation_euler = (center-obj.location).to_track_quat("-Z","Y").to_euler()

area("Studio key", (3,-4,5), 650, 4)
area("Studio fill", (-3,4,4), 530, 4)
scene.camera = cameras["front"]
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(root / 'mpfb-dressed-proxy.blend'))

# Export the selected rig and five weighted meshes, with the rest pose now in T.
bpy.ops.export_scene.gltf(filepath=str(root / "mpfb-dressed-proxy.glb"), export_format="GLB",
                          use_selection=True, export_animations=False, export_def_bones=False)
(root / "mpfb-direct-measurements.json").write_text(json.dumps(report, indent=2)+"\n")
out = root / "diagnostic-ortho"
out.mkdir()
for name,cam in cameras.items():
    scene.camera = cam
    scene.render.filepath = str(out / f"{name}.png")
    bpy.ops.render.render(write_still=True)
