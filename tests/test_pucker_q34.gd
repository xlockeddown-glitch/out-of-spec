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
	gs.pucker_state.merge(extra.duplicate(true), true)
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
		# Level, mark, the quests done before, then which of the two are there.
		for row: Array in [
			[15, "q2", [UP, TEN], false, false],
			[16, "q1", [UP], false, false],
			[16, "q2", [UP, TEN], true, false],
			[22, "q2", [UP, TEN], true, false],
			[21, "q3", [UP, TEN, STONE], true, false],
			[22, "q3", [UP, TEN, STONE], true, true],
		]:
			var gs: State = _farm(row[0])
			var before: Array[String] = []
			before.assign(row[2])
			_done_before(gs, before)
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
		var vol_farm: State = _at("drops")
		vol_farm.pucker_state = {"mark": "volume", "day": 1}
		var vol_save: Dictionary = _save(vol_farm)
		if vol_save["pucker_state"] != {"mark": "volume", "day": 1} or int(vol_save["quest_state"][LAKE]["done"]) >= 0:
			return "The farm should be saved at volume itself: %s" % vol_save["pucker_state"]
		var loaded_vol: State = _load(vol_save)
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
			{"mark": "basket", "miss": "coat"},
			{"mark": "drops", "miss": "339"},
			{"mark": "q2", "weighed": -1},
			{"mark": "q2", "weighed": 1},
			{"mark": "q2", "weighed": 2.5},
			{"mark": "q2", "weighed": "2"},
			{"mark": "drum", "weighed": 2},
			{"mark": "line", "drops": []},
			{"mark": "line", "drops": ["f"]},
			{"mark": "line", "drops": "a"},
			{"mark": "drops", "drops": ["a"]},
		]:
			bad["day"] = 2
			good["pucker_state"] = bad
			if gs_bad.farm_from_dict(good.duplicate(true)) == "":
				return "Bad save was loaded: %s" % bad
		return "")


## What E is for: the job, its value and its words, only where and when it can be done.
func test_the_shore_offers_what_is_next() -> String:
	return _with(func() -> String:
		var drum: Vector2 = _spot("drum")
		var lake: Vector2 = _spot("line")
		var today: int = GameClock.get_day_index()
		for row: Array in [
			["q2", {}, drum, "weigh", "", "verb_weigh_basket"],
			["q2", {"weighed": today}, drum, ""],
			["q2", {"weighed": today - 1}, drum, "weigh", "", "verb_weigh_basket"],
			["basket", {}, drum, ""],
			["why", {}, drum, "drum", "", "verb_drum"],
			["drum", {}, drum, ""],
			["drum", {"day": today - 1}, drum, "weigh", "", "verb_weigh_drum"],
			["q3", {}, drum, ""],
			["q3", {}, lake, "line", "", "verb_line"],
			["line", {}, lake, "drop", "a", "verb_drop"],
			["line", {"drops": ["b", "a"]}, lake, "drop", "c", "verb_drop"],
			["line", {"drops": ["a", "b", "c", "e"]}, lake, "drop", "d", "verb_drop"],
			["drops", {}, lake, ""],
			["q4", {}, lake, ""],
		]:
			var gs: State = _at(row[0], row[1])
			var use: Dictionary = PuckerCase.use_at(gs, row[2])
			if str(use.get("job", "")) != row[3]:
				return "%s offers %s." % [row, use]
			if row[3] == "":
				continue
			if use["value"] != row[4] or use["verb"] != PuckerCase.line(row[5]).format({"square": str(row[4]).to_upper()}) or "{" in use["verb"]:
				return "%s offers %s." % [row, use]
			if not PuckerCase.use_at(gs, PuckerCase.ODILE_AT).is_empty():
				return "%s is offered at the chair too." % [row]
			# What is offered is taken.
			_stand(gs, row[2])
			var why: String = gs.pucker_do(use["job"], use["value"], ME)
			if why != "":
				return "%s was offered and refused: %s" % [row, why]
			gs = _at(row[0], row[1])
			gs.quest_state.erase(STONE)
			gs.quest_state.erase(LAKE)
			if not PuckerCase.use_at(gs, row[2]).is_empty():
				return "%s is offered with no quest." % [row]
		return "")


func test_odiles_way_home_at_both_waits() -> String:
	return _with(func() -> String:
		var today: int = GameClock.get_day_index()
		for row: Array in [
			["q2", {}, false], ["q2", {"weighed": today}, true], ["q2", {"weighed": today - 1}, false],
			["basket", {}, false], ["why", {}, false], ["drum", {}, true], ["drum", {"day": today - 1}, false], ["q3", {}, false],
		]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 15.0)
			var gs: State = _at(row[0], row[1])
			if PuckerCase.wait_open(gs) != row[2]:
				return "%s: the way home should be %s." % [row, row[2]]
			var before: Dictionary = gs.pucker_state.duplicate(true)
			var why: String = _do(gs, "wait")
			if (why == "") != row[2] or gs.pucker_state != before:
				return "%s: Odile said '%s' and left %s." % [row, why, gs.pucker_state]
			if not row[2]:
				continue
			if GameClock.get_day_index() != today + 1 or not is_equal_approx(GameClock.elapsed_days, float(today)):
				return "%s: the night ended at %f." % [row, GameClock.elapsed_days]
			if PuckerCase.wait_open(gs) or _do(gs, "wait") != PuckerCase.line("day_passed"):
				return "%s: a second night was offered." % [row]
			if _do(gs, "weigh") != "":
				return "%s: the scale should be free in the morning." % [row]
			gs = _at(row[0], row[1])
			gs.quest_state.erase(STONE)
			if PuckerCase.wait_open(gs):
				return "%s: the way home is offered with no quest." % [row]
		return "")


