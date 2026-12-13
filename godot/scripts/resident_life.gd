extends Node3D
## Data defines performers, dialogue graphs, and quest rules. Inventory owns all item mutations.
## G32: one resolved waypoint list per resident is the only source for validation, walking and restore.

const Story = preload("res://scripts/coastal_story.gd")
const Actor = preload("res://scripts/resident_actor.gd")
const SPEC_PATH := "res://assets/data/residents.json"
const G33B_RESIDENTS := ["fish_shopkeeper", "repair_keeper", "craft_keeper"]
const GRAPH_PATH := "res://assets/data/resident_dialogue.json"
const TOWN_STORY_PATH := "res://assets/data/g33_town_story.json"
const TOWN_STORY_CONDITIONS := ["story_new", "story_pending", "story_done", "knows_neighbor", "reef_known"]
const EFFECTS := ["", "close", "shop", "accept", "claim"]
const CONDITIONS := ["", "available", "active", "ready", "completed", "knows_resident"]
const ACTIVITIES := ["work", "rest", "observe", "shelter"]
const CONTEXT_KEYS := ["work", "rest", "observe", "shelter", "wet", "dry"]
const R01_POINT_IDS := ["r01.street.0", "r01.street.1", "r01.street.2", "r01.entry", "r01.landing", "r01.marker"]
const NEAR_M := 30.0
const NEAR_EXIT_M := 26.0
const FAR_M := 60.0
const FAR_EXIT_M := 54.0
var host: Node3D
var specs: Dictionary = {}
var nodes: Dictionary = {}
var quests: Dictionary = {}
var actors: Dictionary = {}
var relationships: Dictionary = {}
var progress: Dictionary = {}
var poses: Dictionary = {}
var schedules: Dictionary = {}
var life: Dictionary = {}
var r01_legacy_poses_pending := false
var r01_fisher_route_size := 0
var active_id := ""
var active_node := ""
var known_before := false
var g33b_residents_enabled := false
var actor_limit := 3
var available := false
var schedule_enabled := false
var schedule_requested := false
var story := Story.new()
var relationship_tags: Array[String] = ["met"]
var town_stories: Dictionary = {}
var tiers: Dictionary = {}
var tier_counts := {"near": 0, "mid": 0, "far": 0, "transitions": 0, "physicsOn": 0, "physicsOff": 0,
	"animationPaused": 0, "resumes": 0, "logicTicks": 0}
var life_report: Dictionary = {}

func setup(scene_host: Node3D) -> void:
	host = scene_host
	story.setup()
	var residents: Variant = _read(SPEC_PATH)
	var graph: Variant = _read(GRAPH_PATH)
	var definitions_ok := residents is Dictionary and graph is Dictionary
	if definitions_ok and host.town_story_enabled:
		definitions_ok = _apply_town_story(residents, graph, _read(TOWN_STORY_PATH))
	if definitions_ok and g33b_residents_enabled:
		definitions_ok = _append_g33b(residents, graph)
		if definitions_ok:
			actor_limit = 6
	if definitions_ok and verify_definitions(residents, graph):
		available = true
		if host.worlds.g23_r01_enabled:
			var correction: Dictionary = host.worlds.TownScript.correction_definition()
			r01_fisher_route_size = correction.residentLoop.stops.size() + 3
		if host.worlds.g23_town_enabled:
			var layout: Dictionary = host.worlds.TownScript.production_definition()
			var extension: Dictionary = layout.residentExtension
			var spec: Dictionary = specs[extension.id]
			for at in extension.stops:
				spec.route.append({"at": at})
			for at in extension.townJoinPoints:
				spec.route.append({"at": at})
			var service: Dictionary = layout.buildings.filter(func(lot): return lot.id == extension.townService).front()
			for road in layout.roads:
				if road.id == extension.townRoute:
					for at in road.points:
						if float(at[2]) >= float(service.entry[2]):
							spec.route.append({"at": at})
					break
			spec.route.append({"at": service.entry})
			spec.route.append({"building": service.id, "local": [0.0, 0.06, 1.65]})
			spec.route.append({"building": service.id, "local": service.residentMarker})
			spec.activities[1] = extension.activity
			spec["initialDistrictDwell"] = float(extension.initialDwellSeconds)
	else:
		specs.clear()
		nodes.clear()
		quests.clear()
		life.clear()
		push_error("Invalid resident production data")

