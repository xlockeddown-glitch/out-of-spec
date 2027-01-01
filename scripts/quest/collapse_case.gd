class_name CollapseCase
extends RefCounted
## The Collapse (docs/design/story-acts, slice 12): one morning everything Certainty Plus ever put a
## sticker on is suspect, the colony goes wonky, and people walk to the lab with instruments.
##
## It lives in CertaintyCase's state, under `collapse`, and is absent until that morning:
##   day      the morning it began
##   folded   the morning the company folded, or 0
##   at_door  who stands at the airlock today: { day, who, job } (an id of `walk_ins`, and one of
##            economy.json's job templates), or {}
## For the farm it is the recall the game already has, with a new source: `suspect_units` gets what
## CertaintyCase.touched() lists. So an audit fines it only from the next one on, a traceable
## calibration clears it, and Drift Exposure, the chain and the master audit read it as any recall.
## A walk-in's job is a quest's job (GameState.issue_quest_job) named WALK_IN and the day it came.
## Numbers and lines: data/certainty.json.

const KEY: String = "collapse"
## CertaintyCase's optional key: the day the call was answered. The days to the collapse count from it.
const HEARD_KEY: String = "heard_day"
## CertaintyCase's optional key until the collapse: the mornings it has waited for a standard at OIRM.
const WAITED_KEY: String = "oirm_mornings"
const KEYS: Array[String] = ["day", "folded", "at_door"]
const DOOR_KEYS: Array[String] = ["day", "who", "job"]
const WALK_IN: String = "walk_in_"
const JOBS: Array[String] = ["take", "decline"]
const DEFAULTS: Dictionary = { "DAYS_AFTER_CALL": 10.0, "AUDIT_LEAD": 3.0, "WALK_INS": 4.0, "MORNINGS": 10.0, "PAY_FACTOR": 1.1, "OIRM_MORNINGS": 10.0 }
## Where a walk-in stands (x, z), beside the dome's airlock. The first spot nobody built or dug on.
const SPOTS: Array[Vector2] = [Vector2(28.6, 12.4), Vector2(22.3, 16.3), Vector2(29.2, 10.6)]
const REACH_M: float = 2.6
const PAY_STEP: int = 5


static func num(key: String) -> float:
	return DataManager.get_number(CertaintyCase.TABLE, "collapse/" + key, DEFAULTS[key])


static func line(key: String) -> String:
	return CertaintyCase.line(key)


static func _state(farm: Node) -> Dictionary:
	return farm.certainty_state.get(KEY, {})


## "" until that morning, then wonky, then folded.
static func stage_of(farm: Node) -> String:
	var state: Dictionary = _state(farm)
	if state.is_empty():
		return ""
	return "folded" if int(state.folded) > 0 else "wonky"


static func began(farm: Node) -> int:
	return int(_state(farm).get("day", 0))


# --- Mornings (host) ------------------------------------------------------------------

## Some mornings after the call was answered, on one that leaves days to redo a recall: never an audit
## morning or one just before it, never with a master audit booked, and not with everybody away. Nor
## with the Long Recal's strict audit asked for: it would write up a recall from the same morning. Nor
## while a standard is at OIRM that something to be recalled needs: nobody could redo that in time. That
## last wait has an end (OIRM_MORNINGS), or a farm that always has one away would never see it, and
## waits() then keeps the fine off what could not be redone.
static func is_due(farm: Node, day: int) -> bool:
	if not _is_time(farm, day):
		return false
	if farm.audit_held_day != 0 or farm.next_audit_day(day - 1) == day or int(farm.recal_state["audit"]) >= 0:
		return false
	var cadence: int = farm.next_audit_day(0)
	if farm.next_audit_day(day) - day < mini(int(num("AUDIT_LEAD")), cadence - 1):
		return false
	if _needs_one_away(farm) and int(farm.certainty_state.get(WAITED_KEY, 0)) < int(num("OIRM_MORNINGS")):
		return false
	return str(farm.master_audit.get("status", "")) not in ["booked", "running"] and not farm._everyone_away()


## The call was answered long enough ago.
static func _is_time(farm: Node, day: int) -> bool:
	if CertaintyCase.stage_of(farm) not in ["heard", "subscribed"] or stage_of(farm) != "":
		return false
	var state: Dictionary = farm.certainty_state
	return day >= int(state.get(HEARD_KEY, state.called)) + int(num("DAYS_AFTER_CALL"))


