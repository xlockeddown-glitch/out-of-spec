extends RefCounted
## Slice 1071: the line at the bottom of the farm says one thing at a time, how far the rover is comes
## last, and from the seat the toolbar names what the till key does to the ground under the rover.

const HOST: String = "player_1"
const PATH: String = "user://test_one_hint_line.save"
const SETTINGS_PATH: String = "user://test_one_hint_line_settings.cfg"
const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")
const FIRST_LINE: String = "Use W, A, S and D to walk to the field cal pad"
const CROP: String = "dust_turnip"
const CELL: Vector3i = Vector3i(2, 0, 2)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Runs `body` on a fresh farm at noon of day 2, the tractor errand done and the host on foot at `at`.
func _on_farm(at: Vector2, body: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot()
	var before: Dictionary = {"settings": GameSettings.path, "local": GameState.local_player_id, "guest": FarmCommands.guest,
		"paused": GameClock.paused, "open": SaveGame.farm_open, "out": CoopWalkers.out.duplicate(true), "riding": CoopWalkers.riding.duplicate(true)}
	GameSettings.path = SETTINGS_PATH
	GameSettings.reset()
	CoopWalkers.forget()
	_clean()
	var out: Variant = SaveGame.start_new(PATH)
	SaveGame.farm_open = false
	GameState.local_player_id = HOST
	FarmCommands.guest = false
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(2, 12.0)
	GameState.quest_state = {}
	GameState.tractor_job = GameState.TRACTOR_JOB_DONE
	GameState.ensure_player_rover(HOST)
	CoopWalkers.out.clear()
	CoopWalkers.riding.clear()
	# A prop another test left under the pointer still owns the line. The runner does not clear it.
	Clickable.hovered = null
	_stand(at)
	var farm: Node = FarmScene.instantiate()
	_tree().root.add_child(farm)
	if out == "":
		out = await _settle(farm)
	if out == "":
		out = await body.call(farm)
	farm.get_parent().remove_child(farm)
	farm.free()
	Clickable.hovered = null
	_clean()
	SaveGame.restore(held)
	CoopWalkers.forget()
	SaveGame.farm_open = before["open"]
	DirAccess.remove_absolute(SETTINGS_PATH)
	GameSettings.path = before["settings"]
	GameSettings.reset()
	GameState.local_player_id = before["local"]
	FarmCommands.guest = before["guest"]
	GameClock.paused = before["paused"]
	CoopWalkers.out = before["out"]
	CoopWalkers.riding = before["riding"]
	return out if out is String else "The test stopped early or did not return a String."


func _clean() -> void:
	for suffix: String in ["", ".bak", ".tmp", ".unreadable", ".unreadable2", ".old", ".old.prev", ".new", ".new.tmp"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)


func _stand(at: Vector2) -> void:
	CoopWalkers.out[HOST] = [at.x, Terrain.height(at, GameState.dug), at.y, 0.0, 0.0]


## The walker copies CoopWalkers.out on a later physics tick (farm_walkers.gd).
## Two frames can finish before that body exists.
func _settle(farm: Node) -> String:
	var walkers: FarmWalkers = farm.get(&"_walkers")
	var tree := _tree()
	var want: Array = CoopWalkers.out.get(HOST, [])
	if want.size() < 3:
		return "The test did not give the walker a position."
	# The live walker also publishes to out. Hold the original request while it moves.
	var at := Vector2(float(want[0]), float(want[2]))
	var deadline: SceneTreeTimer = tree.create_timer(2.0)
	while deadline.time_left > 0.0:
		await tree.physics_frame
		var now: Vector2 = walkers.own_at()
		if now.is_finite() and now.distance_to(at) <= FarmWalkers.MOVED_M:
			# SceneTree timers run after node processing, when the hint has been updated.
			await tree.create_timer(0.0).timeout
			return ""
	return "The walker did not take their place in time."


func _hint(farm: Node) -> String:
	return (farm.get(&"_hover_hint") as Label).text


## The place `metres` from the host's rover, on the side away from the field.
func _from_rover(farm: Node, metres: float) -> Vector2:
	var at: Vector3 = (farm.get(&"_rover") as Node3D).global_position
	return Vector2(at.x, at.z + metres)


func test_how_far_the_rover_is_shows_only_from_far_off() -> String:
	return await _on_farm(Vector2(0.0, 40.0), func(farm: Node) -> String:
		var from: float = DataManager.get_number(QuestGuide.TABLE, "rover_far_m", 0.0)
		var walkers: FarmWalkers = farm.get(&"_walkers")
		_stand(_from_rover(farm, from - 5.0))
		var placed: String = await _settle(farm)
		if placed != "":
			return placed
		if walkers.hint() != "":
			return "At %.0f m the walkers' caption reads '%s'." % [from - 5.0, walkers.hint()]
		_stand(_from_rover(farm, from + 5.0))
		placed = await _settle(farm)
		if placed != "":
			return placed
		if not walkers.hint().begins_with("The rover is ") or not walkers.hint().ends_with(" m away."):
			return "At %.0f m the walkers' caption reads '%s'." % [from + 5.0, walkers.hint()]
		var prompt: VerbPrompt = farm.get(&"_verb_prompt")
		prompt.show()
		var beside: String = farm.call(&"walker_caption")
		prompt.hide()
		return "" if beside == "" else "With a prompt over something in reach the line still reads '%s'." % beside)


func test_the_place_of_an_open_quest_comes_before_how_far_the_rover_is() -> String:
	return await _on_farm(Vector2(0.0, 40.0), func(farm: Node) -> String:
		GameState.quest_state = {SurveyCase.QUEST_ID: {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}}
		GameState.survey_state = SurveyCase.clean()
		_stand(SurveyCase.cross_at(SurveyCase.FLAGGED[0]) + Vector2(20.0, 0.0))
		var placed: String = await _settle(farm)
		if placed != "":
			return placed
		var place: String = farm.call(&"_survey_hint")
		if place == "" or (farm.get(&"_walkers") as FarmWalkers).hint() == "":
			return "The test wants both lines to have words: '%s' and '%s'." % [place, (farm.get(&"_walkers") as FarmWalkers).hint()]
		return "" if farm.call(&"_farm_line") == place else "The line reads '%s', want '%s'." % [farm.call(&"_farm_line"), place])


func test_the_first_line_after_the_opening_pages_is_one_message() -> String:
	return await _on_farm(Vector2(-16.0, 0.0), func(farm: Node) -> String:
		GameState.tractor_job = GameState.TRACTOR_JOB_WALK
		# Beside the tractor its lock has words of its own.
		_stand(_from_rover(farm, 2.5))
		var placed: String = await _settle(farm)
		if placed != "":
			return placed
		if (farm.get(&"_walkers") as FarmWalkers).hint() != GameState.TRACTOR_LOCK_TEXT:
			return "Beside the locked tractor the caption reads '%s'." % (farm.get(&"_walkers") as FarmWalkers).hint()
		if _hint(farm) != FIRST_LINE:
			return "The line reads '%s'." % _hint(farm)
		return "")


func test_the_mouse_takes_the_line_only_while_its_words_are_read() -> String:
	return await _on_farm(Vector2(0.0, 40.0), func(farm: Node) -> String:
		GameState.tractor_job = GameState.TRACTOR_JOB_WALK
		var placed: String = await _settle(farm)
		if placed != "":
			return placed
		farm.set_process(false)
		var prop := Clickable.new()
		prop.hint = "An old mast."
		farm.add_child(prop)
		# The walk brings a prop under a mouse that has not moved.
		farm.set(&"_mouse_still_s", 60.0)
		Clickable.hovered = prop
		farm.call(&"_process", 0.01)
		var still: String = _hint(farm)
		Clickable.hovered = null
		farm.call(&"_process", 0.01)
		# The player points at it.
		farm.set(&"_mouse_at", Vector2.INF)
		Clickable.hovered = prop
		farm.call(&"_process", 0.01)
		var pointed: String = _hint(farm)
		farm.call(&"_process", 10.0)
		farm.call(&"_process", 0.01)
		var read: String = _hint(farm)
		# With nothing of its own to say, the farm leaves the prop's words up.
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		farm.call(&"_process", 0.01)
		var idle: String = _hint(farm)
		Clickable.hovered = null
		prop.free()
		if still != FIRST_LINE:
			return "A mouse at rest over a prop took the line: '%s'." % still
		if pointed != "An old mast.":
			return "Pointing at the prop shows '%s'." % pointed
		if read != FIRST_LINE:
			return "Once the prop's words are read the line says '%s'." % read
		return "" if idle == "An old mast." else "With nothing else to say the line reads '%s'." % idle)


func _seat_says(farm: Node, want: String, when: String) -> String:
	farm.call(&"_show_tools", {})
	var line: String = (farm.get(&"_toolbar") as FarmToolbar)._line
	return "" if line == want else "%s the toolbar reads '%s', want '%s'." % [when, line, want]


func test_from_the_seat_the_toolbar_names_what_the_till_key_does() -> String:
	return await _on_farm(Vector2(0.0, 40.0), func(farm: Node) -> String:
		farm.set_process(false)
		CoopWalkers.out.clear()
		(farm.get(&"_toolbar") as FarmToolbar).tools.pick(FarmTools.Tool.HANDS)
		var rover: RoverController = farm.get(&"_rover")
		var put: Callable = func(cell: Vector3i) -> void:
			rover.global_position = rover.soil_grid.to_global(rover.soil_grid.map_to_local(cell))
		var till: String = Controls.prompt(&"rover_till")
		var turnip: String = GameState.crop_name(CROP)
		var seed: String = GameState.current_seed()
		put.call(CELL)
		# While the bottom line teaches the first tilling, the toolbar leaves it to say so.
		var problem: String = _seat_says(farm, "", "Before the first tilling")
		if farm.call(&"_first_plant_hint") == "":
			problem = "The bottom line should teach the first tilling."
		GameState.action_counts = {HOST: {"plant_crop": {"count": 1}}}
		if problem == "":
			problem = _seat_says(farm, "[%s] Till the soil" % till, "On hard soil")
		GameState.tilled_cells[CELL] = true
		if problem == "":
			problem = _seat_says(farm, "[%s] Plant %s (%s CR)   [%s] Change seed" % [till, GameState.crop_name(seed), SP811.integer(GameState.seed_cost(seed)), Controls.prompt(&"cycle_seed")], "On tilled soil")
		GameState.plantings[CELL] = {"crop_id": CROP, "days_grown": 0, "out_of_band_days": 0, "setpoint": 0.2}
		if problem == "":
			problem = _seat_says(farm, "[%s] Check on %s" % [till, turnip], "Over a growing crop")
		GameState.plantings[CELL]["days_grown"] = 90
		GameState.diggers[HOST] = true
		if problem == "":
			problem = _seat_says(farm, "[%s] Harvest %s" % [till, turnip], "Over a ripe crop, with a digger,")
		put.call(Vector3i(20, 0, 20))
		if problem == "":
			problem = _seat_says(farm, "%s Dig   %s Fill" % [Controls.prompt(&"rover_dig"), Controls.prompt(&"rover_fill")], "Off the field with a digger")
		GameState.diggers.clear()
		return problem if problem != "" else _seat_says(farm, "", "Off the field with no digger"))
