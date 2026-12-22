class_name QuietCase
extends RefCounted
## Everything Is Lovely and The Meter That Can't Shout (slice 422), the first two quests of the
## Quiet House line. A rest house whose voice, Hush, rounds everything to something nice, and
## whose radiation meter is deaf for a moment after every click, so its alarm can never ring.
## Every farm has the same numbers. What nobody has worked out yet (the deaf time, the most the
## meter can show, Hush's real numbers) is in no reply and no state until a player gets there.
## Only the host moves the state. Nothing counts down: the storm waits. Numbers and lines:
## data/quiet_house.json. The line's last quest, Forty-Eight Beds, is BedsCase: it keeps one card
## in this state and uses the same step.

const TABLE: StringName = &"quiet_house"
const QUEST: String = "everything_is_lovely"
const METER_QUEST: String = "the_meter_that_cant_shout"
## Flat open ground, off the roads and clear of every other quest site (test_quiet_site.gd).
const CENTER := Vector2(-32.0, -96.0)
const FOOTPRINT := Vector2(5.0, 4.0)  # Half sizes, m.
const HATCH_AT := CENTER + Vector2(0.9, 0.9)  # The front door.
const DOOR_AT := CENTER + Vector2(2.4, 2.4)  # Where a player stands after coming out.
const KEYS: Array[String] = ["step", "met", "fed", "letters", "asks", "watch", "m4", "m2", "m1", "dead", "most", "alarm"]
const FLAGS: Array[String] = ["met", "fed", "letters", "watch", "m4", "m2", "m1"]
const JOBS: Array[String] = ["enter", "look", "meet", "eat", "count", "ask", "watch", "m4", "m2", "m1"]
## The three spots for the source, far to near, with their distance in metres.
const SPOTS: Dictionary[String, float] = { "m4": 4.0, "m2": 2.0, "m1": 1.0 }
const PEOPLE: Array[String] = ["philippa", "bertram"]
## The stage each question is asked at.
const ASKED_AT: Dictionary[String, String] = { "dead": "tested", "most": "fitted", "alarm": "solved" }
const DEFAULTS: Dictionary = { "DEAD_US": 200, "RATE_1M": 16000, "CALL": 20000, "ALARM_WAS": 6000, "ROOM_RATE": 3,
	"NEAR_PCT": 5, "ALARM_NEAR": 100, "OUT": 96, "IN": 116, "PLACES": 48, "PLATES": 41, "WRONG_H": 1, "REACH_M": 3.5 }
const MOST: int = 1000000


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, float(DEFAULTS[key]))


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


## A page of talk: the data keeps it as a list of lines.
static func lines(key: String) -> String:
	return "\n".join(PackedStringArray(DataManager.get_value(TABLE, key, [])))


## Every letter Hush kept: the ones people here wrote, and the ones that came for them.
static func letters() -> int:
	return roundi(num("OUT") + num("IN"))


static func say(value: float, decimals: int = 0) -> String:
	return SP811.number(value, decimals)


## "" until the invitation has come. Every later stage is kept in the state.
static func stage_of(farm: Node) -> String:
	var state: Dictionary = farm.quiet_state
	if state.is_empty():
		return "invited" if farm.quest_state.has(QUEST) else ""
	if int(state.alarm) > 0:
		return "alarm_set"
	if int(state.most) > 0:
		return "solved"
	if int(state.dead) > 0:
		return "fitted"
	if has_all_spots(state):
		return "tested"
	if bool(state.watch):
		return "watch"
	if not bool(state.letters):
		return "arrived"
	return "asked" if int(state.asks) >= 2 else "letters"


static func has_all_spots(state: Dictionary) -> bool:
	return SPOTS.keys().all(func(spot: String) -> bool: return bool(state.get(spot, false)))


# --- The sums -----------------------------------------------------------------

## The source's true rate at `spot`, in counts per second: four times as much at half the distance.
static func _true_rate(spot: String) -> float:
	return num("RATE_1M") / pow(SPOTS[spot], 2)


## What a meter that is deaf for `dead_us` after each click shows for a true rate.
static func shown_for(true_rate: float, dead_us: float) -> float:
	return true_rate / (1.0 + true_rate * dead_us * 1.0e-6)


## The true rate behind a shown one, or INF where no true rate could show so much.
static func corrected(shown: float, dead_us: float) -> float:
	var heard: float = 1.0 - shown * dead_us * 1.0e-6
	return shown / heard if heard > 0.0 else INF


## The reading at `spot`, as the dial has it.
static func reading(spot: String) -> int:
	return roundi(shown_for(_true_rate(spot), num("DEAD_US")))


## The reading at `spot` once somebody has taken it, or -1.
static func taken(state: Dictionary, spot: String) -> int:
	return reading(spot) if bool(state.get(spot, false)) else -1


