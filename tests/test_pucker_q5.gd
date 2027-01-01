extends RefCounted
## Slice 485: One Drop at a Time and the refuge, played by pucker_do. Expected numbers are
## worked out here from the raw readings in data/pucker.json.

const State: GDScript = preload("res://scripts/autoload/GameState.gd")
const Walkers: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const ME: String = GameState.HOST_PLAYER_ID
const UP: String = "pucker_up"
const TEN: String = "ten_times_sourer"
const STONE: String = "the_stone_that_quit"
const LAKE: String = "how_much_lake"
const DROP: String = "one_drop_at_a_time"
const WATER: String = "pucker_lake"
const MAY_CHANGE: Array[String] = ["pucker_state", "quest_state", "quest_points", "lab_xp", "phone_log", "phone_count", "letters", "letter_log", "npc_moods"]

var _spare: Array[Node] = []


func _farm(level: int = 28) -> State:
	var gs: State = State.new()
	gs._set_up_farm(485)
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


func _do(gs: State, job: String, value: String = "") -> String:
	_stand(gs, PuckerCase.sound_at() if job == "pour" else PuckerCase.ODILE_AT)
	return gs.pucker_do(job, value, ME)


func _done_before(gs: State, ids: Array[String]) -> void:
	for id: String in ids:
		gs.quest_state[id] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [ME], "done": 1}


func _at(mark: String, extra: Dictionary = {}) -> State:
	var gs: State = _farm()
	_done_before(gs, [UP, TEN, STONE, LAKE])
	gs.pucker_state = {"mark": mark, "day": GameClock.get_day_index()}
	gs.pucker_state.merge(extra.duplicate(true), true)
	gs.update_quests()
	return gs


func _entry(gs: State, id: String) -> Dictionary:
	return gs.quest_state.get(id, {})


func _save(gs: State) -> Dictionary:
	return bytes_to_var(var_to_bytes(gs.farm_to_dict()))


func _raw(path: String) -> float:
	return DataManager.get_number(&"pucker", path, NAN)


func _curve() -> Array:
	return DataManager.get_value(&"pucker", "jar_curve", [])


## The mL of base at which the measured curve reads neutral.
func _neutral_ml() -> float:
	for point: Array in _curve():
		if is_equal_approx(float(point[1]), _raw("end_ph")):
			return float(point[0])
	return NAN


func _volume_m3() -> float:
	var total: float = 0.0
	for id: String in ["a", "b", "c", "d", "e"]:
		total += _raw("drop_raw/" + id) + _raw("line_short_m")
	return total * 4.0 * _raw("square_m") * _raw("square_m")


func _acid_mmol_l() -> float:
	return _neutral_ml() * _raw("base_mol_l") / _raw("jar_ml") * 1000.0


func _stone_kg(acid_mmol_l: float, acid_per_stone: float) -> float:
	return acid_mmol_l * _volume_m3() / acid_per_stone * _raw("limestone_g_mol") / 1000.0


func _dose_kg() -> float:
	return _stone_kg(_acid_mmol_l(), _raw("acid_per_stone")) / _raw("sack_pure")


func _doubt_pct() -> float:
	return sqrt(pow(_raw("doubt_volume_pct"), 2.0) + pow(_raw("doubt_acid_pct"), 2.0) + pow(_raw("doubt_purity_pct"), 2.0))


## Loose acid only, sack taken as pure, right, tube start forgotten, one acid per stone.
func _kg_choices() -> Array[String]:
	var two: float = _raw("acid_per_stone")
	var loose: float = pow(10.0, -float(_curve()[0][1])) * 1000.0
	var ml: float = _neutral_ml()
	return [
		"%.1f" % (_stone_kg(loose, two) / _raw("sack_pure")),
		"%.1f" % _stone_kg(_acid_mmol_l(), two),
		"%.1f" % _dose_kg(),
		"%.1f" % (_dose_kg() * (ml + _raw("tube_start_ml")) / ml),
		"%.1f" % (_stone_kg(_acid_mmol_l(), 1.0) / _raw("sack_pure")),
	]


