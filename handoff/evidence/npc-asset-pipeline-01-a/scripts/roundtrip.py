import json
from pathlib import Path

import bpy

root = Path(__file__).resolve().parent
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=str(root/"mpfb-dressed-proxy.glb"))
arm = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
base = json.loads((root/"mpfb-direct-measurements.json").read_text())
pose = {b.name: list(arm.matrix_world @ b.head) for b in arm.pose.bones}
deltas = {n: max(abs(a-b) for a,b in zip(pose[n], point["head"])) for n,point in base["joints_m"].items()}
skin = {o.name: {"vertices": len(o.data.vertices), "uv_layers": len(o.data.uv_layers),
                 "skinned": any(m.type == "ARMATURE" and m.object == arm for m in o.modifiers)}
        for o in meshes}
points = [o.matrix_world @ v.co for o in meshes for v in o.data.vertices]
bbox = [[min(p[i] for p in points),max(p[i] for p in points)] for i in range(3)]
bbox_delta = max(abs(a-b) for pair1,pair2 in zip(bbox,base["dressed_bounds_m"]) for a,b in zip(pair1,pair2))
payload = dict(armatures=1, bones=len(arm.data.bones), bone_heads_max_axis_delta_m=max(deltas.values()),
               bone_head_axis_deltas_m=deltas, meshes=skin, dressed_bounds_m=bbox,
               dressed_bounds_max_axis_delta_m=bbox_delta)
(root/"mpfb-glb-roundtrip.json").write_text(json.dumps(payload,indent=2)+"\n")
assert len(meshes)==5 and all(m["skinned"] and m["uv_layers"] for m in skin.values())
assert len(arm.data.bones)==base["bones"]
assert max(deltas.values()) < 0.001 and bbox_delta < 0.001
