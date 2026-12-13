extends Node3D
## Data-backed starter district. G07 terrain and water remain the primary world.

const LAYOUT := "res://assets/data/worlds/coastal_town_01.json"
const CJK := preload("res://assets/fonts/NotoSansSC-Regular.otf")

var data: Dictionary
var production: Dictionary = {}
var production_buildings: Dictionary = {}
const R01_LAYOUT := "res://assets/data/worlds/coastal_town_g23_r01.json"
const R01_SAVE_LAYOUT := "g23-r01-v1"
var correction: Dictionary = {}
var retired_roads: Array = []
const PRODUCTION_LAYOUT := "res://assets/data/worlds/coastal_town_g23.json"
const ProductionBuilding = preload("res://scripts/town_building.gd")
const Upland = preload("res://scripts/town_upland.gd")
var upland: Node3D
var records: Dictionary[String, Dictionary] = {}
var sector_resource: PackedScene
var stone: StandardMaterial3D
var track: ShaderMaterial
var verge_track: ShaderMaterial
var a02_coast_track: ShaderMaterial
var a02_coast_verge_track: ShaderMaterial
const A02_COAST_ROAD_IDS := ["coast_walk"]
var sample_terrain: Callable
var upland_ground: Callable
var transit_materials: Dictionary = {}
var light_system: Node
var ocean: ShaderMaterial
var boat: Node3D
var bicycle: Node3D
var port_group: Node3D
var port_mounts := 0
var port_releases := 0
var port_mount_ms := 0.0
var g33b_shops_enabled := false
var interior_mounts := 0
var interior_releases := 0
var sea_art_a02_enabled := false
var _far_district_culled := false
var _all_land_culled := false

static func definition() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))

static func correction_definition() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(R01_LAYOUT))

static func production_definition() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(PRODUCTION_LAYOUT))

static func vector(v: Array) -> Vector3:
	return Vector3(float(v[0]), float(v[1]), float(v[2]))

static func frame(spec: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(spec.get("yaw", 0.0))), vector(spec["at"]))

func setup(cottage: Dictionary, lighting: Node, terrain_height: Callable = Callable(), expanded := false, corrected := false) -> void:
	light_system = lighting
	sample_terrain = terrain_height
	upland_ground = terrain_height
	data = definition()
	if corrected:
		correction = correction_definition()
		data.foundations = data.foundations.filter(func(base): return base.id not in correction.retiredFoundations)
		data.semanticPoints = data.semanticPoints.filter(func(point): return point.id not in correction.retiredSemanticPoints)
		data.vergePatches.append_array(correction.vergePatches)
	records["cottage"] = cottage
	stone = _surface("res://assets/town/coast_land_rocks_01.jpg", "res://assets/town/coast_land_rocks_01-n.jpg", 0.91)
	track = ShaderMaterial.new()
	track.shader = preload("res://shaders/coastal_track.gdshader")
	track.set_shader_parameter("gravel_map", preload("res://assets/town/rocky_trail.jpg"))
	track.set_shader_parameter("gravel_normal", preload("res://assets/town/rocky_trail-n.jpg"))
	track.set_shader_parameter("verge_map", preload("res://assets/textures/grass.jpg"))
	light_system.register_terrain_material(track)
	verge_track = track.duplicate()
	verge_track.set_shader_parameter("shoulder", true)
	light_system.register_terrain_material(verge_track)
	if sea_art_a02_enabled:
		# Dedicated private-coast material duplicates: keep shared town track/verge_track untouched at A01/G23 defaults!
		a02_coast_track = track.duplicate()
		a02_coast_track.set_shader_parameter("a02_art_weight", 1.0)
		light_system.register_terrain_material(a02_coast_track)
		a02_coast_verge_track = verge_track.duplicate()
		a02_coast_verge_track.set_shader_parameter("a02_art_weight", 1.0)
		light_system.register_terrain_material(a02_coast_verge_track)
	ResourceLoader.load_threaded_request(data["coastPack"], "PackedScene")
	for road in data["roads"]:
		_build_road(road)
	for base in data["foundations"]:
		_build_foundation(base)
	if expanded:
		production = production_definition()
		if g33b_shops_enabled:
			var additions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/worlds/coastal_town_g33b.json"))
			for lot: Dictionary in production.buildings:
				if additions.buildings.has(lot.id):
					lot.merge(additions.buildings[lot.id], true)
		if corrected:
			_apply_correction()
		upland = Upland.new()
		upland.name = "NorthHeadlandUpland"
		add_child(upland)
		upland.build(production.upland, terrain_height, verge_track)
		sample_terrain = supported_height
		for route in production["roads"]:
			var road: Dictionary = route.duplicate()
			if road.get("groundProfile", false):
				road.points = _ground_profile(road.points, float(road.halfWidth), float(road.get("maxGrade", 1.0)),
					float(road.get("joinInLength", 0.0)), production.get("gradeJunctions", []))
			road["raiseRestoredGroundPose"] = true
			_build_road(road)
			data["roads"].append(road)
		data.vergePatches.append_array(production.get("vergePatches", []))