func _stop(taps: int) -> String:
	return "%.1f" % (_raw("tube_start_ml") + _neutral_ml() + taps * _raw("tap_ml"))


func _step(gs: State, job: String, value: String, mark: String) -> String:
	var why: String = _do(gs, job, value)
	if why != "":
		return "%s '%s' was refused: %s" % [job, value, why]
	if gs.pucker_stage != mark:
		return "%s '%s' left the mark at %s, not %s." % [job, value, gs.pucker_stage, mark]
	var steps: Array[String] = ["titrated", "dosed", "refuge", "q5"]
	if _entry(gs, DROP).get("steps_done", []) != steps.slice(0, steps.find(mark) + 1):
		return "%s did not tick off at once: %s." % [mark, _entry(gs, DROP)]
	return ""


func test_the_numbers_come_from_the_parts() -> String:
	for point: Array in _curve():
		if not is_equal_approx(PuckerCase.jar_ph(float(point[0])), float(point[1])):
			return "jar_ph(%s) gave %s, not %s." % [point[0], PuckerCase.jar_ph(float(point[0])), point[1]]
	if not is_equal_approx(PuckerCase.jar_ph(_neutral_ml() * 0.5), 4.4):
		return "The jar at half the dose reads %f, not 4.4." % PuckerCase.jar_ph(_neutral_ml() * 0.5)
	if not is_equal_approx(PuckerCase.dose_ml(), _neutral_ml()):
		return "dose_ml gave %f, not %f." % [PuckerCase.dose_ml(), _neutral_ml()]
	if not is_equal_approx(_acid_mmol_l(), 2.0) or not is_equal_approx(PuckerCase.jar_acid_mmol_l(), _acid_mmol_l()):
		return "The jar's acid is %f (case %f), not 2.00." % [_acid_mmol_l(), PuckerCase.jar_acid_mmol_l()]
	if "%.1f" % _dose_kg() != "37.7" or not is_equal_approx(PuckerCase.dose_kg(), _dose_kg()):
		return "The dose is %f kg (case %f), not 37.7." % [_dose_kg(), PuckerCase.dose_kg()]
	if "%.1f" % _doubt_pct() != "4.6" or "%.1f" % (_doubt_pct() * _raw("safety")) != "9.2" or not is_equal_approx(PuckerCase.doubt_pct(), _doubt_pct()):
		return "The doubts give %f and %f (case %f)." % [_doubt_pct(), _doubt_pct() * _raw("safety"), PuckerCase.doubt_pct()]
	if PuckerCase.dose_choices() != _kg_choices():
		return "The kg choices are %s, not %s." % [PuckerCase.dose_choices(), _kg_choices()]
	var total: float = _raw("doubt_volume_pct") + _raw("doubt_acid_pct") + _raw("doubt_purity_pct")
	var sure: Array[String] = [str(roundi(total)), "%.1f" % _doubt_pct(), "%.1f" % (total / 3.0)]
	if PuckerCase.doubt_choices() != sure:
		return "The percent choices are %s, not %s." % [PuckerCase.doubt_choices(), sure]
	var lead: String = PuckerCase.view({"mark": "dosed", "day": 1}).lead
	for word: String in ["%s %%" % SP811.number(_doubt_pct() * _raw("safety"), 1), "%s mmol of acid per liter" % SP811.number(_acid_mmol_l(), 2)]:
		if not word in lead or "{" in lead:
			return "The explanation after the dose is missing %s: %s." % [word, lead]
	return ""