func _read(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _apply_town_story(residents: Dictionary, graph: Dictionary, overlay: Variant) -> bool:
	if not overlay is Dictionary or overlay.get("version") != 1:
		return false
	for row in graph.nodes:
		if not overlay.legacyNodes.has(row.id):
			return false
		var patch: Dictionary = overlay.legacyNodes[row.id]
		if row.choices.size() != patch.labels.size() or row.has("familiarText") != patch.has("familiarText"):
			return false
		row.text = patch.text
		if row.has("familiarText"):
			row.familiarText = patch.familiarText
		for i in row.choices.size():
			row.choices[i].label = patch.labels[i]
		row.choices.append_array(overlay.entryChoices.get(row.id, []))
	for resident in residents.residents:
		var replacements: Dictionary = overlay.contexts.get(resident.id, {}).duplicate()
		for line in resident.get("life", {}).get("contextLines", []):
			for key in replacements.keys():
				if line.has(key):
					line.text = replacements[key]
					replacements.erase(key)
		if not replacements.is_empty():
			return false
	for quest in graph.quests:
		if quest.id == "first_reef_visit":
			quest.rewardText = overlay.questSuccess
	graph.nodes.append_array(overlay.nodes)
	town_stories = overlay.relationshipStories
	return story.apply_town_story_text(overlay.story)

func _append_g33b(residents: Dictionary, graph: Dictionary) -> bool:
	var expansion: Variant = _read("res://assets/data/g33b_residents.json")
	var overlay: Variant = _read("res://assets/data/g33b_town_story.json")
	if not expansion is Dictionary or expansion.get("version") != 2 or not expansion.get("residents") is Array or expansion.residents.size() != 3:
		return false
	if not overlay is Dictionary or overlay.get("version") != 1 or not overlay.get("nodes") is Array or overlay.nodes.size() != 24:
		return false
	for row: Dictionary in expansion.residents:
		for activity: String in overlay.contexts[row.id]:
			var context := {"text": overlay.contexts[row.id][activity]}
			context[activity] = true
			row.life.contextLines.append(context)
	residents.residents.append_array(expansion.residents)
	graph.nodes.append_array(overlay.nodes)
	town_stories.merge(overlay.relationshipStories)
	for id in G33B_RESIDENTS:
		story.tracked["talk:" + id] = true
	return true

func _index(records: Variant) -> Dictionary:
	var indexed := {}
	if not records is Array:
		return indexed
	for row in records:
		if not row is Dictionary or not row.get("id") is String or row["id"].is_empty() or indexed.has(row["id"]):
			return {}
		indexed[row["id"]] = row
	return indexed

func verify_definitions(residents: Dictionary, graph: Dictionary) -> bool:
	var candidate_specs := _index(residents.get("residents"))
	var candidate_nodes := _index(graph.get("nodes"))
	var candidate_quests := _index(graph.get("quests"))
	if int(residents.get("version", 0)) not in [1, 2] or int(graph.get("version", 0)) not in [1, 2] or candidate_specs.is_empty() or candidate_nodes.is_empty() or candidate_quests.is_empty():
		return false
	var world = _read("res://assets/data/worlds/coastal_town_01.json")
	var reef = _read("res://assets/reef/reef-canyon-waters.json")
	var forage_ids: Array = reef.spawns.map(func(spawn): return spawn.id)
	var known_buildings: Array = world["buildings"].map(func(building): return building["instanceId"])
	if g33b_residents_enabled:
		var layouts: Dictionary = _read("res://assets/data/worlds/coastal_town_g33b.json")
		known_buildings.append_array(layouts.buildings.keys())
	for spec in candidate_specs.values():
		if not candidate_nodes.has(spec.get("dialogue")) or candidate_nodes[spec["dialogue"]].get("speaker") != spec["id"] or not spec.get("route") is Array or spec["route"].size() < 2:
			return false
		var seen_points := {}
		for waypoint in spec["route"]:
			if not waypoint is Dictionary:
				return false
			var building = waypoint.get("building", "")
			if building != "" and (building not in known_buildings or building == "cottage"):
				return false
			if not _vector_is_valid(waypoint.get("at") if building == "" else waypoint.get("local")):
				return false
			if waypoint.has("door") and (building == "" or not str(waypoint["door"]).begins_with(str(building) + ".door.")):
				return false
			if waypoint.has("id"):
				if not waypoint["id"] is String or waypoint["id"].is_empty() or seen_points.has(waypoint["id"]):
					return false
				seen_points[waypoint["id"]] = true
			if waypoint.has("porchCorrection") and (building == "" or typeof(waypoint["porchCorrection"]) not in [TYPE_INT, TYPE_FLOAT]):
				return false
		if spec.has("life") and not _validate_life(spec, seen_points):
			return false
	var tags: Array[String] = ["met"]
	for quest in candidate_quests.values():
		if not candidate_specs.has(quest.get("giver")) or quest.get("optional") != true or not quest.get("evidence") is Array or quest.evidence.is_empty():
			return false
		var item = quest.get("reward", "")
		if not item is String or (item != "" and host.inventory.get_def(item).is_empty()):
			return false
		if graph.get("version") == 1:
			quest.evidence = quest.evidence.map(func(id): return "forage:" + str(id))
		for key in quest.evidence:
			if not Story.event_key_is_valid(key):
				return false
			if key.begins_with("forage:"):
				if key.get_slice(":", 1) not in forage_ids and not story.tracked.has(key):
					return false
			elif not story.tracked.has(key):
				return false
		var tag = quest.get("relationshipTag", "")
		if not tag is String or (tag != "" and not tag.is_valid_identifier()):
			return false
		if tag != "" and tag not in tags:
			tags.append(tag)
	for speaker in town_stories:
		var state: Dictionary = town_stories[speaker]
		if not candidate_specs.has(speaker) or not state.get("first") is Array or state.first.size() != 2 or not state.has("done"):
			return false
		for tag in state.first + [state.done]:
			if not tag is String or not tag.is_valid_identifier() or not tag.begins_with("g33_") or tag in tags:
				return false
			tags.append(tag)
	for row in candidate_nodes.values():
		if not candidate_specs.has(row.get("speaker")) or not row.get("text") is String or not row.get("choices") is Array or row["choices"].is_empty():
			return false
		var speaker: String = row.speaker
		var story_state: Dictionary = town_stories.get(speaker, {})
		if row.has("textByTag"):
			var lines: Variant = row.textByTag
			if story_state.is_empty() or not lines is Dictionary or lines.size() != 2 or not story_state.first.all(func(tag): return lines.get(tag) is String and not lines[tag].is_empty()):
				return false
		var labels := {}
		for choice in row["choices"]:
			if not choice is Dictionary or not choice.get("label") is String or labels.has(choice.get("label")):
				return false
			labels[choice["label"]] = true
			var next = choice.get("next", "")
			var effect = choice.get("effect", "")
			var condition = choice.get("when", "")
			var story_condition: bool = condition in TOWN_STORY_CONDITIONS and not story_state.is_empty()
			if effect not in EFFECTS or (condition not in CONDITIONS and not story_condition) or (effect in ["", "accept", "claim"] and next == ""):
				return false
			if next != "" and (not candidate_nodes.has(next) or candidate_nodes[next].get("speaker") != row["speaker"]):
				return false
			if condition == "knows_resident" and not candidate_specs.has(choice.get("resident")):
				return false
			if condition == "story_pending" and choice.get("tag") not in story_state.first:
				return false
			if choice.has("setTag"):
				if story_state.is_empty() or condition != "" or not row.id.begins_with("g33_"):
					return false
				var tag: Variant = choice.setTag
				if (effect == "close" and tag != story_state.done) or (effect == "" and tag not in story_state.first) or effect not in ["", "close"]:
					return false
			if effect in ["accept", "claim"] or (not story_condition and condition not in ["", "knows_resident"]):
				var quest_id = choice.get("quest")
				if not candidate_quests.has(quest_id) or candidate_quests[quest_id].get("giver") != row["speaker"]:
					return false
	if not _validate_graph_paths(candidate_specs, candidate_nodes):
		return false
	relationship_tags = tags
	specs = candidate_specs
	nodes = candidate_nodes
	quests = candidate_quests
	life = {}
	for id in specs:
		if specs[id].has("life"):
			life[id] = specs[id]["life"]
	schedule_enabled = schedule_requested and not life.is_empty()
	return true

## Life data is optional, but when present it must be finite, semantic and uniquely keyed.
func _validate_life(spec: Dictionary, waypoints: Dictionary) -> bool:
	var row: Dictionary = spec["life"]
	if not row.get("points") is Array or row["points"].size() < 3:
		return false
	# The R01 fisher route is generated from the surveyed street loop, so its point ids are
	# declared here instead of duplicating 44 waypoints in the data table.
	var allowed := waypoints.duplicate()
	if str(spec.get("id", "")) == "bay_fisher":
		for point_id in R01_POINT_IDS:
			allowed[point_id] = true
	var ids := {}
	for point in row["points"]:
		if not point is Dictionary or not point.get("id") is String or point["id"].is_empty() or ids.has(point["id"]):
			return false
		ids[point["id"]] = true
		if not allowed.has(point["id"]):
			return false
		if str(point.get("activity", "")) not in ACTIVITIES:
			return false
		var dwell = point.get("dwell", 0.0)
		if typeof(dwell) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(dwell)) or float(dwell) < 1.0 or float(dwell) > 600.0:
			return false
		if not point.get("clip", "") is String or str(point["clip"]).is_empty():
			return false
		if not _vector_is_valid([point.get("lookYaw", 0.0), 0.0, 0.0]):
			return false
		var point_shelter: Variant = point.get("shelterAt", "")
		if not point_shelter is String:
			return false
		if str(point_shelter) != "" and not ids.has(str(point_shelter)) and not allowed.has(str(point_shelter)):
			return false
	if str(row.get("shelterAt", "")) != "" and not ids.has(str(row.get("shelterAt", ""))):
		return false
	for line in row.get("contextLines", []):
		if not line is Dictionary or not line.get("text") is String or str(line.text).is_empty():
			return false
		var keys: int = 0
		for key in CONTEXT_KEYS:
			if line.has(key) and bool(line[key]):
				keys += 1
		if keys == 0:
			return false
	return true

