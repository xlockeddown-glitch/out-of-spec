class_name BridgeCase
extends RefCounted
## The Bridge That Doesn't Fit and Whose Meter? (slice 421), across the strip of frost by B
## Shift's hatch. Two aluminum sticks agree side by side in the warm, but one was used in the
## cold, so its gap read 33 mm long and the beam doesn't fit. Any player can do any step and
## everyone sees the same numbers; only the host moves the state, kept under KEY in
## GameState.sticks_state. The choice can change until its game day ends. Nothing counts down.
## Numbers and lines: data/bridge.json.

const TABLE: StringName = &"bridge"
const QUEST: String = "the_bridge_that_doesnt_fit"
const CHOICE_QUEST: String = "whose_meter"
## Where this sits in sticks_state. Farms from before slice 421 have no such key.
const KEY: String = "bridge"
const KEYS: Array[String] = ["step", "gaps", "matched", "temps", "cause", "cut", "bridged", "heard_b", "heard_s", "choice", "by", "day", "signed"]
const FLAGS: Array[String] = ["matched", "temps", "cause", "bridged", "heard_b", "heard_s"]
const TABLE_JOBS: Array[String] = ["gap", "match", "temps"]
const JOBS: Array[String] = ["look", "gap", "match", "temps", "hear_b", "hear_s", "sign"]
const CAUSES: Array[String] = ["careless", "stick", "temperature"]
const RIGHT_CAUSE: String = "temperature"
const CHOICES: Array[String] = ["bar", "cards"]
const GAPS: int = 3
## Open ground north of the hatch, clear of roads, water and every other site (test_bridge_site.gd).
const CENTER := Vector2(82.0, -49.0)
const FOOTPRINT := Vector2(4.0, 16.0)  # Half sizes, m.
const TABLE_AT := Vector2(85.0, -34.6)
const MIDDLE_AT := Vector2(81.6, -49.0)  # On the deck, beside where the bar house goes.
const LEAST_MM: int = 23900
const MOST_MM: int = 24200
const BY_MOST: int = 64
const DEFAULTS: Dictionary = { "TRUE_MM": 24000, "STICK_M": 2, "PPM_PER_C": 23, "STEEL_PPM_PER_C": 12, "WARM_C": 20, "COLD_C": -40,
	"U_TEMP_C": 1, "STICKS_APART_MM": 0.1, "PIN_MM": 5, "WRONG_H": 1, "REACH_M": 3.6 }


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, float(DEFAULTS[key]))


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


## A page of talk: the data keeps it as a list of lines.
static func lines(key: String) -> String:
	return "\n".join(PackedStringArray(DataManager.get_value(TABLE, key, [])))


static func say(value: float, decimals: int = 0) -> String:
	return SP811.number(value, decimals)


## A length in mm, written in meters: "24.033 m".
static func meters(mm: float) -> String:
	return say(mm / 1000.0, 3) + "\u00a0m"


static func state_of(farm: Node) -> Dictionary:
	return farm.sticks_state.get(KEY, {})


static func step_of(farm: Node) -> int:
	return int(state_of(farm).get("step", 0))


## "" until Odalys has called about the beam. Every later stage is kept in the state.
static func stage_of(farm: Node) -> String:
	var state: Dictionary = state_of(farm)
	if state.is_empty():
		return "called" if SticksCase.stage_of(farm) == "greeted" and farm.quest_state.has(QUEST) else ""
	if int(state.signed) >= 0:
		return "relieved"
	if str(state.choice) != "":
		return "chosen"
	if bool(state.bridged):
		return "heard" if bool(state.heard_b) and bool(state.heard_s) else "bridged"
	if bool(state.cause):
		return "caused"
	return "measured" if int(state.gaps) >= GAPS and bool(state.matched) and bool(state.temps) else "misfit"


static func choice_of(farm: Node) -> String:
	return str(state_of(farm).get("choice", ""))


static func is_built(farm: Node) -> bool:
	return bool(state_of(farm).get("bridged", false))


## True once `who` of B Shift has come up from the tunnel: Aggie and Wendell for the beam,
## Juniper when the form is signed.
static func is_up(farm: Node, who: String) -> bool:
	if BirthdayQuest.is_below(farm, who) or (who in ["wendell", "juniper"] and (RulerQuest.offered(farm) or BirdWallQuest.offered(farm))):
		return false
	return stage_of(farm) == "relieved" if who == "juniper" else not state_of(farm).is_empty()


## What lies at `who`'s place below while they are up.
static func note(farm: Node, who: String) -> String:
	return lines("off_" + who if who != "juniper" and stage_of(farm) == "relieved" else "away_" + who)


