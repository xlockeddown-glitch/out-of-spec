extends RefCounted
## Slice 484: The Stone That Quit and How Much Lake, played by pucker_do. Expected numbers are
## worked out here from the raw readings in data/pucker.json and PuckerLake.depth_m.

const State: GDScript = preload("res://scripts/autoload/GameState.gd")
const Walkers: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const ME: String = GameState.HOST_PLAYER_ID
const UP: String = "pucker_up"
const TEN: String = "ten_times_sourer"
const STONE: String = "the_stone_that_quit"
const LAKE: String = "how_much_lake"
const MAY_CHANGE: Array[String] = ["pucker_state", "quest_state", "quest_points", "lab_xp", "phone_log", "phone_count", "letters", "letter_log"]

var _spare: Array[Node] = []


func _farm(level: int = 22) -> State:
	var gs: State = State.new()
	gs._set_up_farm(484)
	gs.local_player_id = ME
	var walkers: Node = Walkers.new()
	walkers.farm = gs
	gs.walkers_node = walkers
	gs.lab_xp = gs.xp_for_level(level)
	_spare.append_array([walkers, gs])
	return gs


func _with(body: Callable) -> String:
	var held: Array = [GameClock.elapsed_days, GameClock.morning_waits, GameClock.paused, FarmCommands.guest, CoopSession.players.duplicate()]
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 7.0)
	GameClock.morning_waits = false
	GameClock.paused = true
	FarmCommands.guest = false
	var out: Variant = body.call()
	for node: Node in _spare:
		node.free()
	_spare.clear()
	GameClock.elapsed_days = held[0]
	GameClock.morning_waits = held[1]
	GameClock.paused = held[2]
	FarmCommands.guest = held[3]
	CoopSession.players.assign(held[4])
	return out if out is String else "The test stopped early."


func _stand(gs: State, at: Vector2, who: String = ME) -> void:
	gs.walkers_node.stand(who, Vector3(at.x, 0.0, at.y))


func _spot(job: String) -> Vector2:
	match job:
		"weigh", "drum":
			return PuckerLook.DRUM_AT + Vector2(0.0, PuckerCase.PAN_CLEAR_M + 0.5)
		"line", "drop":
			return PuckerCase.sound_at()
	return PuckerCase.ODILE_AT


func _do(gs: State, job: String, value: String = "") -> String:
	_stand(gs, _spot(job))
	return gs.pucker_do(job, value, ME)


func _done_before(gs: State, ids: Array[String]) -> void:
	for id: String in ids:
		gs.quest_state[id] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [ME], "done": 1}


func _at(mark: String, extra: Dictionary = {}) -> State:
	var gs: State = _farm()
	_done_before(gs, [UP, TEN])
	if PuckerCase.ORDER.find(mark) >= PuckerCase.ORDER.find("q3"):
		_done_before(gs, [STONE])
	gs.pucker_state = {"mark": mark, "day": GameClock.get_day_index()}
	gs.pucker_state.merge(extra.duplicate(true))
	gs.update_quests()
	return gs


func _entry(gs: State, id: String) -> Dictionary:
	return gs.quest_state.get(id, {})


func _save(gs: State) -> Dictionary:
	return bytes_to_var(var_to_bytes(gs.farm_to_dict()))


func _load(saved: Dictionary) -> State:
	var gs: State = _farm()
	return gs if gs.farm_from_dict(saved) == "" else null


func _raw(path: String) -> float:
	return DataManager.get_number(&"pucker", path, NAN)


func _step(gs: State, quest: String, job: String, value: String, mark: String) -> String:
	var why: String = _do(gs, job, value)
	if why != "":
		return "%s '%s' was refused: %s" % [job, value, why]
	if gs.pucker_stage != mark:
		return "%s '%s' left the mark at %s, not %s." % [job, value, gs.pucker_stage, mark]
	if quest != "" and not mark in _entry(gs, quest).get("steps_done", []):
		return "%s did not tick off at once: %s." % [mark, _entry(gs, quest)]
	return ""


