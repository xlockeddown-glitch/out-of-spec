extends RefCounted
## The farm's sounds, on the real farm scene: each signal is heard once, a burst once per
## gap, and a load, a sync or a friend's work not at all. Frames are stepped by hand, so no
## test waits for a sound to end or needs a sound card.

const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const ONE_SHOTS: Array[String] = ["drill", "till", "dig", "no", "phone", "spool", "stamp", "start", "stop", "boop", "fetch_throw", "fetch_pick", "fetch_catch"]
const LOOPS: Array[String] = ["motor", "river", "drips"]
## The generator's PEAK, and room for rounding.
const PEAK_LIMIT: float = 0.71

var _heard: Array[StringName] = []


## Opens the farm past its first hush, runs `check(farm, sounds)`, and puts everything back.
func _on_farm(check: Callable) -> String:
	var world: ClaimWorld = ClaimWorld.new()
	var saved: Dictionary = world._saved()
	var waits: bool = GameClock.morning_waits
	var farm: Node = await world._open_farm()
	var sounds: FarmSounds = farm._rover.get_parent().get_node_or_null("FarmSounds")
	var problem: Variant = "The farm has no FarmSounds."
	if sounds != null:
		sounds.played.connect(func(sound: StringName) -> void: _heard.append(sound))
		_step(sounds, 10.0)
		_heard.clear()
		problem = check.call(farm, sounds)
	world._end_farm(farm)
	world._put_back(saved)
	GameClock.morning_waits = waits
	return problem if problem is String else "The check did not finish."


func _step(sounds: FarmSounds, seconds: float) -> void:
	for i: int in roundi(seconds / 0.05):
		sounds._process(0.05)


## What is heard after `act`, over the next frames.
func _hear(sounds: FarmSounds, act: Callable) -> Array[StringName]:
	_step(sounds, 5.0)
	_heard.clear()
	act.call()
	_step(sounds, 1.0)
	return _heard.duplicate()


## Puts the rover with a cell it may dig in front of it. Vector2i.MAX if the farm has none.
func _park_at_soft_ground(rover: RoverController) -> Vector2i:
	for x: int in range(20, 60):
		for z: int in range(20, 60):
			if GameState.dig_problem(Vector2i(x, z)) == "":
				rover.global_transform = Transform3D(Basis.IDENTITY, Vector3(x + 0.5, 0.0, z + 0.5) * Terrain.CELL_M + Vector3.BACK * rover.dig_reach_m)
				return Vector2i(x, z)
	return Vector2i.MAX


func _dig_by(at: Vector3, steps: int) -> void:
	var cell: Vector2i = Terrain.cell_at(Vector2(at.x, at.z))
	GameState.dug[cell] = GameState.dug.get(cell, 0) + steps
	GameState.terrain_changed.emit()


func test_each_signal_is_heard_once() -> String:
	return await _on_farm(func(farm: Node, sounds: FarmSounds) -> String:
		var rover: RoverController = farm._rover
		var acts: Dictionary[String, Array] = {
			"ore": [&"drill", func() -> void: rover.ore_mined.emit(&"FissureA")],
			"boulder": [&"drill", func() -> void: rover.boulder_hit.emit(1)],
			"till": [&"till", func() -> void: rover.soil_tilled.emit(Vector3i.ZERO)],
			"no till": [&"no", func() -> void: rover.till_rejected.emit("No.")],
			"no dig": [&"no", func() -> void: rover.dig_rejected.emit("No.")],
			"no fill": [&"no", func() -> void: rover.fill_rejected.emit("No.")],
			"no fuel": [&"no", func() -> void: rover.fuel_refused.emit("No.")],
			"phone": [&"phone", func() -> void: GameState.post_phone("Test line.")],
			"spool": [&"spool", func() -> void:
				GameState.optical_silk_spools += 1
				GameState.silk_changed.emit(GameState.optical_silk_spools)],
			"dig": [&"dig", func() -> void: _dig_by(rover.global_position, 1)],
			"fill": [&"dig", func() -> void: _dig_by(rover.global_position, -1)],
			"stamp": [&"stamp", func() -> void: GameState.calibration_recorded.emit({ "performed_by": GameState.local_player_id })],
		}
		for act: String in acts:
			var heard: Array[StringName] = _hear(sounds, acts[act][1])
			if heard != [acts[act][0]]:
				return "%s should be heard once as %s, got %s" % [act, acts[act][0], heard]
		return "")


