extends Control
## Runs before the world resource is loaded. No estimated percentage is shown.

const WORLD := "res://scenes/main.tscn"

func _ready() -> void:
	var background := ColorRect.new()
	background.color = Color(0.045, 0.095, 0.12)
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stage := Label.new()
	stage.text = "正在读取海边小镇…"
	stage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stage.add_theme_font_size_override("font_size", 23)
	add_child(stage)
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	await get_tree().process_frame
	print("TE_G10_LOADING_VISIBLE_UPTIME_MS=", Time.get_ticks_msec())
	var request := ResourceLoader.load_threaded_request(WORLD, "PackedScene")
	if request == OK:
		while ResourceLoader.load_threaded_get_status(WORLD) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
	stage.text = "正在打开小镇…"
	await get_tree().process_frame
	await get_tree().process_frame
	var scene := ResourceLoader.load_threaded_get(WORLD) as PackedScene if request == OK and ResourceLoader.load_threaded_get_status(WORLD) == ResourceLoader.THREAD_LOAD_LOADED else null
	if scene == null:
		scene = load(WORLD) as PackedScene
	if scene == null or get_tree().change_scene_to_packed(scene) != OK:
		stage.text = "小镇资源未能打开。请重新启动。"
