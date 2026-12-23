extends RefCounted
## Pucker Lake heard healing (slice 492), on the real farm scene: each stage has its own loops,
## they end with distance, and only a lake that heals in earshot gets the whistle. Frames are
## stepped by hand, so no test waits for a sound to end or needs a sound card.

const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const SETTINGS_PATH: String = "user://test_pucker_sounds.cfg"
## A mark for each stage.
const MARKS: Array[String] = ["none", "q1", "q2", "q3", "q4", "q5", "q6", "q7"]
## What is heard at each stage, by one who stands beside all of it.
const BEDS: Array[Array] = [
	[&"wind", &"hum"],
	[&"wind", &"hum", &"radio"],
	[&"wind", &"hum", &"radio"],
	[&"wind", &"hum", &"radio", &"drum"],
	[&"wind", &"hum", &"radio", &"drum", &"reeds"],
	[&"wind", &"hum", &"radio", &"drum", &"reeds"],
	[&"wind", &"radio", &"drum", &"reeds", &"trickle"],
	[&"wind", &"radio", &"drum", &"reeds", &"trickle", &"lap"],
]
## The east shore, where the way out of earshot stays inside the bowl.
const SHORE := Vector2(103.0, -92.0)
const NORTH_MOUTH := Vector2(92.0, -100.0)
## Where each loop comes from, and a way to walk away from it.
const SPOTS: Dictionary[StringName, Array] = {
	&"wind": [SHORE, Vector2.RIGHT], &"reeds": [SHORE, Vector2.RIGHT], &"lap": [SHORE, Vector2.RIGHT],
	&"hum": [PuckerLook.HEADWALL_AT, Vector2.LEFT], &"radio": [PuckerLook.HUT_AT, Vector2.DOWN],
	&"drum": [PuckerLook.DRUM_AT, Vector2.LEFT], &"trickle": [NORTH_MOUTH, Vector2.UP],
}
## The new files' lengths, s.
const LOOP_S: Dictionary[StringName, float] = { &"radio": 16.0, &"drum": 6.0, &"reeds": 8.0, &"trickle": 6.0, &"lap": 10.0 }
const ONE_SHOT_S: Dictionary[StringName, float] = { &"laugh": 1.4, &"whistle": 1.1 }
## The generator's PEAK, and room for rounding.
const PEAK_LIMIT: float = 0.71

var _heard: Array[StringName] = []


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


## Opens the farm with the lake at `stage`, past its first hush, runs `check(farm, sounds)`, and
## puts everything back.
func _on_farm(stage: int, check: Callable) -> String:
	var world: ClaimWorld = ClaimWorld.new()
	var saved: Dictionary = world._saved()
	var opened: bool = SaveGame.farm_open
	var path: String = SaveGame.open_path
	var scene: String = SaveGame.open_scene
	var waits: bool = GameClock.morning_waits
	GameState.pucker_state = { "mark": MARKS[stage], "day": 0 }
	var farm: Node = await world._open_farm()
	var sounds: PuckerSounds
	if is_instance_valid(farm) and farm.is_inside_tree():
		sounds = farm._rover.get_parent().get_node_or_null("PuckerSounds")
	var problem: Variant = "The farm has no PuckerSounds."
	if sounds != null:
		sounds.played.connect(func(sound: StringName) -> void: _heard.append(sound))
		_step(sounds, 2.0)
		_heard.clear()
		problem = await check.call(farm, sounds)
	if is_instance_valid(farm):
		world._end_farm(farm)
	FarmCommands.guest = false
	world._put_back(saved)
	SaveGame.farm_open = opened
	SaveGame.open_path = path
	SaveGame.open_scene = scene
	GameClock.morning_waits = waits
	return problem if problem is String else "The check did not finish."


func _step(sounds: PuckerSounds, seconds: float) -> void:
	for i: int in roundi(seconds / 0.05):
		sounds._process(0.05)


## What is heard after `act`, over the next frames.
func _hear(sounds: PuckerSounds, act: Callable) -> Array[StringName]:
	_step(sounds, 6.0)
	_heard.clear()
	act.call()
	_step(sounds, 2.0)
	return _heard.duplicate()


## The ear is the rover's here: nobody walks.
func _put(farm: Node, at: Vector2) -> void:
	farm._rover.global_position = Vector3(at.x, 0.0, at.y)


func _set_stage(stage: int) -> void:
	GameState.pucker_state = { "mark": MARKS[stage], "day": 0 }


