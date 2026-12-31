extends RefCounted
## Slice 486: Fan Nine, played by pucker_do. Expected numbers are worked out here from the raw
## readings in data/pucker.json.

const State: GDScript = preload("res://scripts/autoload/GameState.gd")
const Walkers: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const ME: String = GameState.HOST_PLAYER_ID
const UP: String = "pucker_up"
const TEN: String = "ten_times_sourer"
const STONE: String = "the_stone_that_quit"
const LAKE: String = "how_much_lake"
const DROP: String = "one_drop_at_a_time"
const FAN: String = "fan_nine"
const WATER: String = "pucker_lake"
const BREAM: String = "bathing_cap_bream"
const STEPS: Array[String] = ["log", "drains", "door", "q6"]
const MAY_CHANGE: Array[String] = ["pucker_state", "quest_state", "quest_points", "lab_xp", "phone_log", "phone_count", "letters", "letter_log", "npc_moods"]
## Each wrong answer: the mark it is given at, the job, the value and its hint.
const WRONG: Array = [
	["q5", "log", "35", "first"], ["q5", "log", "17", "second"],
	["drains", "door", "4", "four"], ["drains", "door", "7", "seven"],
]

var _spare: Array[Node] = []


func _farm(level: int = 34) -> State:
	var gs: State = State.new()
	gs._set_up_farm(486)
	gs.local_player_id = ME
	var walkers: Walkers = Walkers.new()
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


func _stand(gs: State, at: Vector2) -> void:
	gs.walkers_node.stand(ME, Vector3(at.x, 0.0, at.y))


func _pipe(id: String) -> Vector2:
	return PuckerLook.pipe_at(id) + Vector2(0.0, 0.7)


func _door() -> Vector2:
	return PuckerLook.doorway_at() + Vector2(0.0, 1.1)


func _place(job: String, value: String) -> Vector2:
	if job == "probe":
		return _pipe(value) if value in PuckerCase.DRAINS else _pipe("4")
	return _door() if job in ["fan", "gate"] else PuckerCase.ODILE_AT


func _do(gs: State, job: String, value: String = "") -> String:
	_stand(gs, _place(job, value))
	return gs.pucker_do(job, value, ME)


func _done_before(gs: State, ids: Array[String]) -> void:
	for id: String in ids:
		gs.quest_state[id] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [ME], "done": 1}


func _at(mark: String, extra: Dictionary = {}) -> State:
	var gs: State = _farm()
	_done_before(gs, [UP, TEN, STONE, LAKE, DROP])
	gs.pucker_state = {"mark": mark, "day": GameClock.get_day_index()}
	gs.pucker_state.merge(extra.duplicate(true), true)
	gs.update_quests()
	return gs


func _said(gs: State) -> Array[String]:
	var said: Array[String] = []
	gs.phone_message.connect(func(text: String) -> void: said.append(text))
	return said


func _entry(gs: State, id: String) -> Dictionary:
	return gs.quest_state.get(id, {})


func _save(gs: State) -> Dictionary:
	return bytes_to_var(var_to_bytes(gs.farm_to_dict()))


func _raw(path: String) -> float:
	return DataManager.get_number(&"pucker", "fan_nine/" + path, NAN)


func _log_kg() -> Array:
	return DataManager.get_value(&"pucker", "fan_nine/log_kg", [])


func _ph(id: String) -> float:
	var slope: float = _raw("slope_mv_k") * (_raw("drains/%s/c" % id) + _raw("kelvin"))
	return _raw("neutral_ph") - _raw("drains/%s/mv" % id) / slope


func _low_kg() -> float:
	return float(_log_kg()[2]) / _raw("slower")


func _step(gs: State, job: String, value: String, mark: String, ticked: int) -> String:
	var why: String = _do(gs, job, value)
	if why != "":
		return "%s '%s' was refused: %s" % [job, value, why]
	if gs.pucker_stage != mark:
		return "%s '%s' left the mark at %s, not %s." % [job, value, gs.pucker_stage, mark]
	if _entry(gs, FAN).get("steps_done", []) != STEPS.slice(0, ticked):
		return "%s '%s' did not tick off at once: %s." % [job, value, _entry(gs, FAN)]
	return ""