func test_the_quest_plays_through() -> String:
	return _with(func() -> String:
		var gs: State = _at("q4")
		if _entry(gs, DROP).is_empty():
			return "One Drop at a Time should be open at q4."
		var said: Array[String] = []
		gs.phone_message.connect(func(text: String) -> void: said.append(text))
		var before: Dictionary = _save(gs)
		var xp: int = gs.lab_xp
		var cr: int = gs.credits
		var why: String = _step(gs, "titrate", _stop(0), "titrated")
		if why != "":
			return why
		why = _step(gs, "dose", "%s:%.1f" % [_kg_choices()[2], _doubt_pct()], "dosed")
		if why != "":
			return why
		var spread: float = _dose_kg() * _doubt_pct() * _raw("safety") / 100.0
		var dosed: String = PuckerCase.line("done_dosed").format({"kg": SP811.number(_dose_kg(), 1), "spread": SP811.number(spread, 1)})
		if not dosed in "\n".join(said):
			return "Odile did not give the dose and its spread: %s" % [said]
		# The drip, so that a choice lost on the way can't pass for the cove.
		why = _step(gs, "refuge", "drip", "refuge")
		if why != "" or gs.pucker_state.get("refuge") != "drip":
			return "The refuge was not built: %s %s" % [why, gs.pucker_state]
		why = _do(gs, "guess", "half")
		if why != "" or gs.pucker_stage != "refuge" or gs.pucker_state.get("guess") != "half":
			return "The guess was not taken: '%s' %s" % [why, gs.pucker_state]
		said.clear()
		why = _step(gs, "pour", "", "q5")
		if why != "":
			return why
		var poured: String = PuckerCase.line("done_q5").format({"half_kg": SP811.number(_dose_kg() * 0.5, 1), "half_ph": SP811.number(PuckerCase.jar_ph(_neutral_ml() * 0.5), 1)})
		if not poured in "\n".join(said):
			return "Odile did not say what the first half did: %s" % [said]
		if gs.pucker_state != {"mark": "q5", "day": GameClock.get_day_index(), "refuge": "drip"}:
			return "The lake ended as %s." % gs.pucker_state
		var points: int = int((gs.quest_points.get(ME, {}) as Dictionary).get(DROP, 0))
		if int(_entry(gs, DROP)["done"]) < 0 or gs.lab_xp - xp != 110 or gs.credits != cr or points != 1:
			return "Want 110 lab XP, 0 CR and 1 point: %d XP, %d CR, %d points." % [gs.lab_xp - xp, gs.credits - cr, points]
		if PuckerCase.stage(gs.pucker_state) != 5:
			return "The lake is not at stage 5."
		var after: Dictionary = _save(gs)
		for key: String in after:
			if not key in MAY_CHANGE and after[key] != before.get(key):
				return "The quest changed %s." % key
		return "")


func test_three_stops_are_good_and_one_tap_past_them_is_free() -> String:
	return _with(func() -> String:
		for taps: int in [-1, 0, 1]:
			var gs: State = _at("q4")
			var why: String = _step(gs, "titrate", _stop(taps), "titrated")
			if why != "":
				return why
		for row: Array in [[-2, "titrate_short"], [2, "titrate_over"]]:
			var gs: State = _at("q4")
			var before: Dictionary = _save(gs)
			var now: float = GameClock.elapsed_days
			var why: String = _do(gs, "titrate", _stop(row[0]))
			if why == "" or why != PuckerCase.line(row[1]):
				return "%s gave '%s'." % [_stop(row[0]), why]
			if _save(gs) != before or GameClock.elapsed_days != now:
				return "The refused stop %s changed something." % _stop(row[0])
		return "")


