"""Append authored sleep clips to the licensed G04 GLB. Output stays local.

Run with Blender in background, passing input GLB then output GLB after --.
The original GLB, skin, material and animation buffers are preserved verbatim.
"""
import json
import math
import struct
import sys
from pathlib import Path

import bpy
from mathutils import Euler, Matrix, Quaternion, Vector

source, output = map(Path, sys.argv[sys.argv.index("--") + 1:])
raw = source.read_bytes()
header = struct.Struct("<II")
size, kind = header.unpack_from(raw, 12)
doc = json.loads(raw[20:20 + size])
binary_size, binary_kind = header.unpack_from(raw, 20 + size)
assert kind == 0x4E4F534A and binary_kind == 0x004E4942
binary = bytearray(raw[28 + size:28 + size + binary_size])
assert not any(a.get("name", "").startswith("g14_") for a in doc["animations"])

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(source))
rig = next(obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE")
rig.animation_data_clear()
skin = next(obj for obj in bpy.context.scene.objects if obj.name.startswith("sculpt"))
bones = rig.pose.bones
rest = {b.name: b.bone.matrix_local.copy() for b in bones}
to_blender = Matrix.Rotation(math.pi / 2, 4, "X")
to_gltf = to_blender.inverted()
parents = {c: i for i, node in enumerate(doc["nodes"]) for c in node.get("children", [])}
joint_ids = doc["skins"][0]["joints"]

def gltf_world(index):
    node = doc["nodes"][index]
    q = node.get("rotation", [0, 0, 0, 1])
    m = Matrix.LocRotScale(Vector(node.get("translation", [0, 0, 0])),
                         Quaternion((q[3], *q[:3])), Vector(node.get("scale", [1, 1, 1])))
    return gltf_world(parents[index]) @ m if index in parents else m

original = {i: to_blender @ gltf_world(i) @ to_gltf for i in joint_ids}
rig_roots = {parents[i] for i in joint_ids if parents.get(i) not in joint_ids}
parent_frames = {i: to_blender @ gltf_world(i) @ to_gltf for i in rig_roots}

def turn(name, angles):
    b = bones[name]
    basis = rest[name].to_3x3().normalized()
    rotation = Euler([math.radians(x) for x in angles], "XYZ").to_matrix()
    b.rotation_quaternion = (basis.inverted() @ rotation @ basis).to_quaternion()

front_toes = {"paw_control_L":"paw2_L", "paw_control_R":"paw2_R"}
hind_toes = {"leg3_control_L":"leg3_L", "leg3_control_R":"leg3_R"}

def pose(amount, inhale=0.0):
    # Fold forearms and hocks relative to the flank. The paws are independent
    # roots in this rig, so they follow the corresponding deform chain.
    for b in bones:
        b.rotation_mode = "QUATERNION"
        b.location = (0, 0, 0)
        b.rotation_quaternion = Quaternion()
        b.scale = (1, 1, 1)
    tuck = math.sin(amount * math.pi / 2)
    turn("CONTROLLER", (7 * math.sin(math.pi * amount), 83 * amount, 0))
    for side, sign in [("L",1),("R",-1)]:
        turn("paw1_"+side, (-(33 if sign>0 else 49)*tuck, 11*sign*tuck, 0))
        turn("paw2_"+side, ((63 if sign>0 else 80)*tuck, 0, 0))
        turn("leg1_"+side, ((27 if sign>0 else 39)*tuck, 11*sign*tuck, 0))
        turn("leg2_"+side, (-46*tuck, 0, 0))
        turn("leg3_"+side, ((64 if sign>0 else 77)*tuck, 0, 0))
    turn("Bone.001", (3*tuck, -4*tuck + 1.0*inhale, 3*tuck))
    turn("Bone.002", (15*tuck, 3*tuck, 3*tuck))
    turn("Bone.004", (-8*tuck, -5*tuck, 3*tuck))
    for i, pitch in enumerate((18, 24, 26, 28, 24), 1):
        # With the flank down, local pitch bends the tail around the body
        # in the floor plane. Yaw here would point the tip into the air.
        turn(f"tail{i}", (pitch*tuck, 0, (-10 if i == 1 else 0)*tuck))
    bpy.context.view_layer.update()
    # Apply the pose before contact correction so all five independent roots
    # are shifted together and remain joined to their parent paw surfaces.
    for toe, lower in (front_toes | hind_toes).items():
        bones[toe].matrix = bones[lower].matrix @ rest[lower].inverted() @ rest[toe]
    bpy.context.view_layer.update()
    evaluated = skin.evaluated_get(bpy.context.evaluated_depsgraph_get())
    floor = min((evaluated.matrix_world @ v.co).z for v in evaluated.data.vertices)
    dz = .002 - floor
    for root in ("CONTROLLER", *front_toes, *hind_toes):
        bones[root].location += rest[root].to_3x3().inverted() @ Vector((0, 0, dz))
    bpy.context.view_layer.update()

def accessor(rows, kind):
    width = len(rows[0])
    blob = b"".join(struct.pack("<"+"f"*width,*row) for row in rows)
    view = len(doc["bufferViews"])
    doc["bufferViews"].append(dict(buffer=0,byteOffset=len(binary),byteLength=len(blob)))
    binary.extend(blob)
    index = len(doc["accessors"])
    doc["accessors"].append(dict(bufferView=view,componentType=5126,count=len(rows),type=kind,
                                 min=[min(col) for col in zip(*rows)],max=[max(col) for col in zip(*rows)]))
    return index

def append_animation(name, duration, frames, fn):
    times = accessor([(duration*f/(frames-1),) for f in range(frames)],"SCALAR")
    tracks = {i:([],[]) for i in joint_ids}
    for f in range(frames):
        pose(*fn(f/(frames-1)))
        current = {i: bones[doc["nodes"][i]["name"]].matrix @ rest[doc["nodes"][i]["name"]].inverted() @ original[i] for i in joint_ids}
        for i in joint_ids:
            parent = current.get(parents[i], parent_frames.get(parents[i]))
            local = to_gltf @ parent.inverted() @ current[i] @ to_blender
            loc, rot, _ = local.decompose()
            if tracks[i][1]:
                x,y,z,w = tracks[i][1][-1]
                rot.make_compatible(Quaternion((w,x,y,z)))
            tracks[i][0].append(tuple(loc))
            tracks[i][1].append((rot.x,rot.y,rot.z,rot.w))
    samplers,channels = [],[]
    for i,(locations,rotations) in tracks.items():
        for path, rows, kind in [("translation",locations,"VEC3"),("rotation",rotations,"VEC4")]:
            channels.append(dict(sampler=len(samplers),target=dict(node=i,path=path)))
            samplers.append(dict(input=times,output=accessor(rows,kind),interpolation="LINEAR"))
    doc["animations"].append(dict(name=name,samplers=samplers,channels=channels))

def ease(x):
    return x*x*(3.0-2.0*x)

append_animation("g14_lie_down", 1.65, 35, lambda t:(ease(t),0))
append_animation("g14_side_sleep", 3.8, 25, lambda t:(1,math.sin(t*2*math.pi)))
append_animation("g14_rise", 1.55, 35, lambda t:(ease(1-t),0))
doc["buffers"][0]["byteLength"] = len(binary)
text = json.dumps(doc,separators=(",", ":")).encode()
text += b" " * ((-len(text)) % 4)
output.write_bytes(struct.pack("<4sII",b"glTF",2,28+len(text)+len(binary))+
                   header.pack(len(text),kind)+text+header.pack(len(binary),binary_kind)+binary)
print(f"Added three G14 animations to {output.name}")
