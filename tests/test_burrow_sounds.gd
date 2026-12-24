extends RefCounted
## Slice 516a: Burrow End's five sounds, in the real scene. Frames are stepped by hand, as in
## test_place_sounds.gd, so no test waits for a sound to end or needs a sound card.

const PlaceTest = preload("res://tests/test_place_sounds.gd")
const SoilTest = preload("res://tests/test_burrow_soil.gd")
const CURLY: String = "curlyhair"
const OTHER: String = "mexican_redknee"
const FILES: Array[StringName] = [&"room", &"stove", &"trowel", &"feet", &"chair"]
const FRAME_S: float = 0.05

var _heard: Array[StringName] = []
var _when: Array[float] = []


# --- Setup -------------------------------------------------------------------------

## Opens Burrow End on day 21 at noon with the book at `stage`, past the first hush, and runs
## `body(scene, sounds)`. Everything is put back after.
func _in_the_house(stage: String, body: Callable) -> String:
	var walkers: Dictionary = CoopWalkers.in_area.duplicate(true)
	var waits: bool = GameClock.morning_waits
	GameClock.morning_waits = false
	var result: String = PlaceTest.new()._in(WalkAreaScene.SCENE_PATH, func(scene: Node, place: PlaceSounds) -> String:
		GameState.set_world_seed(516)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(21, 12.0)
		GameState.burrow_end_state = SoilTest.new()._book(stage)
		var sounds := place.get_node_or_null(^"BurrowSounds") as BurrowSounds
		if sounds == null:
			return "Burrow End has no sounds of its own."
		_listen_to(sounds)
		sounds._hush()
		_step(sounds, 2.0)
		_forget()
		var out: Variant = body.call(scene, sounds)
		return out if out is String else "The test stopped early.", BurrowEnd.ID)
	CoopWalkers.in_area = walkers
	GameClock.morning_waits = waits
	return result


func _listen_to(sounds: BurrowSounds) -> void:
	sounds.played.connect(func(sound: StringName) -> void:
		_heard.append(sound)
		_when.append(sounds._clock_s))


func _forget() -> void:
	_heard.clear()
	_when.clear()


func _step(sounds: BurrowSounds, seconds: float) -> void:
	for i: int in roundi(seconds / FRAME_S):
		sounds._process(FRAME_S)


## What is heard in the second after `act`, a good while after anything before it.
func _hear(sounds: BurrowSounds, act: Callable) -> Array[StringName]:
	_step(sounds, 5.0)
	_forget()
	act.call()
	_step(sounds, 1.0)
	return _heard.duplicate()


## A second set of sounds in the open scene: somebody who comes in now.
func _come_in(scene: Node) -> BurrowSounds:
	var sounds: BurrowSounds = BurrowSounds.build(scene as WalkAreaScene)
	_forget()
	_listen_to(sounds)
	scene.add_child(sounds)
	return sounds


## The stream and the loudness of what played last.
func _last(sounds: BurrowSounds) -> Array:
	var voice: AudioStreamPlayer = sounds._voices[posmod(sounds._voice - 1, SceneSounds.VOICES)]
	return [voice.stream, voice.volume_db]


## A bed or a lead as the farm's news brings it, whoever did it.
func _news(part: String, key: Variant, value: Dictionary) -> void:
	GameState.burrow_end_state[part][key] = value
	GameState.burrow_end_changed.emit()


func _stand_by_the_stove(scene: Node, away_m: float) -> void:
	var stove := scene.find_child("BurrowEndRoom", true, false).get_node(^"Stove") as Node3D
	var walker: Node3D = (scene as WalkAreaScene).walker
	walker.global_position = Vector3(stove.global_position.x + away_m, 0.0, stove.global_position.z)


func _row(sound: StringName) -> Array:
	return BurrowSounds.LOOPS[sound] if BurrowSounds.LOOPS.has(sound) else BurrowSounds.SOUNDS[sound]


# --- The files ---------------------------------------------------------------------