func _validate_graph_paths(people: Dictionary, graph: Dictionary) -> bool:
	var reached := {}
	var exits := {}
	var queue: Array = people.values().map(func(spec): return spec.dialogue)
	while not queue.is_empty():
		var id: String = queue.pop_back()
		if reached.has(id):
			continue
		reached[id] = true
		if not graph[id].choices.any(func(choice): return choice.get("when", "") == ""):
			return false
		for choice in graph[id].choices:
			if choice.has("next"):
				queue.append(choice.next)
			if choice.get("effect") in ["close", "shop"] and choice.get("when", "") == "":
				exits[id] = true
	if reached.size() != graph.size():
		return false
	for pass_index in graph.size():
		for id in graph:
			if graph[id].choices.any(func(choice): return choice.get("when", "") == "" and exits.has(choice.get("next"))):
				exits[id] = true
	return exits.size() == graph.size()

func _vector_is_valid(value: Variant) -> bool:
	return value is Array and value.size() == 3 and value.all(func(x): return typeof(x) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(x)) and absf(float(x)) <= 500.0)

func unmount() -> void:
	end_dialogue()
	for id in actors:
		poses[id] = actors[id].snapshot()
		remove_child(actors[id])
		actors[id].queue_free()
	actors.clear()
	tiers.clear()