func _reach(stage: int) -> void:
	_set_stage(stage)
	GameState.pucker_changed.emit()


func _playing(sounds: PuckerSounds) -> Array[StringName]:
	var out: Array[StringName] = []
	for sound: StringName in sounds._players:
		if sounds._players[sound].playing:
			out.append(sound)
	return out


## The loops with a share above 0 for an ear at `at`.
func _expected(stage: int, at: Vector2) -> Array[StringName]:
	var out: Array[StringName] = []
	for sound: StringName in PuckerSounds.LOOPS:
		if PuckerSounds.share(sound, stage, at) > 0.0:
			out.append(sound)
	return out


# --- The loops ----------------------------------------------------------------------

func test_each_stage_has_its_own_bed() -> String:
	if PuckerSounds.LOOPS.size() != SPOTS.size():
		return "There are loops without a spot here: %s" % [PuckerSounds.LOOPS.keys()]
	for stage: int in BEDS.size():
		for sound: StringName in SPOTS:
			var share: float = PuckerSounds.share(sound, stage, SPOTS[sound][0])
			if (share > 0.0) != (sound in BEDS[stage]) or share > 1.0:
				return "At stage %d, %s beside its spot has the share %s" % [stage, sound, share]
	for stage: int in [5, 6, 7]:
		if PuckerSounds.share(&"wind", stage, SHORE) >= PuckerSounds.share(&"wind", 4, SHORE):
			return "The wind should drop by stage %d." % stage
	return "" if PuckerSounds.share(&"no such sound", 7, SHORE) == 0.0 else "A sound that is not there has a share."


func test_each_loop_ends_with_distance_and_none_is_louder_than_the_river() -> String:
	for sound: StringName in SPOTS:
		var row: Array = PuckerSounds.LOOPS[sound]
		var stage: int = row[1]
		var from: Vector2 = SPOTS[sound][0]
		var way: Vector2 = SPOTS[sound][1]
		var last: float = PuckerSounds.share(sound, stage, from)
		if last < 0.99:
			return "%s should be full beside its spot, not %s" % [sound, last]
		for step: int in range(1, ceili(row[4]) + 3):
			var now: float = PuckerSounds.share(sound, stage, from + way * step)
			if now > last or (now == last and step > row[3] + 0.1 and step < row[4]):
				return "%s does not fade %d m from its spot: %s after %s" % [sound, step, now, last]
			if step > row[4] + 0.1 and now != 0.0:
				return "%s is still heard %d m away" % [sound, step]
			last = now
		for far: Vector2 in [PlaceLabels.DOME_AT, Vector2.ZERO, PuckerLake.CENTER + Vector2.DOWN * 60.0]:
			if PuckerSounds.share(sound, stage, far) != 0.0:
				return "%s is heard at %s" % [sound, far]
		if row[5] > FarmSounds.RIVER_DB:
			return "%s is louder than the river" % sound
		if row[4] > PuckerSounds.FARTHEST_M or not PuckerLake.BOUNDS.has_point(from):
			return "%s can be heard where the lake's sounds rest" % sound
	for sound: StringName in PuckerSounds.SOUNDS:
		if PuckerSounds.SOUNDS[sound][1] > FarmSounds.RIVER_DB:
			return "%s is louder than the river" % sound
	return ""


func test_a_new_stage_fades_in_and_the_old_one_out() -> String:
	return await _on_farm(0, func(farm: Node, sounds: PuckerSounds) -> String:
		if not _playing(sounds).is_empty():
			return "The lake is heard at the farm's start: %s" % [_playing(sounds)]
		for case: Array in [[PuckerLook.HUT_AT, 0, 7, &"lap", &"hum"], [PuckerLook.HEADWALL_AT, 5, 6, &"", &"hum"]]:
			var at: Vector2 = case[0]
			_put(farm, at)
			_reach(case[1])
			_step(sounds, 3.0)
			if _playing(sounds) != _expected(case[1], at) or not case[4] in _playing(sounds):
				return "Stage %d plays %s, not %s" % [case[1], _playing(sounds), _expected(case[1], at)]
			var old: float = sounds._players[case[4]].volume_linear
			_reach(case[2])
			sounds._process(0.02)
			if sounds._players[case[4]].volume_linear >= old or not case[4] in _playing(sounds):
				return "%s should fade out, not stop." % case[4]
			if case[3] != &"" and sounds._shares[case[3]] >= PuckerSounds.share(case[3], case[2], at):
				return "%s should fade in, not start at full." % case[3]
			_step(sounds, 3.0)
			if _playing(sounds) != _expected(case[2], at) or case[4] in _playing(sounds):
				return "Stage %d plays %s, not %s" % [case[2], _playing(sounds), _expected(case[2], at)]
		_put(farm, Vector2.ZERO)
		_step(sounds, 3.0)
		return "" if _playing(sounds).is_empty() and not sounds._sounding else "It goes on far away: %s" % [_playing(sounds)])


