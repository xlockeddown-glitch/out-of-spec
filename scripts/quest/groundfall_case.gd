class_name GroundfallCase
extends RefCounted
## Bad Air, Good Ground (slice 416), the first quest of the Groundfall line. Four people
## came down in a laundry pod. Their CO2 monitor was set up at the pod's lower pressure,
## so in a shelter at 100 kPa it reads high by one factor. A zero bottle and a span bottle
## tell that factor from a fixed offset. Everyone sees the same numbers, so nothing here is
## secret; only the host moves the state. Numbers and lines: data/groundfall.json.

const TABLE: StringName = &"groundfall"
const QUEST: String = "bad_air_good_ground"
## Flat open ground west of the farm, off the roads and clear of every other quest site (test_groundfall_camp.gd).
const CENTER := Vector2(-84.0, -4.0)
const FOOTPRINT := Vector2(6.0, 6.0)  # Half sizes, m. West of the old land, where no ore is drawn.
const HATCH_AT := Vector2(-84.0, -3.5)
const KEYS: Array[String] = ["step", "reads", "air", "why", "day"]
## The three things the monitor can read, then the two pressures.
const MONITOR_READS: Array[String] = ["shelter", "zero", "span"]
const PRESSURE_READS: Array[String] = ["here", "card"]
const PEOPLE: Array[String] = ["tamsin", "ferro", "posy", "dov"]
const FITS: Array[String] = ["offset", "gain"]
const WHYS: Array[String] = ["pressure", "battery", "ground"]
const DEFAULTS: Dictionary = { "TRUE_PPM": 4000, "SPAN_PPM": 2000, "LIMIT_PPM": 5000, "STEP_PPM": 10,
	"SETUP_KPA": 70, "HERE_KPA": 100, "U_READ_PPM": 120, "U_ZERO_PPM": 30, "U_BOTTLE_PCT": 2,
	"NEAR_PPM": 50, "WRONG_H": 1, "REACH_M": 4.5 }
const AIR_MOST: int = 1000000  # A million molecules in a million.


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, float(DEFAULTS[key]))


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func reads_all() -> Array[String]:
	return MONITOR_READS + PRESSURE_READS


## "" until Odalys has called about the pod. Every later stage is kept in the state.
static func stage_of(farm: Node) -> String:
	var state: Dictionary = farm.groundfall_state
	if state.is_empty():
		return "called" if farm.quest_state.has(QUEST) else ""
	if int(state.day) >= 0:
		return "landed"
	if bool(state.why):
		return "explained"
	if int(state.air) > 0:
		return "solved"
	if not "shelter" in state.reads:
		return "met"
	return "spanned" if "zero" in state.reads and "span" in state.reads else "read"


static func has_read(state: Dictionary, what: String) -> bool:
	return what in state.get("reads", [])


# --- The sums -----------------------------------------------------------------

## An NDIR monitor counts CO2 molecules, so its reading rises with pressure by about this.
static func gain() -> float:
	return num("HERE_KPA") / num("SETUP_KPA")


## What the monitor shows in the shelter (CO2 really at TRUE_PPM) or on a bottle.
static func shown_ppm(what: String) -> float:
	var real: float = { "shelter": num("TRUE_PPM"), "zero": 0.0, "span": num("SPAN_PPM") }[what]
	return snappedf(real * gain(), num("STEP_PPM"))


static func kpa(what: String) -> float:
	return num("HERE_KPA") if what == "here" else num("SETUP_KPA")


static func _root(parts: Array[float]) -> float:
	var sum: float = 0.0
	for part: float in parts:
		sum += part * part
	return sqrt(sum)


static func bottle_doubt() -> float:
	return num("SPAN_PPM") * num("U_BOTTLE_PCT") / 100.0


## The reading if the monitor were wrong by a fixed amount: { air, doubt }, doubt at k = 2.
static func as_offset() -> Dictionary:
	return { "air": shown_ppm("shelter") - (shown_ppm("span") - num("SPAN_PPM")),
		"doubt": _root([num("U_READ_PPM"), num("U_READ_PPM"), bottle_doubt()]) }


