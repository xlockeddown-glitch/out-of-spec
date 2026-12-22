extends RefCounted
## The dome's sounds, on the real dome scene, and the farm's sounds down in the rover zones.
## Each signal is heard once, a load not at all, and nothing sounds different for a pass and
## a fail. Frames are stepped by hand, so no test waits for a sound to end or needs a sound card.

const DOME: PackedScene = preload("res://scenes/dome_interior.tscn")
const TUNNELS: PackedScene = preload("res://scenes/basalt_tunnels.tscn")
const ONE_SHOTS: Array[String] = ["airlock", "loom", "kitchen"]
const LOOPS: Array[String] = ["air", "rain"]
const SHARED: Array[StringName] = [&"no", &"phone", &"spool", &"stamp"]
## The generator's PEAK, and room for rounding.
const PEAK_LIMIT: float = 0.71

var _heard: Array[StringName] = []


func _door() -> AudioStreamPlayer:
	return SceneSwitcher.get_node_or_null(DomeSounds.DOOR) as AudioStreamPlayer


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _open(scene: PackedScene) -> Node:
	var made: Node = scene.instantiate()
	_root().add_child(made)
	return made


func _sounds_of(scene: Node) -> SceneSounds:
	var found: Array[Node] = scene.find_children("*", "SceneSounds", true, false)
	return found[0] as SceneSounds if found.size() == 1 else null


## Opens `scene` past its first hush, runs `check(scene, sounds)`, and puts everything back.
func _in(scene: PackedScene, check: Callable) -> String:
	var kept: Dictionary = SaveGame.snapshot()
	var guest: bool = FarmCommands.guest
	var local: String = GameState.local_player_id
	var blocked: bool = RoverController.input_blocked
	FarmCommands.guest = false
	GameState.local_player_id = "player_1"
	if scene == TUNNELS:
		GameState.rover_zone = GameState.TUNNELS_ZONE  # or the scene has no rover to show
	var made: Node = _open(scene)
	var sounds: SceneSounds = _sounds_of(made)
	var problem: Variant = "The scene should have one set of sounds."
	if sounds != null:
		sounds.played.connect(func(sound: StringName) -> void: _heard.append(sound))
		_step(sounds, 10.0)
		_heard.clear()
		problem = check.call(made, sounds)
	made.free()
	if _door() != null:
		_door().free()
	SceneSwitcher._busy = false
	SceneSwitcher.fake_scene_path = ""
	RoverController.input_blocked = blocked
	GameState.local_player_id = local
	FarmCommands.guest = guest
	var back: String = SaveGame.restore(kept)
	if not problem is String:
		return "The check did not finish."
	return problem if problem != "" else back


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


func _spool_more() -> void:
	GameState.optical_silk_spools += 1
	GameState.silk_changed.emit(GameState.optical_silk_spools)


func _stamp(by: String, more: Dictionary = {}) -> void:
	var record: Dictionary = { "performed_by": by }
	record.merge(more)
	GameState.calibration_recorded.emit(record)


## One more of `recipe` in this player's book, as Cooking.cook() leaves it.
func _cook(times: int = 1) -> void:
	var book: Dictionary = GameState.recipes_known.get_or_add(GameState.local_player_id, {})
	book["test_soup"] = int(book.get("test_soup", 0)) + times
	GameState.cooking_changed.emit()


func _playing(sounds: SceneSounds) -> Array[AudioStreamPlayer]:
	var out: Array[AudioStreamPlayer] = []
	for node: Node in sounds.find_children("*", "AudioStreamPlayer", true, false):
		if (node as AudioStreamPlayer).playing:
			out.append(node)
	return out


