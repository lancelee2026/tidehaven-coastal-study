extends RefCounted
## Private cottage policies and derived anchors for the shared item runtime.

const COTTAGE_FLOOR := 2.68
const FRONT_PASSAGE := Rect2(-7.17, -1.25, 1.38, 4.67)
const BEDROOM_PASSAGE := Rect2(-10.03, -4.89, 1.58, 1.25)
const HOME_YARD := Rect2(-10.15, 3.2, 7.20, 3.00)

var app: Node3D
var moving_id := ""
var fixed_yaw := NAN
var rotate_in_place := false
var seats: Dictionary = {}
var cat_anchors: Dictionary = {}
var _access_shape := CapsuleShape3D.new()

func _init(host: Node3D) -> void:
	app = host
	_access_shape.radius = .24
	_access_shape.height = 1.62

func edit_blocked() -> bool:
	return app.player.water_mode != app.player.WaterMode.LAND or app.player.boat_riding 		or app.player.bike_riding or app.player.is_seated or (app.life_ui != null and app.life_ui.any_panel_open())

func clear_edit() -> void:
	moving_id = ""
	fixed_yaw = NAN
	rotate_in_place = false
	app.active_place_item_id = ""
	app.active_place_yaw_offset = 0.0
	if app.player.preview_mesh != null:
		app.player.preview_mesh.hide()

func target(ray: Dictionary) -> Dictionary:
	return app.luminaires.find_item_at_ray(app.get_world_3d().direct_space_state, ray.origin, ray.dir)

func mutable_reason(rec: Dictionary) -> String:
	if rec.is_empty() or not rec.get("ownedByPlayer", false):
		return "NOT_PLAYER_OWNED"
	if app.player.is_seated and app.player.active_seat.get("id") == rec.id:
		return "ITEM_OCCUPIED"
	var cat = app.cat_companion
	if is_instance_valid(cat):
		if cat.home_item_in_use(str(rec.id)):
			return "ITEM_OCCUPIED"
		if seats.has(rec.id):
			var cat_at: Vector3 = rec.root.to_local(cat.global_position)
			var he: Array = app.luminaires.get_item_spec(rec.assetId).halfExtentsM
			if absf(cat_at.x) < he[0] + .10 and absf(cat_at.z) < he[2] + .10 and cat_at.y >= -.05 and cat_at.y < he[1] * 2.0:
				return "ITEM_OCCUPIED"
	return ""

func preview(ray: Dictionary, aid: String, uid: String = "") -> Dictionary:
	if edit_blocked():
		return {"valid": false, "reason": "EDIT_BLOCKED"}
	var origin: Vector3 = ray.origin
	var direction: Vector3 = ray.dir
	if uid != "" and rotate_in_place:
		var rec: Dictionary = app.luminaires.by_id.get(uid, {})
		if rec.is_empty() or target(ray).get("id") != uid:
			return {"valid": false, "reason": "AIM_AT_OWNED"}
		var at: Vector3 = rec.root.global_position
		origin = at + Vector3.UP * .07
		direction = Vector3.DOWN
	return app.luminaires.validate_placement(app.get_world_3d().direct_space_state,
		origin, direction, aid, uid, app.active_place_yaw_offset, NAN if is_nan(fixed_yaw) else fixed_yaw + app.active_place_yaw_offset)