func test_each_wrong_dose_costs_an_hour_and_has_its_own_hint() -> String:
	return _with(func() -> String:
		var kgs: Array[String] = _kg_choices()
		var right: String = "%.1f" % _doubt_pct()
		var hints: Array[String] = []
		var wrong: Dictionary = {
			kgs[0] + ":7": "loose", kgs[1] + ":" + right: "sack", kgs[4] + ":2.3": "two",
			kgs[2] + ":7": "added", kgs[3] + ":2.3": "averaged",
		}
		for value: String in wrong:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 7.0)
			var gs: State = _at("titrated")
			var was: float = GameClock.elapsed_days
			var why: String = _do(gs, "dose", value)
			var took: float = (GameClock.elapsed_days - was) * 24.0
			if why != "" or gs.pucker_stage != "titrated" or not is_equal_approx(took, 1.0):
				return "%s gave '%s', stage %s, took %f h." % [value, why, gs.pucker_stage, took]
			var hint: String = PuckerCase.view(gs.pucker_state)["hint"]
			if gs.pucker_state.get("miss") != wrong[value] or hint != PuckerCase.hint(wrong[value]):
				return "Expected %s for %s, got %s." % [wrong[value], value, gs.pucker_state]
			if hint == "" or "{" in hint or hint in hints:
				return "Bad or repeated hint for %s: '%s'" % [value, hint]
			hints.append(hint)
		# An hour that would run past 06:00 is refused whole: no hint, no time gone.
		var late: State = _at("titrated")
		GameClock.morning_waits = true
		GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 5.5)
		var held: float = GameClock.elapsed_days
		var kept: Dictionary = _save(late)
		var why_late: String = _do(late, "dose", kgs[0] + ":7")
		if why_late != State.NO_TIME_TONIGHT or GameClock.elapsed_days != held or _save(late) != kept:
			return "A wrong dose at 05:30 gave '%s' and %s." % [why_late, late.pucker_state]
		GameClock.morning_waits = false
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 7.0)
		# The tube's start forgotten is near enough, and Odile says so.
		var near: State = _at("titrated")
		var said: Array[String] = []
		near.phone_message.connect(func(text: String) -> void: said.append(text))
		var why_near: String = _step(near, "dose", kgs[3] + ":" + right, "dosed")
		if why_near != "":
			return why_near
		var forgot: String = PuckerCase.line("say_forgot").format({"start": SP811.number(_raw("tube_start_ml"), 2), "kg": SP811.number(_dose_kg(), 1)})
		if not forgot in "\n".join(said):
			return "Odile did not mention the tube's start: %s" % [said]
		return "")


func test_all_three_guesses_are_free() -> String:
	return _with(func() -> String:
		for guess: String in ["half", "less", "more"]:
			var gs: State = _at("refuge", {"refuge": "cove"})
			var now: float = GameClock.elapsed_days
			var credits: int = gs.credits
			if not PuckerCase.bench_open(gs) or not PuckerCase.use_at(gs, PuckerCase.sound_at()).is_empty():
				return "Before the guess, the bench should be open and the shore quiet."
			var why: String = _do(gs, "guess", guess)
			if why != "" or gs.pucker_state.get("guess") != guess or gs.pucker_stage != "refuge":
				return "Guess %s: '%s' %s" % [guess, why, gs.pucker_state]
			if GameClock.elapsed_days != now or gs.credits != credits or gs.pucker_state.has("miss"):
				return "Guess %s was not free." % guess
			var use: Dictionary = PuckerCase.use_at(gs, PuckerCase.sound_at())
			if PuckerCase.bench_open(gs) or use.get("job") != "pour" or use.get("value") != "" or use.get("verb") != PuckerCase.line("verb_pour"):
				return "Guess %s left the wrong prompt: %s." % [guess, use]
			if not PuckerCase.use_at(gs, PuckerCase.sound_at() + Vector2.RIGHT * (PuckerCase.SOUND_M + 0.1)).is_empty():
				return "The pour was offered too far from the sounding place."
			if _do(gs, "refuge", "drip") != "" or gs.pucker_state.get("guess") != guess or gs.pucker_refuge != "drip":
				return "Moving after a guess lost it: %s." % gs.pucker_state
		return "")