func test_a_burst_is_heard_once_per_gap() -> String:
	return await _on_farm(func(_farm: Node, sounds: FarmSounds) -> String:
		for sound: StringName in FarmSounds.SOUNDS:
			var gap: float = FarmSounds.SOUNDS[sound][2]
			_step(sounds, 5.0)
			_heard.clear()
			for i: int in 10:
				sounds.ask(sound)
			sounds._process(0.01)
			for i: int in 10:  # and spread over the gap
				sounds.ask(sound)
				sounds._process(gap / 12.0)
			if _heard != [sound]:
				return "A burst of %s was heard as %s" % [sound, _heard]
			sounds._process(gap)
			sounds.ask(sound)
			sounds._process(0.01)
			if _heard != [sound, sound]:
				return "%s was not heard again after its gap: %s" % [sound, _heard]
		return "")


func test_a_real_dig_in_front_of_the_rover_is_heard() -> String:
	return await _on_farm(func(farm: Node, sounds: FarmSounds) -> String:
		var rover: RoverController = farm._rover
		var cell: Vector2i = _park_at_soft_ground(rover)
		if rover.dig_cell() != cell:
			return "The test found no ground to dig: %s" % cell
		var heard: Array[StringName] = _hear(sounds, func() -> void: GameState.dig(Vector3i(cell.x, 0, cell.y)))
		if not &"dig" in heard:
			return "GameState.dig() in front of the rover was not heard: %s (%s)" % [heard, GameState.dig_problem(cell)]
		return "")


func test_other_peoples_work_and_spent_silk_are_silent() -> String:
	return await _on_farm(func(farm: Node, sounds: FarmSounds) -> String:
		var acts: Dictionary[String, Callable] = {
			"a far dig": func() -> void: _dig_by(farm._rover.global_position + Vector3(30.0, 0.0, 0.0), 1),
			"terrain that did not change": func() -> void: GameState.terrain_changed.emit(),
			"a friend's calibration": func() -> void: GameState.calibration_recorded.emit({ "performed_by": "player_2" }),
			"a robot's calibration": func() -> void: GameState.calibration_recorded.emit({ "performed_by": "TR-1" }),
			"silk that stayed": func() -> void: GameState.silk_changed.emit(GameState.optical_silk_spools),
			"silk that was spent": func() -> void:
				GameState.optical_silk_spools -= 1
				GameState.silk_changed.emit(GameState.optical_silk_spools),
			"a steady uplink and panels redrawn": func() -> void:
				farm._rover.broadcast_state()
				GameState.quests_changed.emit()
				GameState.jobs_changed.emit()
				GameState.credits_changed.emit(GameState.credits),
		}
		GameState.optical_silk_spools = 3
		GameState.silk_changed.emit(3)
		for act: String in acts:
			var heard: Array[StringName] = _hear(sounds, acts[act])
			if not heard.is_empty():
				return "%s was heard as %s" % [act, heard]
		return "")


## The stamp says that a calibration was done, never how it went.
func test_the_stamp_is_the_same_for_every_result() -> String:
	return await _on_farm(func(_farm: Node, sounds: FarmSounds) -> String:
		for result: String in [CalUncertainty.PASS, CalUncertainty.FAIL]:
			for traceable: bool in [true, false]:
				var heard: Array[StringName] = _hear(sounds, func() -> void:
					GameState.calibration_recorded.emit({ "performed_by": GameState.local_player_id, "result": result, "traceable": traceable }))
				if heard != [&"stamp"]:
					return "%s, traceable %s, was heard as %s" % [result, traceable, heard]
		return "")


