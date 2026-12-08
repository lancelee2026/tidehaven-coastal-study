extends SceneTree

## SEA-ART-A01 · Fallback & Default-World Isolation Verification.
## Verifies that:
##   - Running G28 WITHOUT `--sea-art-a01` mounts ZERO A01 nodes and keeps every `a01_art_weight == 0.0`.
##   - Running default G18 (`--world town` without candidate flags) is 100% isolated with ZERO A01/G28 mounts.

func _init() -> void:
	call_deferred("_run")

func _arg_val(prefix: String, fallback: String = "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback

func _run() -> void:
	var mode := _arg_val("--a01-mode=", "g28_fallback")
	var out_path := _arg_val("--a01-out=", "/tmp/a01_fallback.json")

	var main_scn: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_scn)
	for _i in 20:
		await process_frame
		await physics_frame

	var ocean_w := 0.0
	if main_scn.worlds.cottage_ocean_material != null:
		ocean_w = float(main_scn.worlds.cottage_ocean_material.get_shader_parameter("a01_art_weight"))
	var sky_w := 0.0
	if main_scn.lighting.sky_mats.has("day"):
		var sm: ShaderMaterial = main_scn.lighting.sky_mats["day"].sky_material as ShaderMaterial
		if sm != null:
			sky_w = float(sm.get_shader_parameter("a01_art_weight"))
	var terrain_max_w := 0.0
	for m in main_scn.lighting.terrain_mats:
		if is_instance_valid(m):
			terrain_max_w = maxf(terrain_max_w, float(m.get_shader_parameter("a01_art_weight")))
	var reef_a01 := bool(main_scn.worlds.reef_water.sea_art_a01_enabled) if main_scn.worlds.reef_water != null else false

	var result := {
		"mode": mode,
		"seaArtA01Enabled": bool(main_scn.worlds.sea_art_a01_enabled),
		"seaArtA01NodeNull": main_scn.worlds.sea_art_a01 == null,
		"lightingA01Enabled": bool(main_scn.lighting.sea_art_a01_enabled),
		"reefWaterA01Enabled": reef_a01,
		"oceanA01Weight": ocean_w,
		"skyA01Weight": sky_w,
		"terrainMaxA01Weight": terrain_max_w,
		"g28Enabled": bool(main_scn.worlds.g28_wreck_interior_enabled),
		"g20CoastEnabled": bool(main_scn.worlds.g20_coast_enabled),
		"sessionPath": str(main_scn.session_path),
	}
	var pass_ok: bool = (not bool(result["seaArtA01Enabled"])) and bool(result["seaArtA01NodeNull"]) \
		and (not bool(result["lightingA01Enabled"])) and (not reef_a01) \
		and absf(ocean_w) < 0.0001 and absf(sky_w) < 0.0001 and absf(terrain_max_w) < 0.0001
	if mode == "g28_fallback":
		pass_ok = pass_ok and bool(result["g28Enabled"])
	elif mode == "g18_default":
		pass_ok = pass_ok and (not bool(result["g28Enabled"])) and (not bool(result["g20CoastEnabled"]))
	result["pass"] = pass_ok

	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(result, "  "))
		f.close()
	print("A01_FALLBACK_DONE mode=%s pass=%s ocean_w=%.3f sky_w=%.3f g28=%s g20=%s" % [
		mode, str(pass_ok), ocean_w, sky_w, str(result["g28Enabled"]), str(result["g20CoastEnabled"])
	])
	if main_scn.worlds.wreck_interior != null: main_scn.worlds.wreck_interior.stop_for_exit()
	if main_scn.worlds.dive_experience != null: main_scn.worlds.dive_experience.stop_for_exit()
	if main_scn.worlds.reef_habitat != null: main_scn.worlds.reef_habitat.stop_for_exit()
	if main_scn.worlds.sea_life != null: main_scn.worlds.sea_life.stop_for_exit()
	if main_scn.worlds.coast_life != null: main_scn.worlds.coast_life.stop_for_exit()
	quit(0 if pass_ok else 1)
