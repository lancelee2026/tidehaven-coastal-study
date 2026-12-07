extends Node3D
## Data defines performers, dialogue graphs, and quest rules. Inventory owns all item mutations.

const Story = preload("res://scripts/coastal_story.gd")
const Actor = preload("res://scripts/resident_actor.gd")
const SPEC_PATH := "res://assets/data/residents.json"
const GRAPH_PATH := "res://assets/data/resident_dialogue.json"
const EFFECTS := ["", "close", "shop", "accept", "claim"]
const CONDITIONS := ["", "available", "active", "ready", "completed", "knows_resident"]
var host: Node3D
var specs: Dictionary = {}
var nodes: Dictionary = {}
var quests: Dictionary = {}
var actors: Dictionary = {}
var relationships: Dictionary = {}
var progress: Dictionary = {}
var poses: Dictionary = {}
var r01_legacy_poses_pending := false
var r01_fisher_route_size := 0
var active_id := ""
var active_node := ""
var known_before := false
var actor_limit := 3
var available := false
var story := Story.new()
var relationship_tags: Array[String] = ["met"]

func setup(scene_host: Node3D) -> void:
	host = scene_host
	story.setup()
	var residents: Variant = _read(SPEC_PATH)
	var graph: Variant = _read(GRAPH_PATH)
	if residents is Dictionary and graph is Dictionary and verify_definitions(residents, graph):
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
		push_error("Invalid resident production data")

