extends Node3D
class_name CoastWorldStream

## TE-G20 Unified Coastal Geography + Frozen G19 Procedural World Core.
## - Reuses frozen res://experiments/g19/survey.gd (bed_vertex, oasis, plants, noise, field)
##   and res://experiments/g19/ecology.gd assets (reef-profiles.bin, reef-canyon-ecology.glb).
## - Loads editable local coastal layer (res://assets/coast_g20/{coast_height.bin,coast_mask.bin,coast_meta.json}).
## - Streams 17x17 (RADIUS=8) tiles in Production World W coordinates with 2-ring near-field
##   trimesh collision + deterministic G19 ecology, 3-ring release hysteresis, worker thread pool,
##   and missing-tile retreat safety.
## - Single authoritative height source for rendering, collision, support queries, and ocean bathymetry.

const Coords = preload("res://scripts/coast_coords.gd")
const G19Survey = preload("res://experiments/g19/survey.gd")
const ReefG21LifeScript = preload("res://scripts/reef_g21_life.gd")

const RADIUS := 8
const COAST_DIR := "res://assets/coast_g20/"
const SURFACE_SHADER = preload("res://shaders/coast_surface.gdshader")
const ROCK_SHADER = preload("res://shaders/reef_substrate.gdshader")
const FOLIAGE_SHADER = preload("res://shaders/reef_foliage.gdshader")

signal tile_mounted(id: Vector2i, node: Node3D)
signal tile_removing(id: Vector2i)

var meta: Dictionary = {}
var rx_min := -112
var rx_max := 96
var rz_min := -48
var rz_max := 128
var grid_nx := 209
var grid_nz := 177
var coast_heights_reef := PackedFloat32Array()
var coast_mask_tex: ImageTexture

var surface_mat: ShaderMaterial
var open_sea_mat: ShaderMaterial
var stone_mat: ShaderMaterial
var grasses: Dictionary = {}
var rock_profiles: Array[ArrayMesh] = []
var scanned_rocks_root: Node3D

## When true (production opt-in), triangles strictly inside the preserved Cottage ground rectangle
## (wx < COTTAGE_SEAM_X and wz in (COTTAGE_Z_MIN, COTTAGE_Z_MAX)) are omitted and border vertices
## are snapped to the exact seam so zero overlapping mesh/collision exists.
var exclude_cottage_box := false

var active: Dictionary = {}        # Vector2i -> MeshInstance3D
var ready_tiles: Dictionary = {}   # Vector2i -> int (physics frame ready)
var tile_max_y: Dictionary = {}    # Vector2i -> float (max world Y of tile vertices)
var tile_is_coast: Dictionary = {} # Vector2i -> bool (true if coastal/intertidal/steep-mask tile)
var failed: Dictionary = {}        # Vector2i -> bool
var pending: Array[Vector2i] = []
var center := Vector2i(999999, 999999)

var loads := 0
var releases := 0
var waits := 0
var last_generate_us := 0
var last_commit_us := 0

# Runtime spatial contribution & lifecycle budget (TE-G20.1)
var _above_water_far := false
var _dry_inland := false
var _daylight_outcrop_shadows := false
var _frame_tick := 0
var visible_tiles_count := 0
var coastal_tiles_count := 0
var open_sea_tiles_count := 0
var perf_render_01_vis_enabled := true

# TE-G21 modular marine life bound to Near tile lifecycle
var g21_tile_life: Dictionary = {} # Vector2i -> {crabs: Array, jellies: Array, seagrass: Node3D}
var g21_inventory: Node = null
var _g21_sim_time := 0.0
var g34b_crab_burrow := false
var _g34b_crab_scares: Dictionary = {}

var _job := -1
var _building := Vector2i.ZERO
var _result: Array = []
var _job_usec := 0
var _solar := 1.0
var _sun := Vector3(0.49, 0.59, 0.63)

func setup(lighting_env = null, p_exclude_cottage := false) -> bool:
	exclude_cottage_box = p_exclude_cottage
	if not FileAccess.file_exists(COAST_DIR + "coast_meta.json"):
		push_error("TE-G20 coast_meta.json missing")
		return false
	meta = JSON.parse_string(FileAccess.get_file_as_string(COAST_DIR + "coast_meta.json"))
	var g: Dictionary = meta["gridInReefCoords"]
	rx_min = int(g["rxMin"]); rx_max = int(g["rxMax"])
	rz_min = int(g["rzMin"]); rz_max = int(g["rzMax"])
	grid_nx = int(g["nx"]); grid_nz = int(g["nz"])

	coast_heights_reef = FileAccess.get_file_as_bytes(COAST_DIR + "coast_height.bin").to_float32_array()
	if coast_heights_reef.size() != grid_nx * grid_nz:
		push_error("TE-G20 coast_height.bin size mismatch")
		return false

	var mask_bytes := FileAccess.get_file_as_bytes(COAST_DIR + "coast_mask.bin")
	if mask_bytes.size() == grid_nx * grid_nz * 4:
		var mimg := Image.create_from_data(grid_nx, grid_nz, false, Image.FORMAT_RGBA8, mask_bytes)
		coast_mask_tex = ImageTexture.create_from_image(mimg)

	if lighting_env != null and lighting_env.sun_light != null:
		_sun = lighting_env.sun_light.global_basis.z

	_init_materials(lighting_env)
	_init_ecology_assets()
	_mount_scanned_coast_rocks()
	return true