func _apply_correction() -> void:
	var replacements := {}
	for road in correction.roads:
		replacements[road.id] = road
	var active := []
	for road in production.roads:
		if road.id in correction.retiredRoads:
			retired_roads.append(road)
			continue
		active.append(replacements.get(road.id, road))
		replacements.erase(road.id)
	active.append_array(replacements.values())
	production.roads = active
	production.gradeJunctions.append_array(correction.junctions)
	for lot in production.buildings:
		if correction.moves.has(lot.id):
			var move: Dictionary = correction.moves[lot.id]
			lot.merge(move, true)
			if move.has("approach"):
				lot.entry = move.approach.at
				lot.entryTieRoad = move.approach.road
				lot.gradeEntry = true
	production.oliveGroves = production.oliveGroves.filter(func(tree): return tree[1] != -211)
	production.oliveGroves.append_array(correction.oliveGroves)

func place_relocated_shop(spec: Dictionary, definition: Dictionary) -> Dictionary:
	var move: Dictionary = correction.get("moves", {}).get(spec.instanceId, {})
	if not move.has("pad"):
		return spec
	var lot := spec.duplicate(true)
	lot.merge(move, true)
	lot.siteRelocations = []
	definition.instances = definition.instances.filter(func(item):
		return item.asset not in ["shared_cove_olive_near", "shared_coastal_rock", "shared_cove_grass"])
	var pose := frame(lot)
	var pad: Dictionary = move.pad
	var top := -INF
	var bottom := INF
	for x in 9:
		for z in 9:
			var point := pose * Vector3(lerpf(-pad.width / 2, pad.width / 2, x / 8.0), 0,
				lerpf(pad.back, pad.front, z / 8.0))
			var bed: float = sample_terrain.call(point.x, point.z)
			top = maxf(top, bed)
			bottom = minf(bottom, bed)
	lot.at[1] = top + 0.105
	lot.padBaseY = bottom - 0.22 - lot.at[1]
	return lot

func build_relocated_shop_access(spec: Dictionary, record: Dictionary) -> void:
	if not spec.has("padBaseY"):
		return
	var pad: Dictionary = spec.pad
	_build_foundation({"id":spec.instanceId + "_foundation", "at":[0, -0.022, (pad.front + pad.back) / 2],
		"size":[pad.width, pad.front - pad.back], "baseY":spec.padBaseY}, record.node)
	var door_x := float(record.def.region.portal[0])
	var entry := vector(spec.approach.at)
	entry.y = _road_deck_at(entry, spec.approach.road) + 0.012
	var front: Vector3 = record.node.to_global(Vector3(door_x, -0.012, pad.front + 0.45))
	var landing: Vector3 = record.node.to_global(Vector3(door_x, -0.012, pad.front - 0.28))
	var points := [[entry.x,entry.y,entry.z], [front.x,front.y,front.z], [landing.x,landing.y,landing.z]]
	var shoulder: Dictionary = spec.approach.get("shoulder", {})
	if not shoulder.is_empty():
		# Carry the apron across the measured street verge before grading to the porch.
		var edge := entry.lerp(front, float(shoulder.fraction))
		points.insert(1, [edge.x, entry.y + float(shoulder.rise), edge.z])
	_build_road({"id":spec.instanceId + "_entry", "halfWidth":0.88, "terrainShoulders":true, "points":points})

func r01_street_point(at: Vector3, road: String) -> Vector3:
	at.y = _road_deck_at(at, road) + 0.055
	return at

func corrected_resident_route() -> Array[Vector3]:
	var loop: Dictionary = correction.residentLoop
	var target: Dictionary = production_buildings[loop.service]
	var points: Array[Vector3] = []
	for stop in loop.stops:
		points.append(r01_street_point(vector(stop.at), stop.road))
	points.append(r01_street_point(vector(target.spec.entry), target.spec.entryTieRoad))
	points.append(target.node.to_global(Vector3(0, 0.06, 1.65)))
	points.append(target.node.to_global(vector(target.spec.residentMarker)))
	return points

func migrate_legacy_town_position(point: Vector3, yaw: float, owner := "") -> Dictionary:
	for id in correction.get("retiredLots", {}):
		if not records.has(id) or (owner != "" and id != owner):
			continue
		var lot: Dictionary = correction.retiredLots[id]
		var local := frame(lot).affine_inverse() * point
		var lower := vector(lot.bounds[0])
		var upper := vector(lot.bounds[1])
		# Old colliders include deep foundations. Only migrate positions on the room or porch floor.
		lower.y = maxf(lower.y, -0.12)
		if owner == "" and not AABB(lower, upper - lower).has_point(local):
			continue
		var transformed := local_to_world(id, local)
		return {"at": [transformed.x,transformed.y,transformed.z], "local": local, "building":id,
			"yaw": yaw + records[id].node.global_rotation.y - float(lot.yaw)}
	if point.y > 0.12 and _on_retired_ground(point):
		var y := float(sample_terrain.call(point.x, point.z)) + 0.06
		# The inherited shoreline walkway still crosses part of the retired terrace lane.
		var coast := _road_deck_at(point, "coast_walk", true)
		if is_finite(coast):
			y = maxf(y, coast + 0.04)
		return {"at": [point.x,y,point.z], "yaw":yaw}
	return {}