## How many times the rate grows from `far` to `near`, with both readings corrected for `dead_us`.
static func ratio(far: String, near: String, dead_us: float) -> float:
	return corrected(reading(near), dead_us) / corrected(reading(far), dead_us)


## The most the meter can ever show.
static func _ceiling() -> float:
	return 1.0e6 / num("DEAD_US")


## Where the dial stands at the shelter call.
static func _call_shown() -> float:
	return shown_for(num("CALL"), num("DEAD_US"))


# --- What everyone says -------------------------------------------------------

## The wall of displays: whole numbers, until Hush has been asked twice. After the storm it is
## headed the way the farm chose, and once the letters are out none are waiting.
static func board_text(state: Dictionary) -> String:
	var real: bool = int(state.get("asks", 0)) >= 2
	var head: String = line("board_head_real" if real else "board_head")
	if BedsCase.lived(state) != "":
		head = BedsCase.line("board_head_" + BedsCase.lived(state))
	var post: String = line("board_post")
	if real:
		post = line("board_post_given" if BedsCase.is_given(state) else "board_post_real") % say(letters())
	return head + "\n" + _board_rows(state, 2 if real else 0) + "\n" + post


## The numbers themselves. A house that has been through the storm may have its own.
static func _board_rows(state: Dictionary, decimals: int) -> String:
	var rows: PackedStringArray = []
	for row: Dictionary in DataManager.get_value(TABLE, "board", []):
		var plan: String = BedsCase.lived(state)
		rows.append(str(row.text) % say(float(row.get("lived_" + plan, row.value)), int(row.get("lived_decimals", decimals)) if plan != "" else decimals))
	return "\n".join(rows)


## What `who` says on `day` once the alarm can ring. The lines go round in order.
static func daily_line(who: String, day: int) -> String:
	var said: Array = DataManager.get_value(TABLE, "daily/" + who, [])
	return "" if said.is_empty() else str(said[posmod(day, said.size())])


## True once the second quest has been offered: the meter isn't touched before that.
static func storm_watch(farm: Node) -> bool:
	return farm.quest_state.has(METER_QUEST)


## What a player finds at `station` now: { "said", "jobs" }. `jobs` are the steps this page can
## send, in button order. The meter's dial pages are the screen's own (QuietUI).
static func page(farm: Node, station: String, day: int) -> Dictionary:
	var beds: Dictionary = BedsCase.page(farm, station, day)
	if not beds.is_empty():
		return beds
	var state: Dictionary = farm.quiet_state
	var stage: String = stage_of(farm)
	var jobs: Array[String] = []
	var said: String = ""
	var done: bool = stage == "alarm_set"
	var met: bool = bool(state.get("met", false))
	var fed: bool = bool(state.get("fed", false))
	var has_letters: bool = bool(state.get("letters", false))
	match station:
		"board":
			said = board_text(state)
			if state.is_empty():
				said = lines("welcome") + "\n" + said
				jobs.append("look")
		"philippa":
			if state.is_empty():
				said = lines("philippa_wall")
			elif done:
				said = daily_line(station, day)
			elif not met:
				said = lines("philippa_first")
				jobs.append("meet")
			elif not has_letters:
				said = lines("philippa_met")
			elif int(state.asks) < 2:
				said = lines("philippa_letters") % say(letters())
			else:
				said = lines("philippa_asked" if stage == "asked" else "philippa_meter")
		"bertram":
			if state.is_empty():
				said = lines("bertram_wall")
			elif done:
				said = daily_line(station, day)
			elif not fed:
				said = lines("bertram_first")
				jobs.append("eat")
			elif not has_letters:
				said = lines("bertram_fed")
			else:
				said = lines("bertram_letters" if stage in ["letters", "asked"] else "bertram_meter") % [say(num("PLATES")), say(num("PLACES"))]
		"post":
			if has_letters:
				said = lines("post_counted") % [say(letters()), say(num("OUT")), say(num("IN"))]
			elif met and fed:
				said = lines("post_open")
				jobs.append("count")
			else:
				said = lines("post_shut")
		"hush":
			if state.is_empty():
				said = lines("hush_wall")
			else:
				said = daily_line(station, day) if done else lines("hush_asked" if int(state.asks) >= 2 else "hush_once" if int(state.asks) == 1 else "hush_first")
				jobs.append("ask")
		"meter":
			if done:
				said = lines("meter_done") % say(state.alarm)
			elif stage == "asked" and storm_watch(farm):
				said = lines("meter_called") % [say(num("ROOM_RATE")), say(num("ALARM_WAS"))]
				jobs.append("watch")
			else:
				said = lines("meter_first") % say(num("ROOM_RATE"))
		"sign":
			said = lines("sign") % say(num("PLACES"))
		"log":
			said = lines("log")
	return { "said": said, "jobs": jobs }