## The surface side: the camp if it is down, or else Bram.
static func them(farm: Node) -> String:
	return "TAMSIN" if farm.groundfall_stage == "landed" else "BRAM"


static func _voiced(farm: Node, said: String) -> String:
	return said.replace("{them}", them(farm))


## The choice can change until the game day it was made on ends.
static func can_change(farm: Node, day: int) -> bool:
	return stage_of(farm) == "chosen" and int(state_of(farm).day) == day


# --- The sums -----------------------------------------------------------------

static func repeats() -> Array[float]:
	var out: Array[float] = []
	for reading: Variant in DataManager.get_value(TABLE, "REPEATS_MM", []):
		out.append(float(reading))
	return out


## What everybody cut the beam to: Aggie's own reading, the first of the repeats.
static func read_mm() -> float:
	var all: Array[float] = repeats()
	return all[0] if not all.is_empty() else true_mm()


static func spread_mm() -> float:
	var all: Array[float] = repeats()
	return 0.0 if all.is_empty() else float(all.max()) - float(all.min())


static func true_mm() -> float:
	return num("TRUE_MM")


static func miss_mm() -> float:
	return read_mm() - true_mm()


## How much shorter each meter of the stick is out in the cold, as a part of 1.
static func shrink() -> float:
	return num("PPM_PER_C") * 1.0e-6 * (num("WARM_C") - num("COLD_C"))


## The gap from the reading: the stick was short, so it fitted in too many times.
static func corrected_mm() -> float:
	return read_mm() * (1.0 - shrink())


## The same sum with the sign wrong.
static func wrong_way_mm() -> float:
	return read_mm() * (1.0 + shrink())


## What a steel beam would have lost out there: the reason it is carbon fibre.
static func steel_mm() -> float:
	return true_mm() * num("STEEL_PPM_PER_C") * 1.0e-6 * (num("WARM_C") - num("COLD_C"))


static func fits(mm: float) -> bool:
	return absf(mm - true_mm()) <= num("PIN_MM")


# --- Doing it -----------------------------------------------------------------

## Where the work is now: the long table, then the middle of the bridge.
static func spot(farm: Node) -> Vector2:
	return MIDDLE_AT if is_built(farm) else TABLE_AT


## "" when `who` stands at the work, on foot. Guests ask this for their own screen.
static func reach_problem(farm: Node, who: String, slack: float = 0.0) -> String:
	if stage_of(farm) == "":
		return line("not_yet")
	var foot: Vector2 = ClaimCase.foot_of(farm, who)
	if not foot.is_finite():
		return line("on_foot")
	if foot.distance_to(spot(farm)) <= num("REACH_M") + slack:
		return ""
	return line("too_far_bridge" if is_built(farm) else "too_far")


static func _guard(farm: Node, who: String, step: int) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	var why: String = reach_problem(farm, who)
	if why == "" and step != step_of(farm) and (step != -1 or who != farm.HOST_PLAYER_ID):
		why = line("moved_on")
	if why == "" and stage_of(farm) == "relieved":
		why = line("all_signed")
	return why


static func _reply(farm: Node, ok: bool, said: String) -> Dictionary:
	return { "ok": ok, "line": _voiced(farm, said), "step": step_of(farm) }


## The answer names its sound, because a guest can hear back before the new state arrives.
static func _done(farm: Node, said: String, sound: String) -> Dictionary:
	farm.sticks_state[KEY].step += 1
	farm.sticks_changed.emit()
	farm.claim_quests()
	var reply: Dictionary = _reply(farm, true, said)
	reply["sound"] = sound  # A plain key: the wire takes no StringName.
	return reply


## One of JOBS. The table's three go in any order, and so do the two sides.
static func do_step(farm: Node, who: String, job: String, step: int = -1) -> Dictionary:
	var why: String = _guard(farm, who, step)
	if why == "" and job not in JOBS:
		why = line("bad_job")
	if why != "":
		return _reply(farm, false, why)
	var state: Dictionary = state_of(farm)
	var stage: String = stage_of(farm)
	if job == "look":
		if stage != "called":
			return _reply(farm, false, line("moved_on"))
		farm.sticks_state[KEY] = { "step": 0, "gaps": 0, "matched": false, "temps": false, "cause": false, "cut": roundi(read_mm()),
			"bridged": false, "heard_b": false, "heard_s": false, "choice": "", "by": "", "day": -1, "signed": -1 }
		return _done(farm, line("did_look"), "page")
	if state.is_empty():
		return _reply(farm, false, line("look_first"))
	if job in TABLE_JOBS:
		return _table_job(farm, state, job)
	if job in ["hear_b", "hear_s"]:
		if not state.bridged:
			return _reply(farm, false, line("bridge_first"))
		if state[job.replace("hear", "heard")]:
			return _reply(farm, false, line("moved_on"))
		state[job.replace("hear", "heard")] = true
		return _done(farm, line("heard_b") if job == "hear_b" else side_line(farm), "page")
	if stage != "chosen":
		return _reply(farm, false, line("choose_first"))
	if can_change(farm, GameClock.get_day_index()):
		return _reply(farm, false, line("sleep_first"))
	state.signed = GameClock.get_day_index()
	return _done(farm, line("signed"), "good")