func test_the_raw_readings_give_the_story() -> String:
	var flow: float = _raw("bucket_l") / _raw("streams/rust/bucket_min")
	var expected: float = _raw("acid_mmol_l") * flow * 1440.0 / 1000.0 * 0.5 * _raw("limestone_g_mol") / 1000.0
	if not is_equal_approx(snappedf(expected, 0.01), 1.15):
		return "Expected limestone eaten is %.4f kg, not 1.15." % expected
	if not is_equal_approx(PuckerCase.expected_kg(), expected):
		return "PuckerCase.expected_kg() gave %.4f, expected %.4f." % [PuckerCase.expected_kg(), expected]
	var pct: int = roundi((_raw("drum_in_kg") - _raw("drum_out_kg")) / expected * 100.0)
	if pct != 95 or PuckerCase.drum_pct() != 95:
		return "Drum efficiency was %d %% (case %d %%), not 95 %%." % [pct, PuckerCase.drum_pct()]
	var short_m: float = _raw("line_short_m")
	for sq: String in PuckerCase.SQUARES:
		var true_d: float = PuckerLake.depth_m(PuckerCase.square_at(sq))
		var from_raw: float = _raw("drop_raw/" + sq) + short_m
		if not is_equal_approx(snappedf(true_d, 0.1), from_raw):
			return "Square %s: depth_m %.2f rounded is %.1f, raw+short is %.1f." % [sq, true_d, snappedf(true_d, 0.1), from_raw]
	# Integrate depth_m over the bowl on a fine grid.
	var step_m: float = 0.25
	var bowl: float = 0.0
	var x: float = PuckerLake.CENTER.x - PuckerLake.RADII.x
	while x <= PuckerLake.CENTER.x + PuckerLake.RADII.x:
		var z: float = PuckerLake.CENTER.y - PuckerLake.RADII.y
		while z <= PuckerLake.CENTER.y + PuckerLake.RADII.y:
			bowl += PuckerLake.depth_m(Vector2(x, z)) * step_m * step_m
			z += step_m
		x += step_m
	var vol: float = PuckerCase.lake_volume_m3()
	if vol < 330.0 or vol > 348.0 or absf(vol - bowl) / bowl > 0.03:
		return "Volume %.1f m3 is not within 3 %% of bowl %.1f m3 or outside 330..348." % [vol, bowl]
	return ""


func test_both_quests_play_through() -> String:
	return _with(func() -> String:
		var gs: State = _at("q2")
		if _entry(gs, STONE).is_empty() or gs.quest_state.has(LAKE):
			return "At q2 only The Stone That Quit should be open."
		var before: Dictionary = _save(gs)
		var xp: int = gs.lab_xp
		var cr: int = gs.credits
		var points: Callable = func(id: String) -> int: return int((gs.quest_points.get(ME, {}) as Dictionary).get(id, 0))
		# First weigh stores weighed = today and stays at q2.
		var why: String = _step(gs, "", "weigh", "", "q2")
		if why != "" or int(gs.pucker_state.get("weighed", -1)) != GameClock.get_day_index():
			return "First weigh failed: %s (%s)" % [why, gs.pucker_state]
		# A real new day lets the second weigh succeed.
		GameClock.elapsed_days += 1.0
		why = _step(gs, STONE, "weigh", "", "basket")
		if why != "" or gs.pucker_state.has("weighed"):
			return "Second weigh failed: %s (%s)" % [why, gs.pucker_state]
		for row: Array in [["why", "coat", "why"], ["drum", "", "drum"]]:
			why = _step(gs, STONE, row[0], row[1], row[2])
			if why != "":
				return why
		# Odile's skip advances to the next morning without changing the state.
		var day_before: int = GameClock.get_day_index()
		why = _do(gs, "wait", "")
		if why != "" or GameClock.get_day_index() != day_before + 1 or gs.pucker_stage != "drum":
			return "Odile's skip failed: '%s', day %d -> %d, stage %s." % [why, day_before, GameClock.get_day_index(), gs.pucker_stage]
		why = _step(gs, STONE, "weigh", "", "q3")
		if why != "":
			return why
		if int(_entry(gs, STONE)["done"]) < 0 or gs.lab_xp - xp != 80 or gs.credits != cr or points.call(STONE) != 1:
			return "The Stone That Quit should give 80 lab XP, 0 CR, 1 point."
		if not gs.quest_state.has(LAKE):
			return "How Much Lake should open the same moment."
		if PuckerCase.stage(gs.pucker_state) != 3:
			return "The lake is not at stage 3."
		why = _step(gs, LAKE, "line", "", "line")
		if why != "":
			return why
		for i: int in PuckerCase.SQUARES.size():
			var sq: String = PuckerCase.SQUARES[i]
			why = _step(gs, "", "drop", sq, "drops" if i == 4 else "line")
			if why != "":
				return why
		if not "drops" in _entry(gs, LAKE)["steps_done"]:
			return "drops did not tick off at once."
		why = _step(gs, LAKE, "volume", "339", "q4")
		if why != "":
			return why
		if not "volume" in _entry(gs, LAKE)["steps_done"] or int(_entry(gs, LAKE)["done"]) < 0:
			return "Both volume and q4 should tick off at once: %s" % _entry(gs, LAKE)
		if gs.lab_xp - xp != 170 or gs.credits != cr or points.call(LAKE) != 1:
			return "Both quests should give 170 lab XP total and 0 CR."
		if PuckerCase.stage(gs.pucker_state) != 4 or gs.pucker_state.keys() != ["mark", "day"]:
			return "The lake ended as %s." % gs.pucker_state
		var after: Dictionary = _save(gs)
		for key: String in after:
			if not key in MAY_CHANGE + ["npc_moods"] and after[key] != before.get(key):
				return "The quests changed %s." % key
		return "")