func mount(town: Node3D) -> void:
	if not available or town == null:
		return
	for id in specs:
		if actors.size() >= actor_limit:
			break
		var spec: Dictionary = specs[id]
		var records := _resolve(id, town)
		if records.is_empty():
			continue
		var corrected: bool = not town.correction.is_empty()
		if corrected and id != "bay_fisher" and town.correction.retiredLots.has(spec.route[0].building):
			var store_id: String = spec.route[0].building
			var yaw_delta: float = town.records[store_id].node.global_rotation.y - float(town.correction.retiredLots[store_id].yaw)
			spec = spec.duplicate()
			spec.lookYaw = spec.lookYaw.map(func(yaw): return yaw + yaw_delta)
			for index in records.size():
				if records[index].has("lifeLook"):
					records[index].lookYaw = float(records[index].lifeLook) + yaw_delta
		var asset := load("res://assets/residents/%s.glb" % spec["asset"]) as PackedScene
		if asset == null:
			continue
		var actor := Actor.new()
		if not actor.setup(spec, records, host.worlds, host.player, asset):
			actor.free()
			continue
		actor.shelter_index = _shelter_index(id, records)
		add_child(actor)
		if poses.has(id):
			_restore_mounted_pose(town, id, actor, poses[id], r01_legacy_poses_pending)
		elif schedules.has(id):
			actor.restore(pose_from_schedule(id, records))
		elif spec.has("initialDistrictDwell"):
			var at: Vector3 = records.back().world + Vector3.UP * 0.06
			actor.restore({"at":[at.x,at.y,at.z], "yaw":float(spec.lookYaw[1]), "target":records.size()-1, "direction":-1, "dwell":spec.initialDistrictDwell})
		actors[id] = actor
		if r01_legacy_poses_pending and poses.has(id):
			poses[id] = actor.snapshot()
	if g33b_residents_enabled and actors.size() != actor_limit:
		push_error("G33-B resident mount incomplete: %d/%d" % [actors.size(), actor_limit])
	r01_legacy_poses_pending = false

## Resolve every resident waypoint once: world position, door, stable id and life semantics.
func _resolve(id: String, town: Node3D) -> Array[Dictionary]:
	var spec: Dictionary = specs[id]
	var out: Array[Dictionary] = []
	var corrected: bool = not town.correction.is_empty()
	var semantics: Array = life.get(id, {}).get("points", []) if schedule_enabled else []
	var by_id := {}
	for point in semantics:
		by_id[str(point.id)] = point
	var porch: Array = town.correction.get("cafePorchRoute", []) if corrected else []
	var ids: Array = []
	var worlds: Array = []
	var doors: Array = []
	var buildings: Array = []
	if corrected and id == "bay_fisher":
		var points: Array[Vector3] = town.corrected_resident_route()
		for index in points.size():
			ids.append(R01_POINT_IDS[index] if index < R01_POINT_IDS.size() else "r01.extra.%d" % index)
			worlds.append(points[index])
			doors.append("")
			buildings.append("saltwind_tide_hall" if index >= 4 else "")
	else:
		for waypoint in spec["route"]:
			# Candidate-only connection points never appear when the candidate is off.
			if not schedule_enabled and bool(waypoint.get("g32", false)):
				continue
			var building: String = str(waypoint.get("building", ""))
			var at: Vector3
			if building == "":
				at = _point(waypoint["at"])
			elif waypoint.get("shopApproach", false):
				at = town.records[building].walkableEntry
			elif waypoint.has("porchCorrection") and not porch.is_empty():
				at = town.local_to_world(building, _point(porch[int(waypoint.porchCorrection)]))
			else:
				at = town.local_to_world(building, _point(waypoint["local"]))
			ids.append(str(waypoint.get("id", "%s.route.%d" % [id, ids.size()])))
			worlds.append(at)
			doors.append(str(waypoint.get("door", "")))
			buildings.append(building)
	var matched := 0
	for index in ids.size():
		var point: Dictionary = by_id.get(ids[index], {})
		var record := {"index": index, "id": str(ids[index]), "world": worlds[index], "door": str(doors[index]),
			"building": str(buildings[index]), "activity": "", "dwell": 0.0, "clip": "Idle",
			"lookYaw": 0.0, "shelter": false, "indoor": false}
		if not point.is_empty():
			matched += 1
			record.activity = str(point.get("activity", ""))
			record.dwell = float(point.get("dwell", 0.0))
			record.clip = str(point.get("clip", "Idle"))
			record.shelter = bool(point.get("shelter", false))
			record.indoor = bool(point.get("indoor", false))
			record["lifeLook"] = float(point.get("lookYaw", 0.0))
			record.lookYaw = float(point.get("lookYaw", 0.0))
		out.append(record)
	var semantic_total: int = semantics.size()
	life_report[id] = {"points": semantic_total, "matched": matched, "resolved": out.size(),
		"complete": semantic_total > 0 and matched == semantic_total}
	return out

func _shelter_index(id: String, records: Array[Dictionary]) -> int:
	var row: Dictionary = life.get(id, {})
	var target: String = str(row.get("shelterAt", ""))
	if target.is_empty():
		return -1
	for index in records.size():
		if str(records[index].id) == target:
			return index
	return -1

func _restore_mounted_pose(town: Node3D, id: String, actor: CharacterBody3D, saved: Dictionary, migrate_layout: bool,
		preserve_supported_pose := false) -> void:
	var pose := _migrated_r01_pose(town, id, saved, actor.route) if migrate_layout else saved
	var preserve: bool = preserve_supported_pose and not migrate_layout and actor.schedule
	if not preserve:
		pose = _migrate_retired_rest(town, id, actor, pose)
	if schedules.has(id) and actor.schedule:
		var row: Dictionary = schedules[id]
		pose = {"at": pose.at, "yaw": pose.yaw, "target": int(row.get("index", pose.target)),
			"direction": pose.direction, "dwell": float(row.get("dwell", pose.dwell)),
			"point": str(row.get("point", "")), "phase": int(row.get("phase", 0))}
	actor.restore(pose, preserve)