func _on_retired_ground(at: Vector3) -> bool:
	for id in correction.get("retiredLots", {}):
		var lot: Dictionary = correction.retiredLots[id]
		var local := frame(lot).affine_inverse() * at
		if local.x >= lot.bounds[0][0] and local.x <= lot.bounds[1][0] and local.z >= lot.bounds[0][2] and local.z <= lot.bounds[1][2]:
			return true
	for road in retired_roads:
		if is_finite(_sample_road_deck(at, road, true)):
			return true
	return false

func migrate_legacy_placed_item(item: Dictionary) -> void:
	if item.has("buildingInstanceId") and item.has("localAt"):
		return # The existing luminaire contract restores these in the new local frame.
	var moved := migrate_legacy_town_position(vector(item.at), float(item.yaw))
	if moved.is_empty():
		return
	item.at = moved.at
	item.yaw = moved.yaw
	if moved.has("building"):
		item.buildingInstanceId = moved.building
		item.localAt = [moved.local.x,moved.local.y,moved.local.z]
		item.localYaw = moved.yaw - records[moved.building].node.global_rotation.y


func story_street_at(at: Vector3) -> bool:
	if correction.is_empty():
		return true
	var arrival: Dictionary = correction.storyArrival
	var center := Vector2(arrival.XZ[0], arrival.XZ[1])
	# The town entrance and connected interior streets share the existing event ID.
	return at.z <= center.y + 2.0 and at.z >= float(arrival.endZ) and absf(at.x - center.x) <= float(arrival.halfWidth)


func supported_height(x: float, z: float) -> float:
	var original: float = upland_ground.call(x, z)
	return maxf(original, upland.height_at(x, z)) if upland != null and upland.covers(x, z) else original

func _ground_profile(points: Array, width: float, max_grade: float, join_in_length: float, junctions: Array) -> Array:
	var graded := []
	var junction_distance := 0.0
	var junction_height: float = points[0][1]
	var pads := []
	for junction in junctions:
		var at := Vector2(junction[0], junction[1])
		var height: float = sample_terrain.call(at.x, at.y)
		for step in 8:
			var edge := at + Vector2.from_angle(TAU * step / 8.0) * 2.45
			height = maxf(height, sample_terrain.call(edge.x, edge.y))
		pads.append({"at": at, "height": height + 0.17})
	for i in range(1, points.size()):
		var start := vector(points[i-1])
		var finish := vector(points[i])
		var steps := maxi(1, ceili(start.distance_to(finish) / 1.5))
		var axis := finish - start
		var across := Vector3(-axis.z, 0, axis.x).normalized() * width
		for j in range(steps + int(i == points.size() - 1)):
			var at := start.lerp(finish, float(j) / steps)
			var left := at - across
			var right := at + across
			var high: float = maxf(sample_terrain.call(at.x, at.z),
				maxf(sample_terrain.call(left.x, left.z), sample_terrain.call(right.x, right.z)))
			var height := high + 0.15
			for pad in pads:
				var distance := Vector2(at.x, at.z).distance_to(pad.at)
				if distance < 7.0:
					height = maxf(height, float(pad.height) - maxf(0.0, distance - 2.6) * 0.12)
			if join_in_length > 0.0:
				var reach := junction_distance + Vector2(axis.x, axis.z).length() * float(j) / steps
				var t := smoothstep(0.0, join_in_length, reach)
				height = lerpf(at.y if i == 1 else height, height, t)
			graded.append([at.x, height, at.z])
		junction_distance += Vector2(axis.x, axis.z).length()
	# Grade from both ends so a terrain crest distributes its approach over
	# the route instead of leaving a short ledge in the wheel line.
	for i in range(1, graded.size()):
		_raise_road_station(graded[i - 1], graded[i], max_grade)
	for i in range(graded.size() - 2, -1, -1):
		_raise_road_station(graded[i + 1], graded[i], max_grade)
	if join_in_length > 0.0:
		graded[0][1] = junction_height
		for i in range(1, graded.size()):
			var from: Array = graded[i - 1]
			var to: Array = graded[i]
			var spacing := Vector2(from[0], from[2]).distance_to(Vector2(to[0], to[2]))
			to[1] = minf(to[1], from[1] + spacing * max_grade)
	return graded

func _raise_road_station(from: Array, to: Array, max_grade: float) -> void:
	var spacing := Vector2(from[0], from[2]).distance_to(Vector2(to[0], to[2]))
	to[1] = maxf(to[1], from[1] - spacing * max_grade)