func test_the_numbers_come_from_the_parts() -> String:
	var hopper: float = _raw("hopper_kg")
	var days: Array[String] = []
	for kg: float in _log_kg():
		days.append(str(roundi(hopper / kg)))
	if days != ["35", "17", "9"] or PuckerCase.log_choices() != days:
		return "A full hopper lasts %s days (case %s)." % [days, PuckerCase.log_choices()]
	var phs: Array[String] = []
	for id: String in ["4", "7", "9"]:
		if not is_equal_approx(PuckerCase.drain_ph(id), _ph(id)):
			return "Drain %s reads %f, not %f." % [id, PuckerCase.drain_ph(id), _ph(id)]
		phs.append("%.1f" % _ph(id))
	if phs != ["5.2", "3.3", "3.0"]:
		return "The drains read %s." % [phs]
	# With one slope for all three, the warm drain would pass for the sourest.
	var fixed: float = 59.16
	var seven: float = _raw("neutral_ph") - _raw("drains/7/mv") / fixed
	var nine: float = _raw("neutral_ph") - _raw("drains/9/mv") / fixed
	if "%.2f" % seven != "3.20" or "%.2f" % nine != "3.23" or seven >= nine or PuckerCase.sourest_drain() != "9" or _ph("9") >= _ph("7"):
		return "Nine should be the sourest, and Seven only with one slope: %f, %f, %s." % [seven, nine, PuckerCase.sourest_drain()]
	if "%.2f" % pow(10.0, _ph("7") - _ph("9")) != "2.02":
		return "Nine should have twice Seven's acid, not %f times." % pow(10.0, _ph("7") - _ph("9"))
	if "%.2f" % _low_kg() != "0.29" or roundi(hopper / _low_kg()) != 139 or not is_equal_approx(PuckerCase.drowned_kg(), _low_kg()):
		return "Drowned, it takes %f kg a day (case %f)." % [_low_kg(), PuckerCase.drowned_kg()]
	if roundi(SticksCase.num("YEARS") * _raw("days_a_year")) != 9490:
		return "The initials come to %f." % (SticksCase.num("YEARS") * _raw("days_a_year"))
	return ""


func test_the_pages_show_the_raw_readings_and_warn_before_sending() -> String:
	var stone: Dictionary = PuckerCase.view({"mark": "q5", "day": 1})
	var drains: Dictionary = PuckerCase.view({"mark": "drains", "day": 1})
	for page: Dictionary in [stone, drains]:
		if not "hour" in page.lead or page.picks.size() != 1 or page.picks[0].choices.size() != 3:
			return "Missing price or cards on %s." % page.page
	if stone.rows.size() != 4 or stone.rows[3].value != "%s kg" % SP811.integer(int(_raw("hopper_kg"))):
		return "The log needs all three entries and the hopper."
	if drains.rows.size() != 3 or not SP811.number(_raw("slope_mv_k"), 4) in drains.lead or not SP811.number(_raw("kelvin"), 2) in drains.lead:
		return "The drain page needs three readings and the temperature rule."
	for i: int in 3:
		var kg: float = _log_kg()[i]
		if not SP811.number(kg, 2) in stone.rows[i].value or stone.picks[0].choices[i].id != str(roundi(_raw("hopper_kg") / kg)):
			return "Wrong log entry or card at %d." % i
		var id: String = ["4", "7", "9"][i]
		var row: Dictionary = drains.rows[i]
		var mv: String = SP811.integer(int(_raw("drains/%s/mv" % id))) + " mV"
		var temp: String = SP811.integer(int(_raw("drains/%s/c" % id))) + " degrees C"
		if drains.picks[0].choices[i].id != id or row.value != mv or not temp in row.note:
			return "Drain %s is missing or out of order." % id
		var slope: float = _raw("slope_mv_k") * (_raw("drains/%s/c" % id) + _raw("kelvin"))
		for worked: String in [SP811.number(_ph(id), 1), SP811.number(slope, 1)]:
			if worked in str(drains):
				return "The page worked out %s before the answer." % worked
	return ""


