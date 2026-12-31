extends RefCounted
## Slice 471, the rest of the farm sounds: planting, harvesting, selling, and a screen opening
## or closing. Frames are stepped by hand, so no test waits for a sound or needs a sound card.

const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const Everyday: GDScript = preload("res://scripts/world/everyday_sounds.gd")
const CELL := Vector3i(-4, 0, -4)
const SEED: String = "dust_turnip"
const BLANK: Dictionary = {
	TYPE_BOOL: false, TYPE_INT: 0, TYPE_FLOAT: 0.0, TYPE_STRING: "", TYPE_STRING_NAME: &"",
	TYPE_VECTOR2I: Vector2i.ZERO, TYPE_VECTOR3I: Vector3i.ZERO, TYPE_ARRAY: [], TYPE_DICTIONARY: {},
}
## The generator's PEAK, and room for rounding.
const PEAK_LIMIT: float = 0.71
## Every command that has a sound: the sound, an answer that it worked, and a refusal.
const HOOKS: Dictionary[StringName, Array] = {
	&"gem_case_put": [&"gem", "", Gems.STALE_TEXT],
	&"gem_case_take": [&"gem", "", Gems.STALE_TEXT],
	&"plant_crop": [&"plant", "", "Till the soil first."],
	&"hydro_plant": [&"plant", "", "No."],
	&"harvest_crop": [&"harvest", { "crop_id": SEED }, {}],
	&"hydro_harvest": [&"harvest", "", "No."],
	&"sell_harvest_to_lin": [&"sell", 12, 0],
	&"trade_sell": [&"sell", "", "No."],
	&"sell_slings": [&"sell", "", "No."],
	&"larder_export": [&"sell", "", "No."],
	&"sell_fish": [&"sell", { "ok": true }, { "ok": false }],
	&"sell_to_buyer": [&"sell", { "ok": true }, { "ok": false }],
	&"barrel_sell": [&"sell", { "ok": true }, { "ok": false }],
	&"marmalade_sell": [&"sell", { "ok": true }, { "ok": false }],
	&"coffee_serve": [&"sell", { "ok": true }, { "ok": false }],
	&"plant_deliver": [&"sell", { "ok": true }, { "ok": false }],
}

var _heard: Array[StringName] = []


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## A fresh set of the everyday sounds, past its first hush.
func _listening() -> SceneSounds:
	var sounds: SceneSounds = Everyday.new()
	_tree().root.add_child(sounds)
	sounds.played.connect(func(sound: StringName) -> void: _heard.append(sound))
	_step(sounds, 5.0)
	_heard.clear()
	return sounds


## Runs `check(sounds)` with the farm open, and puts everything back.
func _on_farm(check: Callable) -> String:
	var world: ClaimWorld = ClaimWorld.new()
	var saved: Dictionary = world._saved()
	var waits: bool = GameClock.morning_waits
	var remote: Callable = FarmCommands.remote
	var farm: Node = await world._open_farm()
	var sounds: SceneSounds = _listening()
	var problem: Variant = await check.call(sounds)
	sounds.free()
	FarmCommands.remote = remote
	FarmCommands._no_answer.clear()
	world._end_farm(farm)
	world._put_back(saved)
	GameClock.morning_waits = waits
	return problem if problem is String else "The check did not finish."


func _step(sounds: SceneSounds, seconds: float) -> void:
	for i: int in roundi(seconds / 0.05):
		sounds._process(0.05)


## What is heard after `act`, over the next frames.
func _hear(sounds: SceneSounds, act: Callable) -> Array[StringName]:
	_step(sounds, 5.0)
	_heard.clear()
	act.call()
	_step(sounds, 1.0)
	return _heard.duplicate()


## Arguments of the right types for `action`, for a guest to send.
func _arguments(action: StringName) -> Array:
	var expected: Array = FarmCommands._method(action)["args"]
	var given: Array = []
	for argument: Dictionary in expected:
		if argument["name"] == "player_id":
			break
		given.append("colony" if argument["name"] == "dest" else BLANK[argument["type"]])
	return given


## What is heard when a guest asks and the host answers `answer`.
func _guest_hears(sounds: SceneSounds, action: StringName, answer: Variant) -> Array[StringName]:
	FarmCommands.remote = func(_action: StringName, _given: Array) -> Variant: return answer
	_step(sounds, 5.0)
	_heard.clear()
	await FarmCommands.request(action, _arguments(action))
	_step(sounds, 1.0)
	return _heard.duplicate()


func test_a_guest_hears_each_answer_that_worked_and_no_refusal() -> String:
	return await _on_farm(func(sounds: SceneSounds) -> String:
		for action: StringName in HOOKS:
			var hook: Array = HOOKS[action]
			FarmCommands.guest = true
			var heard: Array[StringName] = await _guest_hears(sounds, action, hook[1])
			if heard != [hook[0]]:
				return "%s that worked was heard as %s" % [action, heard]
			heard = await _guest_hears(sounds, action, hook[2])
			if not heard.is_empty():
				return "A refused %s was heard as %s" % [action, heard]
			heard = await _guest_hears(sounds, action, null)
			if not heard.is_empty():
				return "%s with no answer was heard as %s" % [action, heard]
		return "")