func _init_materials(lighting_env) -> void:
	var focus_atlas := preload("res://assets/reef/wave-focus.webp")

	surface_mat = ShaderMaterial.new()
	surface_mat.shader = SURFACE_SHADER
	surface_mat.set_shader_parameter("coast_mask", coast_mask_tex)
	surface_mat.set_shader_parameter("reef_grid_bounds", Vector4(rx_min, rz_min, rx_max, rz_max))
	surface_mat.set_shader_parameter("grass_tile", preload("res://assets/textures/grass.jpg"))
	surface_mat.set_shader_parameter("sand_tile", preload("res://assets/textures/sand.jpg"))
	surface_mat.set_shader_parameter("trail_tile", preload("res://assets/town/rocky_trail.jpg"))
	surface_mat.set_shader_parameter("land_rock_tile", preload("res://assets/town/coast_land_rocks_01.jpg"))
	surface_mat.set_shader_parameter("reef_sand", preload("res://assets/reef/reef-sand-color.webp"))
	surface_mat.set_shader_parameter("reef_sand_relief", preload("res://assets/reef/reef-sand-relief.webp"))
	surface_mat.set_shader_parameter("reef_stone", preload("res://assets/reef/reef-stone-color.webp"))
	surface_mat.set_shader_parameter("reef_stone_relief", preload("res://assets/reef/reef-stone-relief.webp"))
	surface_mat.set_shader_parameter("focus_atlas", focus_atlas)
	surface_mat.set_shader_parameter("waterline", Coords.PRODUCTION_WATERLINE)
	surface_mat.set_shader_parameter("sun_direction", _sun)
	surface_mat.set_shader_parameter("solar_weight", _solar)
	if lighting_env != null and lighting_env.has_method("register_terrain_material"):
		lighting_env.register_terrain_material(surface_mat)

	stone_mat = ShaderMaterial.new()
	stone_mat.shader = ROCK_SHADER
	stone_mat.set_shader_parameter("substrate", preload("res://assets/reef/reef-stone-color.webp"))
	stone_mat.set_shader_parameter("relief", preload("res://assets/reef/reef-stone-relief.webp"))
	stone_mat.set_shader_parameter("focus_atlas", focus_atlas)
	stone_mat.set_shader_parameter("waterline", Coords.PRODUCTION_WATERLINE)
	stone_mat.set_shader_parameter("stone", true)
	stone_mat.set_shader_parameter("triplanar_stone", true)
	stone_mat.set_shader_parameter("sun_direction", _sun)
	stone_mat.set_shader_parameter("solar_weight", _solar)

	# Lightweight G19/G11 seabed material for pure open-sea tiles outside coastal mask (3 texture taps vs 19!)
	open_sea_mat = ShaderMaterial.new()
	open_sea_mat.shader = ROCK_SHADER
	open_sea_mat.set_shader_parameter("substrate", preload("res://assets/reef/reef-sand-color.webp"))
	open_sea_mat.set_shader_parameter("relief", preload("res://assets/reef/reef-sand-relief.webp"))
	open_sea_mat.set_shader_parameter("focus_atlas", focus_atlas)
	open_sea_mat.set_shader_parameter("waterline", Coords.PRODUCTION_WATERLINE)
	open_sea_mat.set_shader_parameter("stone", false)
	open_sea_mat.set_shader_parameter("recovered_optics", true)
	open_sea_mat.set_shader_parameter("sun_direction", _sun)
	open_sea_mat.set_shader_parameter("solar_weight", _solar)