## The hum is Fan 9's motor: heard at the open door, cut the moment it is switched off, and not
## heard again, also after a load or a first sync.
func test_the_hum_stops_with_the_fan() -> String:
	return await _on_farm(0, func(farm: Node, sounds: PuckerSounds) -> String:
		var tell: Callable = func(state: Dictionary) -> void:
			GameState.pucker_state = state.duplicate()
			GameState.pucker_changed.emit()
		var on: Dictionary = {"mark": "door", "day": 0}
		var off: Dictionary = {"mark": "door", "day": 0, "fan_off": true}
		_put(farm, PuckerLook.HEADWALL_AT)
		tell.call(on)
		_step(sounds, 3.0)
		if not &"hum" in _playing(sounds):
			return "No hum at the open door: %s" % [_playing(sounds)]
		tell.call(off)
		if &"hum" in _playing(sounds):
			return "Switched off, the hum did not stop at once."
		for state: Dictionary in [off, {"mark": "q6", "day": 0}, {"mark": "q7", "day": 0}, {"mark": "drains", "day": 0}, on]:
			var expect_hum: bool = state == on or state.mark == "drains"
			tell.call(state)
			_step(sounds, 3.0)
			if (&"hum" in _playing(sounds)) != expect_hum:
				return "Wrong hum at %s." % state
			var saved: PackedByteArray = SaveGame.to_bytes(SaveGame.snapshot())
			var sent: PackedByteArray = FarmSync.capture()
			tell.call(off if expect_hum else on)
			_step(sounds, 3.0)
			var loaded: Dictionary = SaveGame.from_bytes(saved, "Test")
			var problem: String = loaded["problem"] if loaded.has("problem") else SaveGame.restore(loaded["data"])
			if not expect_hum and &"hum" in _playing(sounds):
				return "The motor kept humming when %s loaded." % state
			_put(farm, PuckerLook.HEADWALL_AT)
			_step(sounds, 3.0)
			if problem != "" or (&"hum" in _playing(sounds)) != expect_hum:
				return "After a load at %s: '%s', %s." % [state, problem, _playing(sounds)]
			tell.call(off if expect_hum else on)
			_step(sounds, 3.0)
			var open: bool = SaveGame.farm_open
			FarmCommands.guest = true
			problem = FarmSync.join(sent)
			FarmCommands.guest = false
			SaveGame.farm_open = open
			_put(farm, PuckerLook.HEADWALL_AT)
			_step(sounds, 3.0)
			if problem != "" or (&"hum" in _playing(sounds)) != expect_hum:
				return "After a join at %s: '%s', %s." % [state, problem, _playing(sounds)]
		return "")


# --- The one-shots ------------------------------------------------------------------

func test_the_whistle_greets_only_a_lake_that_heals_nearby() -> String:
	return await _on_farm(6, func(farm: Node, sounds: PuckerSounds) -> String:
		var acts: Dictionary[String, Array] = {
			"healing nearby": [6, PuckerLook.HUT_AT, [&"whistle"], _reach.bind(7)],
			"the same stage told again": [7, PuckerLook.HUT_AT, [], _reach.bind(7)],
			"healing far away": [6, Vector2.ZERO, [], _reach.bind(7)],
			"walking up later": [7, Vector2.ZERO, [], _put.bind(farm, PuckerLook.HUT_AT)],
			"the stage before": [5, PuckerLook.HUT_AT, [], _reach.bind(6)],
		}
		for act: String in acts:
			var row: Array = acts[act]
			_put(farm, row[1])
			_reach(row[0])
			var heard: Array[StringName] = _hear(sounds, row[3])
			if heard != Array(row[2], TYPE_STRING_NAME, &"", null):
				return "%s was heard as %s" % [act, heard]
		return "")