func test_water_to_the_farm_and_a_purchase_are_no_sale() -> String:
	return await _on_farm(func(sounds: SceneSounds) -> String:
		var heard: Array[StringName] = _hear(sounds, func() -> void:
			FarmCommands.answered.emit(&"plant_deliver", ["farm", 5], { "ok": true })
			FarmCommands.answered.emit(&"trade_buy", ["line", 1], "")
			FarmCommands.answered.emit(&"trade_barter", ["line", 1], "")
			FarmCommands.answered.emit(&"coffee_buy", [], ""))
		return "" if heard.is_empty() else "Heard as %s" % [heard])


## The host, with the real farm: plant, harvest and sell, each once, and each refusal silent.
func test_the_host_hears_its_own_planting_harvest_and_sale() -> String:
	return await _on_farm(func(sounds: SceneSounds) -> String:
		GameState.credits = 100000
		GameState.harvest_bin.clear()
		for good: bool in [true, false]:
			GameState.plantings.erase(CELL)
			GameState.tilled_cells[CELL] = true
			var steps: Array = [
				["planting", &"plant", &"plant_crop", [CELL, SEED, 0, GameState.seed_cost(SEED)]],
				["planting a full cell", &"", &"plant_crop", [CELL, SEED, 0, GameState.seed_cost(SEED)]],
				["harvesting too soon", &"", &"harvest_crop", [CELL]],
				["harvesting", &"harvest", &"harvest_crop", [CELL]],
				["harvesting nothing", &"", &"harvest_crop", [CELL]],
				["selling", &"sell", &"sell_harvest_to_lin", []],
				["selling an empty bin", &"", &"sell_harvest_to_lin", []],
			]
			for step: Array in steps:
				if step[0] == "harvesting":
					GameState.plantings[CELL]["days_grown"] = 999
					GameState.plantings[CELL]["out_of_band_days"] = 0 if good else 9
				var heard: Array[StringName] = _hear(sounds, func() -> void: FarmCommands.request(step[2], step[3]))
				var wanted: Array[StringName] = []
				if step[1] != &"":
					wanted.append(step[1])
				if heard != wanted:
					return "%s (in spec %s) was heard as %s" % [step[0], good, heard]
		return "")


func test_a_friends_and_a_machines_work_is_silent() -> String:
	return await _on_farm(func(sounds: SceneSounds) -> String:
		GameState.credits = 100000
		GameState.plantings.erase(CELL)
		GameState.tilled_cells[CELL] = true
		var heard: Array[StringName] = _hear(sounds, func() -> void:
			FarmCommands.execute("player_2", &"plant_crop", [CELL, SEED, 0, GameState.seed_cost(SEED)])
			GameState.plantings[CELL]["days_grown"] = 999
			FarmCommands.execute("player_2", &"harvest_crop", [CELL])
			FarmCommands.execute("player_2", &"sell_harvest_to_lin", [])
			GameState.plant_crop(CELL, SEED)
			GameState.plantings[CELL]["days_grown"] = 999
			GameState.harvest_crop(CELL)
			GameState.sell_harvest_to_lin())
		return "" if heard.is_empty() else "Heard as %s" % [heard])


func test_every_hooked_name_is_a_command() -> String:
	for action: StringName in HOOKS:
		if not action in FarmCommands.ACTIONS:
			return "%s is not a farm command" % action
	return ""


func test_a_whole_row_does_not_pile_up() -> String:
	var sounds: SceneSounds = _listening()
	var problem: String = ""
	for sound: StringName in Everyday.SOUNDS:
		var gap: float = Everyday.SOUNDS[sound][2]
		_step(sounds, 5.0)
		_heard.clear()
		for i: int in 10:
			sounds.ask(sound)
			sounds._process(gap / 20.0)
		if _heard != [sound]:
			problem = "A burst of %s was heard as %s" % [sound, _heard]
		sounds._process(gap)
		sounds.ask(sound)
		sounds._process(0.01)
		if _heard != [sound, sound]:
			problem = "%s was not heard again after its gap: %s" % [sound, _heard]
	sounds.free()
	return problem


func _screen(shown: bool = true) -> Control:
	var screen := Control.new()
	screen.visible = shown
	screen.add_to_group(QuestsUI.MODAL_GROUP)
	_tree().root.add_child(screen)
	return screen


