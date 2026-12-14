extends "r01_route.gd"
## In-engine baseline views only. Waypoints after the doorway use the existing native G22/G23 driver.

func _extra_check() -> void:
	_set_marker("env_art_00_land_views")
	_data["loop"] = []
	_data["views"] = []
	_data["scope"] = "Production player camera. Natural spawn and native keyboard/mouse; no saves, fixtures or placement edits."
	checks.home = await _walk_route(HOME_DOCK.slice(0,1),.28,false)
	if not checks.home:
		return
	if not app.worlds.is_front_door_open():
		await _aim(Vector3(-6.48,3.68,-.02))
		await _tap(KEY_E)
	checks.porch = await _walk_route(HOME_DOCK.slice(1,2),.29,false)
	if not checks.porch:
		return
	await _capture_baseline_view("h01-porch-to-sea",Vector3(2,2.45,-2.8))
	checks.coast = await _walk_route([HOME_DOCK[2]],.24,false)
	if not checks.coast:
		return
	var shore := _centerline(app.worlds.town.data, "coast_walk")
	checks.approach = await _walk_route(shore.slice(0,6),.18,false)
	if not checks.approach:
		return
	await _capture_baseline_view("v01-coast-and-road-shoulder",Vector3(6.3,2.65,-13.0))
	var commute := _centerline(app.worlds.town.correction, "saltwind_commute")
	checks.mainStreet = await _walk_route(commute.slice(0,28),.56,true)
	if checks.mainStreet:
		await _capture_baseline_view("t01-saltwind-street",Vector3(-30,8.6,-209))
	_write_report()

func _capture_baseline_view(id: String, at: Vector3) -> void:
	await _aim(at)
	await _pause(.2)
	checks[id] = await _photo(id)
	_data.views.append({"id":id,"cameraIsPlayer":root.get_camera_3d()==pilot.camera,
		"feet":_bare(pilot.global_position),"camera":_bare(cam.global_position),
		"forward":_bare(-cam.global_basis.z),"weather":app.lighting.current_weather})
	_write_report()