func _init_ecology_assets() -> void:
	# Reuse frozen G19 unit rock profiles (4 Poly Haven CC0 silhouettes)
	var f := FileAccess.open("res://experiments/g19/reef-profiles.bin", FileAccess.READ)
	if f != null:
		for _i in 4:
			var count := f.get_32()
			var indices := f.get_32()
			var a: Array = []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = f.get_buffer(count * 12).to_vector3_array()
			a[Mesh.ARRAY_NORMAL] = f.get_buffer(count * 12).to_vector3_array()
			a[Mesh.ARRAY_TEX_UV] = f.get_buffer(count * 8).to_vector2_array()
			var ix := f.get_buffer(indices * 4).to_int32_array()
			for i in range(0, indices, 3):
				var tmp := ix[i + 1]
				ix[i + 1] = ix[i + 2]
				ix[i + 2] = tmp
			a[Mesh.ARRAY_INDEX] = ix
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			mesh.surface_set_material(0, stone_mat)
			rock_profiles.append(mesh)
		f.close()

	# Reuse historical kelp & seagrass meshes + reef_foliage shader
	var pack := ResourceLoader.load("res://assets/reef/reef-canyon-ecology.glb") as PackedScene
	if pack != null:
		var archived := pack.instantiate()
		var focus_atlas := preload("res://assets/reef/wave-focus.webp")
		var tissue := preload("res://assets/reef/living-tissue-atlas.jpg")
		for child in archived.get_children():
			if not child is MeshInstance3D:
				continue
			var mi := child as MeshInstance3D
			var surf: Material = mi.mesh.surface_get_material(0)
			if surf == null:
				continue
			var kind := str(surf.resource_name)
			if kind not in ["kelp", "seagrass"] or grasses.has(kind):
				continue
			var leaf := ShaderMaterial.new()
			leaf.shader = FOLIAGE_SHADER
			leaf.set_shader_parameter("focus_atlas", focus_atlas)
			leaf.set_shader_parameter("tissue", tissue)
			leaf.set_shader_parameter("blade_height", mi.mesh.get_aabb().size.y)
			leaf.set_shader_parameter("broad_frond", kind == "kelp")
			leaf.set_shader_parameter("waterline", Coords.PRODUCTION_WATERLINE)
			leaf.set_shader_parameter("sun_direction", _sun)
			leaf.set_shader_parameter("solar_weight", _solar)
			grasses[kind] = [mi.mesh, leaf]
		archived.free()

func _mount_scanned_coast_rocks() -> void:
	# Reuse legal Poly Haven CC0 scanned coastal boulders & ledges (g11a-coast-scans.glb)
	# embedded cleanly into coastal headlands and reef transition shelves (no exposed undersides!).
	var clusters: Array = meta.get("scannedRockClustersWorld", [])
	if clusters.is_empty():
		return
	var pack := ResourceLoader.load("res://assets/town/g11a-coast-scans.glb") as PackedScene
	if pack == null:
		return
	scanned_rocks_root = Node3D.new()
	scanned_rocks_root.name = "G20ScannedCoastRocks"
	add_child(scanned_rocks_root)

	var scan_mat := StandardMaterial3D.new()
	scan_mat.albedo_texture = preload("res://assets/town/coast_land_rocks_01.jpg")
	scan_mat.normal_enabled = true
	scan_mat.normal_texture = preload("res://assets/town/coast_land_rocks_01-n.jpg")
	scan_mat.normal_scale = 0.78
	scan_mat.roughness = 0.89
	scan_mat.uv1_triplanar = true
	scan_mat.uv1_world_triplanar = true
	scan_mat.uv1_scale = Vector3(0.32, 0.32, 0.32)

	var src_scene := pack.instantiate()
	var proto_meshes: Dictionary = {}
	for nm in ["Boulder", "Ledge"]:
		var found := src_scene.find_child(nm, true, false) as MeshInstance3D
		if found != null and found.mesh != null:
			proto_meshes[nm] = found.mesh
	for c in clusters:
		var mname := str(c.get("mesh", "Boulder"))
		if not proto_meshes.has(mname):
			continue
		var wx := float(c["x"])
		var wz := float(c["z"])
		# In production opt-in, skip rocks inside the already-populated Cottage dry yard
		if exclude_cottage_box and wx < Coords.COTTAGE_SEAM_X - 1.5 and wz > Coords.COTTAGE_Z_MIN + 2.0 and wz < Coords.COTTAGE_Z_MAX - 2.0:
			continue
		var wy := float(c["y"])
		var sc: Array = c.get("scale", [1.0, 1.0, 1.0])
		var rock := MeshInstance3D.new()
		rock.name = "CoastRock_" + str(c["id"])
		rock.mesh = proto_meshes[mname]
		rock.material_override = stone_mat if wy < Coords.PRODUCTION_WATERLINE - 0.6 else scan_mat
		rock.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		rock.transform = Transform3D(
			Basis(Vector3.UP, float(c.get("yaw", 0.0))).scaled_local(Vector3(float(sc[0]), float(sc[1]), float(sc[2]))),
			Vector3(wx, wy, wz)
		)
		scanned_rocks_root.add_child(rock)
		var faces := rock.mesh.get_faces()
		for k in faces.size():
			faces[k] = rock.transform * faces[k]
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		var body := StaticBody3D.new()
		body.collision_layer = 3
		body.collision_mask = 0
		body.set_meta("surface_type", "terrain")
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		scanned_rocks_root.add_child(body)
	src_scene.free()