func test_each_signal_is_heard_once() -> String:
	return _in(DOME, func(dome: Node, sounds: SceneSounds) -> String:
		var console: LoomConsole = dome.get_node("LoomConsole")
		var acts: Dictionary[String, Array] = {
			"phone": [&"phone", func() -> void: GameState.post_phone("Test line.")],
			"spool": [&"spool", _spool_more],
			"stamp": [&"stamp", _stamp.bind(GameState.local_player_id)],
			"cooked": [&"kitchen", _cook],
			"loom": [&"loom", func() -> void:
				GameState.lab_xp = GameState.xp_for_level(40)
				console.click.clicked.emit()],
			"loom too early": [&"no", func() -> void:
				GameState.lab_xp = GameState.xp_for_level(39)
				console.click.clicked.emit()],
		}
		for act: String in acts:
			var heard: Array[StringName] = _hear(sounds, acts[act][1])
			if heard != [acts[act][0]]:
				return "%s should be heard once as %s, got %s" % [act, acts[act][0], heard]
		return "")


func test_what_is_not_new_or_not_ones_own_is_silent() -> String:
	return _in(DOME, func(_dome: Node, sounds: SceneSounds) -> String:
		GameState.optical_silk_spools = 3
		GameState.silk_changed.emit(3)
		_cook()
		var acts: Dictionary[String, Callable] = {
			"a spool used": func() -> void:
				GameState.optical_silk_spools = 2
				GameState.silk_changed.emit(2),
			"a friend's calibration": _stamp.bind("player_2"),
			"a robot's calibration": _stamp.bind("robot_1"),
			"a recipe learned": func() -> void:
				(GameState.recipes_known[GameState.local_player_id] as Dictionary)["test_pie"] = 0
				GameState.cooking_changed.emit(),
			"a dish back in hand": func() -> void:
				(GameState.dishes_held.get_or_add(GameState.local_player_id, {}) as Dictionary)["test_soup"] = 5
				GameState.cooking_changed.emit(),
			"a friend cooking": func() -> void:
				GameState.recipes_known["player_2"] = { "test_soup": 9 }
				GameState.cooking_changed.emit(),
		}
		for act: String in acts:
			var heard: Array[StringName] = _hear(sounds, acts[act])
			if not heard.is_empty():
				return "%s was heard as %s" % [act, heard]
		return "")


## The stamp says that a calibration was done, never how it went.
func test_a_pass_and_a_fail_play_the_same_stream() -> String:
	return _in(DOME, func(_dome: Node, sounds: SceneSounds) -> String:
		var first: Array = []
		for result: String in [CalUncertainty.PASS, CalUncertainty.FAIL]:
			for in_tolerance: bool in [true, false]:
				for traceable: bool in [true, false]:
					var heard: Array[StringName] = _hear(sounds, _stamp.bind(GameState.local_player_id,
						{ "result": result, "as_found_in_tolerance": in_tolerance, "traceable": traceable }))
					var voice: AudioStreamPlayer = sounds._voices[posmod(sounds._voice - 1, SceneSounds.VOICES)]
					var got: Array = [heard, voice.stream, voice.volume_db, voice.pitch_scale]
					if first.is_empty():
						first = got
					if heard != [&"stamp"] or got != first:
						return "%s, in tolerance %s, traceable %s, was heard as %s" % [result, in_tolerance, traceable, got]
		return "")


func test_a_hidden_error_and_a_sulking_spider_make_no_sound() -> String:
	return _in(DOME, func(dome: Node, sounds: SceneSounds) -> String:
		_step(sounds, 5.0)
		_heard.clear()
		var before: int = _playing(sounds).size()
		for error: float in [0.0, 9.0, 0.0]:
			GameState.hygrometer.reference_offset = error
			GameState.hygrometer.error = error
			for node: Node in dome.find_children("*", "Terrarium", true, false):
				(node as Terrarium)._process(10.0)
			_step(sounds, 1.0)
		return "" if _heard.is_empty() and _playing(sounds).size() <= before else "A hidden error was heard as %s" % [_heard])