func test_a_screen_opens_and_closes_once() -> String:
	var sounds: SceneSounds = _listening()
	var screen: Control = _screen(false)
	var problems: Array[String] = []
	var expect: Callable = func(what: String, wanted: Array, act: Callable) -> void:
		var heard: Array[StringName] = _hear(sounds, act)
		if heard != wanted:
			problems.append("%s was heard as %s" % [what, heard])
	expect.call("a hidden screen", [], func() -> void: pass)
	expect.call("opening", [&"open"], func() -> void: screen.show())
	expect.call("a refresh", [], func() -> void:
		screen.add_child(Label.new())
		screen.queue_redraw())
	expect.call("stepping out of the way and back", [], func() -> void:
		screen.hide()
		sounds._process(0.05)
		screen.show())
	expect.call("closing", [&"close"], func() -> void: screen.hide())
	expect.call("opening again", [&"open"], func() -> void: screen.show())
	var other: Control = _screen(false)
	expect.call("switching at once", [&"open"], func() -> void:
		screen.hide()
		other.show())
	expect.call("switching a frame later", [&"open"], func() -> void:
		other.hide()
		sounds._process(0.05)
		screen.show())
	expect.call("a screen freed", [&"close"], func() -> void: screen.free())
	other.free()
	sounds.free()
	return "\n".join(problems)


func test_a_load_and_a_scene_change_are_silent() -> String:
	var sounds: SceneSounds = _listening()
	var screen: Control = _screen()
	var was: Node = _tree().current_scene
	var scene := Node.new()
	_tree().root.add_child(scene)
	var loaded: Array[StringName] = _hear(sounds, func() -> void:
		GameState.farm_loaded.emit()
		screen.hide())
	_step(sounds, 1.0)
	screen.show()
	_step(sounds, 1.0)
	var changed: Array[StringName] = _hear(sounds, func() -> void:
		_tree().current_scene = scene
		screen.hide())
	var after: Array[StringName] = _hear(sounds, func() -> void: screen.show())
	_tree().current_scene = was
	scene.free()
	screen.free()
	sounds.free()
	if not loaded.is_empty() or not changed.is_empty():
		return "A load was heard as %s, a scene change as %s" % [loaded, changed]
	return "" if after == [&"open"] else "A screen after the change was heard as %s" % [after]


## The real pause menu, which stops the tree, and the autoload that is there in every scene.
func test_the_pause_menu_is_heard_both_ways() -> String:
	var autoload: Node = _tree().root.get_node_or_null("EverydaySounds")
	if autoload == null or autoload.get_script() != Everyday or autoload.process_mode != Node.PROCESS_MODE_ALWAYS:
		return "The everyday sounds are not an autoload that runs while paused"
	var paused: bool = _tree().paused
	var blocked: bool = RoverController.input_blocked
	var sounds: SceneSounds = _listening()
	var pause := PauseUI.new()
	_tree().root.add_child(pause)
	var opened: Array[StringName] = _hear(sounds, pause.open)
	var closed: Array[StringName] = _hear(sounds, pause.close)
	pause.free()
	sounds.free()
	_tree().paused = paused
	RoverController.input_blocked = blocked
	return "" if opened == [&"open"] and closed == [&"close"] else "The pause menu was heard as %s, then %s" % [opened, closed]


## The volume slider sets the first bus, so every voice must play on it, with no place in the world.
func test_the_volume_slider_reaches_every_voice() -> String:
	var sounds: SceneSounds = _listening()
	var players: Array[Node] = sounds.find_children("*", "", true, false)
	var problem: String = "" if players.size() == SceneSounds.VOICES else "Expected a fixed pool, got %d" % players.size()
	for player: Node in players:
		if not player is AudioStreamPlayer or player.bus != AudioServer.get_bus_name(0):
			problem = "%s is not a plain player on the slider's bus" % player
	sounds.free()
	return problem


func test_every_wav_is_short_mono_quiet_and_without_clicks() -> String:
	for sound: StringName in Everyday.SOUNDS:
		var row: Array = Everyday.SOUNDS[sound]
		var path: String = row[0].resource_path
		var made: AudioStreamWAV = row[0]
		if made.stereo or made.mix_rate != 32000 or made.loop_mode != AudioStreamWAV.LOOP_DISABLED or row[1] > 0.0:
			return "%s should be mono at 32 kHz, not looping and not turned up" % path
		if made.get_length() <= 0.0 or made.get_length() >= 0.5:
			return "%s lasts %.2f s" % [path, made.get_length()]
		var raw: AudioStreamWAV = AudioStreamWAV.load_from_file(path)
		var peak: int = 0
		for i: int in range(0, raw.data.size() - 1, 2):
			peak = maxi(peak, absi(raw.data.decode_s16(i)))
		if peak / 32768.0 > PEAK_LIMIT or peak / 32768.0 < 0.5:
			return "%s peaks at %.3f" % [path, peak / 32768.0]
		if absi(raw.data.decode_s16(0)) > 600 or absi(raw.data.decode_s16(raw.data.size() - 2)) > 600:
			return "%s starts or ends with a click" % path
	return ""