## Something to be recalled needs a standard that is at OIRM.
static func _needs_one_away(farm: Node) -> bool:
	return CertaintyCase.touched(farm).any(func(id: String) -> bool: return farm.at_oirm.has(farm.get_sensor(id).calibrated_by))


## The company's morning once it is going under. True if there is nothing left of the usual one.
static func dawn(farm: Node, day: int) -> bool:
	match stage_of(farm):
		"":
			if not is_due(farm, day):
				if _is_time(farm, day) and _needs_one_away(farm):
					farm.certainty_state[WAITED_KEY] = int(farm.certainty_state.get(WAITED_KEY, 0)) + 1
					farm.certainty_changed.emit()
				return false
			_collapse(farm, day)
		"wonky":
			if helped(farm) >= int(num("WALK_INS")) or day >= began(farm) + int(num("MORNINGS")):
				_fold(farm, day)
			else:
				_arrive(farm, day)
	return true


static func _collapse(farm: Node, day: int) -> void:
	var state: Dictionary = farm.certainty_state
	var recalled: Array[String] = CertaintyCase.touched(farm)
	state.subscribed = false
	state.stickers = {}
	state.erase(WAITED_KEY)
	state[KEY] = { "day": day, "folded": 0, "at_door": {} }
	for id: String in recalled:
		if not farm.suspect_units.has(id):  # An older recall keeps its day.
			farm.suspect_units[id] = day
	farm.post_phone(line("collapse_dispatch"))
	farm.post_phone(line("collapse_company"))
	var later: Dictionary = waits(farm, day)
	var no_audits: bool = ZoneSign.is_up(farm)  # Then there is no audit day to name.
	for id: String in later:
		farm.post_phone(ZoneSign.recall([farm.instrument_name(id)], later[id]) if no_audits
			else line("collapse_recall_away") % [farm.instrument_name(id), SP811.integer(later[id]), SP811.integer(farm.next_audit_day(later[id]))])
	var now: Array[String] = recalled.filter(func(id: String) -> bool: return not later.has(id))
	if not now.is_empty():
		var names: Array = now.map(func(id: String) -> String: return farm.instrument_name(id))
		farm.post_phone(ZoneSign.recall(names) if no_audits
			else line("collapse_recall" if names.size() == 1 else "collapse_recall_many") % [", ".join(names), SP811.integer(farm.next_audit_day(day))])
	elif recalled.is_empty():
		var ever: bool = not (state.ever as Dictionary).is_empty()
		var clean: bool = farm.suspect_units.is_empty() and (farm.unit_ids() + farm.standard_ids()).all(func(id: String) -> bool:
			return farm.at_oirm.has(id) or not farm.get_sensor(id).is_overdue(day))
		farm.post_phone(line(("collapse_redone" if ever else "collapse_island") if clean else ("collapse_redone_but" if ever else "collapse_never")))
	farm.certainty_changed.emit()
	farm.oirm_changed.emit()


static func _fold(farm: Node, day: int) -> void:
	var state: Dictionary = _state(farm)
	state.folded = day
	state.at_door = {}
	farm.post_phone(line("folded"))
	var count: int = helped(farm, day)
	farm.post_phone(line("folded_none") if count == 0 else CertaintyCase.counted("folded_count", count))
	farm.certainty_changed.emit()


## Yesterday's walk-in has gone home. Somebody new comes, unless one's instrument is still in the lab.
static func _arrive(farm: Node, day: int) -> void:
	var state: Dictionary = _state(farm)
	state.at_door = {}
	var people: Array = _people()
	var job: String = "" if _working(farm) else _pick(farm, day)
	if job != "" and not people.is_empty():
		state.at_door = { "day": day, "who": str(people[posmod(day - int(state.day) - 1, people.size())].id), "job": job }
		var here: Dictionary = at_door(farm)
		farm.post_phone(line("door_arrived") % [here.name, here.job.item])
	farm.certainty_changed.emit()


static func _people() -> Array:
	return CertaintyCase.lines("walk_ins")


static func _is_walk_in(job: Dictionary) -> bool:
	return str(job.get("quest", "")).begins_with(WALK_IN)