func test_wrong_answers_and_scale_is_free() -> String:
	return _with(func() -> String:
		var hints: Dictionary = {}
		for row: Array in [
			["basket", "why", "stone", 1.0], ["basket", "why", "soaked", 1.0],
			["drops", "volume", "85", 1.0], ["drops", "volume", "275", 1.0], ["drops", "volume", "704", 1.0],
		]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 7.0)
			var gs: State = _at(row[0])
			var hour: float = GameClock.elapsed_days
			var why: String = _do(gs, row[1], row[2])
			var took: float = (GameClock.elapsed_days - hour) * 24.0
			if why != "" or gs.pucker_stage != row[0] or not is_equal_approx(took, row[3]):
				return "%s '%s' gave '%s', stage %s, took %f h." % [row[1], row[2], why, gs.pucker_stage, took]
			var said: String = PuckerCase.view(gs.pucker_state)["hint"]
			if said == "" or "{" in said or said in hints.values():
				return "Bad or duplicate hint for %s: '%s'" % [row[2], said]
			hints[row[2]] = said
		# "scale" asked three times costs nothing and keeps its own hint.
		var gs_scale: State = _at("basket")
		var start: float = GameClock.elapsed_days
		for _i: int in 3:
			if _do(gs_scale, "why", "scale") != "":
				return "scale should be taken."
		if GameClock.elapsed_days != start:
			return "scale moved the clock."
		var scale_hint: String = PuckerCase.view(gs_scale.pucker_state)["hint"]
		if scale_hint == "" or "{" in scale_hint or scale_hint in hints.values():
			return "Bad hint for scale: '%s'" % scale_hint
		return "")