func test_a_load_and_the_first_sync_are_silent() -> String:
	return await _on_farm(func(farm: Node, sounds: FarmSounds) -> String:
		var cell: Vector2i = _park_at_soft_ground(farm._rover)
		var bytes: Array[PackedByteArray] = []
		# Two farms, each with one more spool: one with a hole by the rover, one without. Then this one again.
		var here: PackedByteArray = SaveGame.to_bytes(SaveGame.snapshot())
		for steps: int in [1, 0]:
			GameState._add_spool(&"curlyhair")
			GameState.dug[cell] = steps
			if steps == 0:
				GameState.dug.erase(cell)
			bytes.append(FarmSync.capture())
		var got: Dictionary = SaveGame.from_bytes(here, "Test")
		if got.has("problem"):
			return "The test's own farm did not read back: %s" % got["problem"]
		GameState.farm_from_dict(got["data"]["farm"])
		var problems: Array[String] = []
		var heard: Array[StringName] = _hear(sounds, func() -> void:
			GameState.post_phone("A line from inside the load.")
			var loaded: Dictionary = SaveGame.from_bytes(bytes[0], "Test")
			problems.append(loaded["problem"] if loaded.has("problem") else SaveGame.restore(loaded["data"]))
			_park_at_soft_ground(farm._rover))
		if problems != [""] or GameState.dug.get(cell, 0) != 1:
			return "The load did not work: %s" % [problems]
		if not heard.is_empty():
			return "A load was heard as %s" % [heard]
		var open: bool = SaveGame.farm_open
		FarmCommands.guest = true
		heard = _hear(sounds, func() -> void:
			problems.append(FarmSync.join(bytes[1]))
			_park_at_soft_ground(farm._rover))
		FarmCommands.guest = false
		SaveGame.farm_open = open
		if problems != ["", ""] or GameState.dug.has(cell):
			return "The first sync did not work: %s" % [problems]
		if not heard.is_empty():
			return "The first sync was heard as %s" % [heard]
		heard = _hear(sounds, func() -> void: _dig_by(farm._rover.global_position, 1))
		return "" if heard == [&"dig"] else "A dig after the sync was heard as %s" % [heard])


func test_opening_the_farm_is_silent() -> String:
	return await _on_farm(func(farm: Node, _sounds: FarmSounds) -> String:
		var fresh: FarmSounds = FarmSounds.build(farm._rover)
		fresh.played.connect(func(sound: StringName) -> void: _heard.append(sound))
		farm._rover.get_parent().add_child(fresh)
		_heard.clear()
		farm._rover.fuel_refused.emit("Empty on arrival.")
		GameState.post_phone("Morning lines.")
		fresh._process(2.0)  # one long first frame
		var early: Array[StringName] = _heard.duplicate()
		fresh.free()
		return "" if early.is_empty() else "Opening the farm was heard as %s" % [early])


func test_the_motor_follows_the_speed_and_a_friends_rover_is_quieter() -> String:
	var last: Vector2 = Vector2.ZERO
	for speed: float in [0.5, 3.0, 7.5]:
		var now := Vector2(FarmSounds.motor_loudness(speed, 0.0, true), FarmSounds.motor_pitch(speed))
		if now.x <= last.x or now.y <= last.y:
			return "The motor should be louder and higher at %s m/s: %s after %s" % [speed, now, last]
		last = now
	if FarmSounds.motor_loudness(0.0, 0.0, true) != 0.0 or FarmSounds.motor_loudness(5.0, FarmSounds.MOTOR_FAR_M, true) != 0.0:
		return "A parked rover and one out of earshot should be silent."
	if FarmSounds.motor_loudness(5.0, 0.0, false) >= FarmSounds.motor_loudness(5.0, 0.0, true):
		return "A friend's rover should be quieter than one's own."
	return await _on_farm(func(farm: Node, sounds: FarmSounds) -> String:
		if sounds._motor.playing:
			return "The motor runs with the rover parked."
		farm._rover._speed_mps = 6.0
		_step(sounds, 1.0)
		if not sounds._motor.playing or sounds._motor.volume_linear <= 0.0 or not is_equal_approx(sounds._motor.pitch_scale, FarmSounds.motor_pitch(6.0)):
			return "Driving should run the motor at its speed's pitch: %s" % sounds._motor.pitch_scale
		farm._rover._speed_mps = 0.0
		_step(sounds, 1.0)
		return "" if not sounds._motor.playing else "The motor should stop with the rover.")