## A walk-in's instrument is in the lab now.
static func _working(farm: Node) -> bool:
	return farm.active_jobs.any(_is_walk_in)


## The walk-ins' instruments that got a traceable calibration, before `day` if one is given.
static func helped(farm: Node, day: int = CertaintyCase.DAY_MAX) -> int:
	return farm.job_log.filter(func(row: Dictionary) -> bool:
		return _is_walk_in(row) and bool(row.get("traceable", false)) and int(row.get("day", 0)) < day).size()


## A job template whose item has an as-found (economy.json, jobs/instruments) in the lab's band: one the
## lab can do now if there is one, or else one that says at the door what is missing.
static func _pick(farm: Node, day: int) -> String:
	var fits: Array[String] = []
	var others: Array[String] = []
	for template: Dictionary in farm._job_templates():
		var id: String = str(template.get("id", ""))
		if CertaintyCase._spec(id).is_empty() or farm._band_index_named(str(template.get("min_band", ""))) > farm.credibility_band_index() \
				or int(template.get("lab_level", 0)) > farm.lab_level():
			continue
		(fits if farm.job_accept_problem(template) == "" else others).append(id)
	var from: Array[String] = others if fits.is_empty() else fits
	return "" if from.is_empty() else from[posmod(day, from.size())]


# --- The walk-in at the airlock -------------------------------------------------------

## Who stands there now: { day, name, line, job } with the job as it would be taken, or {}.
static func at_door(farm: Node) -> Dictionary:
	var here: Dictionary = _state(farm).get("at_door", {})
	if here.is_empty() or stage_of(farm) != "wonky":
		return {}
	for person: Dictionary in _people():
		if person.id != here.who:
			continue
		for template: Dictionary in farm._job_templates():
			if str(template.get("id", "")) == here.job:
				var job: Dictionary = CertaintyCase._with_sticker(template, pay(int(template.pay)))
				job["customer"] = person.name
				return { "day": int(here.day), "name": person.name, "line": person.line, "job": job }
	return {}


## A little better than the board's.
static func pay(board_pay: int) -> int:
	return ceili(board_pay * num("PAY_FACTOR") / PAY_STEP - 1.0e-6) * PAY_STEP


static func spot(farm: Node) -> Vector2:
	for at: Vector2 in SPOTS:
		var cell: Vector2i = Terrain.cell_at(at)
		if Structures.find_origin(cell, farm.structures) == Structures.NO_ORIGIN and not farm.stone_pieces.has(cell) and int(farm.dug.get(cell, 0)) == 0:
			return at
	return SPOTS[0]


## Why this player can't talk to the walk-in from where they are, or "".
static func reach_problem(farm: Node, who: String, slack: float = 0.0) -> String:
	var at: Vector2 = ClaimCase.foot_of(farm, who)
	if not at.is_finite():
		return line("door_on_foot")
	return line("door_far") if at.distance_to(spot(farm)) > REACH_M + slack else ""


## `day`: the day on the card they answer, so nobody takes in or turns away somebody they never saw.
static func do_step(farm: Node, who: String, job: String, day: int) -> Dictionary:
	if FarmCommands.guest:
		return CertaintyCase._reply(false, line("not_host"))
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return CertaintyCase._reply(false, line("players_only"))
	var far: String = reach_problem(farm, who, 1.0)
	if far != "":
		return CertaintyCase._reply(false, far)
	var here: Dictionary = at_door(farm)
	if here.is_empty() or job not in JOBS:
		return CertaintyCase._reply(false, line("door_nobody"))
	if here.day != day:
		return CertaintyCase._reply(false, line("door_gone"))
	if job == "take":
		var problem: String = farm.job_accept_problem(here.job)
		if problem != "":
			return CertaintyCase._reply(false, line("door_problem") % problem)
		var taken: Dictionary = farm.issue_quest_job(WALK_IN + str(here.day), here.job)
		if taken.is_empty():
			return CertaintyCase._reply(false, line("door_nobody"))
		farm.post_phone(farm.quest_job_text(taken))
	_state(farm).at_door = {}
	farm.certainty_changed.emit()
	return CertaintyCase._reply(true, line("door_declined") if job == "decline" else farm.quest_job_text(farm.active_jobs[-1]))


# --- What is left of it -----------------------------------------------------------------