func test_the_five_files_are_soft_and_the_loops_have_no_click() -> String:
	if BurrowSounds.LOOPS.size() + BurrowSounds.SOUNDS.size() != FILES.size():
		return "Burrow End has five sounds."
	var place := PlaceTest.new()
	var dome: float = place._rms_db("res://assets/sounds/dome_air.wav") + DomeSounds.AIR_DB
	var loud: Dictionary[StringName, float] = {}
	for sound: StringName in FILES:
		var path: String = "res://assets/sounds/burrow_%s.wav" % sound
		var looped: bool = BurrowSounds.LOOPS.has(sound)
		var made: AudioStreamWAV = _row(sound)[0] as AudioStreamWAV
		if made == null or made.resource_path != path or made.stereo or made.mix_rate != 32000:
			return "%s should load as mono at 32 kHz." % path
		if (made.loop_mode == AudioStreamWAV.LOOP_FORWARD) != looped:
			return "%s has loop mode %d: set it in the import." % [path, made.loop_mode]
		var raw: AudioStreamWAV = AudioStreamWAV.load_from_file(path)
		if raw.format != AudioStreamWAV.FORMAT_16_BITS:
			return "%s should have 16 bits." % path
		var data: PackedByteArray = raw.data
		var count: int = data.size() / 2
		var peak: int = 0
		var sum: float = 0.0
		for i: int in count:
			peak = maxi(peak, absi(data.decode_s16(i * 2)))
			if i > 0:
				sum += float(data.decode_s16(i * 2) - data.decode_s16(i * 2 - 2)) ** 2
		if peak / 32768.0 < 0.5 or peak / 32768.0 > PlaceTest.PEAK_LIMIT:
			return "%s peaks at %.3f." % [path, peak / 32768.0]
		var usual: float = sqrt(sum / (count - 1))
		var seam: int = absi(data.decode_s16(0) - data.decode_s16(count * 2 - 2))
		if looped and seam > 3.5 * usual:
			return "%s jumps by %d at its seam, and by %.0f from one sample to the next." % [sound, seam, usual]
		loud[sound] = place._rms_db(path) + _row(sound)[1]
		if loud[sound] >= dome - 1.0:
			return "%s comes out at %.1f dB, and the dome's air at %.1f dB." % [sound, loud[sound], dome]
	if loud[&"feet"] >= loud[&"trowel"]:
		return "The feet are the quietest: %s." % loud
	return ""


# --- The room ----------------------------------------------------------------------

func test_burrow_end_has_its_two_loops_and_no_other_place_has_them() -> String:
	for area: String in WalkArea.ids():
		if area.begins_with("test"):
			continue  # test_walk_area.gd leaves its own area in the list
		var problem: String = PlaceTest.new()._in(WalkAreaScene.SCENE_PATH, func(scene: Node, _place: PlaceSounds) -> String:
			var found: Array[Node] = scene.find_children("*", "BurrowSounds", true, false)
			if area != BurrowEnd.ID:
				return "" if found.is_empty() else "%s sounds like Burrow End." % area
			if found.size() != 1 or found[0].name != &"BurrowSounds" or not found[0].get_parent() is PlaceSounds:
				return "PlaceSounds adds one BurrowSounds, not %s." % [found]
			_stand_by_the_stove(scene, 0.0)
			_step(found[0] as BurrowSounds, 2.0)
			var got: Array[AudioStream] = PlaceTest.new()._backgrounds(scene)
			var want: Array[AudioStream] = [BurrowSounds.LOOPS[&"room"][0], BurrowSounds.LOOPS[&"stove"][0]]
			return "" if got == want else "By the stove one hears %s." % [got], area)
		if problem != "":
			return problem
	return ""


func test_the_stove_is_heard_near_it_and_the_room_everywhere() -> String:
	return _in_the_house("beds", func(scene: Node, sounds: BurrowSounds) -> String:
		var last: float = INF
		for away: float in [0.0, 1.4, 3.0, 5.0, 7.5, 8.1, 20.0]:
			_stand_by_the_stove(scene, away)
			_step(sounds, 2.0)
			var stove: AudioStreamPlayer = sounds._players[&"stove"]
			var room: AudioStreamPlayer = sounds._players[&"room"]
			var full: float = db_to_linear(BurrowSounds.LOOPS[&"stove"][1])
			if not room.playing or not is_equal_approx(room.volume_linear, db_to_linear(BurrowSounds.LOOPS[&"room"][1])):
				return "The room sounds the same everywhere, not %.4f at %.1f m." % [room.volume_linear, away]
			if stove.playing != (away < 8.0):
				return "At %.1f m the stove %s." % [away, "plays" if stove.playing else "is silent"]
			if away <= 1.5 and not is_equal_approx(stove.volume_linear, full):
				return "At %.1f m the stove should be full, not %.4f." % [away, stove.volume_linear]
			if away > 1.5 and away < 8.0 and (stove.volume_linear >= last or stove.volume_linear <= 0.0):
				return "Farther off it should be softer: %.4f at %.1f m." % [stove.volume_linear, away]
			last = stove.volume_linear
		if BurrowSounds.share(&"stove", 1.5) != 1.0 or BurrowSounds.share(&"stove", 8.0) != 0.0:
			return "Full at 1.5 m, gone at 8 m."
		return "")