func mount_production_buildings() -> void:
	if production.is_empty():
		return
	var kit := ProductionBuilding.new(self)
	for spec in production["buildings"]:
		var record := kit.mount(spec)
		production_buildings[spec.id] = record
		if spec.get("interior", false):
			records[spec.id] = record
			data["buildings"].append({"instanceId":spec.id, "role":"public"})
			var entry := vector(spec.entry)
			if spec.get("gradeEntry", false):
				entry.y = _road_deck_at(entry, spec.entryTieRoad) + 0.012
			if spec.has("shopFurnishings"):
				record["walkableEntry"] = entry + Vector3.UP * 0.053
			var landing: Vector3 = record.node.to_global(Vector3(0, 0.018, float(spec.size[1])/2 - 0.14))
			var front: Vector3 = record.node.to_global(Vector3(0, 0.018, float(spec.size[1])/2 + 0.39))
			var points := [[entry.x, entry.y, entry.z], [front.x, front.y, front.z], [landing.x, landing.y, landing.z]]
			var shoulder: Array = correction.get("entryShoulders", {}).get(spec.id, [])
			if not shoulder.is_empty():
				# Keep the connected deck above the street verge until the apron clears it.
				points.insert(1, [shoulder[0], entry.y + 0.045, shoulder[2]])
			_build_road({"id":spec.id + "_entry", "halfWidth":0.70, "terrainShoulders":true,
				"points":points})

func _road_deck_at(at: Vector3, id: String, within_width := false) -> float:
	for road in data.roads:
		if road.id == id:
			var result := _sample_road_deck(at, road, within_width)
			if not within_width and not is_finite(result):
				return float(sample_terrain.call(at.x, at.z))
			return result
	return INF if within_width else float(sample_terrain.call(at.x, at.z))

func _sample_road_deck(at: Vector3, road: Dictionary, within_width: bool) -> float:
	var best := INF
	var height := INF
	var point := Vector2(at.x, at.z)
	for i in range(1, road.points.size()):
		var first := vector(road.points[i - 1])
		var last := vector(road.points[i])
		var start := Vector2(first.x, first.z)
		var span := Vector2(last.x - first.x, last.z - first.z)
		var length_sq := span.length_squared()
		if length_sq < 0.0001:
			continue
		var t := clampf((point - start).dot(span) / length_sq, 0.0, 1.0)
		var error := point.distance_squared_to(start + span * t)
		if error < best:
			best = error
			height = lerpf(first.y, last.y, t)
	if within_width and best > float(road.halfWidth) * float(road.halfWidth):
		return INF
	return height

func mount_verge(cottage: Node3D, ground_height: Callable) -> void:
	var prototype := cottage.find_child("A8_MM_grass-mat", true, false) as MultiMeshInstance3D
	if prototype == null:
		return
	var placement := RandomNumberGenerator.new()
	placement.seed = 91265
	var transforms: Array[Transform3D] = []
	for patch in data.get("vergePatches", []):
		var center := vector(patch["center"])
		for i in int(patch["count"]):
			var offset := Vector2.from_angle(placement.randf_range(0.0, TAU)) * sqrt(placement.randf())
			var x := center.x + offset.x * float(patch["spread"][0])
			var z := center.z + offset.y * float(patch["spread"][1])
			var height := float(ground_height.call(x,z))
			if height > 0.50:
				var scale := placement.randf_range(0.70, 1.65)
				var basis := Basis(Vector3.UP, placement.randf_range(0.0, TAU)).scaled(Vector3.ONE * scale)
				transforms.append(Transform3D(basis, Vector3(x, height-0.018, z)))
	var grass := MultiMesh.new()
	grass.transform_format = MultiMesh.TRANSFORM_3D
	grass.mesh = prototype.multimesh.mesh
	grass.instance_count = transforms.size()
	for index in transforms.size():
		grass.set_instance_transform(index, transforms[index])
	var verge := MultiMeshInstance3D.new()
	verge.name = "CoastalVergeGrass"
	verge.multimesh = grass
	verge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	verge.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(verge)

func mount_headland_trees(library: AssetLibrary) -> void:
	if production.is_empty():
		return
	for spec: Array in production.get("oliveGroves", []):
		var ground: float = sample_terrain.call(spec[0], spec[1])
		if ground < 0.5:
			continue
		var tree: Node3D = library.instantiate("shared_cove_olive_mid", true)
		if tree == null:
			continue
		tree.position = Vector3(spec[0], ground - 0.12, spec[1])
		tree.rotation.y = spec[2]
		tree.scale = Vector3.ONE * float(spec[3])
		add_child(tree)
		_box_collision(tree, Vector3(0, 0.66, 0), Vector3(0.33, 1.36, 0.33), "wall")
	for spec: Dictionary in production.get("wayfinding", []):
		var sign := Node3D.new()
		sign.transform = frame(spec)
		sign.position.y = sample_terrain.call(sign.position.x, sign.position.z)
		add_child(sign)
		for board in [Vector3(0.10, 1.45, 0.10), Vector3(1.16, 0.28, 0.11)]:
			var mesh := BoxMesh.new()
			mesh.size = board
			var wood := MeshInstance3D.new()
			wood.mesh = mesh
			wood.material_override = stone
			wood.position.y = 0.70 if board.y > 1.0 else 1.42
			sign.add_child(wood)
		add_building_sign_for_node(sign, spec.label, Vector3(0, 1.42, 0.063))