func test_every_refusal_is_free() -> String:
	return _with(func() -> String:
		var chair: Vector2 = PuckerCase.ODILE_AT
		var drum_spot: Vector2 = _spot("drum")
		var sound_spot: Vector2 = _spot("line")
		var rows: Array = [
			["q2", "weigh", "", drum_spot, "wait_day", "", {"weighed": 3}],
			["drum", "weigh", "", drum_spot, "wait_day"],
			["q2", "wait", "", chair, "not_yet"],
			["q2", "wait", "", chair, "day_passed", "", {"weighed": 2}],
			["drum", "wait", "", chair, "day_passed", "", {"day": 2}],
			["q2", "drum", "", drum_spot, "not_yet"],
			["q3", "why", "coat", chair, "done_already"],
			["q2", "weigh", "", chair, "drum_far"],
			["why", "drum", "", chair, "drum_far"],
			["q3", "line", "", chair, "sound_far"],
			["line", "drop", "a", chair, "sound_far"],
			["basket", "why", "coat", drum_spot, "too_far"],
			["drops", "volume", "339", sound_spot, "too_far"],
			["q2", "weigh", "", drum_spot, "on_foot", "rover"],
			["q3", "line", "", sound_spot, "on_foot", "rover"],
			["basket", "why", "rock", chair, "bad_value"],
			["drops", "volume", "291", chair, "bad_value"],
			["line", "drop", "f", sound_spot, "bad_value"],
			["line", "drop", "b", sound_spot, "drop_twice", "", {"drops": ["a", "b"]}],
			["q2", "weigh", "", drum_spot, "not_asked", "closed"],
			["q3", "line", "", sound_spot, "not_asked", "closed"],
			["why", "drum", "", PuckerLook.DRUM_AT + Vector2(0.0, 1.9), "step_back"],
			["why", "drum", "", drum_spot, "step_back", "friend"],
		]
		for row: Array in rows:
			var odd: String = row[5] if row.size() > 5 else ""
			var gs: State = _at(row[0], row[6] if row.size() > 6 else {})
			if odd == "closed":
				gs.quest_state.erase(STONE)
				gs.quest_state.erase(LAKE)
			_stand(gs, row[3])
			if odd == "rover":
				gs.walkers_node.out.erase(ME)
			elif odd == "friend":
				_stand(gs, PuckerLook.DRUM_AT, "player_2")
			var before: Dictionary = _save(gs)
			var now: float = GameClock.elapsed_days
			var got: String = gs.pucker_do(row[1], row[2], ME)
			if got == "" or got != PuckerCase.line(row[4]):
				return "%s: got '%s', not '%s'." % [row, got, PuckerCase.line(row[4])]
			if _save(gs) != before or GameClock.elapsed_days != now:
				return "%s was refused and changed something." % [row]
		return "")


func test_the_gates() -> String:
	return _with(func() -> String:
		for row: Array in [
			[15, "q2", true, false, false],
			[16, "q1", false, false, false],
			[16, "q2", true, true, false],
			[21, "q3", true, true, false],
			[22, "q2", true, true, false],
			[22, "q3", true, true, true],
		]:
			var gs: State = _farm(row[0])
			_done_before(gs, [UP, TEN] if row[2] else [UP])
			if row[4]:
				_done_before(gs, [STONE])
			gs.pucker_state = {"mark": row[1], "day": 1}
			gs.update_quests()
			if gs.quest_state.has(STONE) != row[3] or gs.quest_state.has(LAKE) != row[4]:
				return "Level %d at %s opened stone=%s lake=%s." % [row[0], row[1], gs.quest_state.has(STONE), gs.quest_state.has(LAKE)]
		return "")


func test_reload_and_bad_saves() -> String:
	return _with(func() -> String:
		for extra: Array in [
			["q2", {"weighed": 3}],
			["drum", {}],
			["basket", {"miss": "scale"}],
			["drops", {"miss": "275"}],
			["line", {"drops": ["a", "c", "e"]}],
		]:
			var gs: State = _at(extra[0], extra[1])
			var loaded: State = _load(_save(gs))
			if loaded == null or loaded.pucker_state != gs.pucker_state:
				return "Failed reload at %s: %s" % [extra[0], gs.pucker_state]
		# A farm saved at volume goes on to q4 on load.
		var vol_farm: State = _at("volume")
		var loaded_vol: State = _load(_save(vol_farm))
		loaded_vol.update_quests_on_load()
		if loaded_vol.pucker_stage != "q4" or int(_entry(loaded_vol, LAKE).get("done", -1)) < 0:
			return "Loaded farm at volume did not advance to q4: %s" % loaded_vol.pucker_state
		# Bad saves are refused.
		var good: Dictionary = _save(_farm())
		var gs_bad: State = _farm()
		for bad: Dictionary in [
			{"mark": "line", "drops": ["a", "b", "c", "d", "e"]},
			{"mark": "line", "drops": ["a", "a"]},
			{"mark": "q3", "weighed": 3},
			{"mark": "q2", "miss": "stone"},
			{"mark": "drops", "miss": "coat"},
		]:
			bad["day"] = 2
			good["pucker_state"] = bad
			if gs_bad.farm_from_dict(good.duplicate(true)) == "":
				return "Bad save was loaded: %s" % bad
		return "")