func fit_guard(spec: Dictionary, pose: Dictionary, skip: Array) -> String:
	var at: Vector3 = pose.at
	var half: Vector3 = pose.halfExtents
	var new_item: bool = spec.get("feature") == "g31"
	if app.current_world not in ["cottage", "town"]:
		return "PRIVATE_HOME_ONLY" if new_item else ""
	var here := _cottage_local(at)
	var angle: float = pose.yaw
	if is_instance_valid(app.worlds.town) and app.worlds.town.records.has("cottage"):
		angle -= app.worlds.town.records.cottage.node.global_rotation.y
	var extent := Vector2(absf(cos(angle)) * half.x + absf(sin(angle)) * half.z,
		absf(sin(angle)) * half.x + absf(cos(angle)) * half.z)
	var footprint := Rect2(Vector2(here.x, here.z) - extent, extent * 2.0)
	var ground := is_equal_approx(here.y, COTTAGE_FLOOR) or absf(here.y - COTTAGE_FLOOR) < .09
	var cottage_surface: bool = ground and ((pose.surfaceType == "floor" and Rect2(-12.95, -7.45, 13.05, 7.55).encloses(footprint))
		or (pose.surfaceType == "porch" and Rect2(-8.135, .097, 4.17, 2.958).encloses(footprint)))
	var private_yard: bool = pose.surfaceType == "terrain" and HOME_YARD.encloses(footprint) 		and not app.worlds.is_deep_water_pos(at)
	var private_table: bool = pose.surfaceType in ["tabletop", "desk", "shelf"] and here.y > COTTAGE_FLOOR 		and here.y < COTTAGE_FLOOR + 1.5 and Rect2(-12.85, -7.35, 12.85, 7.35).encloses(footprint)
	if new_item and not (cottage_surface or private_yard or private_table):
		return "PRIVATE_HOME_ONLY"
	if ground and (footprint.intersects(FRONT_PASSAGE) or footprint.intersects(BEDROOM_PASSAGE)):
		return "KEEP_PASSAGE_CLEAR"
	if ground and (cottage_surface or private_yard):
		for s in app.worlds.seating_spots:
			if s.has("building") and s.building != "cottage":
				continue
			var stand := _cottage_local(_vector(s.standPos))
			if _touches(footprint, stand, .28):
				return "KEEP_SEAT_CLEAR"
		for bowl in app.worlds.core_cat_bowls.values():
			if _touches(footprint, _cottage_local(bowl.global_position), .43):
				return "KEEP_BOWLS_CLEAR"
	var axes := Basis(Vector3.UP, pose.yaw)
	if spec.get("use") == "seat":
		var exit := at + axes * _vector(spec.anchorLocal)
		if not _safe_stand(exit, skip):
			return "NO_SAFE_ACCESS"
	if spec.get("use") in ["scratch", "toy"]:
		var access := at + axes * _vector(spec.anchorLocal)
		if not _floor_under(access):
			return "NO_SAFE_ACCESS"
		var ray := PhysicsRayQueryParameters3D.create(access + Vector3.UP * .15, at + Vector3.UP * .15,
			LuminaireSystem.LAYER_WALLS | LuminaireSystem.LAYER_ITEMS)
		ray.exclude = skip
		if not app.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return "NO_SAFE_ACCESS"
	return ""

func _touches(rect: Rect2, point: Vector3, clearance: float) -> bool:
	return rect.grow(clearance).has_point(Vector2(point.x, point.z))

func _cottage_local(at: Vector3) -> Vector3:
	if is_instance_valid(app.worlds.town) and app.worlds.town.records.has("cottage"):
		return app.worlds.town.world_to_local("cottage", at)
	return at

func _floor_under(at: Vector3) -> bool:
	if app.worlds.is_deep_water_pos(at):
		return false
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * .09, at - Vector3.UP * .10,
		LuminaireSystem.LAYER_SURFACES)
	var hit := app.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.normal.y >= .9 and hit.collider.get_meta("surface_type") in ["floor", "porch", "terrain"]