func set_far_district_culled(far_culled: bool, all_land_culled: bool = false) -> void:
	## S2-A2 visibility scheduler:
	## - far_culled (e.g. inside Cottage): hides distant Saltwind Town buildings/upland (z < -60m)
	##   while keeping private coast roads, verge, boat, bicycle, and harbor 100% visible from windows.
	## - all_land_culled (deeply submerged underwater >10m offshore): hides all above-water town/land
	##   children EXCEPT CoastalBoat (always visible from underneath!).
	if far_culled == _far_district_culled and all_land_culled == _all_land_culled:
		return
	_far_district_culled = far_culled
	_all_land_culled = all_land_culled
	for child in get_children():
		if not (child is Node3D):
			continue
		if child == boat:
			continue
		if child == bicycle and not all_land_culled:
			continue
		if child.name == "SpaceBudget" or child.get_script() == preload("res://scripts/space_render_budget.gd"):
			continue
		if all_land_culled:
			child.visible = false
		elif far_culled:
			var is_far: bool = (child == upland) or (child.global_position.z < -60.0) or bool(production_buildings.has(child.name))
			child.visible = not is_far
		else:
			child.visible = true

func update_production_interiors(camera_pos: Vector3) -> void:
	for record in records.values():
		var furnishings: MeshInstance3D = record.get("furnishings")
		if furnishings == null:
			continue
		var distance := camera_pos.distance_squared_to(furnishings.global_position)
		if furnishings.mesh == null and distance < 32.0 * 32.0:
			furnishings.mesh = record.furnishingsMesh
			interior_mounts += 1
		elif furnishings.mesh != null and distance > 40.0 * 40.0:
			furnishings.mesh = null
			interior_releases += 1

func update_transit(camera_pos: Vector3) -> void:
	var sector: Dictionary = data["transitSector"]
	var relative := camera_pos - vector(sector["center"])
	var distance := Vector2(relative.x,relative.z).length()
	if port_group != null:
		if distance >= float(sector["releaseRadius"]):
			for transit in data["transit"]:
				if boat == null or transit["instanceId"] != boat.ID:
					records.erase(transit["instanceId"])
			remove_child(port_group)
			port_group.queue_free()
			port_group = null
			port_releases += 1
			if ocean != null and boat == null:
				ocean.set_shader_parameter("dry_hull", Vector4.ZERO)
		return
	if distance >= float(sector["activationRadius"]):
		return
	if transit_asset_ready():
		_mount_transit()

func transit_asset_ready() -> bool:
	if sector_resource == null:
		var path: String = data["coastPack"]
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_LOADED:
			return false
		sector_resource = ResourceLoader.load_threaded_get(path) as PackedScene
	return sector_resource != null

func _mount_transit() -> void:
	var started := Time.get_ticks_usec()
	port_group = Node3D.new()
	port_group.name = "HarborSector"
	add_child(port_group)
	var pack: Node3D = sector_resource.instantiate()
	for transit in data["transit"]:
		if boat != null and transit["instanceId"] == boat.ID:
			continue
		var source := pack.find_child(transit["mesh"], true, false) as Node3D
		if source == null:
			push_error("Missing T01 transit mesh: " + str(transit["mesh"]))
			continue
		var asset := source.duplicate() as Node3D
		asset.name = transit["instanceId"]
		asset.transform = frame(transit)
		port_group.add_child(asset)
		_apply_transit_materials(asset)
		records[transit["instanceId"]] = {"node": asset, "role": transit["role"]}
		if transit.has("supportRadius"):
			_tower_base(asset, float(transit["supportRadius"]))
		elif transit.has("walkingDeck"):
			var deck: Array = transit["walkingDeck"]
			if ocean != null:
				var anchor: Vector3 = asset.global_position
				ocean.set_shader_parameter("dry_hull", Vector4(anchor.x,anchor.z,float(transit["yaw"]),1.0))
			_box_collision(asset, Vector3(deck[0], deck[1], deck[2]), Vector3(deck[3], deck[4], deck[5]), "floor")
			for lateral in [-0.82,0.82]:
				_box_collision(asset, Vector3(lateral,0.30,0),Vector3(0.16,0.58,3.45),"wall")
		elif transit.has("navigation"):
			_walkable_strip(transit["instanceId"] + "_nav", transit["navigation"], 0.89, false, port_group)
	pack.free()
	port_mounts += 1
	port_mount_ms = float(Time.get_ticks_usec()-started)/1000.0

func _apply_transit_materials(asset: Node3D) -> void:
	for mesh_node in asset.find_children("*","MeshInstance3D",true,false):
		for index in mesh_node.mesh.get_surface_count():
			var base := mesh_node.mesh.surface_get_material(index) as StandardMaterial3D
			if base == null:
				continue
			var id := base.resource_name
			if not transit_materials.has(id):
				var mat := base.duplicate() as StandardMaterial3D
				var path := "res://assets/town/"
				if id in ["limestone","redLime","darkLime"]:
					mat.albedo_texture = load(path+"plaster-c.webp")
					mat.normal_texture = load(path+"plaster-n.webp")
					mat.normal_enabled = true
					mat.normal_scale = 0.25
				elif id.begins_with("decking") or id in ["oak","sage","trim","piles","faded"]:
					mat.albedo_texture = load(path+"floor-c.webp")
					mat.normal_texture = load(path+"floor-n.webp")
					mat.normal_enabled = true
					mat.normal_scale = 0.25
					mat.uv1_scale = Vector3(0.75,0.75,1)
				elif id=="stone":
					mat.albedo_texture = load(path+"fieldstone.webp")
				elif id=="bulb":
					light_system.register_fixture_emissives([{"mat":mat,"nightEnergy":1.6}])
				transit_materials[id] = mat
			mesh_node.set_surface_override_material(index,transit_materials[id])
	light_system.set_fixtures_enabled(light_system.fixtures_enabled)

