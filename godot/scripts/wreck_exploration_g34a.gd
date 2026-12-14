extends Node3D
## Two adjacent fragments of the W01 wreck. Source meshes and optics come from A03.

const ANCHOR := Vector3(67.75, -27.28, 60.06)
const ENTER_RADIUS := 54.0
const LEAVE_RADIUS := 60.0

# Each station follows the measured seabed. The taller cargo frames lead to
# progressively lower, inward-set timbers at the open forward fragment.
const CARGO := [
	Vector4(66.15, 56.08, .69, .94), Vector4(65.12, 55.99, 1.12, 1.12),
	Vector4(64.04, 55.94, 1.00, 1.15), Vector4(62.91, 55.96, 1.11, 1.11),
	Vector4(61.80, 56.04, 1.07, 1.04), Vector4(60.74, 56.17, .69, .94),
]
const FORE := [
	Vector4(59.49, 56.37, .69, .95), Vector4(58.31, 56.62, .62, .91),
	Vector4(57.18, 56.78, .59, .87), Vector4(56.10, 56.96, .54, .81),
	Vector4(55.13, 57.12, .49, .71), Vector4(54.21, 57.19, .39, .49),
]

var mounts := 0
var releases := 0
var builds := 0
var _world
var _hold
var _prototypes: Dictionary
var _wood: Material
var _silt: Material
var _barnacle_mesh: Mesh
var _barnacle_material: Material
var _batches: Array[ArrayMesh] = []
var _collision: ConcavePolygonShape3D
var _mounted: Node3D


func setup(world, hold, prototypes: Dictionary, silt: Material) -> void:
	_world = world
	_hold = hold
	_prototypes = prototypes
	_wood = hold._timber_mat
	_silt = silt
	var barnacles := hold.find_child("WreckAcornBarnacles", true, false) as MultiMeshInstance3D
	if barnacles != null and barnacles.multimesh != null:
		_barnacle_mesh = barnacles.multimesh.mesh
		_barnacle_material = barnacles.material_override


func update(camera_pos: Vector3, indoors: bool) -> void:
	var radius := LEAVE_RADIUS if _mounted != null else ENTER_RADIUS
	var near := not indoors and camera_pos.distance_squared_to(ANCHOR) < radius * radius
	if near and _mounted == null:
		if _batches.is_empty():
			_build()
		_mount()
	elif not near and _mounted != null:
		release()


func release() -> void:
	if _mounted == null:
		return
	remove_child(_mounted)
	_mounted.queue_free()
	_mounted = null
	releases += 1


func get_status() -> Dictionary:
	return {"mounted": _mounted != null, "mounts": mounts, "releases": releases, "builds": builds,
		"batches": _batches.size(), "physicsActive": _mounted != null and _collision != null}


func _bed(x: float, z: float) -> float:
	return _world.sample_bed_height(x, z)


func _piece(st: SurfaceTool, key: String, at: Vector3, size: Vector3, euler := Vector3.ZERO) -> void:
	var mesh: Mesh = _prototypes[key]
	st.append_from(mesh, 0, Transform3D(Basis.from_euler(euler).scaled_local(size), at))


func _start_batch() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _build() -> void:
	var timbers := _start_batch()
	var silt := _start_batch()
	var attachments := _start_batch()
	_build_cargo(timbers, silt, attachments)
	_build_fore(timbers, silt, attachments)
	_batches.assign([timbers.commit(), silt.commit(), attachments.commit() if _barnacle_mesh != null else null])
	_collision = _batches[0].create_trimesh_shape()
	_collision.backface_collision = true
	builds += 1


func _build_cargo(timbers: SurfaceTool, silt: SurfaceTool, attachments: SurfaceTool) -> void:
	for i in CARGO.size():
		var frame: Vector4 = CARGO[i]
		_frame(timbers, attachments, frame, .05 * sin(float(i)), true)
		if i in [1, 3, 4]:
			var floor_y := _bed(frame.x, frame.y)
			var shift := .29 if i < 4 else .64
			_piece(timbers, "WreckBrokenBeam_Curved", Vector3(frame.x, floor_y + 2.98, frame.y + shift),
				Vector3(1.05, 1.0, .98 if i < 4 else .62), Vector3(0.02, .035, -.035))
			# Short, staggered deck boards preserve skylight openings and a straight escape upwards.
			for j in (3 if i == 1 else 2):
				var z := frame.y + .69 + j * .26
				_hold._add_box_to_st(timbers, Vector3(frame.x - .38, floor_y + 3.10, z),
					Vector3(1.18 - j * .14, .11, .21), Vector3(.025, .04 * j, -.03), Color(.82, .78, .70))
	# The long broken port wall, versus missing lower strakes on the opposite side.
	_band(timbers, Vector2(63.37,57.52), "WreckBrokenStrake_A", .72, Vector3(1.42, 1.04, .95), -.025)
	_band(timbers, Vector2(63.04,57.60), "WreckBrokenStrake_A", 1.11, Vector3(1.24, 1.0, .94), -.015)
	_band(timbers, Vector2(63.54,57.58), "WreckBrokenStrake_A", 1.49, Vector3(1.19, .92, .96), .025)
	_band(timbers, Vector2(63.12,57.45), "WreckBrokenStrake_B", 1.86, Vector3(1.32, .79, .90), .040)
	_band(timbers, Vector2(64.72,54.47), "WreckBrokenStrake_A", .75, Vector3(.86, 1.0, .86), .07)
	_band(timbers, Vector2(62.05,54.44), "WreckBrokenStrake_B", .56, Vector3(.79, .93, .89), -.06)
	_band(timbers, Vector2(63.17,56.99), "WreckSiltDrift_Port", -.01, Vector3(1.09, .72, .79), -.01, silt)
	for i in range(3):
		var x := 62.8 + i * .96
		_deck(timbers, Vector2(x, 56.07), 1.02, 5, .04 * sin(i * 2.0))


