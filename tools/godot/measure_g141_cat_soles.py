"""Run in Blender on the licensed production GLB. Writes skinned sole and joint traces."""
import json
import sys
from pathlib import Path

import bpy

CAT_GLTF, OUTPUT = map(Path, sys.argv[sys.argv.index("--") + 1:])
PAWS = ("paw3_L", "paw3_R", "feet_L", "feet_R")
CLIPS = {"walk": 24, "turn_left": 20, "turn_right": 20}
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(CAT_GLTF))
scene = bpy.context.scene
scene.render.fps = 24
rig = next(obj for obj in scene.objects if obj.type == "ARMATURE")
body = max((obj for obj in scene.objects if obj.type == "MESH"), key=lambda obj: len(obj.data.vertices))
depsgraph = bpy.context.evaluated_depsgraph_get()
sole_ids = {}
for name in PAWS:
    group = body.vertex_groups[name].index
    weighted = [v for v in body.data.vertices if any(g.group == group and g.weight > 0.7 for g in v.groups)]
    sole_ids[name] = [v.index for v in sorted(weighted, key=lambda v: v.co.z)[:12]]
results = {"fps": 24, "body_length_reference_m": .49, "clips": {}}
rig.animation_data.use_nla = False
for clip, last in CLIPS.items():
    action = next(a for a in bpy.data.actions if a.name == clip or a.name.startswith(clip + " "))
    rig.animation_data.action = action
    slot = next(iter(action.slots), None)
    if slot is not None:
        rig.animation_data.action_slot = slot
    first = action.frame_range[0]
    samples = []
    for index in range(last * 2 + 1):
        frame = first + index * .5
        scene.frame_set(int(frame), subframe=frame % 1)
        evaluated = body.evaluated_get(depsgraph)
        points = {}
        for paw, ids in sole_ids.items():
            xyz = [evaluated.matrix_world @ evaluated.data.vertices[i].co for i in ids]
            points[paw] = [{"x": v.x, "y": v.y, "z": v.z} for v in xyz]
        samples.append({"phase_seconds": index / 48, "sole": points})
    results["clips"][clip] = samples
OUTPUT.write_text(json.dumps(results, separators=(",", ":")) + "\n")