func restore_ground_pose(feet: Vector3) -> Vector3:
	# A G22 outdoor save can sit under a new foundation. Lift open-room saves
	# to the floor; relocate closed-building overlaps to an adjacent dry edge.
	if feet.y > float(data["waterline"]):
		for record in production_buildings.values():
			var lot: Node3D = record.node
			var local := lot.to_local(feet)
			var w := float(record.spec.size[0])/2
			var d := float(record.spec.size[1])/2
			if absf(local.x) > w+0.22 or absf(local.z) > d+0.22 or local.y > float(record.spec.wallHeight):
				continue
			if record.spec.get("interior", false) and absf(local.x) < w-0.38 and absf(local.z) < d-0.38:
				feet.y = maxf(feet.y,lot.global_position.y+0.065)
				break
			var candidates := [Vector3(local.x,0,d+0.60),Vector3(local.x,0,-d-0.60),Vector3(w+0.60,0,local.z),Vector3(-w-0.60,0,local.z)]
			candidates.sort_custom(func(a,b): return local.distance_squared_to(a)<local.distance_squared_to(b))
			for candidate in candidates:
				var edge := lot.to_global(candidate)
				var height: float = sample_terrain.call(edge.x,edge.z)
				if height > 0.14:
					return Vector3(edge.x,height+0.065,edge.z)
	# The remodeled road occupies space above some older dry land poses.
	# Recover only grounded saves underneath a flagged walking surface.
	if feet.y <= float(data.get("waterline", 0.034)):
		return feet
	var horizontal := Vector2(feet.x, feet.z)
	for road in data["roads"]:
		if not road.get("raiseRestoredGroundPose", false):
			continue
		var points: Array = road["points"]
		for i in range(1, points.size()):
			var first := vector(points[i-1])
			var last := vector(points[i])
			var start := Vector2(first.x, first.z)
			var along := Vector2(last.x, last.z) - start
			var fraction := (horizontal - start).dot(along) / along.length_squared()
			if fraction < 0.0 or fraction > 1.0:
				continue
			if horizontal.distance_to(start + along * fraction) > float(road["halfWidth"]):
				continue
			var height := lerpf(first.y, last.y, fraction)
			if height > feet.y + 0.025 and height - feet.y < 1.35:
				feet.y = height + 0.035
	return feet

func local_to_world(instance_id: String, point: Vector3) -> Vector3:
	return records[instance_id]["node"].to_global(point)

func world_to_local(instance_id: String, point: Vector3) -> Vector3:
	return records[instance_id]["node"].to_local(point)

func building_at(point: Vector3) -> String:
	for item in data["buildings"]:
		var instance_id: String = item["instanceId"]
		if not records.has(instance_id):
			continue
		var local := world_to_local(instance_id, point)
		var bounds: Dictionary = records[instance_id]["def"]["region"]
		var minimum := vector(bounds["min"])
		var maximum := vector(bounds["max"])
		if local.x >= minimum.x and local.x <= maximum.x and local.z >= minimum.z and local.z <= maximum.z and local.y >= minimum.y - 0.12 and local.y <= maximum.y:
			return instance_id
	return ""

func add_building_sign(instance_id: String, label: String, local: Vector3) -> void:
	add_building_sign_for_node(records[instance_id]["node"], label, local)

func add_building_sign_for_node(parent: Node3D, label: String, local: Vector3) -> void:
	var sign := Label3D.new()
	sign.name = "EntranceSign"
	sign.text = label
	sign.font = CJK
	sign.font_size = 64
	sign.pixel_size = 0.004
	sign.outline_size = 5
	sign.position = local
	parent.add_child(sign)

