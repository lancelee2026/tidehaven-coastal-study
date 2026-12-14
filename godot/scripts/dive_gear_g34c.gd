extends Node3D
## The porch model reflects existing N/Y state. It does not own equipment state.

const MODEL := "res://assets/reef/g34c/dive-gear.glb"
const PORCH := Vector3(-4.44, 2.68, 2.25)
const GRIP := Vector3(0, .36, 0)
static var _model: PackedScene
var _kit: Node3D
var _tank: Node3D
var _mask_body: Node3D
var _mask_lens: Node3D
var _collision: CollisionShape3D


func setup() -> void:
	position = PORCH
	if _model == null:
		_model = load(MODEL) as PackedScene if ResourceLoader.exists(MODEL) else _read_source_model()
	if _model == null:
		return
	_kit = _model.instantiate()
	add_child(_kit)
	_tank = _kit.find_child("TankAndRegulator", true, false)
	_mask_body = _kit.find_child("MaskBody", true, false)
	_mask_lens = _kit.find_child("MaskLens", true, false)
	var pad := MeshInstance3D.new()
	var pad_mesh := BoxMesh.new()
	pad_mesh.size = Vector3(.53, .026, .41)
	var pad_material := StandardMaterial3D.new()
	pad_material.albedo_color = Color("#364543")
	pad_material.roughness = .84
	pad_mesh.material = pad_material
	pad.mesh = pad_mesh
	pad.position.y = .013
	add_child(pad)
	_kit.position.y = .026
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var box := BoxShape3D.new()
	box.size = Vector3(.37, .78, .34)
	_collision = CollisionShape3D.new()
	_collision.shape = box
	_collision.position = Vector3(.02,.41,.03)
	body.add_child(_collision)


func reflect(scuba: bool, mask: bool) -> void:
	if not is_instance_valid(_tank):
		return
	_tank.visible = not scuba
	_mask_body.visible = not scuba or not mask
	_mask_lens.visible = _mask_body.visible
	if _collision.disabled != scuba:
		_collision.set_deferred("disabled", scuba)


func target(ray: Dictionary, foraging: ShoreForaging, space: PhysicsDirectSpaceState3D) -> bool:
	if not is_instance_valid(_tank):
		return false
	var at := to_global(GRIP + Vector3(0,0,.22))
	var from: Vector3 = ray.origin
	var offset := at - from
	return offset.length() <= 2.25 and ray.dir.dot(offset.normalized()) >= .87 		and foraging._has_clear_line_of_sight(space, from, at, .08)



static func _read_source_model() -> PackedScene:
	# A source checkout can start before its editor import cache is populated.
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(MODEL, state) != OK:
		return null
	var root := document.generate_scene(state)
	if root == null:
		return null
	var packed := PackedScene.new()
	var result := packed.pack(root)
	root.free()
	return packed if result == OK else null