# --- Single Authoritative Height Query (Reef & Production World) ---

func vertex_reef(rx: int, rz: int) -> float:
	if rx >= rx_min and rx <= rx_max and rz >= rz_min and rz <= rz_max and not coast_heights_reef.is_empty():
		return coast_heights_reef[(rz - rz_min) * grid_nx + (rx - rx_min)]
	return G19Survey.bed_vertex(float(rx), float(rz))

func height_reef(rx: float, rz: float) -> float:
	var i := floori(rx)
	var j := ceili(rz)
	var u := rx - float(i)
	var v := float(j) - rz
	var b := vertex_reef(i + 1, j)
	var c := vertex_reef(i, j - 1)
	if u + v <= 1.0:
		return vertex_reef(i, j) * (1.0 - u - v) + b * u + c * v
	return vertex_reef(i + 1, j - 1) * (u + v - 1.0) + c * (1.0 - u) + b * (1.0 - v)

func sample_world_height(wx: float, wz: float) -> float:
	var r := Coords.world_xz_to_reef_xz(wx, wz)
	return height_reef(r.x, r.y) + Coords.Y_OFFSET

func apply_bathymetry_to_ocean(ocean_mat: ShaderMaterial) -> void:
	## Uploads the EXACT same authoritative coastal heightfield directly to coastal_ocean.gdshader!
	## coastal_ocean.gdshader samples point = vec2(world_xz.x, -world_xz.y) inside survey = vec4(xmin, by_min, xmax, by_max).
	## Notice: by = -wz, so by_min = -wz_max, by_max = -wz_min.
	var wx_min := 79.0 - float(rz_max) # -49.0
	var wx_max := 79.0 - float(rz_min) # 127.0
	var wz_min := float(rx_min) + 9.2  # -102.8
	var wz_max := float(rx_max) + 9.2  # 105.2
	var by_min := -wz_max              # -105.2
	var by_max := -wz_min              # 102.8
	var w_px := grid_nz # 177 along World X
	var h_px := grid_nx # 209 along by = -wz
	var buf := PackedFloat32Array()
	buf.resize(w_px * h_px)
	for iy in h_px:
		# iy=0 -> by=by_min => wz=wz_max => rx=rx_max; iy=h_px-1 -> by=by_max => wz=wz_min => rx=rx_min
		var rx := rx_max - iy
		for ix in w_px:
			# ix=0 -> wx=wx_min => rz=rz_max; ix=w_px-1 -> wx=wx_max => rz=rz_min
			var rz := rz_max - ix
			buf[iy * w_px + ix] = vertex_reef(rx, rz) + Coords.Y_OFFSET
	var img := Image.create_from_data(w_px, h_px, false, Image.FORMAT_RF, buf.to_byte_array())
	var tex := ImageTexture.create_from_image(img)
	ocean_mat.set_shader_parameter("heights", tex)
	ocean_mat.set_shader_parameter("survey", Vector4(wx_min, by_min, wx_max, by_max))
	ocean_mat.set_shader_parameter("outside_bed_y", -23.5)
	ocean_mat.set_shader_parameter("waterline_y", Coords.PRODUCTION_WATERLINE)

func update_sun(solar: float, direction: Vector3) -> void:
	_solar = solar
	_sun = direction
	if surface_mat != null:
		surface_mat.set_shader_parameter("solar_weight", solar)
		surface_mat.set_shader_parameter("sun_direction", direction)
	if open_sea_mat != null:
		open_sea_mat.set_shader_parameter("solar_weight", solar)
		open_sea_mat.set_shader_parameter("sun_direction", direction)
	if stone_mat != null:
		stone_mat.set_shader_parameter("solar_weight", solar)
		stone_mat.set_shader_parameter("sun_direction", direction)
	for pair in grasses.values():
		pair[1].set_shader_parameter("solar_weight", solar)
		pair[1].set_shader_parameter("sun_direction", direction)
	ReefG21LifeScript.update_sun(solar, direction)

func _tile_overlaps_coast_grid(id: Vector2i) -> bool:
	var rx0 := id.x * 32
	var rx1 := rx0 + 32
	var rz0 := id.y * 32
	var rz1 := rz0 + 32
	return rx1 >= rx_min and rx0 <= rx_max and rz1 >= rz_min and rz0 <= rz_max

