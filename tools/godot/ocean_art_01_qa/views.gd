extends "../ocean_art_01/o0_audit.gd"

func _runtime_errors(m: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(m)
	preload("guard.gd").validate(m,app,root,errors)
	return errors

func _camera_meta(mode: String) -> Dictionary:
	var meta := super._camera_meta(mode)
	meta["clock"] = app.worlds.ocean_s2b.get_diagnostics().contract.surfaceClock
	meta["hearth"] = app.worlds.hearth_enabled
	meta["catState"] = cat.state
	meta["fixtures"] = app.lighting.fixtures_enabled
	return meta
