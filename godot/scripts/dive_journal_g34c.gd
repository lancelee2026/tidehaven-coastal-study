extends RefCounted
## Additional pages of the existing dive journal. Discovery is a bounded view of live actors.

const SLOT := "user://tidehaven_g34c_candidate_save.json"
const B_SLOT := "user://tidehaven_g33b_candidate_save.json"
const MARKER := "g34c"
const ABALONE_IDS := ["abalone_01", "abalone_02", "abalone_03"]
const SPECIES := {
	"dolphin": ["宽吻海豚", false, 16.0],
	"whale": ["座头鲸", false, 25.0],
	"butterfly": ["铜带蝶鱼", false, 6.0],
	"turtle": ["海龟", false, 12.0],
	"blue_tang": ["蓝吊", false, 6.0],
	"herring": ["鲱鱼", false, 6.0],
	"reef_abalone": ["皱纹盘鲍", true, 2.6],
	"reef_crab": ["礁岸泥蟹", true, 4.0],
	"reef_scallop": ["活扇贝", true, 2.6],
	"reef_cucumber": ["刺参", true, 2.6],
	"reef_conch": ["冠螺", true, 2.6],
}

var observed: Array = []
var _object: String
var _dwell := 0.0
var _elapsed := 0.0


static func owns_payload(payload: Dictionary) -> bool:
	if payload.has("diveJournal") or payload.has("diveObservationsV1"):
		return true
	var bag: Variant = payload.get("inventory", {})
	if bag is Dictionary:
		for section in ["stacks", "collectedForage", "renewable"]:
			var rows: Variant = bag.get(section, {})
			if rows is Dictionary and (rows.has("reef_abalone") or ABALONE_IDS.any(func(id): return rows.has(id))):
				return true
	var states: Variant = payload.get("worldStates", {})
	if not states is Dictionary:
		return false
	var town: Variant = states.get("town", {})
	var boat: Variant = town.get("coastalBoat", {}) if town is Dictionary else {}
	var cargo: Variant = boat.get("cargo", {}) if boat is Dictionary else {}
	return cargo is Dictionary and cargo.has("reef_abalone")


static func valid_observations(rows: Variant) -> bool:
	if not rows is Array or rows.size() > SPECIES.size():
		return false
	var seen := {}
	for id in rows:
		if not id is String or not SPECIES.has(id) or seen.has(id):
			return false
		seen[id] = true
	return true


func pages(cargo: Dictionary) -> Dictionary:
	var index: Array = []
	for id in SPECIES:
		index.append({"label": SPECIES[id][0], "catchable": SPECIES[id][1], "seen": id in observed})
	return {"species": index, "cargo": cargo.duplicate()}


func reset_tracking() -> void:
	_object = ""
	_dwell = 0.0
	_elapsed = 0.0


func update(delta: float, host) -> void:
	var pilot: CharacterBody3D = host.player
	var camera: Camera3D = pilot.camera
	if pilot.water_mode != pilot.WaterMode.SUBMERGED or not pilot.mouse_captured or host.life_ui.any_panel_open() 			or not camera.is_current() or not camera.get_window().has_focus() or delta > .4:
		reset_tracking()
		return
	_elapsed += delta
	if _elapsed < .2:
		return
	var step := _elapsed
	_elapsed = 0.0
	var marine: Node3D = host.worlds.g34b_marine
	if not is_instance_valid(marine):
		reset_tracking()
		return
	var viewport := camera.get_viewport().get_visible_rect()
	var center := Rect2(viewport.position + viewport.size * .2, viewport.size * .6)
	var candidates: Array = []
	for row in marine.actors.values():
		candidates.append([row.kind, row.node, row.node.global_position])
	var sea: Node3D = host.worlds.sea_life
	if is_instance_valid(sea):
		for row in sea._turtles:
			candidates.append(["turtle", row.node, row.node.global_position])
	var reef: Node3D = host.worlds.reef_habitat
	if is_instance_valid(reef):
		if not "herring" in observed:
			for fish in reef._herring_nodes:
				candidates.append(["herring", fish, fish.global_position])
		var tangs: MultiMeshInstance3D = reef._tang_mmi
		if not "blue_tang" in observed and is_instance_valid(tangs) and tangs.is_visible_in_tree():
			var visible_count := tangs.multimesh.visible_instance_count
			if visible_count < 0:
				visible_count = tangs.multimesh.instance_count
			for i in visible_count:
				candidates.append(["blue_tang", tangs, tangs.to_global(tangs.multimesh.get_instance_transform(i).origin), i])
	for record in host.foraging.forage_nodes:
		if record.item_id in ["reef_abalone", "reef_scallop", "reef_cucumber", "reef_conch"] and is_instance_valid(record.node):
			candidates.append([record.item_id, record.node, record.aim])
	for crab in host.foraging._get_g21_crabs():
		if is_instance_valid(crab) and crab.is_catchable():
			candidates.append(["reef_crab", crab, crab.get_aim_point()])
	var detected: Array = []
	var nearest := INF
	var eye := camera.global_position
	var space := camera.get_world_3d().direct_space_state
	for row in candidates:
		if row[0] in observed or not row[1].is_visible_in_tree():
			continue
		var at: Vector3 = row[2]
		var distance := at.distance_to(eye)
		if distance <= .18 or distance > SPECIES[row[0]][2] or distance >= nearest 				or camera.is_position_behind(at) or not center.has_point(camera.unproject_position(at)):
			continue
		if not host.foraging._has_clear_line_of_sight(space, eye, at, .045):
			continue
		detected = row
		nearest = distance
	if detected.is_empty():
		_object = ""
		_dwell = 0.0
		return
	var instance := str(detected[1].get_instance_id())
	if detected.size() > 3:
		instance += ":" + str(detected[3])
	if instance != _object:
		_object = instance
		_dwell = 0.0
	else:
		_dwell += step
	if _dwell >= 1.0:
		observed.append(detected[0])
		observed.sort()
		reset_tracking()