func update_runtime_budget(camera_pos: Vector3, weather: String, in_water: bool) -> void:
	## Separates residency & physics readiness from render submission using physical depth/height hysteresis.
	## Above-water & shallow-visible tiles (max_y > -4.5m) ALWAYS stay visible (zero window/reflection/shore loss!).
	var wl := Coords.PRODUCTION_WATERLINE
	var next_above_far := _above_water_far
	if perf_render_01_vis_enabled:
		if in_water or camera_pos.y <= wl + 0.05:
			next_above_far = false
		elif camera_pos.y >= wl + 0.12:
			next_above_far = true
	else:
		if in_water or camera_pos.y <= wl + 0.65:
			next_above_far = false
		elif camera_pos.y >= wl + 1.15:
			next_above_far = true

	var next_dry_inland := next_above_far and exclude_cottage_box and camera_pos.x < Coords.COTTAGE_SEAM_X - 4.0 and camera_pos.z > Coords.COTTAGE_Z_MIN + 4.0 and camera_pos.z < Coords.COTTAGE_Z_MAX - 4.0
	var next_outcrop_shadows := (not next_above_far) and weather != "night" and (in_water or camera_pos.y < wl + 0.25)

	var state_changed := (next_above_far != _above_water_far) or (next_outcrop_shadows != _daylight_outcrop_shadows)
	_above_water_far = next_above_far
	_dry_inland = next_dry_inland
	_daylight_outcrop_shadows = next_outcrop_shadows

	if state_changed:
		_refresh_all_tile_visibility()

func _apply_tile_visibility(id: Vector2i, node: MeshInstance3D) -> void:
	var max_y: float = float(tile_max_y.get(id, 0.0))
	var hide_deep := _above_water_far and max_y <= -4.5
	node.visible = not hide_deep
	var detail := node.get_node_or_null("Near")
	if detail != null:
		for ch in detail.get_children():
			if ch is MeshInstance3D:
				ch.visible = not hide_deep
				ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _daylight_outcrop_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif ch is MultiMeshInstance3D:
				ch.visible = not hide_deep
			elif ch.name == "G21Life":
				# Keep underwater crabs, moon jellies & shallow seagrass completely hidden when dry indoors/above-water-far
				ch.visible = not _above_water_far

func _refresh_all_tile_visibility() -> void:
	visible_tiles_count = 0
	for id: Vector2i in active.keys():
		var node: MeshInstance3D = active[id]
		_apply_tile_visibility(id, node)
		if node.visible:
			visible_tiles_count += 1

# --- Frozen G19 17x17 Streaming Window & Worker Thread Pool ---

func distance_to_center(id: Vector2i) -> int:
	var d: Vector2i = (id - center).abs()
	return maxi(d.x, d.y)

func _schedule(id: Vector2i) -> void:
	center = id
	for k: Vector2i in active.keys():
		if distance_to_center(k) > RADIUS + 1:
			tile_removing.emit(k)
			active[k].queue_free()
			active.erase(k)
			ready_tiles.erase(k)
			tile_max_y.erase(k)
			tile_is_coast.erase(k)
			g21_tile_life.erase(k)
			releases += 1
		else:
			_detail(k)
	pending.clear()
	for z in range(-RADIUS, RADIUS + 1):
		for x in range(-RADIUS, RADIUS + 1):
			var k := center + Vector2i(x, z)
			if not active.has(k) and not failed.has(k) and (_job < 0 or k != _building):
				pending.append(k)
	pending.sort_custom(func(a: Vector2i, b: Vector2i): return a.distance_squared_to(center) < b.distance_squared_to(center))

func _arrays_world_at(id: Vector2i) -> Array:
	var cells := 32
	var halo := cells + 3
	var heights := PackedFloat32Array()
	heights.resize(halo * halo)
	for j in halo:
		for i in halo:
			heights[j * halo + i] = vertex_reef(id.x * 32 + (i - 1), (id.y + 1) * 32 - (j - 1))

	var pos := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()

	for j in cells + 1:
		for i in cells + 1:
			var k := (j + 1) * halo + i + 1
			var rx := float(id.x * 32 + i)
			var rz := float((id.y + 1) * 32 - j)
			var w := Coords.reef_to_world(Vector3(rx, heights[k], rz))
			if exclude_cottage_box:
				# Snap exact border columns/rows cleanly onto Cottage ground-height.bin seam,
				# and tuck the 1-meter interior skirt ring slightly beneath Ground (-0.09 m) to seal T-junction cracks without z-fighting.
				if absf(w.x - 22.0) < 0.01 and w.z >= Coords.COTTAGE_Z_MIN - 1.0 and w.z <= Coords.COTTAGE_Z_MAX + 1.0:
					w.x = Coords.COTTAGE_SEAM_X
				if absf(w.z - 38.2) < 0.05 and w.x <= Coords.COTTAGE_SEAM_X + 1.0:
					w.z = Coords.COTTAGE_Z_MAX
				elif absf(w.z - (-70.8)) < 0.05 and w.x <= Coords.COTTAGE_SEAM_X + 1.0:
					w.z = Coords.COTTAGE_Z_MIN
				var inside_x := w.x < Coords.COTTAGE_SEAM_X - 0.35
				var inside_z := w.z > Coords.COTTAGE_Z_MIN + 0.35 and w.z < Coords.COTTAGE_Z_MAX - 0.35
				if inside_x and inside_z:
					w.y -= 0.012
			pos.append(w)
			var rn := Vector3(heights[k - 1] - heights[k + 1], 2.0, heights[k + halo] - heights[k - halo]).normalized()
			normals.append(Coords.reef_normal_to_world(rn))
			uv.append(Vector2(w.x * 0.16, w.z * 0.16))

	for j in cells:
		for i in cells:
			var a := j * (cells + 1) + i
			var b := a + 1
			var c := a + cells + 1
			var d := c + 1
			if exclude_cottage_box:
				var mid := (pos[a] + pos[b] + pos[c] + pos[d]) * 0.25
				if mid.x < Coords.COTTAGE_SEAM_X - 1.05 and mid.z > Coords.COTTAGE_Z_MIN + 1.05 and mid.z < Coords.COTTAGE_Z_MAX - 1.05:
					continue
			ix.append_array(PackedInt32Array([a, c, b, b, c, d]))

	if ix.is_empty():
		return []
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = ix
	return arrays