func test_the_airlock_is_heard_coming_in_and_every_way_out() -> String:
	return _in(DOME, func(_dome: Node, sounds: SceneSounds) -> String:
		if _door() != null:
			return "Nobody came through the airlock, yet it was heard."
		var heard: Array[StringName] = _hear(sounds, func() -> void: SceneSwitcher._busy = true)
		if heard != [&"airlock"]:
			return "Leaving was heard as %s" % [heard]
		heard = _hear(sounds, func() -> void: SceneSwitcher._busy = false)
		if not heard.is_empty():
			return "The end of a swap was heard as %s" % [heard]
		_door().stop()
		SceneSwitcher._busy = true
		var arrived: Node = _open(DOME)
		var fresh: SceneSounds = _sounds_of(arrived)
		var at_once: bool = _door().playing and _door().stream == DomeSounds.SOUNDS[&"airlock"][0] and _playing(fresh).is_empty()
		fresh.played.connect(func(sound: StringName) -> void: _heard.append(sound))
		_heard.clear()
		_step(fresh, 1.0)
		arrived.free()
		if not at_once:
			return "Coming in should play the airlock at once, and it alone."
		if not _door().playing:
			return "The door was cut off when the dome went."
		return "" if _heard.is_empty() else "Coming in was heard again as %s" % [_heard])


func test_a_load_that_moves_the_screen_is_not_the_airlock() -> String:
	return _in(DOME, func(_dome: Node, sounds: SceneSounds) -> String:
		var here: PackedByteArray = SaveGame.to_bytes(SaveGame.snapshot())
		var problems: Array[String] = []
		var heard: Array[StringName] = _hear(sounds, func() -> void:
			var loaded: Dictionary = SaveGame.from_bytes(here, "Test")
			problems.append(loaded["problem"] if loaded.has("problem") else SaveGame.restore(loaded["data"]))
			SceneSwitcher._busy = true)  # the load's own swap to the scene it saved
		SceneSwitcher._busy = false
		if problems != [""] or _door() != null and _door().playing:
			return "The load did not work, or the door sounded: %s %s" % [problems, heard]
		if not heard.is_empty():
			return "A load's swap was heard as %s" % [heard]
		heard = _hear(sounds, func() -> void: SceneSwitcher._busy = true)
		return "" if heard == [&"airlock"] else "A real way out after the load was heard as %s" % [heard])


## As a guest with no host to answer: the real SceneSwitcher says so on the phone.
func test_an_airlock_that_stays_shut_is_a_refusal_and_not_a_call() -> String:
	return _in(DOME, func(_dome: Node, sounds: SceneSounds) -> String:
		var remote: Callable = FarmCommands.remote
		FarmCommands.remote = Callable()
		FarmCommands.guest = true
		SceneSwitcher.fake_scene_path = SceneSwitcher.DOME_SCENE
		var heard: Array[StringName] = _hear(sounds, func() -> void: SceneSwitcher.airlock_to(SceneSwitcher.FARM_SCENE))
		FarmCommands.guest = false
		FarmCommands.remote = remote
		return "" if heard == [&"no"] else "A shut airlock was heard as %s" % [heard])


func test_opening_the_dome_and_a_load_are_silent() -> String:
	return _in(DOME, func(_dome: Node, sounds: SceneSounds) -> String:
		var fresh: Node = _open(DOME)
		var early: SceneSounds = _sounds_of(fresh)
		early.played.connect(func(sound: StringName) -> void: _heard.append(sound))
		_heard.clear()
		GameState.post_phone("Morning lines.")
		_spool_more()
		_stamp(GameState.local_player_id)
		_cook()
		early._process(2.0)  # one long first frame
		var heard: Array[StringName] = _heard.duplicate()
		fresh.free()
		if not heard.is_empty():
			return "Opening the dome was heard as %s" % [heard]
		# Another farm, with more spools and more cooked than this one.
		var here: PackedByteArray = SaveGame.to_bytes(SaveGame.snapshot())
		GameState._add_spool(&"curlyhair")
		GameState.recipes_known[GameState.local_player_id] = { Cooking.recipe_ids()[0]: 7 }
		var there: PackedByteArray = SaveGame.to_bytes(SaveGame.snapshot())
		GameState.farm_from_dict(SaveGame.from_bytes(here, "Test")["data"]["farm"])
		var problems: Array[String] = []
		heard = _hear(sounds, func() -> void:
			GameState.post_phone("A line from inside the load.")
			var loaded: Dictionary = SaveGame.from_bytes(there, "Test")
			problems.append(loaded["problem"] if loaded.has("problem") else SaveGame.restore(loaded["data"])))
		if problems != [""] or (sounds as DomeSounds)._cooked != 7:
			return "The load did not work: %s" % [problems]
		if not heard.is_empty():
			return "A load was heard as %s" % [heard]
		heard = _hear(sounds, _spool_more)
		return "" if heard == [&"spool"] else "A spool after the load was heard as %s" % [heard])