func test_the_quest_plays_through() -> String:
	return _with(func() -> String:
		var gs: State = _at("q5", {"refuge": "drip"})
		if _entry(gs, FAN).is_empty():
			return "Fan Nine should be open at q5."
		var said: Array[String] = _said(gs)
		var before: Dictionary = _save(gs)
		var xp: int = gs.lab_xp
		var cr: int = gs.credits
		var start: float = GameClock.elapsed_days
		for row: Array in [["log", "9", "log", 1], ["probe", "9", "log", 1], ["probe", "4", "log", 1], ["probe", "7", "drains", 2], ["door", "9", "door", 3], ["fan", "", "door", 3], ["gate", "", "q6", 4]]:
			var why: String = _step(gs, row[0], row[1], row[2], row[3])
			if why != "":
				return why
			if row[0] == "fan" and gs.pucker_state != {"mark": "door", "day": GameClock.get_day_index(), "refuge": "drip", "fan_off": true}:
				return "After the fan the lake is %s." % gs.pucker_state
		if gs.pucker_state != {"mark": "q6", "day": GameClock.get_day_index(), "refuge": "drip"}:
			return "The lake ended as %s." % gs.pucker_state
		var all: String = "\n".join(said)
		if GameClock.elapsed_days != start:
			return "The right answers and shore jobs should take no clock time."
		for id: String in ["4", "7", "9"]:
			if said.count(PuckerCase.reading_line("probe", id)) != 1:
				return "Missing or repeated field reading for drain %s." % id
		for mark: String in STEPS:
			var words: String = PuckerCase.line("done_" + mark)
			if words == "" or not words.split("{")[0] in all:
				return "Nothing was said for %s: %s" % [mark, said]
		for number: String in [SP811.number(_low_kg(), 2), SP811.integer(roundi(_raw("hopper_kg") / _low_kg()))]:
			if not number in all or "{" in all:
				return "The last words are missing %s: %s" % [number, said]
		var points: int = int((gs.quest_points.get(ME, {}) as Dictionary).get(FAN, 0))
		if int(_entry(gs, FAN)["done"]) < 0 or gs.lab_xp - xp != 130 or gs.credits != cr or points != 1:
			return "Want 130 lab XP, 0 CR and 1 point: %d XP, %d CR, %d points." % [gs.lab_xp - xp, gs.credits - cr, points]
		if PuckerCase.stage(gs.pucker_state) != 6:
			return "The lake is not at stage 6."
		var after: Dictionary = _save(gs)
		for key: String in after:
			if not key in MAY_CHANGE and after[key] != before.get(key):
				return "The quest changed %s." % key
		return "")


func test_any_order_of_the_drains() -> String:
	return _with(func() -> String:
		for order: Array in [["4", "7", "9"], ["4", "9", "7"], ["7", "4", "9"], ["7", "9", "4"], ["9", "4", "7"], ["9", "7", "4"]]:
			var gs: State = _at("log")
			for i: int in 3:
				var why: String = _do(gs, "probe", order[i])
				var want: String = "log" if i < 2 else "drains"
				if why != "" or gs.pucker_stage != want or (i < 2 and gs.pucker_state.get("probes") != order.slice(0, i + 1)):
					return "%s after %d: '%s' %s" % [order, i + 1, why, gs.pucker_state]
			if gs.pucker_state.has("probes"):
				return "The list should go when drains comes: %s" % gs.pucker_state
		return "")


func test_each_wrong_answer_costs_an_hour_and_has_its_own_hint() -> String:
	return _with(func() -> String:
		var hints: Array[String] = []
		for row: Array in WRONG:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 7.0)
			var gs: State = _at(row[0])
			var was: float = GameClock.elapsed_days
			# What is there to see when the signal comes.
			var seen: Array = []
			gs.pucker_changed.connect(func() -> void: seen.append([GameClock.elapsed_days, gs.pucker_state.get("miss", "")]))
			var why: String = _do(gs, row[1], row[2])
			var took: float = (GameClock.elapsed_days - was) * 24.0
			if why != "" or gs.pucker_stage != row[0] or not is_equal_approx(took, 1.0):
				return "%s gave '%s', stage %s, took %f h." % [row, why, gs.pucker_stage, took]
			if seen != [[was, row[3]]]:
				return "%s: at the signal the clock and the miss were %s." % [row, seen]
			var hint: String = PuckerCase.view(gs.pucker_state)["hint"]
			if hint == "" or "{" in hint or hint in hints or hint != PuckerCase.hint(row[3]):
				return "Bad or repeated hint for %s: '%s'" % [row, hint]
			hints.append(hint)
			var loaded: State = _farm()
			var problem: String = loaded.farm_from_dict(_save(gs))
			if problem != "" or PuckerCase.view(loaded.pucker_state)["hint"] != hint:
				return "%s lost its hint in a save: %s %s" % [row, problem, loaded.pucker_state]
		var warmer: String = SP811.integer(roundi(_raw("drains/7/c") - _raw("drains/9/c")))
		if not warmer in PuckerCase.hint("seven"):
			return "Seven's hint should say it is %s degrees warmer: %s" % [warmer, PuckerCase.hint("seven")]
		return "")