## A G31-era save can restore a full porch dwell on the retired cafe door axis.
func _migrate_retired_rest(town: Node3D, id: String, actor: CharacterBody3D, pose: Dictionary) -> Dictionary:
	if id != "cafe_keeper" or not town.correction.has("cafePorchRoute") or float(pose.get("dwell", 0.0)) <= 0.0:
		return pose
	var retired: Dictionary = town.correction.get("retiredResidentRests", {}).get(id, {})
	if retired.is_empty():
		return pose
	var local: Vector3 = town.world_to_local(str(retired.building), _point(pose.at))
	if Vector2(local.x - float(retired.local[0]), local.z - float(retired.local[2])).length() >= 0.30:
		return pose
	var porch_index: int = -1
	for index in actor.records.size():
		if str(actor.records[index].get("id", "")) == "cafe.porch.end":
			porch_index = index
	if porch_index < 0:
		return pose
	var rest: Vector3 = actor.route[porch_index]
	var migrated: Dictionary = pose.duplicate()
	migrated.at = [rest.x, rest.y, rest.z]
	migrated.target = porch_index
	return migrated

func _migrated_r01_pose(town: Node3D, id: String, old: Dictionary, route: Array[Vector3]) -> Dictionary:
	var pose := old.duplicate()
	if id == "bay_fisher":
		var at := _point(old.at)
		if town.building_at(at) != "saltwind_tide_hall":
			at = route.back() + Vector3.UP * 0.05
		pose.merge({"at":[at.x,at.y,at.z], "target":route.size() - 1, "direction":-1}, true)
	else:
		var store_id: String = specs[id].route[0].building
		var moved: Dictionary = town.migrate_legacy_town_position(_point(old.at), float(old.yaw), store_id)
		if not moved.is_empty():
			pose.merge({"at":moved.at,"yaw":moved.yaw}, true)
	return pose

func _point(arr: Array) -> Vector3:
	return Vector3(float(arr[0]),float(arr[1]),float(arr[2]))

func find_resident(eye: Vector3, heading: Vector3, space: PhysicsDirectSpaceState3D) -> String:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + heading * 2.75, Actor.BODY_LAYER | 1))
	if hit.is_empty() or not (hit.collider is Actor):
		return ""
	return str(hit.collider.specification.id)

func begin_dialogue(id: String) -> void:
	if not actors.has(id) or host.life_ui == null:
		return
	active_id = id
	active_node = specs[id]["dialogue"]
	known_before = relationships.has(id)
	if not known_before:
		relationships[id] = ["met"]
	story.record("talk", id)
	actors[id].begin_talk()
	_render()

func end_dialogue() -> void:
	if actors.has(active_id):
		actors[active_id].talking = false
		actors[active_id].resume_activity()
	active_id = ""
	active_node = ""

## Read-only daily context for the dialogue seam.
## Precedence: wet outdoors, then the current activity, then a covered rest, then weather.
func context_for(id: String) -> String:
	if not actors.has(id):
		return ""
	var actor = actors[id]
	if not actor.schedule:
		return ""
	var info: Dictionary = actor.context()
	var lines: Array = life.get(id, {}).get("contextLines", [])
	if bool(info.wet) and not bool(info.indoor):
		var wet := _first_line(lines, "wet")
		if wet != "":
			return wet
	var own := _first_line(lines, str(info.activity))
	if own != "":
		return own
	if bool(info.shelter):
		var rest := _first_line(lines, "rest")
		if rest != "":
			return rest
	return _first_line(lines, "wet" if bool(info.wet) else "dry")

func _first_line(lines: Array, key: String) -> String:
	for line in lines:
		if line.has(key):
			return str(line.text)
	return ""

func _phase(id: String) -> String:
	return progress.get(id, {}).get("phase", "available")

func _ready_for_claim(id: String) -> bool:
	return _phase(id) == "active" and quests[id]["evidence"].any(_has_event)

func _has_event(key: String) -> bool:
	if story.facts.has(key):
		return true
	return key.begins_with("forage:") and host.inventory.collected_forage.has(key.get_slice(":", 1))

func _shown(choice: Dictionary) -> bool:
	var condition: String = choice.get("when", "")
	if condition == "":
		return true
	if condition == "knows_resident":
		return relationships.has(choice["resident"])
	if condition in TOWN_STORY_CONDITIONS:
		var state: Dictionary = town_stories[active_id]
		var tags: Array = relationships[active_id]
		var done: bool = state.done in tags
		match condition:
			"story_new":
				return not done and not state.first.any(func(tag): return tag in tags)
			"story_pending":
				return not done and choice.tag in tags
			"story_done":
				return done
			"knows_neighbor":
				return relationships.has("cafe_keeper") or relationships.has("grocery_keeper")
			"reef_known":
				return _phase("first_reef_visit") == "completed" or quests["first_reef_visit"].evidence.any(_has_event)
	var id: String = choice["quest"]
	return _ready_for_claim(id) if condition == "ready" else _phase(id) == condition

func _record_story_choice(tag: String) -> bool:
	var state: Dictionary = town_stories[active_id]
	var tags: Array = relationships[active_id]
	if state.done in tags:
		return false
	var has_first: bool = state.first.any(func(first): return first in tags)
	if (tag == state.done) != has_first:
		return false
	tags.append(tag)
	return true

