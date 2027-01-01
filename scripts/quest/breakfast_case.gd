class_name BreakfastCase
extends RefCounted
## Breakfast at Sunset (slice 472). The player catches both of the relay's signals, sets the spare to the
## relay's count, and then says which of its two faults moved breakfast (slice 1235).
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
	return line("first" if index == 0 else "next") % SP811.number(readings()[index].spare_s, 0)


## Two players share the numbers: Pim has the spare's count and Ballast's screen has the relay's. Alone,
## Ballast calls it over.
static func shares(farm: Node) -> bool:
	return farm.breakfast_stage == "read_two" and farm.players_present().size() > 1


static func relay_words(farm: Node) -> String:
	return line("relay_friend") if shares(farm) else line("relay_alone") % SP811.number(elapsed("relay_s"), 0)


static func relay_call() -> String:
	return line("relay_call") % SP811.number(elapsed("relay_s"), 0)


## One of the page's jobs for HandWork: catch the signal, turn the day ring, slow the rate.
static func job(id: String) -> Dictionary:
	var row: Dictionary = DataManager.get_value(TABLE, "jobs/" + id, {})
	var middle: float = { "day": shortfall(), "rate": gain() }.get(id, row.get("middle", 0.0))
	return { "id": id, "read": id, "kind": row.kind, "top": row.top, "rate": row.rate, "from": middle - row.give,
		"to": middle + row.give, "key": line(id + "_do"), "off_key": line(id + "_tap"), "low": line(id + "_low"), "high": line(id + "_high") }


## The day's shortfall in minutes and seconds.
static func _day_gap() -> Array:
	return [SP811.number(floorf(shortfall() / 60.0), 0), SP811.number(fmod(shortfall(), 60.0), 0)]


static func turned(which: String) -> String:
	return line("day_done") % _day_gap() if which == "day" else line("rate_done") % SP811.number(gain(), 0)


static func question() -> String:
	return line("question") % Shuttle.span_text(number("wrong_hours"))


static func choice(which: String) -> String:
	return line("pick_day") % _day_gap() if which == "day" else line("pick_rate") % SP811.number(gain(), 0)


## What an answer sends: how far off the fault that moved breakfast was, then the other one.
static func pair(which: String) -> Array:
	return [shortfall(), gain()] if which == "day" else [gain(), shortfall()]


static func verdict() -> String:
	return line("solved") % (_day_gap() + [SP811.number(gain(), 0)])


## The crew eats outside every morning from the day after the clock was put right.
static func served(farm: Node) -> bool:
	var done := int(farm.quest_state.get(QUEST_ID, {}).get("done", -1))
	var hours: Array = DataManager.get_value(TABLE, "breakfast_hours", [6, 10])
	return done >= 0 and GameClock.get_day_index() > done and GameClock.get_hour() >= hours[0] and GameClock.get_hour() < hours[1]


static func sit_down() -> String:
	return line("served")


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
	if why == "" and [short_s, gain_s] not in [pair("day"), pair("rate")]:
		why = line("invalid")
	if why != "":
		return { "ok": false, "line": why }
	if [short_s, gain_s] != pair("day"):
		var cost := number("wrong_hours") / GameClock.HOURS_PER_DAY
		if GameClock.waits_within(cost):
			return { "ok": false, "line": GameState.NO_TIME_TONIGHT }
		GameClock.advance(cost)
		return { "ok": true, "line": line("wrong") % [SP811.number(gain(), 0), SP811.number(gain() * 30.0 / 60.0, 0)] }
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
