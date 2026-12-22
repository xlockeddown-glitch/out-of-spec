extends RefCounted
## Slice 405: the sound volume slider in the pause menu.

const FILE: String = "user://test_sound_volume.cfg"


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


# Cleanup stays in the caller, so an error inside a check cannot leak its file or leave the game silent.
func _with_settings(check: Callable) -> String:
	var previous: String = GameSettings.path
	var db: float = AudioServer.get_bus_volume_db(0)
	var mute: bool = AudioServer.is_bus_mute(0)
	var blocked: bool = RoverController.input_blocked
	var paused: bool = _tree().paused
	GameSettings.path = FILE
	DirAccess.remove_absolute(FILE)
	GameSettings.reset()
	var pause := PauseUI.new()
	_tree().root.add_child(pause)
	var result: Variant = await check.call(pause)
	pause.free()
	DirAccess.remove_absolute(FILE)
	GameSettings.path = previous
	GameSettings.reset()
	AudioServer.set_bus_volume_db(0, db)
	AudioServer.set_bus_mute(0, mute)
	RoverController.input_blocked = blocked
	_tree().paused = paused
	return result if result is String else "The check did not finish"


func _loud() -> float:
	return 0.0 if AudioServer.is_bus_mute(0) else AudioServer.get_bus_volume_linear(0)


func test_the_slider_is_heard_at_once_and_kept_for_the_next_start() -> String:
	return await _with_settings(func(pause: PauseUI) -> String:
		pause.open()
		if pause._rows.volume.value != 100.0 or pause._rows.volume_label.text != "100 %":
			return "A new player does not start at full volume: %s" % pause._rows.volume.value
		for step: Array in [[40.0, "40 %"], [0.0, "Off"], [65.0, "65 %"]]:
			pause._rows.volume.value = step[0]
			if not is_equal_approx(_loud(), step[0] / 100.0):
				return "At %s the game plays at %s" % [step[0], _loud()]
			if pause._rows.volume_label.text != step[1]:
				return "At %s the label says %s" % [step[0], pause._rows.volume_label.text]
		await _tree().process_frame
		await _tree().process_frame
		var row: Control = pause._rows.volume.get_parent()
		if row.size.y > 40.0 or pause._rows.volume.size.x < 150.0:
			return "The row is squashed: %s, slider %s" % [row.size, pause._rows.volume.size]
		if FileAccess.file_exists(FILE):
			return "The slider wrote the file before the menu closed"
		pause.close()
		# The next start: nothing cached, the bus back at full.
		GameSettings.reset()
		AudioServer.set_bus_volume_db(0, 0.0)
		GameSettings.apply_sound_volume()
		if not is_equal_approx(_loud(), 0.65):
			return "The next start plays at %s, not 0.65" % _loud()
		pause.open()
		return "" if pause._rows.volume.value == 65.0 else "The menu reopened at %s" % pause._rows.volume.value)


func test_quitting_from_the_open_menu_keeps_the_volume() -> String:
	return await _with_settings(func(pause: PauseUI) -> String:
		pause.open()
		pause._rows.volume.value = 30.0
		_tree().root.remove_child(pause)
		GameSettings.reset()
		return "" if is_equal_approx(GameSettings.sound_volume(), 0.3) else "Quitting lost the volume: %s" % GameSettings.sound_volume())


func test_a_sample_plays_per_key_step_but_only_on_release_of_a_drag() -> String:
	return await _with_settings(func(pause: PauseUI) -> String:
		pause.open()
		pause._rows.volume.drag_started.emit()
		pause._rows.volume.value = 50.0
		if pause._rows.sample.playing:
			return "The sample plays during the drag"
		pause._rows.volume.drag_ended.emit(true)
		if not pause._rows.sample.playing:
			return "No sample on release"
		pause._rows.sample.stop()
		pause._rows.volume.grab_focus()
		for action: StringName in [&"ui_left", &"ui_right"]:
			var before: float = pause._rows.volume.value
			var event := InputEventAction.new()
			event.action = action
			event.pressed = true
			_tree().root.push_input(event)
			if pause._rows.volume.value == before:
				return "%s does not move the focused slider" % action
			if not pause._rows.sample.playing:
				return "No sample after %s" % action
			pause._rows.sample.stop()
		return "")


func test_an_unusable_volume_in_the_file_counts_as_full_or_the_nearest_end() -> String:
	return await _with_settings(func(_pause: PauseUI) -> String:
		for pair: Array in [["loud", 1.0], [NAN, 1.0], [INF, 1.0], [null, 1.0], [-3, 0.0], [7.5, 1.0], [1, 1.0]]:
			GameSettings._config().set_value("sound", "volume", pair[0])
			if GameSettings.sound_volume() != pair[1]:
				return "%s reads as %s" % [pair[0], GameSettings.sound_volume()]
		return "")


func test_the_farm_starts_at_the_kept_volume() -> String:
	return await _with_settings(func(_pause: PauseUI) -> String:
		GameSettings.set_sound_volume(0.25)
		AudioServer.set_bus_volume_db(0, 0.0)
		var farm: Node = load("res://scenes/main_farm.tscn").instantiate()
		_tree().root.add_child(farm)
		var loud: float = _loud()
		farm.free()
		return "" if is_equal_approx(loud, 0.25) else "The farm opened at %s" % loud)