func test_guest_hears_one_whistle_for_a_whole_farm_update() -> String:
	return await _on_farm(6, func(farm: Node, sounds: PuckerSounds) -> String:
		_put(farm, PuckerLook.HUT_AT)
		_set_stage(7)
		var bytes: PackedByteArray = FarmSync.capture()
		_set_stage(6)
		FarmCommands.guest = true
		for first: bool in [true, false]:
			var problem: String = FarmSync.update(bytes)
			if problem != "" or GameState.pucker_stage != "q7" or sounds._wanted.has(&"whistle") != first:
				return "Whole farm update (first = %s) asked for %s: %s." % [first, sounds._wanted, problem]
			# Pass the cooldown before the duplicate, so it cannot hide a second whistle.
			_step(sounds, 6.0)
			if _heard != [&"whistle"]:
				return "The guest heard %s." % [_heard]
		return "")


func test_pause_and_the_dome_during_the_whistle() -> String:
	var blocked: bool = RoverController.input_blocked
	var problem: String = await _on_farm(6, func(farm: Node, sounds: PuckerSounds) -> String:
		_put(farm, PuckerLook.HUT_AT)
		_step(sounds, 1.0)
		_reach(7)
		sounds._process(0.01)
		var voice: AudioStreamPlayer = sounds._voices[0]
		if _heard != [&"whistle"] or not voice.playing:
			return "No live whistle to pause."
		var tree := farm.get_tree()
		var paused: bool = tree.paused
		tree.paused = true
		var held: bool = voice.stream_paused
		tree.paused = paused
		sounds._process(0.01)
		if not held or _heard != [&"whistle"] or not voice.playing:
			return "Pausing lost or restarted the whistle."
		# Leave the farm while it is playing. Inspect its players before freeing the old scene.
		_root().remove_child(farm)
		var dome: Node = (load(SceneSwitcher.DOME_SCENE) as PackedScene).instantiate()
		_root().add_child(dome)
		var left: bool = not _playing(sounds).is_empty() or sounds._voices.any(func(player: AudioStreamPlayer) -> bool: return player.playing)
		farm.free()
		dome.free()
		if left:
			return "A lake sound kept playing in the dome."
		var world: ClaimWorld = ClaimWorld.new()
		var back: Node = await world._open_farm()
		if not is_instance_valid(back) or not back.is_inside_tree():
			return "The return to the farm failed."
		_put(back, PuckerLook.HUT_AT)
		var fresh: PuckerSounds = back._rover.get_parent().get_node("PuckerSounds")
		fresh.played.connect(func(sound: StringName) -> void: _heard.append(sound))
		_step(fresh, 6.0)
		world._end_farm(back)
		return "" if _heard == [&"whistle"] else "Returning restarted the whistle: %s." % [_heard])
	RoverController.input_blocked = blocked
	return problem


func test_a_load_and_the_first_sync_are_silent() -> String:
	return await _on_farm(6, func(farm: Node, sounds: PuckerSounds) -> String:
		_set_stage(7)
		var saved: PackedByteArray = SaveGame.to_bytes(SaveGame.snapshot())
		var sent: PackedByteArray = FarmSync.capture()
		var problems: Array[String] = []
		_put(farm, PuckerLook.HUT_AT)
		_reach(6)
		var heard: Array[StringName] = _hear(sounds, func() -> void:
			var loaded: Dictionary = SaveGame.from_bytes(saved, "Test")
			problems.append(loaded["problem"] if loaded.has("problem") else SaveGame.restore(loaded["data"]))
			_put(farm, PuckerLook.HUT_AT))
		if problems != [""] or GameState.pucker_stage != "q7":
			return "The load did not work: %s" % [problems]
		if not heard.is_empty():
			return "A load was heard as %s" % [heard]
		_reach(6)
		var open: bool = SaveGame.farm_open
		FarmCommands.guest = true
		heard = _hear(sounds, func() -> void:
			problems.append(FarmSync.join(sent))
			_put(farm, PuckerLook.HUT_AT))
		FarmCommands.guest = false
		SaveGame.farm_open = open
		if problems != ["", ""] or GameState.pucker_stage != "q7":
			return "The first sync did not work: %s" % [problems]
		if not heard.is_empty():
			return "The first sync was heard as %s" % [heard]
		# The lake's own signal may come long after the farm: what was there is still not news.
		_reach(6)
		_step(sounds, 1.0)
		_set_stage(7)
		sounds._laugh_in_s = 0.1
		sounds._hush()
		if sounds._laugh_in_s < PuckerSounds.LAUGH_EVERY_S.x:
			return "A load should start the wait for the next laugh over."
		heard = _hear(sounds, func() -> void: GameState.pucker_changed.emit())
		if not heard.is_empty():
			return "A healed lake that was loaded was heard as %s" % [heard]
		var fresh: PuckerSounds = PuckerSounds.build(farm._rover)
		fresh.played.connect(func(sound: StringName) -> void: _heard.append(sound))
		farm._rover.get_parent().add_child(fresh)
		heard = _hear(fresh, func() -> void: GameState.pucker_changed.emit())
		fresh.free()
		return "" if heard.is_empty() else "Opening the farm by a healed lake was heard as %s" % [heard])