func test_every_refusal_is_free() -> String:
	return _with(func() -> String:
		var chair: Vector2 = PuckerCase.ODILE_AT
		var sound: Vector2 = PuckerCase.sound_at()
		var cove: Dictionary = {"refuge": "cove"}
		var ready: Dictionary = {"refuge": "cove", "guess": "half"}
		var rows: Array = [
			["q4", "dose", "37.7:4.6", chair, "not_yet"],
			["q4", "refuge", "cove", chair, "not_yet"],
			["dosed", "guess", "half", chair, "not_yet"],
			["dosed", "pour", "", sound, "not_yet"],
			["titrated", "titrate", "10.3", chair, "done_already"],
			["q5", "pour", "", sound, "done_already", "", cove],
			["q5", "refuge", "drip", chair, "done_already", "", cove],
			["q4", "titrate", "10.3", sound, "too_far"],
			["refuge", "guess", "half", sound, "too_far", "", cove],
			["refuge", "pour", "", chair, "sound_far", "", ready],
			["refuge", "pour", "", sound, "on_foot", "rover", ready],
			["q4", "titrate", "10.35", chair, "bad_value"],
			["q4", "titrate", "0.2", chair, "bad_value"],
			["q4", "titrate", "11.4", chair, "bad_value"],
			["titrated", "dose", "37.7", chair, "bad_value"],
			["titrated", "dose", "40.0:4.6", chair, "bad_value"],
			["titrated", "dose", "37.7:5", chair, "bad_value"],
			["dosed", "refuge", "pond", chair, "bad_value"],
			["refuge", "guess", "lots", chair, "bad_value", "", cove],
			["refuge", "pour", "all", sound, "bad_value", "", ready],
			["refuge", "refuge", "cove", chair, "refuge_same", "", cove],
			["refuge", "guess", "less", chair, "done_already", "", ready],
			["refuge", "pour", "", sound, "pour_unguessed", "", cove],
			["q4", "titrate", "10.3", chair, "not_asked", "closed"],
			["refuge", "pour", "", sound, "not_asked", "closed", ready],
		]
		for row: Array in rows:
			var odd: String = row[5] if row.size() > 5 else ""
			var gs: State = _at(row[0], row[6] if row.size() > 6 else {})
			if odd == "closed":
				gs.quest_state.erase(DROP)
			_stand(gs, row[3])
			if odd == "rover":
				gs.walkers_node.out.erase(ME)
			var before: Dictionary = _save(gs)
			var now: float = GameClock.elapsed_days
			var got: String = gs.pucker_do(row[1], row[2], ME)
			if got == "" or got != PuckerCase.line(row[4]):
				return "%s: got '%s', not '%s'." % [row, got, PuckerCase.line(row[4])]
			if _save(gs) != before or GameClock.elapsed_days != now:
				return "%s was refused and changed something." % [row]
		return "")


func test_the_gate() -> String:
	return _with(func() -> String:
		# Level, mark, the quests done before, then whether this one is there.
		for row: Array in [
			[27, "q4", [UP, TEN, STONE, LAKE], false],
			[28, "q3", [UP, TEN, STONE], false],
			[28, "q4", [UP, TEN, STONE, LAKE], true],
		]:
			var gs: State = _farm(row[0])
			var before: Array[String] = []
			before.assign(row[2])
			_done_before(gs, before)
			gs.pucker_state = {"mark": row[1], "day": 1}
			gs.update_quests()
			if gs.quest_state.has(DROP) != row[3]:
				return "Level %d with %s done opened it: %s." % [row[0], row[2], gs.quest_state.has(DROP)]
		return "")


## A spot on the bank beside a home of the fish.
func _bank(home: Vector2) -> Vector2:
	var way: Vector2 = ((home - PuckerLake.CENTER) / PuckerLake.RADII).normalized()
	return PuckerLake.CENTER + PuckerLake.RADII * way + (way / PuckerLake.RADII).normalized() * 0.6


func _bites(gs: State, at: Vector2) -> Array[String]:
	_stand(gs, at)
	return Fishing.eligible(WATER, 99, Fishing.water(gs, ME, WATER))