func _build_fore(timbers: SurfaceTool, silt: SurfaceTool, attachments: SurfaceTool) -> void:
	for i in FORE.size():
		var frame: Vector4 = FORE[i]
		_frame(timbers, attachments, frame, .13 + .055 * i, i % 2 == 0)
	for i in range(3):
		var x := 55.6 + i * 1.40
		_deck(timbers, Vector2(x, 57.08 - i * .17), 1.33, 3, -.12)
	_band(timbers, Vector2(57.46,57.91), "WreckBrokenStrake_A", .57, Vector3(1.03, .95, .9), -.135)
	_band(timbers, Vector2(56.43,57.85), "WreckBrokenStrake_B", .94, Vector3(.8, .7, .9), -.18)
	_band(timbers, Vector2(57.42,55.69), "WreckBrokenStrake_B", .38, Vector3(.94, .85, .85), .05)
	_band(timbers, Vector2(58.13,57.53), "WreckSiltDrift_Stbd", -.02, Vector3(.88, .65, .80), -.16, silt)


func _frame(timbers: SurfaceTool, attachments: SurfaceTool, station: Vector4, heel: float, paired: bool) -> void:
	var at := Vector3(station.x, _bed(station.x, station.y) - .06, station.y)
	_piece(timbers, "WreckCurvedRib_Port", at, Vector3(1.13, station.z, station.w), Vector3(heel, .02, -.035))
	if paired:
		_piece(timbers, "WreckCurvedRib_Stbd", at, Vector3(1.03, station.z * .76, station.w), Vector3(heel * .75, -.045, .045))
	# A partially buried transverse timber visually connects both heels to the bed.
	_hold._add_box_to_st(timbers, at + Vector3(0, .07, 0), Vector3(.16, .19, 1.9 * station.w),
		Vector3(heel, .02, -.035), Color(.69, .64, .55))
	if _barnacle_mesh == null:
		return
	for i in range(5):
		var h := .30 + float(i) * .067
		var z := (0.88 + float(i) * .048) * station.w
		var pos := at + Vector3(.005, h * station.z, z)
		var base := Basis.from_euler(Vector3(-1.57, 0, i * .46)).scaled_local(Vector3.ONE * (.034 + .007 * (i % 3)))
		attachments.append_from(_barnacle_mesh, 0, Transform3D(base, pos))


func _band(wood: SurfaceTool, xz: Vector2, key: String, y: float, size: Vector3, yaw: float, sediment: SurfaceTool = null) -> void:
	var dx := .75
	var grade := atan2(_bed(xz.x + dx, xz.y) - _bed(xz.x - dx, xz.y), 2.0 * dx)
	_piece(sediment if sediment != null else wood, key, Vector3(xz.x, _bed(xz.x, xz.y) + y, xz.y),
		size, Vector3(.06, yaw, grade))


func _deck(st: SurfaceTool, xz: Vector2, length_m: float, count: int, yaw: float) -> void:
	for i in count:
		var z := xz.y + (float(i) - float(count - 1) * .5) * .245
		var x := xz.x - .09 * (i % 3)
		var grade := atan2(_bed(x + .5, z) - _bed(x - .5, z), 1.0)
		_hold._add_box_to_st(st, Vector3(x, _bed(x, z) + .055, z),
			Vector3(length_m - (i % 3) * .14, .105, .209), Vector3(.015 * i, yaw, grade),
			Color(.76 - i * .045, .69 - i * .04, .60 - i * .035))


func _mount() -> void:
	_mounted = Node3D.new()
	_mounted.name = "W01ConnectedFragments"
	var materials: Array = [_wood, _silt, _barnacle_material]
	for i in _batches.size():
		if _batches[i] == null:
			continue
		var group := MeshInstance3D.new()
		group.name = ["TimberFrames", "Sediment", "AttachedBarnacles"][i]
		group.mesh = _batches[i]
		group.material_override = materials[i]
		group.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if i == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mounted.add_child(group)
	var solid := StaticBody3D.new()
	solid.name = "FragmentTimberCollision"
	solid.collision_layer = 1
	solid.collision_mask = 0
	solid.set_meta("surface_type", "wood")
	solid.set_meta("sector", "g34a_wreck_fragments")
	var shape := CollisionShape3D.new()
	shape.shape = _collision
	solid.add_child(shape)
	_mounted.add_child(solid)
	add_child(_mounted)
	mounts += 1
