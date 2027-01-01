class_name SticksCase
extends RefCounted
## Something Knocks Back (slice 420), the first quest of the Two Sticks line. B Shift is
## fourteen maintenance workers under Basalt Ridge who never went off duty, because nobody
## came to sign their handover form. Everyone sees the same state, so nothing here is
## secret; only the host moves it. Lines and numbers: data/sticks.json.

const TABLE: StringName = &"sticks"
const QUEST: String = "something_knocks_back"
## Open ground east of the ridge, off the roads and clear of every other quest site (test_sticks_site.gd).
const CENTER := Vector2(84.0, -28.0)
const FOOTPRINT := Vector2(4.0, 4.0)  # Half sizes, m.
const HATCH_AT := Vector2(84.6, -27.4)
## Where a player stands after climbing out: on the hatch's open side, clear of the solids.
const DOOR_AT := Vector2(86.0, -26.0)
const KEYS: Array[String] = ["step", "boots", "met", "read", "said", "day"]
const GREETINGS: Array[String] = ["who", "long", "lunch"]
const JOBS: Array[String] = ["enter", "knock", "wipe", "meet", "read", "say_who", "say_long", "say_lunch", "log"]
const PEOPLE: Array[String] = ["aggie", "wendell", "juniper"]
const DEFAULTS: Dictionary = { "CREW": 14, "YEARS": 26, "CARDS_A_YEAR": 52, "REACH_M": 4.5 }


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, float(DEFAULTS[key]))


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


## A page of talk: the data keeps it as a list of lines.
static func lines(key: String) -> String:
	return "\n".join(PackedStringArray(DataManager.get_value(TABLE, key, [])))


## "" until Odalys has called about the knocking. Every later stage is kept in the state.
static func stage_of(farm: Node) -> String:
	var state: Dictionary = farm.sticks_state
	if state.is_empty():
		return "called" if farm.quest_state.has(QUEST) else ""
	if str(state.said) != "":
		return "greeted"
	return "met" if bool(state.met) else "knocked"


## True once the hatch has opened. It never shuts again.
static func is_open(farm: Node) -> bool:
	return not (farm.sticks_state as Dictionary).is_empty()


# --- The log and the wall -----------------------------------------------------

static func log_pages() -> Array:
	return DataManager.get_value(TABLE, "log", [])


static func log_text(page: int) -> String:
	var pages: Array = log_pages()
	if page < 0 or page >= pages.size():
		return ""
	return "%s\n%s" % [line("log_year") % SP811.number(float(pages[page].year), 0), pages[page].text]


## One card a week each, for every year of the shift.
static func card_count() -> float:
	return num("CREW") * num("YEARS") * num("CARDS_A_YEAR")


## What `who` of PEOPLE says on `day` once the ice is broken. The lines go round in order.
static func daily_line(who: String, day: int) -> String:
	var said: Array = DataManager.get_value(TABLE, "daily/" + who, [])
	return "" if said.is_empty() else str(said[posmod(day, said.size())])


