extends RefCounted

signal reply(answer: String)

var _view: SkillsUI
var _tree := Engine.get_main_loop() as SceneTree
var _states: Array[Array] = []


func _run(check: Callable, calm: bool = false) -> String:
	var saved: Dictionary = SaveGame.snapshot()
	var reduced: bool = GameSettings.reduced_effects()
	var remote: Callable = FarmCommands.remote
	var guest: bool = FarmCommands.guest
	GameSettings.set_reduced_effects(calm)
	GameState.player_skill_xp = {GameState.local_player_id: {"driving": GameState.xp_for_level(64)}}
	GameState.skill_picks = {}
	_view = SkillsUI.new()
	_tree.root.add_child(_view)
	_view.open()
	var result: Variant = await check.call()
	_view.free()
	FarmCommands.guest = guest
	FarmCommands.remote = remote
	GameSettings.set_reduced_effects(reduced)
	var restored: String = SaveGame.restore(saved)
	return restored if result == "" else (result if result is String else "Motion check stopped early.")


func test_first_frame_press_and_matching_end_states() -> String:
	_states.clear()
	var problem: String = await _run(_sequence)
	return problem if problem != "" else await _run(_sequence, true)


func _sequence() -> String:
	if not _view._close_button.has_focus():
		return "Missing safe opening focus."
	for i: int in 7:
		if i == 1:
			_view._page.pressed.emit()
			if not _view._steps.values()[0].has_focus():
				return "Missing first-frame path focus."
		if i < 2:
			if not GameSettings.reduced_effects():
				_view._arrival.custom_step(0.08)
				if _view._rising[0].modulate.a <= _view._rising[1].modulate.a:
					return "Cards did not arrive in order."
				_view._arrival.custom_step(0.26)
		else:
			var track: SkillsUI.PathTrack = _view._tracks["Calibration"]
			var key: Button = track.keys[mini(i - 2, 3)]
			key.pressed.emit()
			_view._action.pressed.emit()
			if track.count != (3 if i == 6 else i - 1) or not key.has_focus() or _view._action.disabled:
				return "Press or focus lost on step %d." % i
			if not GameSettings.reduced_effects():
				track._process(0.08 if i == 6 else 0.2)
				if track.card.scale == Vector2.ONE or not track.is_processing():
					return "Missing pop on step %d." % i
				track._process(0.4)
		var state: Array = [_view._page.text, _view._points.text, _view._hint.text, _view._action.text]
		for card: Control in _view._cards.values() + _view._path_cards:
			if card.scale != Vector2.ONE or card.modulate.a != 1.0:
				return "Card did not settle."
		for path: SkillsUI.PathTrack in _view._tracks.values():
			state.append_array([path.count, path.stitch.draw_center, path.moving, path.is_processing()])
			for button: Button in path.keys:
				var mark := button.get_node("HeldMark") as Control
				state.append_array([button.text, mark.visible, mark.scale, mark.modulate.a])
		if GameSettings.reduced_effects():
			if _states[i] != state:
				return "Motion changed the final page at %d." % i
		else:
			_states.append(state)
	return ""


func test_close_and_flip_cancel_motion() -> String:
	return await _run(func() -> String:
		var arrival: Tween = _view._arrival
		arrival.custom_step(0.08)
		_view.close()
		if arrival.is_valid() or _view.is_processing() or _view._cards[""].modulate.a != 1:
			return "Closed with a live tween or unfinished card."
		_view.open()
		_view._page.pressed.emit()
		var track: SkillsUI.PathTrack = _view._tracks["Calibration"]
		arrival = _view._arrival
		track.keys[0].pressed.emit()
		_view._action.pressed.emit()
		if arrival.is_valid() or track.count != 1:
			return "The first press during the flip was lost."
		track._process(0.2)
		_view._flip()
		if track.is_processing() or track.card.scale != Vector2.ONE or not track.mark.visible:
			return "Flip left a pop behind."
		GameState.farm_loaded.emit()
		return "" if not _view.visible and _view._arrival == null else "Load left a page moving.")


func test_late_refusal_restores_card() -> String:
	return await _run(func() -> String:
		_view._flip()
		_view._action.pressed.emit()
		var track: SkillsUI.PathTrack = _view._tracks["Calibration"]
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant: return await reply
		_view._action.pressed.emit()
		track._process(0.2)
		if not _view._pending or track.card.scale == Vector2.ONE:
			return "Expected a pending give-back during the pop."
		reply.emit("Too late.")
		if track.is_processing() or track.card.scale != Vector2.ONE or track.mark.scale != Vector2.ONE:
			return "Refusal left a scaled card or check."
		return "" if track.mark.visible and _view._hint.text == "Too late." else "Lost the held step or refusal.")


func test_refresh_and_close_during_step() -> String:
	return await _run(func() -> String:
		_view._flip()
		var track: SkillsUI.PathTrack = _view._tracks["Calibration"]
		_view._action.pressed.emit()
		track._process(0.18)
		_view._process(0.1)
		var phase: float = _view._breath
		GameState.skill_picks["player_2"] = ["dig_wear"]
		GameState.skill_picks_changed.emit()
		_view._process(0.0)
		if track.is_processing() or track.card.scale != Vector2.ONE or not track.mark.visible or phase != _view._breath:
			return "Refresh restarted motion or left a pop."
		_view._action.pressed.emit()
		track._process(0.08)
		var imprint: SkillsUI.HeldMark = track.mark
		_view.close()
		if track.is_processing() or track.card.scale != Vector2.ONE or is_instance_valid(imprint):
			return "Closed with a reverse still painted."
		return "" if track.count == 0 and not _view.is_processing() else "Closed with stale steps or processing.")


func test_reduced_effects_and_live_levels() -> String:
	return await _run(func() -> String:
		if _view._arrival != null:
			return "Reduced effects animated opening."
		_view._flip()
		_view._action.pressed.emit()
		var track: SkillsUI.PathTrack = _view._tracks["Calibration"]
		_view._process(0.2)
		if _view._arrival != null or track.is_processing() or _view._breath != 0 or not _view._lift.is_empty():
			return "Reduced effects moved the page."
		GameSettings.set_reduced_effects(false)
		_view._process(0.8)
		if _view._edges[0].modulate.a <= 0 or not _view._lift.has(track.keys[0]):
			return "Missing breath or lift."
		_view._flip()
		GameState.give_skill_xp("calibration", 55, GameState.local_player_id)
		_view._process(0.01)
		var bar := _view._cards["calibration"].get_child(0).get_node("LevelBar") as SkillsUI.LevelBar
		if not bar.gained or bar.fraction != 0 or bar.ratio <= 0:
			return "Missing level flash or current value."
		bar.glide.custom_step(0.12)
		GameSettings.set_reduced_effects(true)
		return "" if bar.fraction == 1 and not bar.glide.is_valid() else "Left the meter moving.", true)