# --- Doing it -----------------------------------------------------------------

## "" when `who` stands on foot at the front door. Guests ask this for their own screen.
static func reach_problem(farm: Node, who: String, slack: float = 0.0) -> String:
	if stage_of(farm) == "":
		return line("not_yet")
	var foot: Vector2 = ClaimCase.foot_of(farm, who)
	if not foot.is_finite():
		return line("on_foot")
	return "" if foot.distance_to(HATCH_AT) <= num("REACH_M") + slack else line("too_far")


## "" when `who` is inside the house.
static func inside_problem(farm: Node, who: String) -> String:
	return "" if farm._walkers().is_in_area(who, QuietHouse.ID) else line("not_inside")


static func _guard(farm: Node, who: String, outside: bool, step: int) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	var why: String = reach_problem(farm, who) if outside else inside_problem(farm, who)
	# Going in changes nothing, so an old step is no reason to keep someone out.
	if why == "" and not outside and step != int(farm.quiet_state.get("step", 0)) and (step != -1 or who != farm.HOST_PLAYER_ID):
		why = line("moved_on")
	return why


static func _reply(farm: Node, ok: bool, said: String, sound: String = "") -> Dictionary:
	var reply: Dictionary = { "ok": ok, "line": said, "step": int(farm.quiet_state.get("step", 0)) }
	if sound != "":
		reply["sound"] = sound  # A plain key: the wire takes no StringName.
	return reply


## The answer names its sound, because a guest can hear back before the new state arrives.
static func _done(farm: Node, said: String, sound: String) -> Dictionary:
	farm.quiet_state.step += 1
	farm.quiet_changed.emit()
	farm.claim_quests()
	return _reply(farm, true, said, sound)


## One of JOBS, or of BedsCase.JOBS. Each has a friendly line when it comes too early or a second time.
static func do_step(farm: Node, who: String, job: String, step: int = -1) -> Dictionary:
	var why: String = _guard(farm, who, job == "enter", step)
	if why == "" and job not in JOBS and not BedsCase.JOBS.has(job):
		why = line("bad_job")
	if why != "":
		return _reply(farm, false, why)
	if job == "enter":
		farm._walkers().open_quiet_door(who)
		return _reply(farm, true, "")
	var state: Dictionary = farm.quiet_state
	if job == "look":
		if not state.is_empty():
			return _reply(farm, false, line("moved_on"))
		farm.quiet_state = { "step": 0, "met": false, "fed": false, "letters": false, "asks": 0, "watch": false,
			"m4": false, "m2": false, "m1": false, "dead": 0, "most": 0, "alarm": 0 }
		return _done(farm, line("did_look"), "page")
	if state.is_empty():
		return _reply(farm, false, line("look_first"))
	if BedsCase.JOBS.has(job):
		return BedsCase.do_step(farm, job)
	if job == "ask":
		return _ask_hush(farm, state)
	var flag: String = { "meet": "met", "eat": "fed", "count": "letters" }.get(job, job)
	if bool(state[flag]):
		return _reply(farm, false, line("moved_on"))
	if job == "count" and not (state.met and state.fed):
		return _reply(farm, false, line("post_first"))
	if job == "watch" and not (state.letters and int(state.asks) >= 2 and storm_watch(farm)):
		return _reply(farm, false, line("early"))
	if SPOTS.has(job):
		if not state.watch:
			return _reply(farm, false, line("early"))
		state[job] = true
		var said: String = line("did_source") % [say(SPOTS[job]), say(reading(job))]
		return _done(farm, line("did_last") if has_all_spots(state) else said, "read")
	state[flag] = true
	return _done(farm, line("did_" + job) % ([say(letters())] if job == "count" else []), "good" if job == "count" else "page")


## Hush changes the subject once. Asked again, by anybody, it gives the numbers, and goes on
## giving them for as long as people ask.
static func _ask_hush(farm: Node, state: Dictionary) -> Dictionary:
	if BedsCase.is_night(state):
		return _reply(farm, false, line("early"))
	var how: String = BedsCase.ask_line(state)
	var numbers: String = (how if how != "" else line("did_ask_twice")) % _board_rows(state, 2).replace("\n", " ")
	if int(state.asks) >= 2:
		return _reply(farm, true, numbers, "page")
	state.asks += 1
	return _done(farm, numbers, "good") if int(state.asks) == 2 else _done(farm, line("did_ask_once"), "page")


