extends SceneTree
## TE-G21-DS-R01 targeted technical verification (headless, real Godot physics).
## Builds a synthetic seabed + reef boulder + forage capture spheres, instantiates
## the production CrabActor and checks that route selection:
##   A open bed still moves freely;
##   B refuses targets that overlap a forage prop, and picks a clear alternative;
##   C refuses targets that overlap a reef boulder;
##   D reports "no feasible direction" instead of teleporting when fully enclosed;
##   E startle-flee is refused when every escape direction is blocked, and stays
##     geometrically clear while it runs when a direction is open.
## Output: single JSON line "DS_AVOIDANCE " + JSON.

const G21 := preload("res://scripts/reef_g21_life.gd")
const BED_Y := 0.0
const WATERLINE := 1.0
const PROP_RADIUS := 0.24
const PROP_Y := 0.12
const CLEAR_RADIUS := 0.30  # prop capture radius + probe radius
# Probe mask mirrors production: terrain bodies are layer 3 (bit 0 reaches them),
# layer 2 is omitted because the world-wide furniture support slab lives there.

var _stage: Node3D
var _space: PhysicsDirectSpaceState3D
var _props: Array[Vector3] = []
var _checks := {}
var _fail := 0

func _initialize() -> void:
	call_deferred("_run")

func _faces_quad(size: float) -> PackedVector3Array:
	var h := size * 0.5
	return PackedVector3Array([
		Vector3(-h, 0, -h), Vector3(-h, 0, h), Vector3(h, 0, h),
		Vector3(-h, 0, -h), Vector3(h, 0, h), Vector3(h, 0, -h),
	])

func _faces_box(center: Vector3, half: Vector3) -> PackedVector3Array:
	var c := center
	var h := half
	var v := [
		c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z),
		c + Vector3(h.x, -h.y, h.z), c + Vector3(-h.x, -h.y, h.z),
		c + Vector3(-h.x, h.y, -h.z), c + Vector3(h.x, h.y, -h.z),
		c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z),
	]
	var idx := [
		0, 1, 2, 0, 2, 3,        # bottom
		4, 6, 5, 4, 7, 6,        # top
		0, 4, 5, 0, 5, 1,        # -z
		1, 5, 6, 1, 6, 2,        # +x
		2, 6, 7, 2, 7, 3,        # +z
		3, 7, 4, 3, 4, 0,        # -x
	]
	var out := PackedVector3Array()
	for i in idx:
		out.append(v[i])
	return out

func _add_trimesh(faces: PackedVector3Array, layer: int) -> void:
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	# Synthetic test walls are double-sided so a probe cannot hide inside the box.
	shape.backface_collision = true
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	_stage.add_child(body)