## The night Odile passes is a whole one: the farm's morning work is done, once.
func test_odiles_night_ends_in_a_normal_morning() -> String:
	return _with(func() -> String:
		var gs: State = _at("drum")
		var today: int = GameClock.get_day_index()
		var days: Array[int] = []
		var dawn: Callable = func(day: int) -> void:
			days.append(day)
			gs._on_day_started(day)
		gs.cistern_liters = 5.0
		gs.rover_battery = {"used": 1.0}
		GameClock.day_started.connect(dawn)
		var why: String = _do(gs, "wait")
		GameClock.day_started.disconnect(dawn)
		if why != "" or days != [today + 1]:
			return "She said '%s' and the mornings were %s." % [why, days]
		if gs.cistern_liters != gs.CISTERN_CAPACITY_L or not gs.rover_battery.is_empty():
			return "The morning left %.0f L in the cistern and the pack at %s." % [gs.cistern_liters, gs.rover_battery]
		return "")


## Somebody still on the way in would miss the night: Odile waits for them.
func test_odile_passes_no_night_while_somebody_joins() -> String:
	return _with(func() -> String:
		var gs: State = _at("drum")
		var now: float = GameClock.elapsed_days
		var before: Dictionary = gs.pucker_state.duplicate(true)
		const LINK: int = 484484
		CoopSession.players.assign([ME])
		CoopSession._links[LINK] = {"player": ""}
		var why: String = _do(gs, "wait")
		var stood: bool = GameClock.elapsed_days == now and gs.pucker_state == before
		CoopSession._links[LINK]["gone"] = true
		var after: String = _do(gs, "wait")
		CoopSession._links.erase(LINK)
		if why == "" or why != PuckerCase.line("wait_joining") or not stood:
			return "With somebody joining she said '%s'." % why
		return "" if after == "" and GameClock.elapsed_days > now else "Once they were gone she said '%s'." % after)


## Close to 06:00, with the day waiting for everyone, a wrong answer can't take its whole hour:
## it is refused free on every page. What costs no hour is still taken.
func test_a_wrong_answer_near_morning_is_refused_free() -> String:
	return _with(func() -> String:
		var late: float = GameClock.elapsed_at_hour(3, 5.5)
		for row: Array in [
			["fished", "bottles", "7"], ["fished", "bottles", ""], ["set", "lake_ph", PuckerCase.lake_value("7")],
			["sours", "culprit", "clean:100"], ["sours", "culprit", "rust:2"],
			["basket", "why", "stone"], ["basket", "why", "soaked"], ["drops", "volume", "85"], ["drops", "volume", "275"],
		]:
			GameClock.elapsed_days = late
			GameClock.morning_waits = true
			var gs: State = _at(row[0])
			var before: Dictionary = _save(gs)
			var told: Array[int] = [0]
			gs.pucker_changed.connect(func() -> void: told[0] += 1)
			var why: String = _do(gs, row[1], row[2])
			if why != State.NO_TIME_TONIGHT or GameClock.elapsed_days != late or _save(gs) != before or told[0] != 0:
				return "%s: said '%s', left %s, %.2f h later." % [row, why, gs.pucker_state, (GameClock.elapsed_days - late) * 24.0]
			# With an hour to spare, or a day that doesn't wait, it is taken and costs all of it.
			for waits: bool in [true, false]:
				var from: float = GameClock.elapsed_at_hour(3, 4.5) if waits else late
				GameClock.elapsed_days = from
				GameClock.morning_waits = waits
				why = _do(gs, row[1], row[2])
				if why != "" or not gs.pucker_state.has("miss") or not is_equal_approx((GameClock.elapsed_days - from) * 24.0, 1.0):
					return "%s with waits=%s: '%s', %s." % [row, waits, why, gs.pucker_state]
		GameClock.morning_waits = true
		for row: Array in [["fished", "bottles", "3+7", "set"], ["basket", "why", "scale", "basket"], ["basket", "why", "coat", "why"]]:
			GameClock.elapsed_days = late
			var gs: State = _at(row[0])
			if _do(gs, row[1], row[2]) != "" or gs.pucker_stage != row[3] or GameClock.elapsed_days != late:
				return "%s costs no time and should be taken: %s." % [row, gs.pucker_state]
		return "")


