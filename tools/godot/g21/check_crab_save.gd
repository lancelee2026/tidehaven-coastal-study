extends SceneTree

# Targeted development smoke of the public save path. The catch is seeded by
# the inventory API so this test does not duplicate the independent dive route.
const CRAB_ID := "g21_crab:0:1:0"
const MALFORMED_ID := "g21_crab:0:1:05"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var slot_arg := args.find("--g10-qa-slot")
	if slot_arg < 0 or slot_arg + 1 >= args.size() or not args[slot_arg + 1].begins_with("/tmp/g21-close-"):
		printerr("Use a dedicated /tmp/g21-close-* slot.")
		quit(2)
		return
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = current_scene
	var slot: String = args[slot_arg + 1]
	var result := {"pid":OS.get_process_id(), "candidate":game.worlds.reef_water.g20_stream != null,
		"scubaDefaultOff":not game.audio_env.scuba_gear_mode, "reopen":args.has("--g21-read")}
	if args.has("--g21-read"):
		var loaded: Dictionary = game.load_session_state(slot)
		var journal: Dictionary = game.dive_journal()
		result["loaded"] = loaded.get("loaded",false)
		result["inventory"] = game.inventory.get_count("reef_crab")
		result["journal"] = journal.counts.get("reef_crab", 0)
		result["stillDepleted"] = not game.inventory.renewable_available(CRAB_ID)
		result["ok"] = result.loaded and result.inventory == 1 and result.journal == 1 and result.stillDepleted
	else:
		var catch_record: Dictionary = game.inventory.collect_renewable(CRAB_ID, "reef_crab", 55.0)
		var saved: Dictionary = game.save_session_state(slot)
		var invalid: Dictionary = game.inventory.serialize()
		invalid.renewable[MALFORMED_ID] = invalid.renewable[CRAB_ID]
		invalid.collectedForage[MALFORMED_ID] = invalid.collectedForage[CRAB_ID]
		result["saved"] = saved.get("saved",false)
		result["reason"] = saved.get("reason","")
		result["rejectMalformed"] = not game.inventory.validate_serialized_dict(invalid).valid
		result["ok"] = catch_record.ok and result.saved and result.rejectMalformed
	result["ok"] = result.ok and result.candidate and result.scubaDefaultOff
	print("G21_SAVE_SMOKE ",JSON.stringify(result))
	quit(0 if result.ok else 1)