func _build_task(id: Vector2i) -> void:
	var t := Time.get_ticks_usec()
	_result = _arrays_world_at(id)
	_job_usec = Time.get_ticks_usec() - t

func follow(world_pos: Vector3) -> void:
	_frame_tick += 1
	var id := Coords.world_to_reef_tile(world_pos)
	if id != center:
		_schedule(id)
	if _job >= 0:
		if not WorkerThreadPool.is_task_completed(_job):
			return
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1
		last_generate_us = _job_usec
		if distance_to_center(_building) <= RADIUS + 1 and not failed.has(_building):
			var t := Time.get_ticks_usec()
			var node := MeshInstance3D.new()
			node.name = "g20_bed_%d_%d" % [_building.x, _building.y]
			var max_y := -999.0
			var is_coast := false
			if not _result.is_empty():
				var mesh := ArrayMesh.new()
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _result)
				var aabb := mesh.get_aabb()
				max_y = aabb.position.y + aabb.size.y
				# Geographic material tiering: edited coastal/intertidal/reef-slope tiles (max_y > -16m) use coast_surface;
				# pure deep open-sea tiles reuse lightweight G19/G11 reef_substrate (stone=false).
				is_coast = _tile_overlaps_coast_grid(_building) and max_y > -16.0
				node.mesh = mesh
				node.material_override = surface_mat if is_coast else open_sea_mat
				node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tile_max_y[_building] = max_y
			tile_is_coast[_building] = is_coast
			add_child(node)
			active[_building] = node
			loads += 1
			_detail(_building)
			_apply_tile_visibility(_building, node)
			_recount_tile_stats()
			tile_mounted.emit(_building, node)
			last_commit_us = Time.get_ticks_usec() - t
		_result = []
	if not pending.is_empty():
		var pick_idx := -1
		if not _dry_inland:
			pick_idx = 0
		else:
			for pi in pending.size():
				var cand: Vector2i = pending[pi]
				if distance_to_center(cand) <= 3 or _tile_overlaps_coast_grid(cand):
					pick_idx = pi
					break
		if pick_idx >= 0:
			_building = pending[pick_idx]
			pending.remove_at(pick_idx)
			_job = WorkerThreadPool.add_task(_build_task.bind(_building))

func _recount_tile_stats() -> void:
	visible_tiles_count = 0
	coastal_tiles_count = 0
	open_sea_tiles_count = 0
	for k: Vector2i in active.keys():
		if active[k].visible:
			visible_tiles_count += 1
		if bool(tile_is_coast.get(k, false)):
			coastal_tiles_count += 1
		else:
			open_sea_tiles_count += 1

func _detail(id: Vector2i) -> void:
	var node: MeshInstance3D = active[id]
	var detail := node.get_node_or_null("Near")
	if distance_to_center(id) <= 2 and detail == null:
		detail = Node3D.new()
		detail.name = "Near"
		node.add_child(detail)
		if node.mesh != null:
			var body := StaticBody3D.new()
			body.collision_layer = 3
			body.collision_mask = 0
			body.set_meta("surface_type", "terrain")
			body.set_meta("tile", id)
			var shape := CollisionShape3D.new()
			shape.shape = node.mesh.create_trimesh_shape()
			body.add_child(shape)
			detail.add_child(body)
		_populate_tile_ecology(id, detail)
		ready_tiles[id] = Engine.get_physics_frames() + 2
	elif distance_to_center(id) > 3 and detail != null:
		node.remove_child(detail)
		detail.queue_free()
		ready_tiles.erase(id)
		g21_tile_life.erase(id)

