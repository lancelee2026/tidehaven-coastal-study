"""Export only the editable A3 replacement layer from the staged scene."""
from pathlib import Path
import bpy

root = Path(__file__).resolve().parents[2]
overlay = bpy.data.collections['A3 | editable game replacement layer']
bpy.ops.object.select_all(action='DESELECT')
for item in overlay.objects:
    item.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(root/'web/assets/a3-interior.glb'),
    export_format='GLB',use_selection=True,export_apply=True,export_vertex_color='ACTIVE',
    export_extras=True,export_cameras=False,export_lights=False,export_image_format='AUTO')