## The reading if the monitor is wrong by one factor and its zero is right: { air, doubt }.
static func as_gain() -> Dictionary:
	var shelter: float = shown_ppm("shelter")
	var span: float = shown_ppm("span")
	var ppm: float = shelter * num("SPAN_PPM") / span
	return { "air": ppm, "doubt": _root([ppm * num("U_READ_PPM") / shelter, ppm * num("U_READ_PPM") / span,
		ppm * num("U_BOTTLE_PCT") / 100.0, num("U_ZERO_PPM") * num("SPAN_PPM") / span * (shelter / span - 1.0)]) }


## True when the whole band is under the limit.
static func clears(result: Dictionary) -> bool:
	return float(result.air) + float(result.doubt) < num("LIMIT_PPM")


## "3990 ± 200", both to 10 µmol/mol.
static func band_text(result: Dictionary) -> String:
	return "%s ± %s" % [SP811.number(snappedf(result.air, 10.0), 0), SP811.number(snappedf(result.doubt, 10.0), 0)]


## What is said over a reading, with its numbers.
static func read_line(what: String) -> String:
	var said: String = line("read_" + what)
	if what in PRESSURE_READS:
		return said % SP811.number(kpa(what), 0)
	var shown: String = SP811.number(shown_ppm(what), 0)
	return said % ([SP811.number(num("SPAN_PPM"), 0), shown] if what == "span" else [shown])


# --- Doing it -----------------------------------------------------------------

## "" when `who` stands at the pod's hatch, on foot. Guests ask this for their own screen.
static func reach_problem(farm: Node, who: String, slack: float = 0.0) -> String:
	if stage_of(farm) == "":
		return line("not_yet")
	var foot: Vector2 = ClaimCase.foot_of(farm, who)
	if not foot.is_finite():
		return line("on_foot")
	return "" if foot.distance_to(HATCH_AT) <= num("REACH_M") + slack else line("too_far")


static func _guard(farm: Node, who: String, step: int) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	var why: String = reach_problem(farm, who)
	if why == "" and step != int(farm.groundfall_state.get("step", 0)) and (step != -1 or who != farm.HOST_PLAYER_ID):
		why = line("moved_on")
	if why == "" and stage_of(farm) == "landed":
		why = line("landed_already")
	return why


static func _reply(farm: Node, ok: bool, said: String) -> Dictionary:
	return { "ok": ok, "line": said, "step": int(farm.groundfall_state.get("step", 0)) }


## The answer names its sound, because a guest can hear back before the new state arrives.
static func _done(farm: Node, said: String, sound: String) -> Dictionary:
	farm.groundfall_state.step += 1
	farm.groundfall_changed.emit()
	farm.claim_quests()
	var reply: Dictionary = _reply(farm, true, said)
	reply["sound"] = sound  # A plain key: the wire takes no StringName.
	return reply


## One job at the hatch: "meet" Tamsin, take a reading (reads_all, in any order), or "sign".
static func do_step(farm: Node, who: String, job: String, step: int = -1) -> Dictionary:
	var why: String = _guard(farm, who, step)
	if why == "" and job != "meet" and job != "sign" and job not in reads_all():
		why = line("bad_job")
	if why != "":
		return _reply(farm, false, why)
	var state: Dictionary = farm.groundfall_state
	if job == "meet":
		if not state.is_empty():
			return _reply(farm, false, line("moved_on"))
		farm.groundfall_state = { "step": 0, "reads": [], "air": 0, "why": false, "day": -1 }
		return _done(farm, line("met"), "page")
	if state.is_empty():
		return _reply(farm, false, line("meet_first"))
	if job == "sign":
		if not bool(state.why):
			return _reply(farm, false, line("sign_early"))
		state.day = GameClock.get_day_index()
		return _done(farm, line("signed"), "good")
	if has_read(state, job):
		return _reply(farm, false, line("moved_on"))
	(state.reads as Array).append(job)
	return _done(farm, read_line(job), "read")