func _populate_tile_ecology(id: Vector2i, parent: Node3D) -> void:
	# 1. Frozen G19 deterministic rock outcrops (converted cleanly to Production World W!)
	var site := G19Survey.oasis(id.x, id.y)
	if not site.is_empty() and not rock_profiles.is_empty():
		var h_r := height_reef(float(site.x), float(site.z))
		if h_r < 6.0:
			_mount_outcrop_world(site, parent)

	# 2. Frozen G19 deterministic kelp & seagrass (converted cleanly to Production World W!)
	var transforms: Dictionary = {}
	for p in G19Survey.plants(id.x, id.y):
		var kind := str(p.kind)
		if not grasses.has(kind):
			continue
		var y_r := height_reef(float(p.x), float(p.z))
		if y_r >= 7.5: # Keep dry land and shallow swash free of kelp/seagrass!
			continue
		var w := Coords.reef_to_world(Vector3(float(p.x), y_r, float(p.z)))
		if exclude_cottage_box and w.x < Coords.COTTAGE_SEAM_X + 0.5 and w.z > Coords.COTTAGE_Z_MIN and w.z < Coords.COTTAGE_Z_MAX:
			continue
		var mesh: Mesh = grasses[kind][0]
		var sc_y := minf(float(p.scale), (8.6 - y_r) / maxf(mesh.get_aabb().size.y, 0.1))
		var sc := Vector3(float(p.scale), sc_y, float(p.scale))
		var tr := Transform3D(Basis(Vector3.UP, float(p.turn) - PI * 0.5).scaled_local(sc), Vector3(w.x, w.y - 0.04, w.z))
		if not transforms.has(kind):
			transforms[kind] = []
		transforms[kind].append(tr)

	for kind in transforms:
		var list: Array = transforms[kind]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = grasses[kind][0]
		multi.instance_count = list.size()
		for i in list.size():
			multi.set_instance_transform(i, list[i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		node.material_override = grasses[kind][1]
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)

	# 3. TE-G21 restored marine life (Mudflat Crabs, Moon Jellyfish, Shallow Seagrass Meadow)
	var avail_fn := Callable()
	if g21_inventory != null and g21_inventory.has_method("renewable_available"):
		avail_fn = Callable(g21_inventory, "renewable_available")
	var life_data: Dictionary = ReefG21LifeScript.populate_tile(
		"%d:%d" % [id.x, id.y],
		id.x,
		id.y,
		parent,
		Callable(self, "sample_world_height"),
		Coords.PRODUCTION_WATERLINE,
		avail_fn
	)
	if g34b_crab_burrow:
		for crab in life_data.crabs:
			crab.enable_burrowing(_g34b_crab_scares)
	ReefG21LifeScript.update_sun(_solar, _sun)
	g21_tile_life[id] = life_data
	var g21_node := parent.get_node_or_null("G21Life")
	if g21_node != null:
		g21_node.visible = not _above_water_far

func update_g21_life(delta: float, diver_pos: Vector3, diver_underwater: bool) -> void:
	if _above_water_far:
		return
	_g21_sim_time += minf(delta, 0.05)
	var height_fn := Callable(self, "sample_world_height")
	var wl := Coords.PRODUCTION_WATERLINE
	for tile_id: Vector2i in g21_tile_life.keys():
		var tile_node: MeshInstance3D = active.get(tile_id, null)
		var tile_vis := tile_node != null and is_instance_valid(tile_node) and tile_node.visible
		var entry: Dictionary = g21_tile_life[tile_id]
		for crab in entry.get("crabs", []):
			if is_instance_valid(crab):
				crab.update_crab(_g21_sim_time, diver_pos, diver_underwater, wl, height_fn, tile_vis)
		for jelly in entry.get("jellies", []):
			if is_instance_valid(jelly):
				jelly.update_drift(_g21_sim_time, wl, height_fn, tile_vis)

func get_active_g21_crabs() -> Array:
	var out: Array = []
	for entry: Dictionary in g21_tile_life.values():
		for crab in entry.get("crabs", []):
			if is_instance_valid(crab):
				out.append(crab)
	return out

func get_active_g21_jellies() -> Array:
	var out: Array = []
	for entry: Dictionary in g21_tile_life.values():
		for jelly in entry.get("jellies", []):
			if is_instance_valid(jelly):
				out.append(jelly)
	return out

func get_g21_life_stats() -> Dictionary:
	var crabs := get_active_g21_crabs()
	var jellies := get_active_g21_jellies()
	var vis_crabs := 0
	var vis_jellies := 0
	var escapes_total := 0
	var blocked_routes := 0
	var escape_routes := 0
	for c in crabs:
		if c.visible:
			vis_crabs += 1
		escapes_total += int(c.escapes)
		blocked_routes += int(c.blocked_routes)
		escape_routes += int(c.escape_routes)
	for j in jellies:
		if j.visible:
			vis_jellies += 1
	return {
		"tiles": g21_tile_life.size(),
		"crabsMounted": crabs.size(),
		"crabsVisible": vis_crabs,
		"crabEscapes": escapes_total,
		"crabBlockedRoutes": blocked_routes,
		"crabEscapeRoutes": escape_routes,
		"jelliesMounted": jellies.size(),
		"jelliesVisible": vis_jellies,
		"aboveWaterFar": _above_water_far,
	}

func _mount_outcrop_world(site: Dictionary, parent: Node3D) -> void:
	var sample := func(i: int, salt: int) -> float: return G19Survey.noise(site.tx * 89 + i * 19 + salt, site.tz * 47 - i * 31 - salt)
	var count := int({"outcrop": 1, "split": 4}.get(site.layout, 3)) + floori(sample.call(0, 51) * 3)
	var spread: float = 2.9 if site.layout == "outcrop" else 4.1 + sample.call(1, 29) * 2.4
	var bend: float = (sample.call(1, 62) - 0.5) * 3.2
	var seed_v := floori(sample.call(0, 241) * 8192)
	for i in count:
		var t := float(i) / maxi(count - 1, 1)
		var u: float = (t - 0.5) * 2.0 * spread + (sample.call(i, 79) - 0.5) * 1.15
		var v: float = bend * sin(t * PI) + (sample.call(i, 39) - 0.5) * 2.3
		if site.layout == "split": v = 4.2 if i % 2 else -4.2
		if site.layout == "spur": v = t * t * 3.5
		var p_r := Vector2(u, v).rotated(site.turn) + Vector2(site.x, site.z)
		var y_r := height_reef(p_r.x, p_r.y)
		if y_r >= 6.8:
			continue
		var bulk: float = 1.0 if i == 0 or i == count / 2 else 0.45 + 0.45 * sample.call(i, 54)
		var sz := Vector3(2.5 + 1.7 * sample.call(i, 78), 1.5 + 2.1 * sample.call(i, 88), 1.65 + 1.25 * sample.call(i, 101)) * bulk
		var w := Coords.reef_to_world(Vector3(p_r.x, y_r + sz.y * 0.24, p_r.y))
		var rock := MeshInstance3D.new()
		rock.mesh = rock_profiles[(seed_v + i) % rock_profiles.size()]
		rock.material_override = stone_mat
		rock.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _daylight_outcrop_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rock.transform = Transform3D(
			Basis(Vector3.UP, (sample.call(i, 16) - 0.5) * 0.8 - site.turn - PI * 0.5).scaled_local(sz),
			w
		)
		parent.add_child(rock)
		var faces := rock.mesh.get_faces()
		for k in faces.size():
			faces[k] = rock.transform * faces[k]
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		var body := StaticBody3D.new()
		body.collision_layer = 3
		body.collision_mask = 0
		body.set_meta("surface_type", "terrain")
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		parent.add_child(body)

func prioritize_passage(world_pos: Vector3) -> void:
	var id := Coords.world_to_reef_tile(world_pos)
	# The boat can reorder existing jobs inside the collision ring. The normal
	# player-centered job, detail and release budgets remain authoritative.
	if distance_to_center(id) > 2:
		return
	var index := pending.find(id)
	if index > 0:
		pending.remove_at(index)
		pending.push_front(id)


func ready_at_world(world_pos: Vector3) -> bool:
	if exclude_cottage_box and world_pos.x < Coords.COTTAGE_SEAM_X - 0.5 and world_pos.z > Coords.COTTAGE_Z_MIN + 0.5 and world_pos.z < Coords.COTTAGE_Z_MAX - 0.5:
		return true
	var k := Coords.world_to_reef_tile(world_pos)
	return ready_tiles.has(k) and Engine.get_physics_frames() >= int(ready_tiles[k]) and not failed.has(k)

func passage_ready(world_pos: Vector3, origin := Vector3.INF) -> bool:
	if ready_at_world(world_pos):
		return true
	var k := Coords.world_to_reef_tile(world_pos)
	if failed.has(k) and origin.is_finite():
		# Allow retreating back out of a failed tile boundary!
		var orig_k := Coords.world_to_reef_tile(origin)
		if orig_k == k and world_pos.y >= Coords.PRODUCTION_WATERLINE - 0.55:
			var to_shore := Vector2(3.2 - origin.x, 10.4 - origin.z).normalized()
			var move_v := Vector2(world_pos.x - origin.x, world_pos.z - origin.z)
			if move_v.dot(to_shore) > 0.0:
				return true
	waits += 1
	return false

func _exit_tree() -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1