func _safe_stand(at: Vector3, skip: Array = []) -> bool:
	if not _floor_under(at):
		return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _access_shape
	query.transform.origin = at + Vector3.UP * .84
	query.collision_mask = LuminaireSystem.LAYER_WALLS | LuminaireSystem.LAYER_ITEMS | LuminaireSystem.LAYER_SURFACES
	query.exclude = skip
	return app.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func aimed_seat(ray: Dictionary) -> Dictionary:
	var uid: String = str(target(ray).get("id", ""))
	var seat: Dictionary = seats.get(uid, {})
	if seat.is_empty() or _vector(seat.anchor).distance_to(app.player.global_position) > 1.7:
		return {}
	var rec: Dictionary = app.luminaires.by_id[uid]
	if mutable_reason(rec) != "":
		return {}
	var approach: Vector3 = app.player.global_position
	var exit := _clear_chair_stance(rec, seat, approach)
	if not exit.is_finite():
		return {}
	var line := PhysicsRayQueryParameters3D.create(approach + Vector3.UP * .5,
		exit + Vector3.UP * .5, LuminaireSystem.LAYER_WALLS | LuminaireSystem.LAYER_ITEMS)
	line.exclude = [rec.colliderBody.get_rid()]
	return seat if app.get_world_3d().direct_space_state.intersect_ray(line).is_empty() else {}

func mobile_chair_exit() -> Vector3:
	var seat: Dictionary = app.player.active_seat
	var record: Dictionary = app.luminaires.by_id.get(str(seat.get("id", "")), {})
	if record.is_empty():
		return Vector3.INF
	return _clear_chair_stance(record, seat, app.player.get_pre_seat_position())

func _clear_chair_stance(record: Dictionary, seat: Dictionary, approach: Vector3) -> Vector3:
	var chair: Node3D = record.root
	var preferred := _vector(seat.standPos)
	var origin: Vector3 = chair.global_position + Vector3.UP * .55
	var alternatives: Array[Vector3] = [preferred, approach]
	# A cat can briefly occupy the usual approach before or after seating.
	for angle: float in [.64, -.64, 1.18, -1.18]:
		alternatives.append(chair.global_position + (preferred - chair.global_position).rotated(Vector3.UP, angle))
	for at in alternatives:
		if at.distance_to(chair.global_position) > 1.7 or not _safe_stand(at):
			continue
		var line := PhysicsRayQueryParameters3D.create(origin, at + Vector3.UP * .55,
			LuminaireSystem.LAYER_WALLS | LuminaireSystem.LAYER_ITEMS | LuminaireSystem.LAYER_SURFACES)
		line.exclude = [record.colliderBody.get_rid()]
		if app.get_world_3d().direct_space_state.intersect_ray(line).is_empty():
			return at
	return Vector3.INF

func item_changed(uid: String) -> void:
	seats.erase(uid)
	cat_anchors.erase(uid)
	var rec: Dictionary = app.luminaires.by_id.get(uid, {})
	if not rec.is_empty() and rec.ownedByPlayer:
		var spec: Dictionary = app.luminaires.get_item_spec(rec.assetId)
		var root: Node3D = rec.root
		var at: Vector3 = root.global_position
		match str(spec.get("use", "")):
			"seat":
				var facing := Basis(Vector3.UP, root.rotation.y + float(spec.facingYaw)) * Vector3.FORWARD
				var eye := at + Vector3.UP * 1.17 + facing * .02
				seats[uid] = {"id": uid, "mobile": true, "label": spec.label, "anchor": _array(at),
					"sitEye": _array(eye), "lookAt": _array(eye + facing * 4.0 - Vector3.UP * .18),
					"standPos": _array(root.to_global(_vector(spec.anchorLocal)))}
			"scratch", "toy":
				var tags := ["scratch_post"] if spec.use == "scratch" else ["home_toy"]
				if rec.surfaceType == "porch":
					tags.append("porch")
				cat_anchors[uid] = {"id": "home_" + uid, "homeItem": uid, "use": spec.use,
					"pos": _array(root.to_global(_vector(spec.anchorLocal))), "yaw": root.global_rotation.y, "tags": tags}
	if is_instance_valid(app.cat_companion):
		app.cat_companion.set_home_item_anchor(uid, cat_anchors.get(uid, {}))

func attach_cat() -> void:
	for uid in cat_anchors:
		app.cat_companion.set_home_item_anchor(uid, cat_anchors[uid])

static func _vector(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

static func _array(v: Vector3) -> Array:
	return [v.x, v.y, v.z]