func _render() -> void:
	var spec: Dictionary = specs[active_id]
	var row: Dictionary = nodes[active_node]
	var labels: Array[String] = []
	var options: Array[Callable] = []
	for choice in row["choices"]:
		if _shown(choice):
			labels.append(choice["label"])
			options.append(_choose.bind(active_node, choice))
	var line: String = row.get("familiarText", row["text"]) if known_before else row["text"]
	for tag in relationships[active_id]:
		line = row.get("textByTag", {}).get(tag, line)
	var context := context_for(active_id) if town_stories.is_empty() or active_node == spec.dialogue else ""
	host.life_ui.present_dialogue(spec["name"] + " · " + spec["role"], line, labels, options, context)

func _choose(from_node: String, choice: Dictionary) -> void:
	if active_node != from_node or not nodes[from_node].choices.has(choice) or not _shown(choice):
		return
	if choice.has("setTag") and not _record_story_choice(choice.setTag):
		return
	var effect: String = choice.get("effect", "")
	var id: String = choice.get("quest", "")
	story.record("choice", from_node)
	match effect:
		"close":
			host.life_ui.close_all_panels()
			return
		"shop":
			host.life_ui.close_all_panels()
			host.life_ui.open_shop()
			return
		"accept":
			if _phase(id) != "available":
				return
			progress[id] = {"phase":"active"}
		"claim":
			var result := commit_reward(id)
			if not result.ok:
				host.life_ui.show_toast(result.message, 4.5)
				return
			host.life_ui.set_has_save(true)
			host.life_ui.show_toast(result.message, 4.5)
	active_node = choice["next"]
	_render()

func reward_id(id: String) -> String:
	return "quest_reward_" + id

func commit_reward(id: String, save_path: String = "", failure_options: Dictionary = {}) -> Dictionary:
	if not quests.has(id) or not _ready_for_claim(id):
		return {"ok":false,"message":"目前没有可以领取的奖励。"}
	var snapshot: Dictionary = host.inventory.snapshot_state()
	var item: String = quests[id]["reward"]
	var token := reward_id(id)
	if item != "" and not host.inventory.add_item(item, 1, {"instanceId":token}).ok:
		return {"ok":false,"message":"背包里的这类物品已满。腾出位置后还可以来领。"}
	var giver: String = quests[id].giver
	var previous_tags: Array = relationships.get(giver, ["met"]).duplicate()
	var tag: String = quests[id].get("relationshipTag", "")
	if tag != "" and tag not in previous_tags:
		relationships[giver] = previous_tags + [tag]
	progress[id] = {"phase":"completed", "rewardId":token}
	var saved: Dictionary = host.save_session_state(save_path, failure_options)
	if not saved.saved:
		push_warning("Resident reward transaction rolled back: " + str(saved.get("reason", "")))
		host.inventory.restore_snapshot(snapshot)
		relationships[giver] = previous_tags
		progress[id] = {"phase":"active"}
		return {"ok":false,"message":"奖励未保存，请重试。"}
	return {"ok":true,"message":str(quests[id].get("rewardText", "进度已保存。"))}

func reset() -> void:
	end_dialogue()
	relationships.clear()
	progress.clear()
	poses.clear()
	schedules.clear()
	tiers.clear()
	r01_legacy_poses_pending = false
	story.reset()

func serialize() -> Dictionary:
	var latest := poses.duplicate(true)
	for id in actors:
		latest[id] = actors[id].snapshot()
	var out := {"version":2,"relationships":relationships.duplicate(true),"quests":progress.duplicate(true),"poses":latest,"story":story.serialize()}
	if schedule_enabled:
		var rows := {}
		for id in latest:
			var pose: Dictionary = latest[id]
			if not pose.has("point"):
				continue
			rows[id] = {"point": str(pose.point), "phase": int(pose.get("phase", 0)),
				"dwell": maxf(float(pose.get("dwell", 0.0)), 0.0), "index": int(pose.get("target", 0))}
		if not rows.is_empty() or g33b_residents_enabled:
			out.version = 3
			out["schedules"] = rows
	return out