## An answer at the meter: "dead" takes µs, "most" and "alarm" take counts per second.
## BedsCase.QUESTION, at the shelter's sign, takes people. A wrong one costs WRONG_H of the day and earns a hint, never a dead end. It moves the step on too, so
## the same answer sent twice is only charged once.
static func answer(farm: Node, who: String, question: String, value: int, step: int = -1) -> Dictionary:
	var why: String = _guard(farm, who, false, step)
	var state: Dictionary = farm.quiet_state
	if why == "":
		if not (ASKED_AT.has(question) or question == BedsCase.QUESTION) or value < 0 or value > MOST:
			why = line("bad_job")
		elif state.is_empty():
			why = line("look_first")
		elif question == BedsCase.QUESTION:
			why = BedsCase.ask_problem(farm)
		elif stage_of(farm) != ASKED_AT[question]:
			why = line("moved_on" if int(state[question]) > 0 else "early")
	# Asked before the answer is judged, so a full evening gives nothing away.
	var hours: float = num("WRONG_H")
	if why == "" and GameClock.waits_within(hours / GameClock.HOURS_PER_DAY):
		why = GameState.NO_TIME_TONIGHT
	if why != "":
		return _reply(farm, false, why)
	var hint: String = BedsCase.hint(value) if question == BedsCase.QUESTION else _hint(question, value)
	if hint != "":
		state.step += 1
		farm.quiet_changed.emit()
		GameClock.advance(hours / GameClock.HOURS_PER_DAY)
		return _reply(farm, false, hint, "bad")
	match question:
		BedsCase.QUESTION:
			return BedsCase.accept(farm)
		"dead":
			state.dead = roundi(num("DEAD_US"))
			return _done(farm, line("dead_good") % [say(state.dead), say(reading("m1")), say(roundf(corrected(reading("m1"), state.dead) / 100.0) * 100.0)], "good")
		"most":
			state.most = roundi(_ceiling())
			return _done(farm, line("most_good") % [say(state.most), say(num("ALARM_WAS"))], "good")
	state.alarm = value
	return _done(farm, line("alarm_good") % say(value), "ring")


## "" when the answer is right.
static func _hint(question: String, value: int) -> String:
	var near: float = num("NEAR_PCT") / 100.0
	match question:
		"dead":
			if absf(value - num("DEAD_US")) <= num("DEAD_US") * near:
				return ""
			var last: float = ratio("m2", "m1", value)
			if not is_finite(last) or last < 0.0:
				return line("dead_wild")
			return line("dead_short" if value < num("DEAD_US") else "dead_long") % say(last, 2)
		"most":
			if absf(value - _ceiling()) <= _ceiling() * near:
				return ""
			if value <= reading("m1"):
				return line("most_seen") % say(reading("m1"))
			return line("most_low" if value < _ceiling() else "most_high")
	if value >= _ceiling():
		return line("alarm_never")
	if value > roundi(_call_shown()):
		return line("alarm_late") % [say(value), say(roundf(corrected(value, num("DEAD_US")) / 1000.0) * 1000.0), say(num("CALL"))]
	return "" if value >= roundi(_call_shown() - num("ALARM_NEAR")) else line("alarm_early") % say(num("CALL"))


## Why a saved state can't be used, or "".
static func problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'quiet_state' is not a dictionary."
	var state: Dictionary = raw
	if state.is_empty():
		return ""
	if state.has(BedsCase.KEY):
		if BedsCase.problem(state[BedsCase.KEY]) != "":
			return BedsCase.problem(state[BedsCase.KEY])
		state = state.duplicate()  # The rest is checked as in a save from before the beds.
		state.erase(BedsCase.KEY)
		if typeof(state.get("alarm")) == TYPE_INT and state.alarm == 0:
			return "'quiet_state' has its steps out of order."
	if state.size() != KEYS.size() or not state.has_all(KEYS):
		return "'quiet_state' has the wrong keys."
	for key: String in KEYS:
		if typeof(state[key]) != (TYPE_BOOL if key in FLAGS else TYPE_INT):
			return "'quiet_state' has a bad '%s'." % key
	if state.step < 1 or state.asks < 0 or state.asks > 2:
		return "'quiet_state' has a bad value."
	for key: String in ASKED_AT:  # Not against today's numbers: those may be tuned.
		if state[key] < 0 or state[key] > MOST:
			return "'quiet_state' has an impossible '%s'." % key
	if (state.letters and not (state.met and state.fed)) or (state.watch and not (state.letters and state.asks == 2)):
		return "'quiet_state' has its steps out of order."
	if (state.m4 or state.m2 or state.m1) and not state.watch:
		return "'quiet_state' has its steps out of order."
	if (state.dead > 0 and not has_all_spots(state)) or (state.most > 0 and state.dead == 0) or (state.alarm > 0 and state.most == 0):
		return "'quiet_state' has its steps out of order."
	return ""