func test_a_late_evening_refuses_right_and_wrong_alike() -> String:
	return _with(func() -> String:
		for row: Array in [["q5", "log", "35"], ["q5", "log", "17"], ["q5", "log", "9"], ["drains", "door", "4"], ["drains", "door", "7"], ["drains", "door", "9"]]:
			GameClock.morning_waits = false
			GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 7.0)
			var gs: State = _at(row[0])
			GameClock.morning_waits = true
			GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 5.5)
			var held: float = GameClock.elapsed_days
			var kept: Dictionary = _save(gs)
			if _do(gs, row[1], "unknown") != PuckerCase.line("bad_value"):
				return "The evening check came before checking the card."
			var why: String = _do(gs, row[1], row[2])
			if why != State.NO_TIME_TONIGHT or GameClock.elapsed_days != held or _save(gs) != kept:
				return "%s at 05:30 gave '%s' and %s." % [row, why, gs.pucker_state]
		return "")


func test_every_refusal_is_free() -> String:
	return _with(func() -> String:
		var chair: Vector2 = PuckerCase.ODILE_AT
		var door: Vector2 = _door()
		var off: Dictionary = {"fan_off": true}
		# Mark, job, value, where, the refusal, the odd thing, the rest of the state.
		var rows: Array = [
			["q5", "probe", "4", _pipe("4"), "not_yet"],
			["q5", "door", "9", chair, "not_yet"],
			["log", "fan", "", door, "not_yet"],
			["log", "gate", "", door, "not_yet"],
			["log", "log", "9", chair, "done_already"],
			["drains", "probe", "4", _pipe("4"), "done_already"],
			["door", "door", "9", chair, "done_already"],
			["q6", "fan", "", door, "done_already"],
			["q6", "gate", "", door, "done_already"],
			["q5", "log", "9", door, "too_far"],
			["drains", "door", "9", _pipe("9"), "too_far"],
			["log", "probe", "4", chair, "pipe_far"],
			["door", "fan", "", chair, "door_far"],
			["door", "gate", "", chair, "door_far", "", off],
			["door", "gate", "", door, "fan_first"],
			["door", "fan", "", door, "done_already", "", off],
			["log", "probe", "7", _pipe("7"), "pipe_twice", "", {"probes": ["7"]}],
			["log", "probe", "4", _pipe("4"), "on_foot", "rover"],
			["door", "fan", "", door, "on_foot", "rover"],
			["door", "gate", "", door, "on_foot", "rover", off],
			["q5", "log", "9", chair, "players_only", "manager"],
			["log", "probe", "4", _pipe("4"), "players_only", "manager"],
			["q5", "log", "9", chair, "players_only", "robot"],
			["log", "probe", "4", _pipe("4"), "players_only", "robot"],
			["door", "fan", "", door, "players_only", "robot"],
			["q5", "log", "8", chair, "bad_value"],
			["log", "probe", "5", _pipe("4"), "bad_value"],
			["drains", "door", "3", chair, "bad_value"],
			["door", "fan", "off", door, "bad_value"],
			["door", "gate", "shut", door, "bad_value", "", off],
			["q5", "log", "9", chair, "not_asked", "closed"],
			["log", "probe", "4", _pipe("4"), "not_asked", "closed"],
			["drains", "door", "9", chair, "not_asked", "closed"],
			["door", "fan", "", door, "not_asked", "closed"],
			["door", "gate", "", door, "not_asked", "closed", off],
			["q5", "log", "9", chair, "not_host", "guest"],
		]
		for row: Array in rows:
			var odd: String = row[5] if row.size() > 5 else ""
			var gs: State = _at(row[0], row[6] if row.size() > 6 else {})
			var who: String = ME
			if odd == "closed":
				gs.quest_state.erase(FAN)
			_stand(gs, row[3])
			if odd == "rover":
				gs.walkers_node.out.erase(ME)
			if odd == "robot":
				who = "robot_x"
				gs.robots[who] = {}
				gs.walkers_node.stand(who, Vector3(row[3].x, 0.0, row[3].y))
			if odd == "manager":
				who = gs.MANAGER_ID
			var before: Dictionary = _save(gs)
			var now: float = GameClock.elapsed_days
			FarmCommands.guest = odd == "guest"
			var got: String = PuckerCase.do_job(gs, row[1], row[2], who)
			FarmCommands.guest = false
			if got == "" or got != PuckerCase.line(row[4]):
				return "%s: got '%s', not '%s'." % [row, got, PuckerCase.line(row[4])]
			if _save(gs) != before or GameClock.elapsed_days != now:
				return "%s was refused and changed something." % [row]
		return "")


