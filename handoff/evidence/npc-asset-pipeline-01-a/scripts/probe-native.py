import json
import sys
from pathlib import Path

import addon_utils
import bpy

root = Path(__file__).resolve().parent
sys.path.insert(0, str(root))
if not addon_utils.enable("bl_ext.user_default.mpfb", default_set=True, persistent=True):
    raise RuntimeError("MPFB registration failed")
from bl_ext.user_default.mpfb.services import HumanService, RigService, TargetService

options = TargetService.get_default_macro_info_dict()
options.update(gender=1.0, age=0.70, muscle=0.43, weight=0.56, proportions=0.5,
               race=dict(asian=1.0, caucasian=0.0, african=0.0))
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
human = HumanService.create_human(macro_detail_dict=options)
arm = HumanService.add_builtin_rig(human, "game_engine")
bpy.context.view_layer.objects.active = arm
arm.select_set(True)
bpy.context.view_layer.update()
names = ["head", "neck_01", "pelvis"]
names += [f"{name}_{side}" for side in ("l", "r") for name in
          ("upperarm", "lowerarm", "hand", "middle_03", "thigh", "calf", "foot", "ball")]

def snapshot():
    bpy.context.view_layer.update()
    evaluated = human.evaluated_get(bpy.context.evaluated_depsgraph_get())
    points = [human.matrix_world @ v.co for v in evaluated.data.vertices]
    box = [[min(p[i] for p in points), max(p[i] for p in points)] for i in range(3)]
    return {
        "mesh": {"raw_vertices": len(human.data.vertices), "visible_vertices": len(points),
                 "visible_faces": len(evaluated.data.polygons), "bounds_xyz": box},
        "bones": {name: {"/head": list(arm.matrix_world @ arm.pose.bones[name].head),
                         "/tail": list(arm.matrix_world @ arm.pose.bones[name].tail)}
                  for name in names},
    }

rest = snapshot()
pose = json.loads((root / 'mpfb/data/poses/game_engine_fk/t-pose.json').read_text())
bpy.ops.object.mode_set(mode="POSE")
RigService.set_pose_from_dict(arm, pose)
bpy.ops.object.mode_set(mode="OBJECT")
posed = snapshot()
(root / "mpfb-preset-observations.json").write_text(json.dumps(
    {"version": bpy.app.version_string, "options": options, "bone_count": len(arm.data.bones),
     "armature_modifiers": [m.type for m in human.modifiers],
     "rest": rest, "mpfb_builtin_t_pose": posed}, indent=2))
bpy.ops.wm.save_as_mainfile(filepath=str(root / 'mpfb-probe.blend'))
