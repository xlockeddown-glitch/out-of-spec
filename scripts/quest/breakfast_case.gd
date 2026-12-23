class_name BreakfastCase
extends RefCounted
## Breakfast at Sunset (slice 472). Both records are already in the galley log.
## Only the last completed step needs saving. A guest never supplies a reading.

const TABLE: StringName = &"breakfast_at_sunset"
const QUEST_ID: String = "breakfast_at_sunset"
const QUESTS: Array[String] = [QUEST_ID]
const STAGES: Array[String] = ["", "offered", "read_one", "read_two", "solved", "told"]
const KEEPER: String = "pim"


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, "lines/" + key, ""))


static func number(key: String) -> float:
	return DataManager.get_number(TABLE, key, 0.0)


static func readings() -> Array:
	return DataManager.get_value(TABLE, "signals", [])


static func elapsed(counter: String) -> float:
	var log_rows := readings()
	return float(log_rows[1][counter]) - float(log_rows[0][counter])


static func shortfall() -> float:
	return elapsed("relay_s") - number("earth_day_s")


static func gain() -> float:
	return elapsed("spare_s") - elapsed("relay_s")


static func reading(index: int) -> String:
	var row: Dictionary = readings()[index]
	return line("first" if index == 0 else "next") % [SP811.number(row.relay_s, 0), SP811.number(row.spare_s, 0)]


static func verdict() -> String:
	var short_s := shortfall()
	return line("solved") % [SP811.number(short_s, 0), SP811.number(floorf(short_s / 60.0), 0),
		SP811.number(fmod(short_s, 60.0), 0), SP811.number(gain(), 0), SP811.number(gain() / elapsed("relay_s") * 1e6, 0)]


static func _shown(value: float) -> String:
	return SP811.number(value, 0 if value == roundf(value) else 1)


## Empty for a correct pair. Compare each difference with the reference, never
## with a rounded rate in parts per million.
static func hint(short_s: float, gain_s: float) -> String:
	var day_gap := shortfall()
	var fast := gain()
	var day_tol := number("short_tolerance_s")
	var rate_tol := number("gain_tolerance_s")
	if short_s < 0.0 or gain_s < 0.0:
		return line("negative") % _shown(short_s if short_s < 0.0 else gain_s)
	if absf(short_s - fast) <= rate_tol and absf(gain_s - day_gap) <= day_tol:
		return line("swapped") % [_shown(short_s), _shown(gain_s)]
	for value: float in [short_s, gain_s]:
		if absf(value - day_gap - fast) <= day_tol:
			return line("mixed") % _shown(value)
	if absf(short_s - day_gap) > day_tol:
		return line("miss_short") % _shown(short_s)
	if absf(gain_s - fast) > rate_tol:
		return line("miss_gain") % _shown(gain_s)
	return ""


static func open(farm: Node) -> bool:
	return farm.quest_state.has(QUEST_ID) and not QuestEngine.is_done(farm, QUEST_ID)


static func has_log(farm: Node) -> bool:
	return open(farm) and farm.breakfast_stage in ["offered", "read_one", "read_two", "solved"]


static func reach_problem(farm: Node, who: String, crew: String, slack: float = 0.0) -> String:
	if not open(farm):
		return line("not_asked")
	var at := ClaimCase.foot_of(farm, who)
	if not at.is_finite():
		return line("on_foot")
	return "" if at.distance_to(SecondCase.spot(crew)) <= SecondCase.REACH_M + slack else line("too_far")


static func _guard(farm: Node, who: String, crew: String, expected: String) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	if farm.breakfast_stage != expected:
		return line("changed")
	return reach_problem(farm, who, crew)


static func _step(farm: Node, stage: String) -> void:
	farm.breakfast_stage = stage
	farm.breakfast_changed.emit()
	if QuestEngine.update(farm, farm.players_present(), false):
		farm.quests_changed.emit()


## Ondine's conversation has a topic before the first reading and after the solution.
static func talk(farm: Node, stage: String, who: String) -> String:
	var why := _guard(farm, who, SecondCase.NPC, stage)
	if why != "":
		return why
	match stage:
		"":
			_step(farm, "offered")
			farm.post_phone(line("pim"))
			return line("offered")
		"solved":
			_step(farm, "told")
			farm.post_phone(line("trim"))
			farm.post_phone(line("thanks"))
			return line("told")
	return line("changed")


static func read_signal(farm: Node, stage: String, who: String) -> Dictionary:
	var why := _guard(farm, who, KEEPER, stage)
	if why != "" or stage not in ["offered", "read_one"]:
		return { "ok": false, "line": why if why != "" else line("changed") }
	_step(farm, "read_one" if stage == "offered" else "read_two")
	return { "ok": true, "line": reading(0 if stage == "offered" else 1) }


static func answer(farm: Node, short_s: float, gain_s: float, who: String) -> Dictionary:
	var why := _guard(farm, who, KEEPER, "read_two")
	if why == "" and (not is_finite(short_s) or not is_finite(gain_s) or maxf(absf(short_s), absf(gain_s)) > elapsed("spare_s")):
		why = line("invalid")
	if why != "":
		return { "ok": false, "line": why }
	var miss := hint(short_s, gain_s)
	if miss != "":
		var cost := number("wrong_hours") / GameClock.HOURS_PER_DAY
		if GameClock.waits_within(cost):
			return { "ok": false, "line": GameState.NO_TIME_TONIGHT }
		GameClock.advance(cost)
		return { "ok": true, "line": miss }
	_step(farm, "solved")
	return { "ok": true, "line": verdict() }


## Saves use the fixed sequence, independent of today's clock settings.
static func problem(stage: Variant, quests: Dictionary) -> String:
	var bad := "'breakfast_stage' disagrees with the galley log."
	if not stage is String or stage not in STAGES:
		return bad
	var entry: Dictionary = quests.get(QUEST_ID, {})
	if entry.get("steps_done", []) != STAGES.slice(1, STAGES.find(stage) + 1):
		return bad
	return "" if (int(entry.get("done", -1)) >= 0) == (stage == "told") else bad
