extends "r01_modal.gd"

# Reuse the native input baseline and include the actual Control with GUI focus
# in every before/after comparison of the exclusive modals.
func _modal_state() -> Dictionary:
	var state := super._modal_state()
	var owner := root.gui_get_focus_owner()
	state["guiFocus"] = str(owner.get_path()) if is_instance_valid(owner) else ""
	state["windowFocused"] = root.has_focus()
	return state

func _extra_check() -> void:
	var origin: Vector3 = pilot.global_position
	await super._extra_check()
	if not _stop.is_empty():
		return
	_data["entryFixture"] = "Store and dialogue use the existing modal UI entry APIs; contested shortcuts and clicks use native input."
	checks.allExclusiveCasesAttested = ["pause","inventory","shop","dialogue"].all(func(key): return _data.has(key))
	checks.modalSequenceDidNotWalk = origin.distance_to(pilot.global_position) < .04
	await _capture_mouse()
	await _tap(KEY_J)
	await _tap(KEY_ESCAPE)
	var start: Vector3 = pilot.global_position
	await _hold(KEY_W,.26)
	checks.worldMovementAfterModalClose = pilot.global_position.distance_to(start) > .10 and not pilot.ui_input_blocked and pilot.mouse_captured
	_data["worldMovement"] = {"before":_bare(start),"after":_bare(pilot.global_position),"capture":pilot.mouse_captured}