func test_people_laugh_now_and_then_by_the_healed_lake_only() -> String:
	return await _on_farm(7, func(farm: Node, sounds: PuckerSounds) -> String:
		seed(492)
		var next: int = randi()
		seed(492)
		var problem: String = ""
		for case: Array in [[7, PuckerLook.HUT_AT, true], [6, PuckerLook.HUT_AT, false], [7, Vector2.ZERO, false]]:
			_put(farm, case[1])
			_reach(case[0])
			_step(sounds, 6.0)  # past the whistle
			_heard.clear()
			var last_s: float = -INF
			var laughs: int = 0
			for i: int in 6000:  # 300 s
				sounds._process(0.05)
				if _heard.is_empty():
					continue
				if _heard != [&"laugh"]:
					problem = "Something else was heard: %s" % [_heard]
				if i * 0.05 - last_s < PuckerSounds.LAUGH_EVERY_S.x - 0.2:
					problem = "Two laughs came %.1f s apart" % (i * 0.05 - last_s)
				last_s = i * 0.05
				laughs += 1
				_heard.clear()
			if (laughs >= 4) != case[2] or (laughs > 0) != case[2]:
				problem = "At stage %d and %s people laughed %d times in 300 s" % [case[0], case[1], laughs]
			if problem != "":
				break
		var same: bool = randi() == next
		randomize()
		if problem != "":
			return problem
		if PuckerSounds.LAUGH_EVERY_S.x < 25.0:
			return "People laugh too often."
		return "" if same else "The laughter used the game's random numbers.")


func test_the_farms_own_sounds_are_not_played_twice() -> String:
	return await _on_farm(7, func(farm: Node, sounds: PuckerSounds) -> String:
		_put(farm, PuckerLook.HUT_AT)
		var acts: Dictionary[String, Callable] = {
			"the phone": func() -> void: GameState.post_phone("Test line."),
			"a spool": func() -> void:
				GameState.optical_silk_spools += 1
				GameState.silk_changed.emit(GameState.optical_silk_spools),
			"a stamp": func() -> void: GameState.calibration_recorded.emit({ "performed_by": GameState.local_player_id }),
		}
		for act: String in acts:
			sounds._hush()  # starts the wait for the next laugh over
			var heard: Array[StringName] = _hear(sounds, acts[act])
			if not heard.is_empty():
				return "%s was heard by the lake as %s" % [act, heard]
		for changed: Signal in [GameState.phone_message, GameState.silk_changed, GameState.calibration_recorded]:
			for link: Dictionary in changed.get_connections():
				if (link["callable"] as Callable).get_object() == sounds:
					return "The lake's sounds listen to %s, as the farm's do." % changed.get_name()
		return "")


# --- The slider, the save and leaving -------------------------------------------------

func test_sounds_are_on_the_slider_and_add_nothing_to_the_save() -> String:
	var path: String = GameSettings.path
	var db: float = AudioServer.get_bus_volume_db(0)
	var mute: bool = AudioServer.is_bus_mute(0)
	GameSettings.path = SETTINGS_PATH
	GameSettings.reset()
	var problem: String = await _on_farm(7, func(farm: Node, sounds: PuckerSounds) -> String:
		var before: Dictionary = GameState.farm_to_dict()
		var players: Array[Node] = sounds.find_children("*", "AudioStreamPlayer", true, false)
		if players.size() != SceneSounds.VOICES + PuckerSounds.LOOPS.size():
			return "Expected a fixed pool of players, got %d" % players.size()
		for volume: float in [1.0, 0.3, 0.0]:
			GameSettings.set_sound_volume(volume)
			for player: AudioStreamPlayer in players:
				var bus: int = AudioServer.get_bus_index(player.bus)
				var loud: float = 0.0 if AudioServer.is_bus_mute(bus) else AudioServer.get_bus_volume_linear(bus)
				if player.bus != &"Master" or not is_equal_approx(loud, volume):
					return "%s plays at %s with the slider at %s" % [player.name, loud, volume]
		_put(farm, PuckerLook.HUT_AT)
		for sound: StringName in PuckerSounds.SOUNDS:
			sounds.ask(sound)
		_step(sounds, 1.0)
		if _playing(sounds).is_empty() or _heard.size() != PuckerSounds.SOUNDS.size():
			return "Nothing played: %s, %s" % [_playing(sounds), _heard]
		return "" if GameState.farm_to_dict() == before else "Playing sounds changed the farm.")
	DirAccess.remove_absolute(SETTINGS_PATH)
	GameSettings.path = path
	GameSettings.reset()
	AudioServer.set_bus_volume_db(0, db)
	AudioServer.set_bus_mute(0, mute)
	return problem