func _surface(color: String, normal: String, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(color)
	mat.normal_enabled = true
	mat.normal_texture = load(normal)
	mat.roughness = roughness
	return mat

func _build_foundation(spec: Dictionary, parent: Node3D = null) -> void:
	var at := vector(spec["at"])
	var size: Array = spec["size"]
	var height := at.y - float(spec["baseY"])
	var dims := Vector3(size[0], height, size[1])
	var center := at - Vector3.UP * height * 0.5
	var box := BoxMesh.new()
	box.size = dims
	var view := MeshInstance3D.new()
	view.mesh = box
	view.name = spec["id"]
	view.material_override = stone
	view.position = center
	(self if parent == null else parent).add_child(view)
	_box_collision(view, Vector3.ZERO, dims, "floor")

func _tower_base(parent: Node3D, radius: float) -> void:
	var base := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius + 0.25
	mesh.height = 1.2
	base.mesh = mesh
	base.material_override = stone
	base.position.y = -0.60
	parent.add_child(base)
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = 11.0
	collider.shape = shape
	collider.position.y = 4.5
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_child(collider)
	parent.add_child(body)

func _box_collision(parent: Node3D, at: Vector3, dims: Vector3, surface: String) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 3 if surface == "floor" else 1
	body.collision_mask = 0
	body.set_meta("surface_type", surface)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = dims
	shape.shape = box
	body.position = at
	body.add_child(shape)
	parent.add_child(body)

func _build_road(road: Dictionary) -> void:
	_walkable_strip(road["id"], road["points"], float(road["halfWidth"]), true, null, float(road.get("retainingDepth", 1.4)), bool(road.get("terrainShoulders", false)))

func _smooth_road_points(raw: Array) -> Array:
	## Opt-in SEA-ART-A02 Catmull-Rom road spline smoothing erasing coarse polygonal road bends
	## while preserving exact start/end anchors and road elevation profile.
	if raw.size() < 3:
		return raw
	var out: Array = []
	var subdiv := 3
	for i in range(raw.size() - 1):
		var p0 := vector(raw[maxi(0, i - 1)])
		var p1 := vector(raw[i])
		var p2 := vector(raw[i + 1])
		var p3 := vector(raw[mini(raw.size() - 1, i + 2)])
		var steps := subdiv if p1.distance_to(p2) > 1.8 else 1
		for s in steps:
			var t := float(s) / float(steps)
			var t2 := t * t
			var t3 := t2 * t
			var pos := 0.5 * (
				(2.0 * p1)
				+ (-p0 + p2) * t
				+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
			)
			# Keep elevation gently interpolated between p1 and p2 to prevent overshoot humps
			pos.y = lerpf(p1.y, p2.y, t)
			out.append([pos.x, pos.y, pos.z])
	out.append(raw[raw.size() - 1])
	return out

func _walkable_strip(id: String, points: Array, half_width: float, render_surface: bool, parent: Node3D = null, retaining_depth := 1.4, earth_shoulders := false) -> void:
	if parent == null:
		parent = self
	# Strictly scope SEA-ART-A02 spline/shoulder & material enhancement to approved private coast roads only!
	var a02_coast_profile: bool = sea_art_a02_enabled and render_surface and earth_shoulders and (id in A02_COAST_ROAD_IDS)
	var active_points: Array = _smooth_road_points(points) if (a02_coast_profile and points.size() >= 3) else points
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cross_sections: Array = []
	for i in active_points.size():
		var at := vector(active_points[i])
		var before := vector(active_points[maxi(0,i-1)])
		var after := vector(active_points[mini(active_points.size()-1,i+1)])
		var direction := after - before
		var side := Vector3(-direction.z,0,direction.x).normalized() * half_width
		cross_sections.append([at-side,at+side])
	var length := 0.0
	var skirt := SurfaceTool.new()
	skirt.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, active_points.size()):
		var a: Array = cross_sections[i-1]
		var b: Array = cross_sections[i]
		var end_length := length + vector(active_points[i]).distance_to(vector(active_points[i-1]))
		var uv := [Vector2(0,length),Vector2(0,end_length),Vector2(1,end_length),Vector2(1,length)]
		_strip_quad(top, [a[0],b[0],b[1],a[1]], uv)
		if render_surface and not earth_shoulders:
			var drop := Vector3.DOWN * retaining_depth
			_strip_quad(skirt, [a[0],a[0]+drop,b[0]+drop,b[0]], uv)
			_strip_quad(skirt, [b[1],b[1]+drop,a[1]+drop,a[1]], uv)
		length = end_length
	top.generate_normals()
	top.generate_tangents()
	var mesh := top.commit()
	if render_surface:
		var view := MeshInstance3D.new()
		view.mesh = mesh
		view.material_override = a02_coast_track if (a02_coast_profile and a02_coast_track != null) else track
		view.name = id
		add_child(view)
		if earth_shoulders and sample_terrain.is_valid():
			_build_shoulders(view, cross_sections, a02_coast_profile)
		elif not earth_shoulders:
			skirt.generate_normals()
			skirt.generate_tangents()
			var masonry := MeshInstance3D.new()
			masonry.mesh = skirt.commit()
			masonry.material_override = stone
			view.add_child(masonry)

	var body := StaticBody3D.new()
	body.name = id + "_collision"
	body.collision_layer = 3
	body.collision_mask = 0
	body.set_meta("surface_type", "floor")
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	body.add_child(shape)
	parent.add_child(body)

	var nav := NavigationRegion3D.new()
	nav.name = id + "_navigation"
	var triangles := mesh.get_faces()
	var navmesh := NavigationMesh.new()
	navmesh.set_vertices(triangles)
	for i in range(0, triangles.size(), 3):
		navmesh.add_polygon(PackedInt32Array([i,i+1,i+2]))
	nav.navigation_mesh = navmesh
	parent.add_child(nav)

