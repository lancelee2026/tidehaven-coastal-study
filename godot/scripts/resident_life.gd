extends Node3D
## Data defines performers, dialogue graphs, and quest rules. Inventory owns all item mutations.

const Actor = preload("res://scripts/resident_actor.gd")
const SPEC_PATH := "res://assets/data/residents.json"
const GRAPH_PATH := "res://assets/data/resident_dialogue.json"
const EFFECTS := ["", "close", "shop", "accept", "claim"]
const CONDITIONS := ["", "available", "active", "ready", "completed"]
var host: Node3D
var specs: Dictionary = {}
var nodes: Dictionary = {}
var quests: Dictionary = {}
var actors: Dictionary = {}
var relationships: Dictionary = {}
var progress: Dictionary = {}
var poses: Dictionary = {}
var active_id := ""
var active_node := ""
var known_before := false
var actor_limit := 3
var available := false

func setup(scene_host: Node3D) -> void:
	host = scene_host
	var residents: Variant = _read(SPEC_PATH)
	var graph: Variant = _read(GRAPH_PATH)
	if residents is Dictionary and graph is Dictionary and verify_definitions(residents, graph):
		available = true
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
	if residents.get("version") != 1 or graph.get("version") != 1 or candidate_specs.is_empty() or candidate_nodes.is_empty() or candidate_quests.is_empty():
		return false
	var world = _read("res://assets/data/worlds/coastal_town_01.json")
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
	for quest in candidate_quests.values():
		if not candidate_specs.has(quest.get("giver")) or quest.get("optional") != true or not quest.get("evidence") is Array or quest["evidence"].is_empty() or host.inventory.get_def(str(quest.get("reward", ""))).is_empty():
			return false
		for event_id in quest["evidence"]:
			if not event_id is String or not event_id.begins_with("reef_canyon_"):
				return false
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
			if effect not in EFFECTS or condition not in CONDITIONS or (effect == "" and next == ""):
				return false
			if next != "" and (not candidate_nodes.has(next) or candidate_nodes[next].get("speaker") != row["speaker"]):
				return false
			if effect in ["accept", "claim"] or condition != "":
				var quest_id = choice.get("quest")
				if not candidate_quests.has(quest_id) or candidate_quests[quest_id].get("giver") != row["speaker"]:
					return false
	specs = candidate_specs
	nodes = candidate_nodes
	quests = candidate_quests
	return true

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
		var asset := load("res://assets/residents/%s.glb" % spec["asset"]) as PackedScene
		if asset == null:
			continue
		var actor := Actor.new()
		if not actor.setup(spec, points, host.worlds, host.player, asset):
			actor.free()
			continue
		add_child(actor)
		if poses.has(id):
			actor.restore(poses[id])
		actors[id] = actor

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
	relationships[id] = "met"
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
	return _phase(id) == "active" and quests[id]["evidence"].any(func(event_id): return host.inventory.collected_forage.has(event_id))

func _shown(choice: Dictionary) -> bool:
	var condition: String = choice.get("when", "")
	if condition == "":
		return true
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
	if not host.inventory.add_item(item, 1, {"instanceId":token}).ok:
		return {"ok":false,"message":"背包里的这类物品已满。腾出位置后还可以来领。"}
	progress[id] = {"phase":"completed", "rewardId":token}
	var saved: Dictionary = host.save_session_state(save_path, failure_options)
	if not saved.saved:
		push_warning("Resident reward transaction rolled back: " + str(saved.get("reason", "")))
		host.inventory.restore_snapshot(snapshot)
		progress[id] = {"phase":"active"}
		return {"ok":false,"message":"奖励未保存，请重试。"}
	return {"ok":true,"message":"收下了小杯，进度已保存。"}

func reset() -> void:
	end_dialogue()
	relationships.clear()
	progress.clear()
	poses.clear()

func serialize() -> Dictionary:
	var latest := poses.duplicate(true)
	for id in actors:
		latest[id] = actors[id].snapshot()
	return {"version":1,"relationships":relationships.duplicate(true),"quests":progress.duplicate(true),"poses":latest}

func validate(value: Variant) -> bool:
	if not value is Dictionary or value.get("version") != 1:
		return false
	for section in ["relationships", "quests", "poses"]:
		if not value.get(section) is Dictionary:
			return false
	for id in value.relationships:
		if not specs.has(id) or value.relationships[id] != "met":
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
		if record.target < 0 or record.target >= specs[id].route.size() or record.target != int(record.target) or absf(float(record.direction)) != 1.0 or record.dwell < 0 or record.dwell > 600:
			return false
	return true

func restore(saved: Dictionary) -> void:
	reset()
	relationships = saved.get("relationships", {}).duplicate(true)
	progress = saved.get("quests", {}).duplicate(true)
	poses = saved.get("poses", {}).duplicate(true)
	for id in actors:
		var actor = actors[id]
		if poses.has(id):
			actor.restore(poses[id])
		else:
			var at: Vector3 = actor.route[0] + Vector3.UP * 0.06
			actor.restore({"at":[at.x,at.y,at.z],"target":0,"direction":1,"yaw":specs[id].lookYaw[0],"dwell":specs[id].stopsSeconds[0]})