func test_the_river_fades_with_distance_and_is_quiet_by_the_lake() -> String:
	var ford := Vector2(-56.5, -9.0)
	if WestRiver.shore_m(ford) >= 0.0:
		return "The test's ford is not in the river."
	if FarmSounds.river_loudness(ford) != 1.0 or FarmSounds.river_loudness(Vector2.ZERO) != 0.0:
		return "The river should be full at the ford and silent at the plot."
	var last: float = 1.0
	for step: int in 20:
		var now: float = FarmSounds.river_loudness(ford + Vector2.RIGHT * step)
		if now > last:
			return "The river got louder %d m from the ford" % step
		last = now
	var lake: float = FarmSounds.river_loudness(Vector2(-70.5, 66.0))
	if lake <= 0.0 or lake >= 1.0:
		return "The lake should be quieter than the river: %s" % lake
	return await _on_farm(func(farm: Node, sounds: FarmSounds) -> String:
		if sounds._river.playing:
			return "The river plays at the farm's start."
		farm._rover.global_position = Vector3(ford.x, 0.0, ford.y)
		_step(sounds, 1.0)
		return "" if sounds._river.playing else "The river is silent at the ford.")


func test_leaving_the_farm_stops_every_sound() -> String:
	return await _on_farm(func(farm: Node, sounds: FarmSounds) -> String:
		farm._rover._speed_mps = 6.0
		farm._rover.global_position = Vector3(-56.5, 0.0, -9.0)
		_step(sounds, 1.0)
		sounds.ask(&"phone")
		sounds._process(0.05)
		var players: Array[Node] = sounds.find_children("*", "AudioStreamPlayer", true, false)
		if players.size() != FarmSounds.VOICES + 5 or not sounds.has_node("Wheels") or not sounds.has_node("ScooterHum"):
			return "Expected a fixed pool of players, got %d" % players.size()
		var going: int = players.filter(func(player: AudioStreamPlayer) -> bool: return player.playing).size()
		if going < 4 or not sounds._roll.playing:
			return "The motor, the tyres, the river and the phone should play first, got %d" % going
		var parent: Node = sounds.get_parent()
		parent.remove_child(sounds)
		going = players.filter(func(player: AudioStreamPlayer) -> bool: return player.playing).size()
		parent.add_child(sounds)
		return "" if going == 0 else "%d sounds went on after leaving" % going)


func test_sounds_add_nothing_to_the_save() -> String:
	return await _on_farm(func(farm: Node, sounds: FarmSounds) -> String:
		var before: Dictionary = GameState.farm_to_dict()
		farm._rover._speed_mps = 6.0
		for sound: StringName in FarmSounds.SOUNDS:
			sounds.ask(sound)
		_step(sounds, 1.0)
		return "" if GameState.farm_to_dict() == before else "Playing sounds changed the farm.")


func test_every_wav_loads_is_mono_and_keeps_under_the_peak() -> String:
	for sound: String in ONE_SHOTS + LOOPS:
		var path: String = "res://assets/sounds/farm_%s.wav" % sound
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
	for sound: StringName in FarmSounds.SOUNDS:
		if not str(sound) in ONE_SHOTS or FarmSounds.SOUNDS[sound][1] > 0.0:
			return "%s is not a tested one-shot, or is played louder than its file" % sound
	return ""