# --- The trowel --------------------------------------------------------------------

func test_anybodys_bed_or_lead_is_heard_once() -> String:
	return _in_the_house("probes", func(_scene: Node, sounds: BurrowSounds) -> String:
		var soil := SoilTest.new()
		var acts: Dictionary[String, Array] = {
			"a friend's bed": [[&"trowel"], _news.bind("bays", CURLY, soil._bed(CURLY))],
			"the same news again": [[], func() -> void: GameState.burrow_end_changed.emit()],
			"a lead buried": [[&"trowel"], _news.bind("probes", 1, { "depth": 20, "from": GameClock.elapsed_days })],
			"a lead read": [[&"trowel"], _news.bind("probes", 1, {})],
			"a count": [[], _news.bind("rounds", CURLY, {})],
			"the clock": [[], func() -> void: GameClock.elapsed_days += 0.5],
		}
		for guest: bool in [false, true]:
			FarmCommands.guest = guest
			GameState.burrow_end_state["bays"].clear()
			GameState.burrow_end_changed.emit()
			for act: String in acts:
				var heard: Array[StringName] = _hear(sounds, acts[act][1])
				if heard != Array(acts[act][0], TYPE_STRING_NAME, &"", null):
					return "Guest %s: %s was heard as %s." % [guest, act, heard]
		return "")


func test_entering_loading_and_a_first_snapshot_are_silent() -> String:
	return _in_the_house("beds", func(scene: Node, sounds: BurrowSounds) -> String:
		var full: Dictionary = GameState.burrow_end_state.duplicate(true)
		var saved: PackedByteArray = SaveGame.to_bytes(SaveGame.snapshot())
		var fresh: BurrowSounds = _come_in(scene)
		_step(fresh, 2.0)
		if not _heard.is_empty():
			return "Coming in to six beds was heard as %s." % [_heard]
		fresh.free()
		var problems: Array[String] = []
		GameState.burrow_end_state = SoilTest.new()._book("probes")
		GameState.burrow_end_changed.emit()
		var heard: Array[StringName] = _hear(sounds, func() -> void:
			var loaded: Dictionary = SaveGame.from_bytes(saved, "Test")
			problems.append(loaded["problem"] if loaded.has("problem") else SaveGame.restore(loaded["data"])))
		if problems != [""] or not heard.is_empty() or GameState.burrow_end_state["bays"].size() != 6:
			return "A load was heard as %s (%s)." % [heard, problems]
		# A guest's first snapshot: the farm's signals, then the word that it is all there.
		GameState.burrow_end_state = SoilTest.new()._book("probes")
		GameState.burrow_end_changed.emit()
		heard = _hear(sounds, func() -> void:
			GameState.burrow_end_state = full.duplicate(true)
			GameState.burrow_end_changed.emit()
			GameState.farm_loaded.emit())
		if not heard.is_empty():
			return "A first snapshot was heard as %s." % [heard]
		# And after it the ear is open again.
		heard = _hear(sounds, _news.bind("bays", CURLY, { "depth": 5, "water": 0, "pipe": 20 }))
		return "" if heard == [&"trowel"] else "After a load a bed was heard as %s." % [heard])


