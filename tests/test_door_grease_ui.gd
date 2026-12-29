extends RefCounted
## Door Grease (slice 405) on the real farm scene: the prompt, E, the screen and the hiss.

const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const WellTests: GDScript = preload("res://tests/test_well_site.gd")


func _keys(screen: DoorGreaseUI) -> Array[String]:
	var live: Array[String] = []
	for key: String in screen._buttons:
		if screen.button_for(key) != null:
			live.append(key)
	return live


func test_e_at_the_door_opens_the_test_and_plays_it_through() -> String:
	var world: ClaimWorld = ClaimWorld.new()
	var saved: Dictionary = world._saved()
	var waits: bool = GameClock.morning_waits
	var calm: bool = GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(false)
	var farm: Node = await world._open_farm()
	var problem: String = await _play(world, farm)
	for screen: Node in world._tree().get_nodes_in_group(DoorGreaseUI.GROUP):
		screen.free()
	GameState.door_state = {}
	GameState.door_secret = {}
	world._end_farm(farm)
	world._put_back(saved)
	GameSettings.set_reduced_effects(calm)
	GameClock.morning_waits = waits
	return problem


func test_the_hiss_fades_with_distance() -> String:
	if DoorHiss.loudness(1.0) != 1.0 or DoorHiss.loudness(20.0) != 0.0 or DoorHiss.loudness(6.0) <= DoorHiss.loudness(9.0):
		return "The hiss should fade as the player walks off."
	return ""


func _play(world: ClaimWorld, farm: Node) -> String:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameClock.morning_waits = false
	GameState.well_state = WellTests._state("done", 3, 3)
	GameState.marmalade_state = {}
	GameState.door_state = {}
	GameState.door_secret = { "leak": 0.07, "clear": 0.05, "cloudy": 0.45 }
	GameState.marmalade_changed.emit()
	var door: Vector3 = farm._airlock.global_position
	if not DoorGrease.spot().is_equal_approx(Vector2(door.x, door.z)):
		return "The door in the data and the door on the farm have parted: %s" % door
	await world._stand(DoorGrease.spot() + Vector2(1.5, 1.5))
	var hiss: DoorHiss = farm._airlock.get_node("DoorHiss")
	if farm.verb_target().has("door") or hiss.visible:
		return "Nothing should happen at the door before a drum is sold."
	if not farm._dome_door_target().has("dome_door"):
		return "The dome door should be in reach before the job."
	GameState.marmalade_state = { "dial": 0.0, "drum_at": "", "sheet": MarmaladeRun.sheet_for(400.0, 400.0, 0.02) }
	GameState.marmalade_changed.emit()
	if farm.verb_target().get("verb", "") != DoorGrease.line("verb_ask") or not hiss.visible or not hiss._puffs.emitting:
		return "The sold drum should bring the prompt and the hiss: %s" % farm.verb_target()
	await world._frames(3)
	if not hiss._audio.playing or hiss._audio.volume_linear <= 0.0 or DoorHiss.LOOP.loop_mode != AudioStreamWAV.LOOP_FORWARD:
		return "The hiss should loop out loud beside the door."
	await world._stand(DoorGrease.spot() + Vector2(30, 30))
	await world._frames(3)
	if hiss._audio.volume_linear > 0.0:
		return "Far from the door the hiss should be silent."
	await world._stand(DoorGrease.spot() + Vector2(1.5, 1.5))
	GameSettings.set_reduced_effects(true)
	if hiss._puffs.emitting or not hiss._audio.playing:
		return "Reduced effects should still the puffs and keep the sound."
	var gauge: DriftingSensor = GameState.get_sensor(DoorGrease.GAUGE_ID)
	gauge.last_cal_day = GameClock.get_day_index()
	gauge.cal_due_day = gauge.last_cal_day + 5
	GameState.suspect_units.erase(DoorGrease.GAUGE_ID)
	if not farm._dome_door_target().is_empty():
		return "The dome target competed with Bram's grease job."
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames(3)
	var screen: DoorGreaseUI = world._tree().get_first_node_in_group(DoorGreaseUI.GROUP) as DoorGreaseUI
	if screen == null:
		return "E should open the door test."
	var times: Array[String] = ["hold_6", "hold_60", "hold_120", "hold_240"]
	if _keys(screen) != times or not RoverController.input_blocked:
		return "At first only the holds should be live: %s" % [_keys(screen)]
	GameState.suspect_units[DoorGrease.GAUGE_ID] = 1
	screen.button_for("hold_60").pressed.emit()
	await world._frames(3)
	GameState.suspect_units.erase(DoorGrease.GAUGE_ID)
	if screen._sound.stream != null or not GameState.door_state.is_empty():
		return "A refused hold should stay silent."
	for job: Array in [["hold_240", times + ["grease"], "hold"], ["grease", times + ["wipe"], "grease"], ["hold_240", [], "better"]]:
		screen.button_for(job[0]).pressed.emit()
		await world._frames(3)
		if _keys(screen) != job[1]:
			return "After %s: %s, %s" % [job[0], _keys(screen), screen._message.text]
		if screen._sound.stream != DoorGreaseUI.SOUNDS[job[2]]:
			return "%s should play %s." % [job[0], job[2]]
	if hiss.visible or hiss._audio.playing or screen._plot.results.size() != 2 or not screen._after.text.contains("±") or GameState.door_stage != "done":
		return "The finished test should show both results and a quiet door."
	var extent: Vector2 = screen.get_viewport().get_visible_rect().size
	if screen._panel.size.x > extent.x or screen._panel.size.y > extent.y:
		return "The screen is larger than the window: %s in %s" % [screen._panel.size, extent]
	await world._stand(DoorGrease.spot() + Vector2(9, 9))
	await world._frames(3)
	if is_instance_valid(screen) or RoverController.input_blocked:
		return "Walking off should close the screen and give the controls back."
	await world._stand(DoorGrease.spot() + Vector2(1.5, 1.5))
	for way: String in ["escape", "button", "busy"]:
		GameState.door_state = {}
		DoorGreaseUI.open_for(farm)
		await world._frames(3)
		screen = world._tree().get_first_node_in_group(DoorGreaseUI.GROUP) as DoorGreaseUI
		if screen == null or not RoverController.input_blocked:
			return "The screen should open again (%s)." % way
		if way == "busy":
			screen.button_for("hold_60").pressed.emit()
		if way == "button":
			screen._close.pressed.emit()
		else:
			world._tree().root.push_input(world._press(KEY_ESCAPE))
		await world._frames(3)
		if is_instance_valid(screen) or RoverController.input_blocked:
			return "Closing by %s should give the controls back." % way
	return ""