## What a player finds at `station` now: { "said", "jobs" }. `jobs` are the steps this page can
## send, in button order. `day` picks the daily lines and shows the first meeting again until night.
static func page(farm: Node, station: String, day: int) -> Dictionary:
	var state: Dictionary = farm.sticks_state
	var stage: String = stage_of(farm)
	var jobs: Array[String] = []
	var said: String = ""
	if station in PEOPLE and BridgeCase.is_up(farm, station):  # Slice 421: they left a note.
		return { "said": BridgeCase.note(farm, station), "jobs": jobs }
	if BirthdayQuest.is_below(farm, station) or (station in ["wendell", "juniper"] and (RulerQuest.offered(farm) or BirdWallQuest.offered(farm))):
		return { "said": line("birthday/" + station), "jobs": jobs }
	match station:
		"hatch":
			said = lines("hatch_called" if stage == "called" else "hatch_open")
			jobs.append("knock" if stage == "called" else "enter")
		"mat":
			said = lines("mat_done" if state.get("boots", false) else "mat")
			if not state.get("boots", false):
				jobs.append("wipe")
		"aggie":
			if stage == "greeted":
				said = daily_line(station, day)
			elif stage == "met":
				said = lines("aggie_log" if not state.read else "aggie_talk")
			elif state.get("boots", false):
				said = lines("aggie_relief")
				jobs.append("meet")
			else:
				said = lines("aggie_boots")
		"wendell":
			if stage == "greeted":
				said = lines("scene/" + str(state.said)) if int(state.day) == day else daily_line(station, day)
			elif stage == "met" and state.read:
				said = lines("wendell_choose")
				for greeting: String in GREETINGS:
					jobs.append("say_" + greeting)
			else:
				said = lines("wendell_log" if stage == "met" else "wendell_first")
		"juniper":
			said = daily_line(station, day) if stage == "greeted" else lines("juniper_met" if stage == "met" else "juniper_first")
		"book":
			if stage not in ["met", "greeted"]:
				said = lines("book_first")
			elif not state.read:
				jobs.append("read")
			elif stage == "greeted" and state.get("logged_day", -1) != day:
				jobs.append("log")
		"cards":
			said = lines("cards") % [SP811.number(num("CREW"), 0), SP811.number(num("YEARS"), 0), SP811.number(card_count(), 0)]
		"lockers", "locker", "urn":
			said = lines(station)
	return { "said": said, "jobs": jobs }


# --- Doing it -----------------------------------------------------------------

## "" when `who` stands on foot at the hatch. Guests ask this for their own screen.
static func reach_problem(farm: Node, who: String, slack: float = 0.0) -> String:
	if stage_of(farm) == "":
		return line("not_yet")
	var foot: Vector2 = ClaimCase.foot_of(farm, who)
	if not foot.is_finite():
		return line("on_foot")
	return "" if foot.distance_to(HATCH_AT) <= num("REACH_M") + slack else line("too_far")


## "" when `who` is down in the tunnel.
static func inside_problem(farm: Node, who: String) -> String:
	return "" if farm._walkers().is_in_area(who, BShift.ID) else line("not_inside")


static func gauge_seed(world_seed: int, day: int) -> int:
	return ZoneDepth.stream(world_seed, "tea_urn", 0, day)


static func log_problem(farm: Node, day: int) -> String:
	if stage_of(farm) != "greeted":
		return line("greet_first")
	if day != GameClock.get_day_index():
		return line("urn_old")
	return line("urn_again") if farm.sticks_state.get("logged_day", -1) == day else ""


static func _guard(farm: Node, who: String, job: String, step: int) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	if job not in JOBS:
		return line("bad_job")
	var why: String = reach_problem(farm, who) if job in ["enter", "knock"] else inside_problem(farm, who)
	# The gauge uses the day shown in place of a story step.
	if why == "" and job == "log":
		var walkers: Node = farm._walkers()
		var at: Vector3 = walkers.spot(walkers.in_area[who].pose)
		var book: Vector3 = WalkArea.get_area(BShift.ID).cell_to_world(BShift.CELLS["book"])
		if Vector2(at.x - book.x, at.z - book.z).length() > WalkArea.REACH_M:
			return line("book_far")
		return log_problem(farm, step)
	# Climbing down changes nothing, so an old step is no reason to keep someone out.
	if why == "" and job != "enter" and step != int(farm.sticks_state.get("step", 0)) and (step != -1 or who != farm.HOST_PLAYER_ID):
		why = line("moved_on")
	return why


static func _reply(farm: Node, ok: bool, said: String) -> Dictionary:
	return { "ok": ok, "line": said, "step": int(farm.sticks_state.get("step", 0)) }