func _add_prop(at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 16
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = PROP_RADIUS
	cs.shape = sph
	cs.position = Vector3(0, PROP_Y, 0)
	body.add_child(cs)
	body.position = at
	_stage.add_child(body)
	_props.append(at)

func _make_crab(at: Vector3, seed_int: int) -> Node3D:
	G21.ensure_shared_assets()
	var crab: Node3D = G21.CrabActor.new()
	crab.setup("g21_crab:test:0:0", "test", at, 0.90, 0.0, seed_int, true)
	_stage.add_child(crab)
	crab._rng.seed = seed_int
	return crab

func _flat_bed(_x: float, _z: float) -> float:
	return BED_Y

func _clear(space: PhysicsDirectSpaceState3D, probe: PhysicsShapeQueryParameters3D, p: Vector3) -> bool:
	return G21._spot_clear(space, probe, p.x, p.z, BED_Y)

## Independent geometric assertion: centre never closer than
## prop capture radius + probe radius, footprint ring also clear.
func _valid_target(p: Vector3, space: PhysicsDirectSpaceState3D, probe: PhysicsShapeQueryParameters3D) -> bool:
	if not _clear(space, probe, p):
		return false
	for k in G21.CRAB_FOOT_SAMPLES:
		var a := TAU * float(k) / float(G21.CRAB_FOOT_SAMPLES)
		var q := p + Vector3(cos(a) * G21.CRAB_FOOT_RADIUS, 0, sin(a) * G21.CRAB_FOOT_RADIUS)
		if not _clear(space, probe, q):
			return false
	return true

func _nearest_prop(p: Vector3) -> float:
	var best := 999.0
	for c in _props:
		best = minf(best, Vector2(p.x - c.x, p.z - c.z).length())
	return best

func _record(key: String, ok: bool, detail: Dictionary) -> void:
	detail["pass"] = ok
	_checks[key] = detail
	if not ok:
		_fail += 1

func _run() -> void:
	_stage = Node3D.new()
	root.add_child(_stage)
	_add_trimesh(_faces_quad(80.0), 3)  # seabed, layer 3 (LAYER_FLOOR bit)
	for i in 4:
		await physics_frame
	_space = _stage.get_world_3d().direct_space_state
	var probe := G21._make_obstacle_probe()

	# --- A: open bed, no obstacles -----------------------------------------
	var open_crab := _make_crab(Vector3(0, 0, 0), 11)
	var open_ok := 0
	var open_valid := 0
	for i in 24:
		var pick: Dictionary = open_crab._choose_target(float(i) * 0.2618, 0.72, 1.55, WATERLINE, Callable(self, "_flat_bed"))
		if bool(pick.get("ok", false)):
			open_ok += 1
			if _valid_target(pick["to"], _space, probe):
				open_valid += 1
	_record("A_open_bed", open_ok == 24 and open_valid == open_ok,
		{"tries": 24, "accepted": open_ok, "clear": open_valid})
	open_crab.queue_free()

	# --- B: forage prop directly ahead -------------------------------------
	_add_prop(Vector3(1.10, 0, 0))
	var prop_crab := _make_crab(Vector3(0, 0, 0), 22)
	var b_accepted := 0
	var b_rerouted := 0
	var b_min_prop := 999.0
	var b_valid := true
	for i in 60:
		var pick: Dictionary = prop_crab._choose_target(0.0, 0.72, 1.55, WATERLINE, Callable(self, "_flat_bed"))
		if bool(pick.get("ok", false)):
			b_accepted += 1
			if absf(wrapf(float(pick["heading"]), -PI, PI)) > 1e-4:
				b_rerouted += 1
			var p: Vector3 = pick["to"]
			b_min_prop = minf(b_min_prop, _nearest_prop(p))
			if not _valid_target(p, _space, probe):
				b_valid = false
	var b_prop_spot_blocked := not _valid_target(Vector3(1.10, 0, 0), _space, probe)
	_record("B_prop_ahead", b_valid and b_accepted > 0 and b_prop_spot_blocked and b_rerouted > 0 and b_min_prop >= 0.44,
		{"accepted": b_accepted, "reroutedToOtherHeading": b_rerouted, "propSpotRejected": b_prop_spot_blocked,
			"minPropDist": snappedf(b_min_prop, 0.001), "allAcceptedClear": b_valid})
	prop_crab.queue_free()
	# Remove prop body for later cases by rebuilding the stage.
	_reset_stage()
	await physics_frame

	# --- C: reef boulder directly ahead ------------------------------------
	_add_trimesh(_faces_box(Vector3(1.35, 0.75, 0), Vector3(0.75, 0.75, 0.75)), 3)
	var rock_crab := _make_crab(Vector3(0, 0, 0), 33)
	var c_accepted := 0
	var c_rerouted := 0
	var c_valid := true
	var c_outside_box := 0
	for i in 60:
		var pick: Dictionary = rock_crab._choose_target(0.0, 0.72, 1.55, WATERLINE, Callable(self, "_flat_bed"))
		if bool(pick.get("ok", false)):
			c_accepted += 1
			if absf(wrapf(float(pick["heading"]), -PI, PI)) > 1e-4:
				c_rerouted += 1
			var p: Vector3 = pick["to"]
			var inside_expanded_box := absf(p.x - 1.35) < 0.75 + G21.CRAB_FOOT_RADIUS \
				and absf(p.z) < 0.75 + G21.CRAB_FOOT_RADIUS
			if inside_expanded_box or not _valid_target(p, _space, probe):
				c_valid = false
			else:
				c_outside_box += 1
	# Probe exactly on the -x face: the lifted probe sphere straddles the wall.
	var c_face_blocked := not _valid_target(Vector3(0.58, 0, 0), _space, probe)
	_record("C_boulder_ahead", c_valid and c_accepted > 0 and c_face_blocked and c_rerouted > 0,
		{"accepted": c_accepted, "outsideExpandedBox": c_outside_box, "reroutedToOtherHeading": c_rerouted,
			"boulderFaceRejected": c_face_blocked, "allAcceptedClear": c_valid})
	rock_crab.queue_free()
	_reset_stage()
	await physics_frame

	# --- D: fully enclosed by props ----------------------------------------
	for k in 12:
		var a := TAU * float(k) / 12.0
		_add_prop(Vector3(cos(a) * 0.75, 0, sin(a) * 0.75))
	var ring_crab := _make_crab(Vector3(0, 0, 0), 44)
	var d_any := false
	for i in 24:
		var pick: Dictionary = ring_crab._choose_target(TAU * float(i) / 24.0, 0.72, 1.55, WATERLINE, Callable(self, "_flat_bed"))
		if bool(pick.get("ok", false)):
			d_any = true
	var pos_before: Vector3 = ring_crab.position
	# Hold still: update for 2 s of sim time; the crab must not move or teleport.
	for i in 120:
		ring_crab.update_crab(float(i) / 60.0, Vector3(0.4, 0, 0.0), true, WATERLINE, Callable(self, "_flat_bed"), true)
	var moved: float = ring_crab.position.distance_to(pos_before)
	_record("D_no_direction", (not d_any) and moved < 1e-4 and int(ring_crab.blocked_routes) > 0,
		{"anyAccepted": d_any, "movedDuringHold": snappedf(moved, 0.0001),
			"blockedRoutes": int(ring_crab.blocked_routes), "escapes": int(ring_crab.escapes)})
	ring_crab.queue_free()
	_reset_stage()
	await physics_frame

	# --- E: flee with an open lane ----------------------------------------
	# Prop wall behind the crab (+x), diver in front (-x): flee must go -x and stay clear.
	for k in 7:
		_add_prop(Vector3(1.05 + 0.12 * float(k % 2), 0, -0.9 + 0.30 * float(k)))
	var flee_crab := _make_crab(Vector3(0, 0, 0), 55)
	var started: bool = flee_crab.trigger_startle(0.0, Vector3(-0.55, 0, 0), WATERLINE, Callable(self, "_flat_bed"))
	var min_clear := 999.0
	var teleport := 0.0
	var prev: Vector3 = flee_crab.position
	var max_step := 0.0
	for i in 260:
		var t := float(i) / 60.0
		flee_crab.update_crab(t, Vector3(-0.55, 0, 0), true, WATERLINE, Callable(self, "_flat_bed"), true)
		var p: Vector3 = flee_crab.position
		if p.y != BED_Y:
			teleport = maxf(teleport, absf(p.y - BED_Y))
		max_step = maxf(max_step, p.distance_to(prev))
		prev = p
		if p.distance_to(Vector3(0, 0, 0)) < 0.01:
			continue
		min_clear = minf(min_clear, _nearest_prop(p))
	_record("E_flee_open_lane", started and teleport < 0.001 and max_step < 0.35 and min_clear >= 0.44,
		{"started": started, "escapes": int(flee_crab.escapes), "minPropDistDuringFlee": snappedf(min_clear, 0.001),
			"maxFrameStep": snappedf(max_step, 0.001), "bedDelta": snappedf(teleport, 0.0001)})
	flee_crab.queue_free()
	_reset_stage()
	await physics_frame

	# --- F: crab already inside a streamed boulder -------------------------
	# A neighbouring tile's outcrop can appear on top of a crab. It must walk out
	# toward a clear target instead of freezing inside the rock.
	# Boulder face at x=0.10 so the crab at the origin straddles it with one leg.
	_add_trimesh(_faces_box(Vector3(0.85, 0.75, 0), Vector3(0.75, 0.75, 0.75)), 3)
	var stuck_crab := _make_crab(Vector3(0, 0, 0), 66)
	var f_pick: Dictionary = stuck_crab._choose_target(0.0, 0.72, 1.55, WATERLINE, Callable(self, "_flat_bed"))
	var f_started: bool = bool(f_pick.get("ok", false)) and bool(f_pick.get("escaping", false))
	var f_clear := false
	if f_started:
		var tp: Vector3 = f_pick["to"]
		f_clear = _valid_target(tp, _space, probe) \
			and not (absf(tp.x - 0.85) < 0.75 + G21.CRAB_FOOT_RADIUS and absf(tp.z) < 0.75 + G21.CRAB_FOOT_RADIUS)
	_record("F_escape_streamed_boulder", f_started and f_clear,
		{"started": f_started, "escaping": bool(f_pick.get("escaping", false)),
			"targetClear": f_clear, "target": [snappedf(f_pick.get("to", Vector3.ZERO).x, 0.01), snappedf(f_pick.get("to", Vector3.ZERO).z, 0.01)]})
	stuck_crab.queue_free()

	var report := {
		"stage": "TE-G21-DS-R01",
		"engine": Engine.get_version_info()["string"],
		"physics": "PhysicsServer3D headless",
		"clearRadius": CLEAR_RADIUS,
		"footprintRadius": G21.CRAB_FOOT_RADIUS,
		"checks": _checks,
		"failed": _fail,
		"verdict": "PASS" if _fail == 0 else "FAIL",
	}
	print("DS_AVOIDANCE ", JSON.stringify(report))
	quit(0 if _fail == 0 else 1)

func _reset_stage() -> void:
	for c in _stage.get_children():
		_stage.remove_child(c)
		c.queue_free()
	_props.clear()
	_add_trimesh(_faces_quad(80.0), 3)