## With company the night is the farm's beds' business; Odile says so and the clock stays.
func test_odile_passes_no_night_in_company() -> String:
	return _with(func() -> String:
		var gs: State = _at("drum")
		var now: float = GameClock.elapsed_days
		CoopSession.players.assign([ME, "player_2"])
		var why: String = _do(gs, "wait")
		if why == "" or why != PuckerCase.line("wait_coop") or GameClock.elapsed_days != now:
			return "With two on the farm she said '%s'." % why
		return "")


func test_only_players_do_the_shore_jobs() -> String:
	return _with(func() -> String:
		for row: Array in [["q2", "weigh", ""], ["why", "drum", ""], ["q3", "line", ""], ["line", "drop", "a"]]:
			var gs: State = _at(row[0])
			gs.robots["robot_x"] = {}
			for who: String in [gs.MANAGER_ID, "robot_x"]:
				_stand(gs, _spot(row[1]), who)
				var held: Dictionary = gs.pucker_state.duplicate(true)
				if gs.pucker_do(row[1], row[2], who) == "" or gs.pucker_state != held:
					return "%s did %s." % [who, row[1]]
			gs.robots.erase("robot_x")
		return "")


## Every word these two quests can say has its numbers filled in, and they are the raw ones' own.
func test_the_words_have_their_numbers() -> String:
	return _with(func() -> String:
		var said: Array[String] = []
		var gs: State = _at("q2")
		gs.phone_message.connect(func(text: String) -> void: said.append(text))
		for row: Array in [["weigh", ""], ["day", ""], ["weigh", ""], ["why", "coat"], ["drum", ""], ["day", ""], ["weigh", ""], ["line", ""],
				["drop", "a"], ["drop", "b"], ["drop", "c"], ["drop", "d"], ["drop", "e"], ["volume", "339"]]:
			if row[0] == "day":
				GameClock.elapsed_days += 1.0
			elif _do(gs, row[0], row[1]) != "":
				return "%s was refused." % [row]
		var all: String = "\n".join(said)
		if "{" in all:
			return "A number is missing: %s" % all
		var wants: Array[String] = ["%.2f kg" % _raw("basket_in_kg"), "%.2f kg" % _raw("basket_out_kg"), "%.2f kg" % _raw("drum_out_kg"), "1.15 kg", "95 %", "339 m³"]
		for m: float in [1.0, 2.0]:
			wants.append("%.2f m reads %.2f m" % [m, m - _raw("line_short_m")])
		for sq: String in PuckerCase.SQUARES:
			wants.append("%.1f m" % _raw("drop_raw/" + sq))
		for want: String in wants:
			if not want in all:
				return "Nobody said '%s' in: %s" % [want, all]
		return "")


## The two new pages show what was read and leave the thinking to the player.
func test_the_new_pages_give_nothing_away() -> String:
	return _with(func() -> String:
		var short_m: float = _raw("line_short_m")
		var sum: float = 0.0
		for sq: String in PuckerCase.SQUARES:
			sum += _raw("drop_raw/" + sq)
		var drops: Dictionary = PuckerCase.view({"mark": "drops", "day": 1})
		var shown: String = str(drops["lead"]) + str(drops["rows"])
		for sq: String in PuckerCase.SQUARES:
			if not "%.1f m" % _raw("drop_raw/" + sq) in shown:
				return "Square %s's reading is missing: %s" % [sq, shown]
		for secret: String in ["%.2f" % short_m, "%.1f" % sum, "%.1f" % (sum + 5.0 * short_m), "339", "275", "704", "85"]:
			if secret in shown:
				return "The page works out %s for the player: %s" % [secret, shown]
		# The choices are the four sums, worked out here.
		var side: float = _raw("square_m")
		var deepest: float = 0.0
		for sq: String in PuckerCase.SQUARES:
			deepest = maxf(deepest, _raw("drop_raw/" + sq) + short_m)
		var sums: Array = [(sum + 5.0 * short_m) * side * side, sum * 4.0 * side * side, (sum + 5.0 * short_m) * 4.0 * side * side, 20.0 * side * side * deepest]
		if (drops["picks"][0]["choices"] as Array).map(func(c: Dictionary) -> String: return c["id"]) != sums.map(func(v: float) -> String: return str(roundi(v))):
			return "The choices are %s, not %s." % [drops["picks"][0]["choices"], sums]
		var basket: Dictionary = PuckerCase.view({"mark": "basket", "day": 1})
		var rows: Array = (basket["rows"] as Array).map(func(row: Dictionary) -> String: return row["value"])
		if rows != ["%.2f kg" % _raw("basket_in_kg"), "%.2f kg" % _raw("basket_out_kg"), "1.15 kg"]:
			return "The basket's rows are %s." % [rows]
		for with: Dictionary in [drops, basket]:
			if with["hint"] != "":
				return "A hint shows before any answer: %s" % with["hint"]
		var told: String = (str(basket["lead"]) + str(basket["rows"])).to_lower()
		return "The page names the coat already: %s" % told if "coat" in told or "rust" in told else "")