## The answer names its sound, because a guest can hear back before the new state arrives.
static func _done(farm: Node, said: String, sound: String) -> Dictionary:
	farm.sticks_state.step += 1
	farm.sticks_changed.emit()
	farm.claim_quests()
	var reply: Dictionary = _reply(farm, true, said)
	reply["sound"] = sound  # A plain key: the wire takes no StringName.
	return reply


## One of JOBS. Each has a friendly line when it comes too early or a second time.
static func do_step(farm: Node, who: String, job: String, step: int = -1) -> Dictionary:
	var why: String = _guard(farm, who, job, step)
	if why != "":
		return _reply(farm, false, why)
	var state: Dictionary = farm.sticks_state
	if job == "log":
		state.logged_day = step
		farm._award_xp("log_urn", who)
		farm.sticks_changed.emit()
		return _reply(farm, true, line("urn_done"))
	if job == "knock":
		if not state.is_empty():
			return _reply(farm, false, line("moved_on"))
		farm.sticks_state = { "step": 0, "boots": false, "met": false, "read": false, "said": "", "day": -1 }
		return _done(farm, line("did_knock"), "knock")
	if state.is_empty():
		return _reply(farm, false, line("knock_first"))
	if job == "enter":
		farm._walkers().open_hatch(who)
		return _reply(farm, true, "")
	if job == "wipe":
		if state.boots:
			return _reply(farm, false, line("moved_on"))
		state.boots = true
		return _done(farm, line("did_wipe"), "page")
	if job == "meet":
		if not state.boots:
			return _reply(farm, false, line("boots_first"))
		if state.met:
			return _reply(farm, false, line("moved_on"))
		state.met = true
		return _done(farm, line("did_meet"), "good")
	if not state.met:
		return _reply(farm, false, line("meet_first"))
	if job == "read":
		if state.read:
			return _reply(farm, false, line("moved_on"))
		state.read = true
		return _done(farm, line("did_read"), "page")
	if not state.read:
		return _reply(farm, false, line("read_first"))
	if str(state.said) != "":
		return _reply(farm, false, line("moved_on"))
	state.said = job.trim_prefix("say_")
	state.day = GameClock.get_day_index()
	return _done(farm, line("did_say"), "good")


## A clock can move behind the saved log day. Treat it as today's, so it pays once and no longer locks out.
static func mend(farm: Node) -> void:
	if FarmCommands.guest:
		return
	if farm.sticks_state.get("logged_day", -1) > GameClock.get_day_index():
		farm.sticks_state.logged_day = GameClock.get_day_index()
		farm.sticks_changed.emit()


## Why a saved state can't be used, or "".
static func problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'sticks_state' is not a dictionary."
	var state: Dictionary = raw
	if state.is_empty():
		return ""
	var bridge: bool = state.has(BridgeCase.KEY)  # Slice 421: farms from before it have no such key.
	var logged: bool = state.has("logged_day")
	if state.size() != KEYS.size() + int(bridge) + int(logged) or not state.has_all(KEYS):
		return "'sticks_state' has the wrong keys."
	if not state.step is int or state.step < 1 or not state.day is int or state.day < -1 or not state.said is String:
		return "'sticks_state' has a bad value."
	if not state.boots is bool or not state.met is bool or not state.read is bool:
		return "'sticks_state' has a bad flag."
	if state.said != "" and state.said not in GREETINGS:
		return "'sticks_state' has an unknown greeting."
	if (state.met and not state.boots) or (state.read and not state.met) or (state.said != "" and not state.read) or (state.said != "") != (state.day >= 0):
		return "'sticks_state' has its steps out of order."
	if logged and (not state.logged_day is int or state.logged_day < 0 or state.said == ""):
		return "'sticks_state' has a bad log day."
	if bridge and state.said == "":
		return "'sticks_state' has a bridge before B Shift has met anybody."
	return BridgeCase.problem(state[BridgeCase.KEY]) if bridge else ""