func _read(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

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
	if residents.get("version") != 1 or graph.get("version") not in [1.0,2.0] and graph.get("version") not in [1,2] or candidate_specs.is_empty() or candidate_nodes.is_empty() or candidate_quests.is_empty():
		return false
	var world = _read("res://assets/data/worlds/coastal_town_01.json")
	var reef = _read("res://assets/reef/reef-canyon-waters.json")
	var forage_ids: Array = reef.spawns.map(func(spawn): return spawn.id)
	var known_buildings: Array = world["buildings"].map(func(building): return building["instanceId"])
	for spec in candidate_specs.values():
		if not candidate_nodes.has(spec.get("dialogue")) or candidate_nodes[spec["dialogue"]].get("speaker") != spec["id"] or not spec.get("route") is Array or spec["route"].size() < 2:
			return false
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
	for row in candidate_nodes.values():
		if not candidate_specs.has(row.get("speaker")) or not row.get("text") is String or not row.get("choices") is Array or row["choices"].is_empty():
			return false
		var labels := {}
		for choice in row["choices"]:
			if not choice is Dictionary or not choice.get("label") is String or labels.has(choice.get("label")):
				return false
			labels[choice["label"]] = true
			var next = choice.get("next", "")
			var effect = choice.get("effect", "")
			var condition = choice.get("when", "")
			if effect not in EFFECTS or condition not in CONDITIONS or (effect in ["", "accept", "claim"] and next == ""):
				return false
			if next != "" and (not candidate_nodes.has(next) or candidate_nodes[next].get("speaker") != row["speaker"]):
				return false
			if condition == "knows_resident" and not candidate_specs.has(choice.get("resident")):
				return false
			if effect in ["accept", "claim"] or condition not in ["", "knows_resident"]:
				var quest_id = choice.get("quest")
				if not candidate_quests.has(quest_id) or candidate_quests[quest_id].get("giver") != row["speaker"]:
					return false
	if not _validate_graph_paths(candidate_specs, candidate_nodes):
		return false
	relationship_tags = tags
	specs = candidate_specs
	nodes = candidate_nodes
	quests = candidate_quests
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

func mount(town: Node3D) -> void:
	if not available or town == null:
		return
	for id in specs:
		if actors.size() >= actor_limit:
			break
		var spec: Dictionary = specs[id]
		var points: Array[Vector3] = []
		for waypoint in spec["route"]:
			if waypoint.has("building"):
				points.append(town.local_to_world(waypoint["building"], _point(waypoint["local"])))
			else:
				points.append(_point(waypoint["at"]))
		var corrected: bool = not town.correction.is_empty()
		var is_fisher: bool = id == "bay_fisher"
		if corrected:
			if is_fisher:
				points = town.corrected_resident_route()
			else:
				var store_id: String = spec.route[0].building
				var yaw_delta: float = town.records[store_id].node.global_rotation.y - float(town.correction.retiredLots[store_id].yaw)
				spec = spec.duplicate()
				spec.lookYaw = spec.lookYaw.map(func(yaw): return yaw + yaw_delta)
				if id == "cafe_keeper" and town.correction.has("cafePorchRoute"):
					var porch: Array = town.correction.cafePorchRoute
					for index in porch.size():
						points[points.size() - porch.size() + index] = town.local_to_world(store_id, _point(porch[index]))
		var asset := load("res://assets/residents/%s.glb" % spec["asset"]) as PackedScene
		if asset == null:
			continue
		var actor := Actor.new()
		if not actor.setup(spec, points, host.worlds, host.player, asset):
			actor.free()
			continue
		if corrected and is_fisher:
			actor.shelter_point = points.back()
		elif spec.has("shelterPoint"):
			var point: Dictionary = spec.shelterPoint
			actor.shelter_point = town.local_to_world(point.building, _point(point.local))
		add_child(actor)
		if poses.has(id):
			_restore_mounted_pose(town, id, actor, poses[id], r01_legacy_poses_pending)
		elif spec.has("initialDistrictDwell"):
			var at: Vector3 = points.back() + Vector3.UP * 0.06
			actor.restore({"at":[at.x,at.y,at.z], "yaw":spec.lookYaw[1], "target":points.size()-1, "direction":-1, "dwell":spec.initialDistrictDwell})
		actors[id] = actor
		if r01_legacy_poses_pending and poses.has(id):
			poses[id] = actor.snapshot()
	r01_legacy_poses_pending = false

func _restore_mounted_pose(town: Node3D, id: String, actor: CharacterBody3D, saved: Dictionary, migrate_layout: bool) -> void:
	var pose := _migrated_r01_pose(town, id, saved, actor.route) if migrate_layout else saved
	if id == "cafe_keeper" and town.correction.has("cafePorchRoute") and pose.target == actor.route.size() - 1 and pose.dwell > 0.0:
		# A previous R01 save can restore a full porch dwell on the old door axis.
		# Keep the patrol indices and remaining dwell. Remap only the retired resting position.
		var former: Dictionary = specs[id].route.back()
		var local: Vector3 = town.world_to_local(former.building, _point(pose.at))
		var old_stop := _point(former.local)
		if Vector2(local.x - old_stop.x, local.z - old_stop.z).length() < 0.30:
			var rest: Vector3 = actor.route.back()
			pose = pose.duplicate()
			pose.at = [rest.x, rest.y, rest.z]
	actor.restore(pose)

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
	actors[id].talking = true
	_render()

func end_dialogue() -> void:
	if actors.has(active_id):
		actors[active_id].talking = false
	active_id = ""
	active_node = ""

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
	var id: String = choice["quest"]
	return _ready_for_claim(id) if condition == "ready" else _phase(id) == condition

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
	host.life_ui.present_dialogue(spec["name"] + " · " + spec["role"], line, labels, options)

func _choose(from_node: String, choice: Dictionary) -> void:
	if active_node != from_node or not _shown(choice):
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
	r01_legacy_poses_pending = false
	story.reset()

func serialize() -> Dictionary:
	var latest := poses.duplicate(true)
	for id in actors:
		latest[id] = actors[id].snapshot()
	return {"version":2,"relationships":relationships.duplicate(true),"quests":progress.duplicate(true),"poses":latest,"story":story.serialize()}

func validate(value: Variant, corrected_layout := false) -> bool:
	if not value is Dictionary or float(value.get("version", 0)) not in [1.0, 2.0]:
		return false
	for section in ["relationships", "quests", "poses"]:
		if not value.get(section) is Dictionary:
			return false
	var legacy: bool = int(value.version) == 1
	if not legacy and not story.validate(value.get("story")):
		return false
	for id in value.relationships:
		var tags = value.relationships[id]
		if not specs.has(id):
			return false
		if legacy:
			if tags != "met":
				return false
		elif not tags is Array or not "met" in tags or not tags.all(func(tag): return tag in relationship_tags) or tags.size() > relationship_tags.size():
			return false
	for id in value.quests:
		var record = value.quests[id]
		if not quests.has(id) or not record is Dictionary or record.get("phase") not in ["active", "completed"] or not value.relationships.has(quests[id]["giver"]):
			return false
		if record.phase == "completed" and record.get("rewardId") != reward_id(id):
			return false
	for id in value.poses:
		var record = value.poses[id]
		if not specs.has(id) or not record is Dictionary or not _vector_is_valid(record.get("at")):
			return false
		for key in ["target", "direction", "yaw", "dwell"]:
			if typeof(record.get(key)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(record[key])):
				return false
		var point_count: int = r01_fisher_route_size if corrected_layout and id == "bay_fisher" else specs[id].route.size()
		if record.target < 0 or record.target >= point_count or record.target != int(record.target) or absf(float(record.direction)) != 1.0 or record.dwell < 0 or record.dwell > 600:
			return false
	return true

func restore(saved: Dictionary, migrate_r01_poses := false) -> void:
	reset()
	relationships = saved.get("relationships", {}).duplicate(true)
	for id in relationships:
		if relationships[id] is String and relationships[id] == "met":
			relationships[id] = ["met"]
	story.restore(saved.get("story", {}))
	progress = saved.get("quests", {}).duplicate(true)
	poses = saved.get("poses", {}).duplicate(true)
	r01_legacy_poses_pending = migrate_r01_poses and host.worlds.town == null and not poses.is_empty()
	for id in actors:
		var actor = actors[id]
		if poses.has(id):
			_restore_mounted_pose(host.worlds.town, id, actor, poses[id], migrate_r01_poses)
			poses[id] = actor.snapshot()
		else:
			var anchor: int = actor.route.size() - 1 if migrate_r01_poses and id == "bay_fisher" else 0
			var at: Vector3 = actor.route[anchor] + Vector3.UP * 0.06
			actor.restore({"at":[at.x,at.y,at.z],"target":anchor,"direction":-1 if anchor else 1,"yaw":specs[id].lookYaw[0],"dwell":specs[id].stopsSeconds[0]})