func test_the_gate() -> String:
	return _with(func() -> String:
		var all: Array = [UP, TEN, STONE, LAKE, DROP]
		# Level, mark, the quests done before, then whether this one is there.
		for row: Array in [
			[33, "q5", all, false],
			[34, "refuge", [UP, TEN, STONE, LAKE], false],
			[34, "q5", all, true],
		]:
			var gs: State = _farm(row[0])
			var before: Array[String] = []
			before.assign(row[2])
			_done_before(gs, before)
			gs.pucker_state = {"mark": row[1], "day": 1}
			gs.update_quests()
			if gs.quest_state.has(FAN) != row[3]:
				return "Level %d with %s done opened it: %s." % [row[0], row[2], gs.quest_state.has(FAN)]
			if row[1] == "q5" and PuckerCase.bench_open(gs) != row[3]:
				return "The screen at q5 should open with the quest alone, not at level %d." % row[0]
		return "")


func test_e_and_odile_say_where_to_go() -> String:
	return _with(func() -> String:
		var gs: State = _at("log")
		for id: String in PuckerCase.DRAINS:
			var use: Dictionary = PuckerCase.use_at(gs, _pipe(id))
			var verb: String = PuckerCase.line("verb_probe").format({"drain": PuckerCase.line("drain_" + id)})
			if use.get("job") != "probe" or use.get("value") != id or use.get("verb") != verb:
				return "At pipe %s E gives %s." % [id, use]
		var first: String = PuckerCase.use_at(gs, _pipe("7")).get("value", "")
		if _do(gs, "probe", first) != "" or PuckerCase.use_at(gs, _pipe(first)).get("value", "") == first:
			return "A measured pipe was offered again."
		if not PuckerCase.use_at(gs, PuckerCase.ODILE_AT).is_empty():
			return "A pipe was offered at the chair."
		if PuckerCase.bench_open(gs) or PuckerCase.now_line(gs) != PuckerCase.line("now_log"):
			return "At log Odile should say where to go: %s" % PuckerCase.now_line(gs)
		gs = _at("door")
		if PuckerCase.bench_open(gs) or PuckerCase.now_line(gs) != PuckerCase.line("now_door"):
			return "At door Odile should say where to go: %s" % PuckerCase.now_line(gs)
		for row: Array in [["fan", {}], ["gate", {"fan_off": true}]]:
			gs = _at("door", row[1])
			var use: Dictionary = PuckerCase.use_at(gs, _door())
			if use.get("job") != row[0] or use.get("verb") != PuckerCase.line("verb_" + row[0]):
				return "At the doorway E gives %s, not %s." % [use, row[0]]
		if not "KEEP ON" in PuckerCase.line("verb_fan"):
			return "Before the fan is off, E should read its tag."
		return "")


func test_fan_on_at_every_mark() -> String:
	var door: int = PuckerCase.ORDER.find("door")
	for mark: String in PuckerCase.ORDER:
		var want: bool = PuckerCase.ORDER.find(mark) <= door
		if PuckerCase.fan_on({"mark": mark, "day": 1}) != want:
			return "fan_on at %s should be %s." % [mark, want]
	if PuckerCase.fan_on({"mark": "door", "day": 1, "fan_off": true}):
		return "Switched off, the fan is still on."
	return ""