static func has_g33b_state(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	for section in ["relationships", "poses", "schedules"]:
		var rows: Variant = value.get(section)
		if rows is Dictionary and G33B_RESIDENTS.any(func(id): return rows.has(id)):
			return true
	var relations: Variant = value.get("relationships")
	if relations is Dictionary:
		for tags in relations.values():
			if tags is Array and tags.any(func(tag): return tag is String and (
					tag.begins_with("g33_fish_") or tag.begins_with("g33_repair_") or tag.begins_with("g33_craft_"))):
				return true
	var coastal: Variant = value.get("story")
	if coastal is Dictionary and coastal.get("facts") is Dictionary:
		return G33B_RESIDENTS.any(func(id): return coastal.facts.has("talk:" + id))
	return false

static func has_town_story_tags(value: Variant) -> bool:
	if not value is Dictionary or not value.get("relationships") is Dictionary:
		return false
	for tags in value.relationships.values():
		if tags is Array and tags.any(func(tag): return tag is String and tag.begins_with("g33_")):
			return true
	return false

func valid_town_story_tags(value: Variant) -> bool:
	if not has_town_story_tags(value):
		return true
	for id in value.relationships:
		var tags: Variant = value.relationships[id]
		if not tags is Array:
			continue
		var state: Dictionary = town_stories.get(id, {})
		var own: Array = state.first + [state.done] if not state.is_empty() else []
		var seen := {}
		for tag in tags:
			if tag is String and tag.begins_with("g33_"):
				if tag not in own or seen.has(tag):
					return false
				seen[tag] = true
		if seen.is_empty():
			continue
		var selected: int = state.first.filter(func(tag): return seen.has(tag)).size()
		if selected > 1 or (seen.has(state.done) and selected != 1):
			return false
	return true

## Accepts v1/v2 saves unchanged. A v3 save only parses when this candidate owns the life data.
func validate(value: Variant, corrected_layout := false) -> bool:
	if not value is Dictionary or float(value.get("version", 0)) not in [1.0, 2.0, 3.0]:
		return _invalid("VAL")
	for section in ["relationships", "quests", "poses"]:
		if not value.get(section) is Dictionary:
			return _invalid("VAL")
	var legacy: bool = int(value.version) == 1
	if not legacy and not story.validate(value.get("story")):
		return _invalid("VAL")
	if int(value.version) == 3 and (not schedule_enabled or not value.get("schedules") is Dictionary):
		return _invalid("VAL")
	for id in value.relationships:
		var tags = value.relationships[id]
		if not specs.has(id):
			return _invalid("VAL")
		if legacy:
			if tags != "met":
				return _invalid("VAL")
		elif not tags is Array or not "met" in tags or not tags.all(func(tag): return tag in relationship_tags) or tags.size() > relationship_tags.size():
			return _invalid("VAL")
		if g33b_residents_enabled and tags is Array:
			var unique := {}
			for tag in tags:
				if unique.has(tag):
					return _invalid("DUPLICATE_RELATIONSHIP_TAG")
				unique[tag] = true
	if not valid_town_story_tags(value):
		return _invalid("VAL")
	for id in value.quests:
		var record = value.quests[id]
		if not quests.has(id) or not record is Dictionary or record.get("phase") not in ["active", "completed"] or not value.relationships.has(quests[id]["giver"]):
			return _invalid("VAL")
		if record.phase == "completed" and record.get("rewardId") != reward_id(id):
			return _invalid("VAL")
	for id in value.poses:
		var record = value.poses[id]
		if not specs.has(id) or not record is Dictionary or not _vector_is_valid(record.get("at")):
			return _invalid("VAL")
		for key in ["target", "direction", "yaw", "dwell"]:
			if typeof(record.get(key)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(record[key])):
				return _invalid("VAL")
		var point_count: int = _route_point_count(str(id), corrected_layout)
		if record.target < 0 or record.target >= point_count or record.target != int(record.target) or absf(float(record.direction)) != 1.0 or record.dwell < 0 or record.dwell > 600:
			return _invalid("VAL")
	if int(value.version) == 3 and not _validate_schedules(value.schedules, corrected_layout):
		return _invalid("VAL")
	return true

func _invalid(tag: String) -> bool:
	push_warning("RESIDENT_LIFE_INVALID:" + tag)
	return false

## One resolved route size for restored poses and schedule rows alike. The corrected R01
## fisher corridor has six resolved points while the raw table still lists five, so a
## row bound to the raw table refused every save made while the fisher heads for r01.marker.
func _route_point_count(id: String, corrected_layout: bool) -> int:
	return r01_fisher_route_size if corrected_layout and id == "bay_fisher" else specs[id].route.size()

func _validate_schedules(rows: Dictionary, corrected_layout := false) -> bool:
	for id in rows:
		var row: Variant = rows[id]
		if not specs.has(id) or not life.has(id) or not row is Dictionary:
			return _invalid("SCHEDULE_OWNER:" + str(id))
		var point: String = str(row.get("point", ""))
		if not _life_ids(id).has(point):
			return _invalid("SCHEDULE_POINT:%s:%s" % [str(id), point])
		# A save is always read back through JSON, so integral floats are the normal form.
		var phase_value: Variant = row.get("phase")
		var phase_index: int = int(phase_value) if typeof(phase_value) in [TYPE_INT, TYPE_FLOAT] else -1
		if phase_index < 0 or phase_index >= life[id].points.size() or float(phase_value) != float(phase_index):
			return _invalid("SCHEDULE_PHASE:%s:%s" % [str(id), str(phase_value)])
		var route_value: Variant = row.get("index")
		var route_index: int = int(route_value) if typeof(route_value) in [TYPE_INT, TYPE_FLOAT] else -1
		var route_size: int = _route_point_count(str(id), corrected_layout)
		if route_index < 0 or route_index >= route_size or float(route_value) != float(route_index):
			return _invalid("SCHEDULE_INDEX:%s:%s/%d" % [str(id), str(route_value), route_size])
		if typeof(row.get("dwell")) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(row.get("dwell"))) or float(row.get("dwell")) < 0.0 or float(row.get("dwell")) > 600.0:
			return _invalid("SCHEDULE_DWELL:%s:%s" % [str(id), str(row.get("dwell"))])
	return true

func _life_ids(id: String) -> Dictionary:
	var out := {}
	for point in life.get(id, {}).get("points", []):
		out[str(point.id)] = true
	return out

func restore(saved: Dictionary, migrate_r01_poses := false, preserve_supported_pose := false) -> void:
	reset()
	relationships = saved.get("relationships", {}).duplicate(true)
	for id in relationships:
		if relationships[id] is String and relationships[id] == "met":
			relationships[id] = ["met"]
	story.restore(saved.get("story", {}))
	progress = saved.get("quests", {}).duplicate(true)
	poses = saved.get("poses", {}).duplicate(true)
	schedules = saved.get("schedules", {}).duplicate(true)
	r01_legacy_poses_pending = migrate_r01_poses and host.worlds.town == null and not poses.is_empty()
	for id in actors:
		var actor = actors[id]
		if poses.has(id):
			_restore_mounted_pose(host.worlds.town, id, actor, poses[id], migrate_r01_poses,
				preserve_supported_pose and int(saved.get("version", 0)) == 3)
			poses[id] = actor.snapshot()
		else:
			var anchor: int = actor.route.size() - 1 if migrate_r01_poses and id == "bay_fisher" else 0
			var at: Vector3 = actor.route[anchor] + Vector3.UP * 0.06
			actor.restore({"at":[at.x,at.y,at.z],"target":anchor,"direction":-1 if anchor else 1,"yaw":specs[id].lookYaw[0],"dwell":specs[id].stopsSeconds[0]})