func test_a_right_and_a_wrong_bed_sound_the_same() -> String:
	return _in_the_house("probes", func(scene: Node, sounds: BurrowSounds) -> String:
		var at: Vector3 = (scene as WalkAreaScene).area.cell_to_world(BurrowEnd.CELLS["bays"])
		CoopWalkers.in_area["player_1"] = { "area": BurrowEnd.ID, "pose": [at.x, at.y, at.z, 0.0, 0.0] }
		var first: Array = []
		for row: Array in [["shallow", 5, 32, 24], ["damp", 55, 32, 24], ["dry", 30, 0, 24], ["pipe", 30, 32, 18], ["right", 30, 32, 24]]:
			var answers: Array[Dictionary] = []
			var heard: Array[StringName] = _hear(sounds, func() -> void:
				answers.append(GameState.burrow_bed(CURLY, row[1], row[2], row[3])))
			if answers[0]["line"] != BurrowCase.line("bed/" + row[0]):
				return "Setup, %s: %s." % [row[0], answers]
			first = first if not first.is_empty() else _last(sounds)
			if heard != [&"trowel"] or _last(sounds) != first:
				return "A bed that is %s was heard as %s, %s, and not as %s." % [row[0], heard, _last(sounds), first]
		# A refusal digs nothing, so it says nothing.
		var again: Array[StringName] = _hear(sounds, func() -> void: GameState.burrow_bed(CURLY, 5, 0, 20))
		return "" if again.is_empty() else "A refused bed was heard as %s." % [again])


# --- The feet ----------------------------------------------------------------------

func test_feet_are_heard_while_the_room_shows_them_walking() -> String:
	return _in_the_house("beds", func(scene: Node, sounds: BurrowSounds) -> String:
		var room := scene.find_child("BurrowEndRoom", true, false) as BurrowEndRoom
		var from: float = GameClock.elapsed_at_hour(21, 20.0)
		var length: float = BurrowHomes.WALK_H / GameClock.HOURS_PER_DAY
		# One group has long walked, one has not, and the one between them goes at `from`.
		var homes: Dictionary = {
			OTHER: { "count": 2, "day": 1, "walk": 2.5 }, CURLY: { "count": 6, "day": 1, "walk": -1.0 },
			"cobalt_sentinel": { "count": 1, "day": 20, "walk": -1.0 },
		}
		GameState.burrow_end_state["stage"] = "walkout"
		GameState.burrow_end_state["homes"] = homes
		for row: Array in [["before it begins", -1.0, from, false], ["at its start", from, from, true], ["in the middle", from, from + length * 0.5, true],
				["just before its end", from, from + length * 0.99, true], ["at its end", from, from + length, false], ["later", from, from + 1.0, false]]:
			homes[CURLY]["walk"] = row[1]
			GameClock.elapsed_days = row[2]
			var shown: bool = homes.keys().any(func(kind: String) -> bool: return room._walking(kind))
			var heard: Array[StringName] = _hear(sounds, func() -> void: _step(sounds, 4.0))
			if shown != row[3] or BurrowSounds.walking() != shown:
				return "%s the room shows %s and the ear says %s." % [row[0], shown, BurrowSounds.walking()]
			if heard.has(&"feet") != row[3] or heard.any(func(sound: StringName) -> bool: return sound != &"feet"):
				return "%s one hears %s." % [row[0], heard]
		GameState.burrow_end_state["homes"] = {}
		return "" if not BurrowSounds.walking() else "Nobody lives here, so nobody walks.")


func test_feet_come_now_and_then_and_to_whoever_comes_in_late() -> String:
	return _in_the_house("beds", func(scene: Node, sounds: BurrowSounds) -> String:
		GameState.burrow_end_state["stage"] = "walkout"
		GameState.burrow_end_state["homes"] = { CURLY: { "count": 6, "day": 1, "walk": GameClock.elapsed_days - 0.01 } }
		_forget()
		_step(sounds, 21.0)
		if _heard.size() < 4 or _heard.size() > 6:
			return "In 21 s of a walk-out the feet were heard %d times." % _heard.size()
		for i: int in range(1, _when.size()):
			if _when[i] - _when[i - 1] < 4.0 - 0.001:
				return "The feet came again after %.2f s." % (_when[i] - _when[i - 1])
		var late: BurrowSounds = _come_in(scene)
		_step(late, SceneSounds.HUSH_S - 2.0 * FRAME_S)
		if not _heard.is_empty():
			return "Coming in is quiet at first, not %s." % [_heard]
		_step(late, 1.0)
		return "" if _heard == [&"feet"] else "A walk-out under way was heard as %s." % [_heard])


