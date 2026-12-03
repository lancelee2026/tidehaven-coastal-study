extends SceneTree
## Additional native menu and fixed-camera diagnostics. Run with --world town --evidence DIR.

class FixedCameraComparison extends "res://scripts/g08_validation.gd":
	func _shot(file: String) -> void:
		if file == "reef-recovered":
			host.player.set_physics_process(false)
		await super._shot(file)
		if file == "reef-g07-material":
			host.player.set_physics_process(true)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var idx := args.find("--evidence")
	var dest := args[idx+1] if idx >= 0 else "/tmp/g08-closeout"
	DirAccess.make_dir_recursive_absolute(dest)
	var host = load("res://scenes/main.tscn").instantiate()
	root.add_child(host)
	var runner := FixedCameraComparison.new()
	host.add_child(runner)
	runner.host = host
	runner.district = dest
	runner.route_clock = Time.get_ticks_usec()
	await runner._wait_frames(45)
	await runner._await_scene()
	await runner._tap_key(KEY_ESCAPE)
	var low_button: Button = host.life_ui.quality_buttons["low"]
	var opened := low_button.is_visible_in_tree()
	await runner._click(low_button)
	var low: bool = host.lighting.quality_tier == "low"
	await runner._click(host.life_ui.quality_buttons["medium"])
	var restored: bool = host.lighting.quality_tier == "medium"
	var file := FileAccess.open(dest.path_join("menu-native.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"build":host.G07_BUILD,"mode":"interactive",
			"input":"Godot button and popup mouse events", "option_opened":opened,
			"selected_low":low,"restored_medium":restored}, "  "))
		file.close()
	if host.life_ui.is_pause_menu_open():
		await runner._tap_key(KEY_ESCAPE)
	await runner._await_scene()
	if not restored and low:
		host.lighting.set_quality_tier("medium")
	await runner._reef_compare()
	file = FileAccess.open(dest.path_join("fixed-reef-camera.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"build":host.G07_BUILD,"mode":"interactive",
			"input":"Godot key/mouse to reef; player physics paused only for the two comparison exposures.",
			"steps":runner.evidence}, "  "))
		file.close()
	quit()
