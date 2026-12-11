extends "../perf_thermal_01/runner.gd"
## TE-G32 / G32-0 baseline audit. Read-only: no resident, save or world state is written.
## Proves what the shipped data and runtime actually contain before any life-schedule change.

const G31_SLOT := "res://../handoff/g30_trial_evidence/g31/furnished.f5.json"
const CURATED := ["cafe_keeper", "grocery_keeper", "bay_fisher"]

func _run() -> void:
	_thermal_dir = OS.get_environment("TIDEHAVEN_THERM_RUN_DIR")
	if not _thermal_dir.begins_with("/tmp/"):
		printerr("G32_STRICT_RUN_DIRECTORY_REQUIRED")
		quit(2)
		return
	_mode = "audit"
	_thermal_scene = "g32_audit"
	_set_marker("cold_start")
	var clock := Timer.new()
	clock.wait_time = .25
	clock.timeout.connect(_check_abort)
	root.add_child(clock)
	clock.start()
	var scene: PackedScene = load("res://scenes/main.tscn")
	if scene == null or change_scene_to_packed(scene) != OK:
		printerr("G32_MAIN_SCENE_CANNOT_LOAD")
		quit(2)
		return
	await scene_changed
	app = current_scene
	if app == null or app.get("residents") == null:
		_data = {"manifestErrors": ["G32_SCENE_DID_NOT_INITIALIZE"], "windows": [], "checks": checks}
		await _finish_thermal(2)
		return
	pilot = app.player
	cam = pilot.camera
	for i in 30:
		await process_frame
	var manifest := _make_manifest()
	manifest["productionSourceSha"] = _arg("--g32-source", "")
	manifest["candidateOn"] = app.get("home_life") != null
	manifest["residentScheduleOn"] = app.get("resident_schedule") != null
	manifest["sessionIsIsolated"] = app.session_path == _thermal_dir.path_join("slot.json")
	var errors := _audit_errors(manifest)
	_data = {"manifest": manifest, "manifestErrors": errors, "windows": [], "checks": checks,
		"mode": _mode, "scene": _thermal_scene, "audit": _audit_baseline()}
	await _finish_thermal(0 if errors.is_empty() else 2)

func _audit_errors(m: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for k in ["g23Town", "g23R01", "g29Bicycle", "g30Cat"]:
		if not bool(m.get(k, false)):
			errors.append("MISSING_REQUIRED_FLAG:" + k)
	if m.productionSourceSha.length() != 40 or m.sourceSha.length() != 40:
		errors.append("SOURCE_SHA_MISSING")
	if not m.sessionIsIsolated:
		errors.append("UNISOLATED_SAVE_SLOT")
	if absf(float(m.scale) - 0.77) > 0.02 or int(m.cap) != 60:
		errors.append("DISPLAY_PROFILE_MISMATCH")
	return errors

func _audit_baseline() -> Dictionary:
	var town: Node3D = app.worlds.town
	var out := {
		"weather": str(app.lighting.current_weather),
		"weatherIds": ["day", "overcast", "night"],
		"actorLimit": int(app.residents.actor_limit),
		"actorCount": app.residents.actors.size(),
		"logicClock": float(app.inventory.simulated_seconds),
		"candidateSaves": _candidate_saves(),
		"g31Fixture": _file_hash(ProjectSettings.globalize_path(G31_SLOT)),
		"resolvedRouteSize": int(app.residents.r01_fisher_route_size),
		"doors": {},
		"residents": {},
	}
	var doors: Dictionary = app.worlds.get_doors_state_dict()
	for id in doors:
		for key in ["cafe_wharf", "grocery_harbor", "saltwind_tide_hall", "harbor_reading_room"]:
			if str(id).begins_with(key) and not out.doors.has(str(id)):
				out.doors[str(id)] = bool(doors[id])
	for id in CURATED:
		if not app.residents.specs.has(id):
			continue
		var spec: Dictionary = app.residents.specs[id]
		var row := {
			"name": str(spec.get("name", "")),
			"role": str(spec.get("role", "")),
			"asset": str(spec.get("asset", "")),
			"speed": float(spec.get("speed", 0.0)),
			"dialogue": str(spec.get("dialogue", "")),
			"shelterAtStart": bool(spec.get("shelterAtStart", false)),
			"hasShelterPoint": spec.has("shelterPoint"),
			"activities": spec.get("activities", []),
			"clipsDeclared": spec.get("clips", []),
			"specRouteSize": spec.route.size(),
			"specPoints": [],
		}
		for index in spec.route.size():
			var way: Dictionary = spec.route[index]
			row.specPoints.append({"index": index, "building": str(way.get("building", "")),
				"door": str(way.get("door", "")), "at": way.get("at", []), "local": way.get("local", [])})
		var actor = app.residents.actors.get(id)
		if actor == null:
			row["mounted"] = false
			out.residents[id] = row
			continue
		row.merge({
			"mounted": true,
			"actorRouteSize": actor.route.size(),
			"routeSameSource": actor.route.size() == spec.route.size(),
			"doorMetadataMatchesRoute": _door_metadata_matches(spec, actor),
			"actorPoints": _points(actor.route),
			"position": _vec(actor.global_position),
			"buildingAt": str(town.building_at(actor.global_position)) if town != null else "",
			"state": str(actor.state),
			"target": int(actor.target),
			"direction": int(actor.direction),
			"dwell": float(actor.dwell),
			"arrivals": int(actor.arrivals),
			"meters": float(actor.meters),
			"shelterPoint": _vec(actor.shelter_point) if actor.shelter_point.is_finite() else null,
			"clipsAvailable": _clips(id),
			"physicsProcess": actor.is_physics_processing(),
			"animationPlaying": str(actor.animation.current_animation) if actor.animation != null else "",
			"hasSitClip": actor.animation.has_animation("Sit") if actor.animation != null else false,
			"hasWorkClip": actor.animation.has_animation("Work") if actor.animation != null else false,
		}, true)
		out.residents[id] = row
	return out

## The shipped actor reads door metadata from spec.route[target] while walking
## actor.route. This proves whether those two lists are the same source.
func _door_metadata_matches(spec: Dictionary, actor: Node3D) -> bool:
	if spec.route.size() != actor.route.size():
		return false
	for index in spec.route.size():
		var way: Dictionary = spec.route[index]
		var world: Vector3 = actor.route[index]
		var declared: Vector3 = Vector3.ZERO
		if way.has("building"):
			declared = app.worlds.town.local_to_world(str(way.building), Vector3(
				float(way.local[0]), float(way.local[1]), float(way.local[2])))
		else:
			declared = Vector3(float(way.at[0]), float(way.at[1]), float(way.at[2]))
		if declared.distance_to(world) > 0.75:
			return false
	return true

func _clips(id: String) -> Array:
	var actor = app.residents.actors.get(id)
	if actor == null or actor.animation == null:
		return []
	return Array(actor.animation.get_animation_list())

func _candidate_saves() -> Dictionary:
	var out := {}
	for name in ["tidehaven_save_v2.json", "tidehaven_g31_candidate_save.json", "tidehaven_g23_r01_candidate_save.json"]:
		var path: String = "user://" + str(name)
		out[name] = _file_hash(path) if FileAccess.file_exists(path) else null
	out["session"] = app.session_path
	return out

func _file_hash(path: String) -> Variant:
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else null

func _points(list: Array[Vector3]) -> Array:
	var out := []
	for point in list:
		out.append(_vec(point))
	return out

func _vec(v: Vector3) -> Array:
	return [snapped(v.x, 0.02), snapped(v.y, 0.02), snapped(v.z, 0.02)]