func test_b_shift_speak_only_once_met() -> String:
	return _with(func() -> String:
		for shift: String in ["none", "called", "met", "greeted"]:
			var gs: State = _at("door")
			if shift != "none":
				gs.quest_state[SticksCase.QUEST] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [ME], "done": -1}
			if shift in ["met", "greeted"]:
				var greeted: bool = shift == "greeted"
				gs.sticks_state = {"step": 5 if greeted else 3, "boots": true, "met": true, "read": greeted,
					"said": "who" if greeted else "", "day": 1 if greeted else -1}
			if SticksCase.problem(gs.sticks_state) != "" or SticksCase.stage_of(gs) != ("" if shift == "none" else shift):
				return "Invalid B Shift setup at %s." % shift
			var said: Array[String] = _said(gs)
			if _do(gs, "fan") != "":
				return "%s: the fan would not stop." % shift
			var initials: String = SP811.integer(roundi(SticksCase.num("YEARS") * _raw("days_a_year")))
			var voices: Array[String] = [
				"AGGIE: " + PuckerCase.line("say_fan_aggie"),
				"ODILE: " + PuckerCase.line("say_fan_odile"),
				"WENDELL: " + PuckerCase.line("say_fan_wendell").format({"initials": initials}),
			]
			var unmet: String = PuckerCase.line("say_fan_unmet")
			var met: bool = shift in ["met", "greeted"]
			for voice: String in voices:
				if said.count(voice) != (1 if met else 0):
					return "%s: B Shift said %s." % [shift, said]
			if said.count(unmet) != (0 if met else 1):
				return "%s: the voice on the extension: %s." % [shift, said]
			if not met and not gs.letters.any(func(row: Dictionary) -> bool: return row.who == "Unknown voice" and row.text == "Item nine is off? Well. I don't know what I'll do with my mornings."):
				return "The anonymous call did not make it into Messages."
			for name: String in ["aggie", "odile", "wendell"]:
				if unmet.containsn(name):
					return "The unmet voice names %s." % name
			if _do(gs, "gate") != "" or gs.pucker_stage != "q6":
				return "%s: the quest waited for B Shift: %s." % [shift, gs.pucker_state]
		return "")


func _bank(home: Vector2) -> Vector2:
	var way: Vector2 = ((home - PuckerLake.CENTER) / PuckerLake.RADII).normalized()
	return PuckerLake.CENTER + PuckerLake.RADII * way + (way / PuckerLake.RADII).normalized() * 0.6


func test_the_bream_bites_after_the_gate() -> String:
	return _with(func() -> String:
		var gs: State = _at("door", {"fan_off": true})
		var bank: Vector2 = _bank(PuckerLook.NORTH_MOUTH)
		_stand(gs, bank)
		if BREAM in Fishing.eligible(WATER, 99, Fishing.water(gs, ME, WATER)):
			return "The bream bit before the gate was shut."
		if _do(gs, "gate") != "":
			return "The gate would not shut."
		_stand(gs, bank)
		if not BREAM in Fishing.eligible(WATER, 99, Fishing.water(gs, ME, WATER)):
			return "No bream at the mouth after q6."
		return "")


func test_saves_keep_the_quest() -> String:
	return _with(func() -> String:
		var rows: Array = [
			["log", {"probes": ["7"]}], ["log", {"probes": ["9", "4"]}], ["door", {"fan_off": true}],
			["q5", {"miss": "first"}], ["q5", {"miss": "second"}], ["drains", {"miss": "four"}], ["drains", {"miss": "seven"}],
		]
		for home: String in PuckerCase.REFUGES:
			rows.append_array([["log", {"refuge": home}], ["q6", {"refuge": home}]])
		for mark: String in PuckerCase.ORDER:
			rows.append([mark, {}])
		for row: Array in rows:
			var gs: State = _at(row[0], row[1])
			var loaded: State = _farm()
			var why: String = loaded.farm_from_dict(_save(gs))
			if why != "" or loaded.pucker_state != gs.pucker_state:
				return "Failed reload of %s: %s %s" % [gs.pucker_state, why, loaded.pucker_state]
		var good: Dictionary = _save(_farm())
		var target: State = _farm()
		var bad: Array[Dictionary] = [
			{"mark": "log", "probes": ["4", "7", "9"]},
			{"mark": "log", "probes": ["4", "4"]},
			{"mark": "log", "probes": []},
			{"mark": "log", "probes": ["5"]},
			{"mark": "drains", "probes": ["4"]},
			{"mark": "door", "fan_off": false},
			{"mark": "door", "fan_off": 1},
			{"mark": "q6", "fan_off": true},
			{"mark": "drains", "miss": "first"},
			{"mark": "q5", "miss": "four"},
			{"mark": "door", "miss": "seven"},
		]
		for row: Dictionary in bad:
			row["day"] = 2
		for number: Variant in [NAN, INF, -INF, 1.5, 2.0, -1, PuckerCase.MAX_DAY + 1, 1e300]:
			for mark: String in ["q5", "log", "drains", "door", "q6"]:
				bad.append({"mark": mark, "day": number})
			bad.append({"mark": "q2", "day": 1, "weighed": number})
		for row: Dictionary in bad:
			good["pucker_state"] = row
			if target.farm_from_dict(good.duplicate(true)) == "":
				return "Bad save was loaded: %s" % row
		return "")