## What the surface side says for its own stick.
static func side_line(farm: Node) -> String:
	return line("heard_s_camp" if them(farm) == "TAMSIN" else "heard_s_bram")


static func _table_job(farm: Node, state: Dictionary, job: String) -> Dictionary:
	if stage_of(farm) != "misfit" or (job == "gap" and state.gaps >= GAPS) or (job == "match" and state.matched) or (job == "temps" and state.temps):
		return _reply(farm, false, line("moved_on"))
	match job:
		"gap":
			var shown: String = meters(repeats()[state.gaps])
			state.gaps += 1
			var said: String = str(DataManager.get_value(TABLE, "did_gap", [])[state.gaps - 1])
			return _done(farm, said % ([shown, say(spread_mm())] if state.gaps == GAPS else shown), "read")
		"match":
			state.matched = true
			return _done(farm, line("did_match") % say(num("STICKS_APART_MM"), 1), "read")
	state.temps = true
	return _done(farm, line("did_temps") % [say(num("WARM_C")), say(num("COLD_C"))], "read")


## An answer at the table. "cause" takes one of CAUSES and a wrong one is free, answered with
## the players' own data. "span" takes the length in mm; one that doesn't fit the pins is cut
## anyway, jams, and costs WRONG_H of the day. It moves the step on too, so the same answer
## sent twice is only charged once.
static func answer(farm: Node, who: String, question: String, pick: String, mm: int, step: int = -1) -> Dictionary:
	var why: String = _guard(farm, who, step)
	if why == "" and not ((question == "cause" and pick in CAUSES and mm == 0) or (question == "span" and pick == "" and mm >= LEAST_MM and mm <= MOST_MM)):
		why = line("bad_job")
	if why != "":
		return _reply(farm, false, why)
	var state: Dictionary = state_of(farm)
	var stage: String = stage_of(farm)
	if stage in ["called", "misfit"]:
		return _reply(farm, false, line("look_first" if stage == "called" else "table_first"))
	if question == "cause":
		if stage != "measured":
			return _reply(farm, false, line("moved_on"))
		if pick != RIGHT_CAUSE:
			var wrong_pick: Dictionary = _reply(farm, false, cause_line(pick))
			wrong_pick["sound"] = "bad"
			return wrong_pick
		state.cause = true
		return _done(farm, line("cause_temperature"), "good")
	if stage != "caused":
		return _reply(farm, false, line("cause_first" if stage == "measured" else "moved_on"))
	if _rover_in_way(farm):
		return _reply(farm, false, line("rover_in_way"))
	# Asked before the cut is judged, so a full evening gives nothing away.
	var hours: float = num("WRONG_H")
	if GameClock.waits_within(hours / GameClock.HOURS_PER_DAY):
		return _reply(farm, false, GameState.NO_TIME_TONIGHT)
	state.cut = mm
	if fits(mm):
		state.bridged = true
		return _done(farm, line("span_good"), "good")
	state.step += 1
	farm.sticks_changed.emit()
	GameClock.advance(hours / GameClock.HOURS_PER_DAY)
	var wrong: Dictionary = _reply(farm, false, span_line(mm))
	wrong["sound"] = "bad"
	return wrong


## Why `pick` can't be the cause, from what is already on the table.
static func cause_line(pick: String) -> String:
	if pick == "careless":
		var shown: PackedStringArray = []
		for reading: float in repeats():
			shown.append(meters(reading))
		return line("cause_careless") % [", ".join(shown), say(spread_mm()), say(miss_mm())]
	return line("cause_stick") % [say(num("STICKS_APART_MM"), 1), say(num("STICK_M")), say(num("STICKS_APART_MM") * true_mm() / 1000.0 / num("STICK_M"), 1), say(miss_mm())]


## What a beam of `mm` does on the pins when it doesn't fit.
static func span_line(mm: float) -> String:
	var off: float = mm - true_mm()
	var near: float = num("PIN_MM")
	var key: String = "span_short" if off < 0.0 else "span_long"
	if absf(mm - read_mm()) <= near:
		key = "span_same"
	elif absf(mm - wrong_way_mm()) <= near:
		key = "span_wrong_way"
	return line(key) % say(absf(off))