## An answer on the card: "fit" (offset or gain, with the corrected ppm) or "why" (one of
## WHYS). A wrong one costs WRONG_H of the day and earns a hint, never a dead end. It moves
## the card's step on too, so the same answer sent twice is only charged once.
static func answer(farm: Node, who: String, question: String, choice: String, ppm: int, step: int = -1) -> Dictionary:
	var why: String = _guard(farm, who, step)
	var state: Dictionary = farm.groundfall_state
	var stage: String = stage_of(farm)
	if why == "":
		if state.is_empty():
			why = line("meet_first")
		elif question == "fit" and choice in FITS:
			if stage in ["solved", "explained"]:
				why = line("moved_on")
			elif not has_read(state, "shelter") or not has_read(state, "span"):
				why = line("fit_early")
		elif question == "why" and choice in WHYS:
			if stage != "solved":
				why = line("moved_on" if stage == "explained" else "why_early")
			elif not has_read(state, "here") or not has_read(state, "card"):
				why = line("why_no_pressures")
		else:
			why = line("bad_job")
	# Asked before the answer is judged, so a full evening gives nothing away.
	var hours: float = num("WRONG_H")
	if why == "" and GameClock.waits_within(hours / GameClock.HOURS_PER_DAY):
		why = GameState.NO_TIME_TONIGHT
	if why != "":
		return _reply(farm, false, why)
	var hint: String = _fit_hint(state, choice, ppm) if question == "fit" else ("" if choice == "pressure" else line("why_" + choice))
	if hint != "":
		state.step += 1
		farm.groundfall_changed.emit()
		GameClock.advance(hours / GameClock.HOURS_PER_DAY)
		var wrong: Dictionary = _reply(farm, false, hint)
		wrong["sound"] = "bad"
		return wrong
	if question == "fit":
		state.air = roundi(as_gain().air / 10.0) * 10
		return _done(farm, line("fit_good") % [band_text(as_gain()), SP811.number(num("LIMIT_PPM"), 0)], "good")
	state.why = true
	return _done(farm, line("why_good") % [SP811.number(kpa("here"), 0), SP811.number(kpa("card"), 0), SP811.number(gain(), 2), SP811.number(shown_ppm("span") / num("SPAN_PPM"), 2)], "good")


## "" when the answer is right. One bottle alone can't tell the two kinds of error apart.
static func _fit_hint(state: Dictionary, choice: String, ppm: int) -> String:
	if not has_read(state, "zero"):
		return line("fit_no_zero") % [band_text(as_offset()), SP811.number(num("LIMIT_PPM"), 0)]
	if choice == "offset":
		return line("fit_offset")
	if absf(ppm - float(as_gain().air)) > num("NEAR_PPM"):
		return line("fit_sum") % [SP811.number(num("SPAN_PPM"), 0), SP811.number(shown_ppm("span"), 0)]
	return ""


## What `who` of PEOPLE says at the camp on `day`. The lines go round in order.
static func daily_line(who: String, day: int) -> String:
	var said: Array = DataManager.get_value(TABLE, "daily/" + who, [])
	return "" if said.is_empty() else str(said[posmod(day, said.size())])


## Why a saved state can't be used, or "".
static func problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'groundfall_state' is not a dictionary."
	var state: Dictionary = raw
	if state.is_empty():
		return ""
	# The ring's card (slice 417) sits in here too, once the camp is down.
	var ring: bool = state.has(RingCase.KEY)
	var vote: bool = state.has(VoteCase.KEY)  # And the vote's (slice 418), once the ring has its number.
	if state.size() != KEYS.size() + int(ring) + int(vote) or not state.has_all(KEYS):
		return "'groundfall_state' has the wrong keys."
	if not state.step is int or state.step < 1 or not state.air is int or not state.why is bool or not state.day is int or state.day < -1:
		return "'groundfall_state' has a bad value."
	if not state.reads is Array:
		return "'groundfall_state' has a bad list of readings."
	var seen: Array[String] = []
	for what: Variant in state.reads:
		if not what is String or what not in reads_all() or what in seen:
			return "'groundfall_state' has a bad reading."
		seen.append(what)
	var solved: bool = state.air != 0
	if state.air < 0 or state.air > AIR_MOST:  # Not against today's numbers: those may be tuned.
		return "'groundfall_state' has an impossible result."
	if solved and (not "shelter" in seen or not "zero" in seen or not "span" in seen):
		return "'groundfall_state' has a result with no readings behind it."
	if (state.why and (not solved or not "here" in seen or not "card" in seen)) or (state.day >= 0 and not state.why):
		return "'groundfall_state' has its steps out of order."
	if ring and state.day < 0:
		return "'groundfall_state' has a ring card and no camp."
	var why: String = RingCase.problem(state[RingCase.KEY]) if ring else ""
	if why == "" and vote:
		if not ring or int(state[RingCase.KEY].told) < 0:
			return "'groundfall_state' has a vote and no number for the ring."
		why = VoteCase.problem(state[VoteCase.KEY])
	return why
