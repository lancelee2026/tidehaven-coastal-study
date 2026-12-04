@tool
extends Node3D
## Installed only in the local bake scene alongside the G06-W1 editor helper.
func _ready() -> void:
	if Engine.is_editor_hint() and "--g12b-bake" in OS.get_cmdline_user_args():
		call_deferred("_bake")

func _bake() -> void:
	await get_tree().create_timer(2.0).timeout
	if EditorInterface.get_edited_scene_root() != self:
		return
	var helper = load("res://g12b_local/w1_baker.gd").new()
	add_child(helper)
	var result: Dictionary = await helper._bake_one(self, get_node("Indirect"), "res://g12b_local/night.lmbake")
	print("G12B_BAKE ",JSON.stringify(result))
	get_tree().quit(0 if result.ok else 1)