func test_it_rains_only_while_the_cloud_has_a_cause() -> String:
	return _in(DOME, func(dome: Node, sounds: SceneSounds) -> String:
		var cloud: BenchRain = dome.get_node("CalStation/BenchRain")
		var rain: AudioStreamPlayer = (sounds as DomeSounds)._rain
		var air: AudioStreamPlayer = (sounds as DomeSounds)._air
		if not air.playing or not is_equal_approx(air.volume_linear, db_to_linear(DomeSounds.AIR_DB)):
			return "The dome's air should be playing at its own loudness."
		for wet: bool in [false, true, false]:
			cloud.cause = GameState.HYGROMETER_ID if wet else ""
			_step(sounds, 1.0)
			if rain.playing != wet:
				return "With a cause %s, the rain plays %s." % [wet, rain.playing]
		return "" if air.playing and _heard.is_empty() else "The rain changed the rest: %s" % [_heard])


func test_ten_trips_leave_one_set_of_players_and_leaving_stops_them() -> String:
	return _in(DOME, func(dome: Node, sounds: SceneSounds) -> String:
		var expected: int = SceneSounds.VOICES + 2
		SceneSwitcher._busy = true
		_step(sounds, 0.1)
		var was: int = _root().find_children("*", "AudioStreamPlayer", true, false).size()
		for trip: int in 10:
			var made: Node = _open(DOME)
			_step(_sounds_of(made), 1.0)
			made.free()
		var now: int = _root().find_children("*", "AudioStreamPlayer", true, false).size()
		if now != was:
			return "Ten trips left %d players, from %d." % [now, was]
		(dome.get_node("CalStation/BenchRain") as BenchRain).cause = GameState.HYGROMETER_ID
		_step(sounds, 1.0)
		sounds.ask(&"phone")
		sounds._process(0.05)
		var players: Array[Node] = sounds.find_children("*", "AudioStreamPlayer", true, false)
		if players.size() != expected or _playing(sounds).size() < 3:
			return "The air, the rain and the phone should play from %d players: %d of %d do." % [expected, _playing(sounds).size(), players.size()]
		dome.remove_child(sounds)
		var left: int = _playing(sounds).size()
		dome.add_child(sounds)
		return "" if left == 0 else "%d sounds went on after leaving." % left)


func test_everything_is_quieter_than_on_the_farm_and_follows_the_slider() -> String:
	for sound: StringName in SHARED:
		var here: Array = DomeSounds.SOUNDS[sound]
		var there: Array = FarmSounds.SOUNDS[sound]
		if here[0] != there[0] or here[1] >= there[1]:
			return "%s should be the farm's own sound, and quieter: %s dB against %s dB." % [sound, here[1], there[1]]
	return _in(DOME, func(_dome: Node, sounds: SceneSounds) -> String:
		SceneSwitcher._busy = true
		_step(sounds, 0.1)
		for player: Node in sounds.find_children("*", "AudioStreamPlayer", true, false) + [_door()]:
			if (player as AudioStreamPlayer).bus != &"Master":
				return "%s is not on the bus that the volume slider sets." % player.name
		return "")


func test_sounds_add_nothing_to_the_save() -> String:
	return _in(DOME, func(_dome: Node, sounds: SceneSounds) -> String:
		var before: Dictionary = GameState.farm_to_dict()
		for sound: StringName in DomeSounds.SOUNDS:
			sounds.ask(sound)
		_step(sounds, 1.0)
		return "" if GameState.farm_to_dict() == before else "Playing sounds changed the farm.")