func test_the_five_are_always_within_reach_of_the_shore() -> String:
	return _with(func() -> String:
		var weird: Array[String] = PuckerFish.IDS.slice(0, 5)
		var banks: Dictionary = {"cove": _bank(PuckerLook.REFUGE_AT), "drip": _bank(PuckerLook.DRIP_AT)}
		var gs: State = _farm()
		# Before the pour the whole lake has all five, chosen home or not.
		for state: Dictionary in [{"mark": "q4"}, {"mark": "titrated"}, {"mark": "dosed"}, {"mark": "refuge", "refuge": "cove"}, {"mark": "refuge", "refuge": "drip"}]:
			state["day"] = 1
			gs.pucker_state = state
			for at: Vector2 in [banks["cove"], banks["drip"], PuckerLook.DOCK_AT, PuckerLook.NORTH_MOUTH]:
				var got: Array[String] = _bites(gs, at)
				for id: String in weird:
					if not id in got:
						return "%s is missing at %s in %s." % [id, at, state]
		for home: String in banks:
			var other: String = "drip" if home == "cove" else "cove"
			for mark: String in ["q5", "q6", "q7"]:
				gs.pucker_state = {"mark": mark, "day": 1, "refuge": home}
				var here: Array[String] = _bites(gs, banks[home])
				if not Fishing.at_spot(gs, ME, WATER) or here != weird:
					return "%s at %s: the refuge's bank gives %s." % [home, mark, here]
				var words: String = Fishing.water_text(gs, ME, WATER)
				if home == "drip" and words != "The water under the old drain's roof is still red and sour.":
					return "The Drip says '%s'." % words
				if mark == "q5" and not ("roof" if home == "drip" else "floats") in PuckerCase.now_line(gs):
					return "Odile missed the home at %s." % home
				var there: Array[String] = _bites(gs, banks[other])
				if Fishing.water(gs, ME, WATER)["side"] != "open" or not Fishing.at_spot(gs, ME, WATER):
					return "%s at %s: the other bank is not open water." % [home, mark]
				for id: String in weird.slice(1):
					if id in there:
						return "%s at %s: %s still bites at the other place." % [home, mark, id]
		return "")


func test_saves_keep_the_quest() -> String:
	return _with(func() -> String:
		for row: Array in [
			["q4", {}], ["titrated", {}], ["titrated", {"miss": "sack"}], ["dosed", {}],
			["refuge", {"refuge": "cove"}], ["refuge", {"refuge": "drip"}], ["refuge", {"refuge": "drip", "guess": "more"}],
			["q5", {"refuge": "cove"}], ["q5", {"refuge": "drip"}], ["log", {"refuge": "cove"}], ["log", {"refuge": "drip"}],
		]:
			var gs: State = _at(row[0], row[1])
			var loaded: State = _farm()
			var why: String = loaded.farm_from_dict(_save(gs))
			if why != "" or loaded.pucker_state != gs.pucker_state:
				return "Failed reload of %s: %s %s" % [gs.pucker_state, why, loaded.pucker_state]
		for mark: String in PuckerCase.ORDER:
			var legacy: Dictionary = {"mark": mark, "day": 1}
			var built: bool = PuckerCase.ORDER.find(mark) >= PuckerCase.ORDER.find("refuge")
			if PuckerCase.refuge_of(legacy) != ("cove" if built else ""):
				return "Wrong default refuge at %s." % mark
			for home: String in ["drip", "cove"]:
				var state: Dictionary = legacy.duplicate()
				state["refuge"] = home
				if PuckerCase.problem(state).is_empty() != built:
					return "Wrong save rule for %s." % state
				if built:
					var features: Array = PuckerCase.features(state)
					if features.count("refuge") != int(home == "cove") or features.count("refuge_drip") != int(home == "drip"):
						return "Wrong features at %s: %s." % [state, features]
		var good: Dictionary = _save(_farm())
		var target: State = _farm()
		for bad: Dictionary in [
			{"mark": "q5", "refuge": "cove", "guess": "half"},
			{"mark": "dosed", "refuge": "cove"},
			{"mark": "refuge", "refuge": "pond"},
			{"mark": "q5", "refuge": ""},
			{"mark": "refuge", "refuge": "cove", "guess": "lots"},
			{"mark": "q4", "miss": "loose"},
		]:
			bad["day"] = 2
			good["pucker_state"] = bad
			if target.farm_from_dict(good.duplicate(true)) == "":
				return "Bad save was loaded: %s" % bad
		return "")