## The farm's own that wore a sticker and are suspect still, with the day of the recall.
static func still_suspect(farm: Node) -> Dictionary:
	var out: Dictionary = {}
	for id: String in CertaintyCase.touched(farm):
		if farm.suspect_units.has(id):
			out[id] = int(farm.suspect_units[id])
	return out


## Those of them that could not be redone that morning, because their standard was at OIRM, up to and with
## the morning it is back: { id: that day }. A regular audit judges them from the next one on.
static func waits(farm: Node, day: int) -> Dictionary:
	var out: Dictionary = {}
	var suspect: Dictionary = still_suspect(farm)
	for id: String in suspect:
		if suspect[id] != began(farm):
			continue  # An older recall. It had its time.
		for i: int in farm.oirm_trips.size():
			var trip: Dictionary = farm.oirm_trips[i]
			if farm.is_sample_oirm_trip(trip) or trip.standard_id != farm.get_sensor(id).calibrated_by or int(trip.sent_day) >= began(farm):
				continue
			var back: int = farm._trip_back(i, day)
			if back > began(farm) and day <= back:
				out[id] = back
	return out


## A traceable calibration of one of them: the record says what the sticker had said, and goes in the
## folder as one from under a sticker does. Not suspect after it, so it counts once.
static func redone(farm: Node, record: Dictionary) -> void:
	record["sticker"] = CertaintyCase.SOURCE
	farm.post_phone(line("collapse_redo") % [farm.instrument_name(record["instrument_id"]), CertaintyCase.record_text(farm, record)])


## The line for the certificate wall, { title, day }, or {} if no walk-in was helped before the fold.
static func wall(farm: Node) -> Dictionary:
	if stage_of(farm) != "folded":
		return {}
	var day: int = int(_state(farm).folded)
	var count: int = helped(farm, day)
	return {} if count == 0 else { "title": CertaintyCase.counted("wall", count), "day": day }


## What the radio in the dome shows, over CertaintyCase's own call sign, or {}.
static func call_sign(farm: Node) -> Dictionary:
	var stage: String = stage_of(farm)
	return {} if stage == "" else { "title": line("stand_title"), "hint": line("stand_hint_" + stage), "verb": line("verb_listen") }


# --- The folder, at the master audit ------------------------------------------------------

## Vance peels a sticker on the audit's last morning. With Presumed Innocent done it is one from the
## folder, the furthest out of tolerance, and he reads its as-found. Words only: "" before the call.
static func vance(farm: Node) -> String:
	if CertaintyCase.stage_of(farm) in ["", "called"]:
		return ""
	var rows: Array[Dictionary] = CertaintyCase.records(farm)
	if rows.is_empty() or not QuestEngine.is_done(farm, CertaintyCase.QUESTS[1]):
		return line("vance_plain")
	var worst: Dictionary = rows[0]
	for row: Dictionary in rows:
		if absf(float(row.as_found)) / float(row.mpe) > absf(float(worst.as_found)) / float(worst.mpe):
			worst = row
	var name: String = "%s, %s" % [worst.customer, str(worst.item).trim_suffix(line("job_item") % "")] if worst.has("job_id") \
		else farm.instrument_name(worst.instrument_id)
	return line("vance_folder") % [name, CertaintyCase.record_text(farm, worst)]


# --- Saves --------------------------------------------------------------------------------

static func _day_ok(raw: Variant, least: int) -> bool:
	return raw is int and raw >= least and raw <= CertaintyCase.DAY_MAX


## True if a saved `collapse` can be, in a certainty_state that is right without it.
static func is_ok(raw: Variant, certainty: Dictionary) -> bool:
	if not raw is Dictionary or raw.size() != KEYS.size() or not raw.has_all(KEYS) or not certainty.heard or certainty.subscribed:
		return false
	if not _day_ok(raw.day, 1) or not raw.folded is int or raw.folded != 0 and not _day_ok(raw.folded, raw.day) or not raw.at_door is Dictionary:
		return false
	var here: Dictionary = raw.at_door
	if here.is_empty():
		return true
	return raw.folded == 0 and here.size() == DOOR_KEYS.size() and here.has_all(DOOR_KEYS) and _day_ok(here.day, raw.day) \
		and here.who is String and here.job is String and here.who.length() <= CoopSession.MAX_TEXT and here.job.length() <= CoopSession.MAX_TEXT