func pose_from_schedule(id: String, records: Array[Dictionary]) -> Dictionary:
	var row: Dictionary = schedules.get(id, {})
	var index := clampi(int(row.get("index", records.size() - 1)), 0, records.size() - 1)
	var at: Vector3 = records[index].world + Vector3.UP * 0.06
	return {"at": [at.x, at.y, at.z], "yaw": float(records[index].get("lookYaw", 0.0)), "target": index,
	# R01: no minimum dwell. A saved traveller (dwell 0) keeps walking instead of being
	# credited with the stop it was heading for.
		"direction": 1, "dwell": maxf(float(row.get("dwell", 0.0)), 0.0),
		"point": str(row.get("point", "")), "phase": int(row.get("phase", 0))}

## Bounded layer switch, idempotent per tier: near = full physics and animation;
## mid = physics kept, skeleton paused; far = physics stopped, skeleton paused.
## Each tier sets its own target state, so it never depends on the tier before it
## (R01: far -> mid used to leave the body frozen). far leaves the resident standing
## where it really is; a frozen far tier is not a background schedule.
func _process(_delta: float) -> void:
	if not schedule_enabled or actors.is_empty() or host.player == null or host.life_ui == null:
		return
	var cam: Vector3 = host.player.camera.global_position
	var town_active: bool = host.current_world == "town"
	tier_counts.logicTicks = int(tier_counts.logicTicks) + 1
	for id in actors:
		var actor = actors[id]
		if not actor.schedule:
			continue
		var distance: float = actor.global_position.distance_to(cam)
		var current: String = str(tiers.get(id, "near"))
		var next := current
		match current:
			"near":
				if not town_active or distance > FAR_M:
					next = "far"
				elif distance > NEAR_M:
					next = "mid"
			"mid":
				if not town_active or distance > FAR_M:
					next = "far"
				elif distance <= NEAR_EXIT_M:
					next = "near"
			_:
				if town_active and distance <= FAR_EXIT_M:
					next = "near" if distance <= NEAR_EXIT_M else "mid"
		if next != current or not tiers.has(id):
			_apply_tier(actor, id, next)

func _apply_tier(actor: CharacterBody3D, id: String, tier: String) -> void:
	tiers[id] = tier
	tier_counts[tier] = int(tier_counts[tier]) + 1
	tier_counts.transitions = int(tier_counts.transitions) + 1
	match tier:
		"near":
			if not actor.is_physics_processing():
				actor.set_physics_process(true)
				tier_counts.physicsOn = int(tier_counts.physicsOn) + 1
				tier_counts.resumes = int(tier_counts.resumes) + 1
			if actor.animation != null:
				actor.animation.speed_scale = 1.0
		"mid":
			if not actor.is_physics_processing():
				actor.set_physics_process(true)
				tier_counts.physicsOn = int(tier_counts.physicsOn) + 1
				tier_counts.resumes = int(tier_counts.resumes) + 1
			if actor.animation != null and actor.animation.speed_scale != 0.0:
				actor.animation.speed_scale = 0.0
				tier_counts.animationPaused = int(tier_counts.animationPaused) + 1
		"far":
			if actor.is_physics_processing():
				actor.set_physics_process(false)
				tier_counts.physicsOff = int(tier_counts.physicsOff) + 1
			if actor.animation != null and actor.animation.speed_scale != 0.0:
				actor.animation.speed_scale = 0.0
				tier_counts.animationPaused = int(tier_counts.animationPaused) + 1

func schedule_report() -> Dictionary:
	var rows := {}
	for id in actors:
		var actor = actors[id]
		var stop: Dictionary = actor._stop() if actor.schedule else {}
		rows[id] = {"tier": str(tiers.get(id, "unset")), "schedule": actor.schedule,
			"point": str(stop.get("id", "")), "activity": str(stop.get("activity", "")),
			"phase": int(actor.phase), "target": int(actor.target), "walkGoal": int(actor.walk_goal),
			"dwell": snapped(float(actor.dwell), 0.01), "state": str(actor.state),
			"shelterIndex": int(actor.shelter_index), "sheltering": bool(actor.sheltering),
		"shelterArrived": bool(actor.shelter_arrived), "shelterLegs": int(actor.shelter_legs),
		"resumePhase": int(actor.resume_phase), "grounded": actor.is_on_floor(),
			"arrivals": int(actor.arrivals), "meters": snapped(float(actor.meters), 0.01),
			"clip": str(actor.animation.current_animation) if actor.animation != null else "",
			"physics": actor.is_physics_processing(),
			"pos": [snappedf(actor.global_position.x, 0.02), snappedf(actor.global_position.y, 0.02),
				snappedf(actor.global_position.z, 0.02)],
			"animationSpeed": float(actor.animation.speed_scale) if actor.animation != null else -1.0}
	return {"tiers": rows, "counts": tier_counts.duplicate(true), "resolved": life_report.duplicate(true)}