## True while the rover of somebody who is here stands where the bridge will be.
static func _rover_in_way(farm: Node) -> bool:
	for id: String in farm.players_present():
		var rover: String = farm.rover_for(id)
		var pose: Variant = farm.rover_transforms.get(rover)
		if pose is Transform3D and not farm.rover_is_away(rover) and SticksBridge.deck_rect().grow(1.5).has_point(Vector2(pose.origin.x, pose.origin.z)):
			return true
	return false


## Whose meter. The first pick and every change of mind come through here; the last one of the
## game day stands.
static func choose(farm: Node, who: String, choice: String, step: int = -1) -> Dictionary:
	var why: String = _guard(farm, who, step)
	if why == "" and choice not in CHOICES:
		why = line("bad_job")
	if why == "":
		match stage_of(farm):
			"called", "misfit", "measured", "caused":
				why = line("bridge_first")
			"bridged":
				why = line("hear_first")
			"chosen":
				if not can_change(farm, GameClock.get_day_index()):
					why = line("final")
				elif choice == choice_of(farm):
					why = line("same_choice")
	if why != "":
		return _reply(farm, false, why)
	var state: Dictionary = state_of(farm)
	state.choice = choice
	state.by = who
	state.day = GameClock.get_day_index()
	return _done(farm, line("chose") % line("endings/%s/name" % choice), "good")


## The words at the top of the screen for this stage, on `day`. `chooser` is who chose, by name.
static func talk(farm: Node, day: int, chooser: String = "") -> String:
	var stage: String = stage_of(farm)
	match stage:
		"chosen":
			if not can_change(farm, day):
				return _voiced(farm, lines("talk/chosen_after"))
			return lines("talk/chosen_today") % [chooser, line("endings/%s/name" % choice_of(farm))]
		"relieved":
			if BirthdayQuest.is_below(farm, "wendell"):
				return BirthdayQuest.D.line("bridge_note")
			if RulerQuest.offered(farm):
				return RulerQuest.line("away") + "\n" + after_line(farm, day)
			if BirdWallQuest.offered(farm):
				return BirdWallQuest.line("away") + "\n" + after_line(farm, day)
			var state: Dictionary = state_of(farm)
			if int(state.signed) != day:
				return after_line(farm, day)
			return lines("talk/relieved") + ("\n" + lines("talk/relieved_camp") if them(farm) == "TAMSIN" else "")
	return _voiced(farm, lines("talk/" + stage))


## A line a day from each of B Shift at the bridge, once everybody is off duty. Only from those who are there.
static func after_line(farm: Node, day: int) -> String:
	var all: Array = DataManager.get_value(TABLE, "after/" + choice_of(farm), [])
	var said: PackedStringArray = []
	for who: String in SticksCase.PEOPLE:
		if (RulerQuest.offered(farm) or BirdWallQuest.offered(farm)) and not is_up(farm, who):
			continue
		var own: Array = all.filter(func(words: String) -> bool: return words.begins_with(who.to_upper() + ":"))
		said.append(NpcMoods.everyday_line(farm, who, day, own))
	return "\n".join(said).replace("%s", say(num("WARM_C")))


## Why a saved state can't be used, or "". Not tied to the numbers in the data, which can change.
static func problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'sticks_state' has a bad bridge."
	var state: Dictionary = raw
	if state.size() != KEYS.size() or not state.has_all(KEYS):
		return "'sticks_state' has the wrong bridge keys."
	for flag: String in FLAGS:
		if not state[flag] is bool:
			return "'sticks_state' has a bad bridge flag."
	for key: String in ["step", "gaps", "cut", "day", "signed"]:
		if not state[key] is int:
			return "'sticks_state' has a bad bridge number."
	if state.step < 1 or state.gaps < 0 or state.gaps > GAPS or state.cut < LEAST_MM or state.cut > MOST_MM or state.day < -1 or state.signed < -1:
		return "'sticks_state' has a bad bridge number."
	if not state.choice is String or not state.by is String or state.by.length() > BY_MOST or (state.choice != "" and state.choice not in CHOICES):
		return "'sticks_state' has a bad choice."
	var chosen: bool = state.choice != ""
	if chosen != (state.day >= 0) or chosen != (state.by != "") or (state.signed >= 0 and (not chosen or state.signed <= state.day)):
		return "'sticks_state' has its choice out of order."
	if (state.cause and not (state.gaps == GAPS and state.matched and state.temps)) or (state.bridged and not state.cause) \
			or ((state.heard_b or state.heard_s) and not state.bridged) or (chosen and not (state.heard_b and state.heard_s)):
		return "'sticks_state' has its bridge steps out of order."
	return ""