func _build_shoulders(parent: Node3D, sections: Array, a02_coast_profile := false) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	if a02_coast_profile:
		# Opt-in SEA-ART-A02: 6-band zero-slope-crown organic hillside embankment erasing angular berm creases!
		var bands := [0.0, 0.14, 0.30, 0.50, 0.70, 0.88, 1.0]
		for side in range(2):
			for i in range(1, sections.size()):
				var first: Vector3 = sections[i-1][side]
				var last: Vector3 = sections[i][side]
				var side_start: Vector3 = (first - sections[i-1][1-side]).normalized()
				var side_end: Vector3 = (last - sections[i][1-side]).normalized()
				var steps := maxi(1, ceili(first.distance_to(last) / 0.55))
				for tick in steps:
					var blend_a := float(tick) / steps
					var blend_b := float(tick+1) / steps
					var inner_a := first.lerp(last, blend_a)
					var inner_b := first.lerp(last, blend_b)
					var out_a := side_start.lerp(side_end, blend_a).normalized()
					var out_b := side_start.lerp(side_end, blend_b).normalized()
					var ext_a := _shoulder_extent_a02(inner_a)
					var ext_b := _shoulder_extent_a02(inner_b)
					for bi in range(bands.size() - 1):
						var u0 := float(bands[bi])
						var u1 := float(bands[bi + 1])
						var pa0 := _shoulder_profile_a02(inner_a, out_a, ext_a, u0)
						var pa1 := _shoulder_profile_a02(inner_a, out_a, ext_a, u1)
						var pb0 := _shoulder_profile_a02(inner_b, out_b, ext_b, u0)
						var pb1 := _shoulder_profile_a02(inner_b, out_b, ext_b, u1)
						if side == 0:
							_strip_quad(surface, [pa1, pb1, pb0, pa0], [Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1), Vector2(u0, 0)])
						else:
							_strip_quad(surface, [pa0, pb0, pb1, pa1], [Vector2(u0, 0), Vector2(u0, 1), Vector2(u1, 1), Vector2(u1, 0)])
		surface.index()
		surface.generate_normals()
		surface.generate_tangents()
	else:
		for side in range(2):
			for i in range(1, sections.size()):
				var first: Vector3 = sections[i-1][side]
				var last: Vector3 = sections[i][side]
				var side_start: Vector3 = (first - sections[i-1][1-side]).normalized()
				var side_end: Vector3 = (last - sections[i][1-side]).normalized()
				var steps := maxi(1, ceili(first.distance_to(last) / 0.72))
				for tick in steps:
					var blend_a := float(tick) / steps
					var blend_b := float(tick+1) / steps
					var inner_a := first.lerp(last, blend_a)
					var inner_b := first.lerp(last, blend_b)
					var outer_a := _shoulder_foot(inner_a, side_start.lerp(side_end, blend_a).normalized())
					var outer_b := _shoulder_foot(inner_b, side_start.lerp(side_end, blend_b).normalized())
					var uv := [Vector2(1,0),Vector2(1,1),Vector2(0,1),Vector2(0,0)]
					if side == 0:
						_strip_quad(surface, [outer_a,outer_b,inner_b,inner_a], uv)
					else:
						_strip_quad(surface, [inner_a,inner_b,outer_b,outer_a], [uv[3],uv[2],uv[1],uv[0]])
		surface.generate_normals()
		surface.generate_tangents()
	var mesh := surface.commit()
	var shoulder := MeshInstance3D.new()
	shoulder.name = "GradedVerge"
	shoulder.mesh = mesh
	shoulder.material_override = a02_coast_verge_track if (a02_coast_profile and a02_coast_verge_track != null) else verge_track
	shoulder.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(shoulder)
	var support := StaticBody3D.new()
	support.collision_layer = 3
	support.collision_mask = 0
	support.set_meta("surface_type", "terrain")
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	support.add_child(shape)
	shoulder.add_child(support)

func _shoulder_extent_a02(inner: Vector3) -> float:
	var bed := float(sample_terrain.call(inner.x, inner.z))
	var organic := 1.0 + 0.18 * sin(inner.x * 0.68 + inner.z * 0.52) + 0.08 * cos(inner.x * 1.4 - inner.z * 1.1)
	return clampf(maxf(0.0, inner.y - bed) * 2.25 * organic, 0.85, 2.85)

func _shoulder_profile_a02(inner: Vector3, outward: Vector3, extent: float, u: float) -> Vector3:
	var p := inner + outward * (extent * u)
	if u <= 0.001:
		return inner
	var bed := float(sample_terrain.call(p.x, p.z)) - 0.036 * u
	# Quintic smootherstep gives zero-slope tangent at road edge (no hard crease!) and gentle hillside roll
	var s := u * u * u * (u * (u * 6.0 - 15.0) + 10.0)
	var undul := (0.065 * sin(p.x * 0.92 + p.z * 0.78) + 0.035 * cos(p.x * 1.85 - p.z * 1.35)) * sin(u * PI)
	p.y = lerpf(inner.y, bed, s) + undul
	return p

func _shoulder_foot(inner: Vector3, outward: Vector3) -> Vector3:
	var bed := float(sample_terrain.call(inner.x, inner.z))
	var extent := clampf(maxf(0.0, inner.y - bed) * 1.23, 0.35, 1.40)
	var toe := inner + outward * extent
	toe.y = float(sample_terrain.call(toe.x, toe.z)) - 0.028
	return toe

func _strip_quad(surface: SurfaceTool, corners: Array, uv: Array) -> void:
	for i in [0,1,2,0,2,3]:
		surface.set_uv(uv[i])
		surface.add_vertex(corners[i])