func test_two_farms_leave_no_player_behind() -> String:
	var before: int = _root().find_children("*", "AudioStreamPlayer", true, false).size()
	for visit: int in 2:
		var problem: String = await _on_farm(7, func(farm: Node, sounds: PuckerSounds) -> String:
			var here: int = _root().find_children("*", "PuckerSounds", true, false).size()
			if here != 1:
				return "Visit %d has %d sets of the lake's sounds." % [visit, here]
			_put(farm, PuckerLook.HUT_AT)
			_step(sounds, 2.0)
			if _playing(sounds).is_empty():
				return "The lake should be heard on visit %d." % visit
			var parent: Node = sounds.get_parent()
			parent.remove_child(sounds)
			var going: Array[StringName] = _playing(sounds)
			parent.add_child(sounds)
			return "" if going.is_empty() else "After leaving, %s went on." % [going])
		if problem != "":
			return problem
	var after: int = _root().find_children("*", "AudioStreamPlayer", true, false).size()
	return "" if after == before else "Two farms left %d players, from %d." % [after, before]


# --- The files ----------------------------------------------------------------------

func test_every_wav_is_mono_under_the_peak_and_as_long_as_it_should_be() -> String:
	for sound: StringName in LOOP_S.keys() + ONE_SHOT_S.keys():
		var path: String = "res://assets/sounds/pucker_%s.wav" % sound
		var looped: bool = LOOP_S.has(sound)
		var made: AudioStreamWAV = load(path) as AudioStreamWAV
		if made == null or made.stereo or made.mix_rate != 32000:
			return "%s should load as mono at 32 kHz" % path
		if (made.loop_mode == AudioStreamWAV.LOOP_FORWARD) != looped:
			return "%s has loop mode %d" % [path, made.loop_mode]
		if absf(made.get_length() - (LOOP_S[sound] if looped else ONE_SHOT_S[sound])) > 0.01:
			return "%s lasts %.2f s" % [path, made.get_length()]
		var used: AudioStream = PuckerSounds.LOOPS[sound][0] if looped else PuckerSounds.SOUNDS[sound][0]
		if used.resource_path != path:
			return "%s plays %s" % [sound, used.resource_path]
		var raw: AudioStreamWAV = AudioStreamWAV.load_from_file(path)
		if raw == null or raw.format != AudioStreamWAV.FORMAT_16_BITS or raw.stereo:
			return "%s should be a mono 16-bit file" % path
		var peak: int = 0
		for i: int in range(0, raw.data.size() - 1, 2):
			peak = maxi(peak, absi(raw.data.decode_s16(i)))
		if peak / 32768.0 > PEAK_LIMIT or peak / 32768.0 < 0.5:
			return "%s peaks at %.3f" % [path, peak / 32768.0]
	return ""


func test_a_loop_has_no_click_where_it_starts_again() -> String:
	for sound: StringName in LOOP_S:
		var data: PackedByteArray = AudioStreamWAV.load_from_file("res://assets/sounds/pucker_%s.wav" % sound).data
		var count: int = data.size() / 2
		var sum: float = 0.0
		for i: int in range(1, count):
			sum += float(data.decode_s16(i * 2) - data.decode_s16(i * 2 - 2)) ** 2
		var usual: float = sqrt(sum / (count - 1))
		var seam: int = absi(data.decode_s16(0) - data.decode_s16(count * 2 - 2))
		if seam > 3.5 * usual:
			return "%s jumps by %d at its seam, and by %.0f from one sample to the next." % [sound, seam, usual]
	return ""