## The rover's sounds down below: its drill and motor, and neither the river nor a dig on the farm.
func test_the_rover_is_heard_in_the_zones_without_the_farm_above() -> String:
	return _in(TUNNELS, func(tunnels: Node, sounds: SceneSounds) -> String:
		var rover: RoverController = tunnels.get_node("%Rover")
		var heard: Array[StringName] = _hear(sounds, func() -> void: rover.ore_mined.emit(&"FissureA"))
		if heard != [&"drill"]:
			return "Drilling below was heard as %s" % [heard]
		heard = _hear(sounds, func() -> void: rover.dig_rejected.emit("No."))
		if heard != [&"no"]:
			return "A refusal below was heard as %s" % [heard]
		var cell: Vector2i = Terrain.cell_at(Vector2(rover.global_position.x, rover.global_position.z))
		heard = _hear(sounds, func() -> void:
			GameState.dug[cell] = GameState.dug.get(cell, 0) + 1
			GameState.terrain_changed.emit())
		if not heard.is_empty():
			return "A friend's dig on the farm was heard below as %s" % [heard]
		var below := sounds as FarmSounds
		if below._motor.playing:
			return "The motor runs with the rover parked."
		rover._speed_mps = 6.0
		rover.global_position = Vector3(-56.5, 0.0, -9.0)  # where the farm has its ford
		_step(sounds, 1.0)
		if not below._motor.playing or below._river.playing:
			return "Below, driving should run the motor (%s), and there is no river (%s)." % [below._motor.playing, below._river.playing]
		rover._speed_mps = 0.0
		return "")


## The airlock's refusal sounds like a no below as well as in the dome, and any other phone message like the phone.
func test_a_refused_airlock_below_is_a_no_and_other_messages_ring() -> String:
	return _in(TUNNELS, func(_tunnels: Node, sounds: SceneSounds) -> String:
		var heard: Array[StringName] = _hear(sounds, func() -> void: GameState.phone_message.emit(DomeSounds.AIRLOCK_REFUSED + "Not yet."))
		if heard != [&"no"]:
			return "A refused airlock below was heard as %s" % [heard]
		heard = _hear(sounds, func() -> void: GameState.phone_message.emit("Dispatch: all quiet."))
		return "" if heard == [&"phone"] else "An ordinary message below was heard as %s" % [heard])


func test_every_wav_loads_is_mono_and_keeps_under_the_peak() -> String:
	for sound: String in ONE_SHOTS + LOOPS:
		var path: String = "res://assets/sounds/dome_%s.wav" % sound
		var made: AudioStreamWAV = load(path) as AudioStreamWAV
		if made == null or made.stereo or made.mix_rate != 32000 or made.get_length() <= 0.0:
			return "%s should load as mono at 32 kHz" % path
		if (made.loop_mode == AudioStreamWAV.LOOP_FORWARD) != (sound in LOOPS):
			return "%s has loop mode %d" % [path, made.loop_mode]
		var raw: AudioStreamWAV = AudioStreamWAV.load_from_file(path)
		if raw == null or raw.format != AudioStreamWAV.FORMAT_16_BITS or raw.stereo:
			return "%s should be a mono 16-bit file" % path
		var peak: int = 0
		for i: int in range(0, raw.data.size() - 1, 2):
			peak = maxi(peak, absi(raw.data.decode_s16(i)))
		if peak / 32768.0 > PEAK_LIMIT or peak / 32768.0 < 0.5:
			return "%s peaks at %.3f" % [path, peak / 32768.0]
	for sound: StringName in DomeSounds.SOUNDS:
		if not (str(sound) in ONE_SHOTS or sound in SHARED) or DomeSounds.SOUNDS[sound][1] > 0.0:
			return "%s is not a tested one-shot, or is played louder than its file" % sound
	return ""