# --- The pool, and leaving ---------------------------------------------------------

func test_twenty_beds_in_a_second_keep_to_the_pool() -> String:
	return _in_the_house("beds", func(scene: Node, sounds: BurrowSounds) -> String:
		_stand_by_the_stove(scene, 0.0)
		GameState.burrow_end_state["stage"] = "walkout"
		GameState.burrow_end_state["homes"] = { OTHER: { "count": 6, "day": 1, "walk": GameClock.elapsed_days - 0.01 } }
		for i: int in 20:
			_news("bays", CURLY, { "depth": 5 + 5 * (i % 2), "water": i, "pipe": 24 })
			_step(sounds, FRAME_S)
			var playing: int = sounds.find_children("*", "AudioStreamPlayer", true, false).filter(
				func(player: AudioStreamPlayer) -> bool: return player.playing).size()
			if playing > SceneSounds.VOICES + 2:
				return "%d sound at once." % playing
		var players: int = sounds.find_children("*", "AudioStreamPlayer", true, false).size()
		if players != SceneSounds.VOICES + 2 or sounds._voices.size() != SceneSounds.VOICES:
			return "The pool grew: %d players." % players
		var dug: int = _heard.count(&"trowel")
		return "" if dug >= 1 and dug <= 3 else "Twenty beds in a second were heard %d times." % dug)


func test_closing_the_place_leaves_nothing_sounding() -> String:
	var root: Window = PlaceTest.new()._root()
	var before: int = root.find_children("*", "AudioStreamPlayer", true, false).size()
	var problem: String = _in_the_house("beds", func(scene: Node, sounds: BurrowSounds) -> String:
		_stand_by_the_stove(scene, 0.0)
		_news("bays", CURLY, { "depth": 5, "water": 0, "pipe": 20 })
		_step(sounds, 1.0)
		var players: Array[Node] = sounds.find_children("*", "AudioStreamPlayer", true, false)
		if not sounds._players[&"room"].playing or not sounds._players[&"stove"].playing or _heard != [&"trowel"]:
			return "Setup: the room, the stove and the trowel should sound."
		var up: Node = sounds.get_parent()
		up.remove_child(sounds)
		var on: Array[Node] = players.filter(func(player: AudioStreamPlayer) -> bool: return player.playing)
		up.add_child(sounds)
		return "" if on.is_empty() else "%s went on after leaving." % [on])
	if problem != "":
		return problem
	var after: int = root.find_children("*", "AudioStreamPlayer", true, false).size()
	return "" if after == before else "A visit left %d players, from %d." % [after, before]


## In again after leaving: one set, one trowel for one push, and the first visit hears no more.
func test_a_second_visit_has_one_set_of_sounds() -> String:
	for visit: int in 2:
		var problem: String = _in_the_house("beds", func(scene: Node, sounds: BurrowSounds) -> String:
			_stand_by_the_stove(scene, 0.0)
			_news("bays", CURLY, { "depth": 5, "water": 0, "pipe": 20 })
			_step(sounds, 1.0)
			var on: Array[Node] = scene.find_children("*", "AudioStreamPlayer", true, false).filter(
				func(player: AudioStreamPlayer) -> bool: return player.playing and player.stream in [_row(&"room")[0], _row(&"stove")[0]])
			var ears: int = GameState.burrow_end_changed.get_connections().filter(
				func(row: Dictionary) -> bool: return (row["callable"] as Callable).get_object() is BurrowSounds).size()
			return "" if on.size() == 2 and ears == 1 and _heard == [&"trowel"] \
				else "%d loops, %d sets listening, heard %s." % [on.size(), ears, _heard])
		if problem != "":
			return "Visit %d: %s" % [visit + 1, problem]
	return ""


func test_the_sounds_change_nothing_on_the_farm() -> String:
	return _in_the_house("beds", func(_scene: Node, sounds: BurrowSounds) -> String:
		var before: Dictionary = GameState.farm_to_dict()
		for sound: StringName in BurrowSounds.SOUNDS:
			sounds.ask(sound)
		_step(sounds, 2.0)
		return "" if GameState.farm_to_dict() == before else "Playing sounds changed the farm.")
