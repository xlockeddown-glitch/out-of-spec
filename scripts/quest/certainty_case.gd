class_name CertaintyCase
extends RefCounted
## Certainty Plus, the Stickers (docs/design/story-acts, slice 11). A company sells the farm green
## stickers for what is overdue, by the morning. A regular audit has to accept them, and nothing
## else changes.
##
## A sticker is only ever a sticker. It is an id in certainty_state and never touches a sensor: not
## its error, its due day or its drift. Drift Exposure, the glitches, the spiders, the traceability
## chain and the master audit don't read it. What reads it: a regular audit (accept), the sticker
## text (TagOut.sticker) and the phone's own line.
##
## The as-founds taken under a sticker are kept on the rows of cal_log and job_log themselves
## (`sticker`: SOURCE), so each counts once: records() gives them. For the collapse (CollapseCase),
## touched() gives the instruments that have not been calibrated since they last wore one.
## Numbers and lines: data/certainty.json.

const TABLE: StringName = &"certainty"
## Chet's call and the folder.
const QUESTS: Array[String] = ["all_gauges_are_fine", "presumed_innocent", "mass_approx", OnBehalfCase.QUEST, ChetErrands.QUEST]
const AFTER: String = "calibrating_chet"
## What a cal_log or job_log row says in `sticker` when one was on the instrument.
const SOURCE: String = "certainty_plus"
const JOBS: Array[String] = ["hear", "subscribe", "cancel"]
const KEYS: Array[String] = ["called", "heard", "subscribed", "warned", "stickers", "ever"]
## Not there until they mean something (CollapseCase, OnBehalfCase).
const LATER_KEYS: Array[String] = [CollapseCase.HEARD_KEY, CollapseCase.WAITED_KEY, CollapseCase.KEY, OnBehalfCase.KEY, ChetErrands.KEY]
const DEFAULTS: Dictionary = { "PRICE": 40.0, "DAYS_AFTER": 12.0, "HUT_WAIT": 10.0, "WARN_TIER": 2.0, "SPREAD": 0.9 }
const DAY_MAX: int = 1000000000


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, DEFAULTS[key])


static func price() -> int:
	return maxi(int(num("PRICE")), 0)


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func lines(key: String) -> Array:
	var found: Variant = DataManager.get_value(TABLE, key, [])
	return found if found is Array else []


## called: the day it first rang. stickers: instrument id -> the day its sticker went on. ever:
## instrument id -> the last day it wore one, kept after a cancel.
static func begin(day: int) -> Dictionary:
	return { "called": day, "heard": false, "subscribed": false, "warned": false, "stickers": {}, "ever": {} }


## "" until the company calls, then called, heard or subscribed. A cancel goes back to heard.
static func stage_of(farm: Node) -> String:
	var state: Dictionary = farm.certainty_state
	if state.is_empty():
		return ""
	return "subscribed" if state.subscribed else "heard" if state.heard else "called"


## What the radio in the dome shows once the company has it.
static func call_sign(stage: String) -> Dictionary:
	return { "title": line("stand_title"), "hint": line("stand_hint"), "verb": line("verb_answer" if stage == "called" else "verb_open") }


static func is_stickered(farm: Node, id: String) -> bool:
	return (farm.certainty_state.get("stickers", {}) as Dictionary).has(id)


static func stickered(farm: Node) -> Array[String]:
	var out: Array[String] = []
	out.assign((farm.certainty_state.get("stickers", {}) as Dictionary).keys())
	return out


## The instruments that wore a sticker and have had no traceable calibration since.
static func touched(farm: Node) -> Array[String]:
	var ever: Dictionary = farm.certainty_state.get("ever", {})
	return farm.unit_ids().filter(func(id: String) -> bool:
		return ever.has(id) and farm.get_sensor(id).last_cal_day < int(ever[id]))


static func counted(key: String, count: int) -> String:
	return line(key + "_one") if count == 1 else line(key + "_many") % SP811.integer(count)


# --- Mornings (host) ----------------------------------------------------------------

## Chet's three shifts (HutCase) come first in the story: while they are offered or under way the
## call waits, for HUT_WAIT more mornings at most.
static func is_due(farm: Node, day: int) -> bool:
	var done: int = int((farm.quest_state.get(AFTER, {}) as Dictionary).get("done", -1))
	var wait: int = int(num("DAYS_AFTER")) + (0 if HutCase.stage_of(farm) in ["", "done"] else int(num("HUT_WAIT")))
	return done >= 0 and day >= done + wait \
			and farm.credibility_band_index() >= farm._band_index_named(line("band"))


## One morning, before the audit: the first call, or the day's charge and stickers.
static func dawn(farm: Node, day: int) -> void:
	if FarmCommands.guest or CollapseCase.dawn(farm, day):
		return
	match stage_of(farm):
		"":
			if is_due(farm, day):
				farm.certainty_state = begin(day)
				farm.certainty_changed.emit()
		"subscribed":
			if farm.credits < price():
				_end(farm, "phone_broke")
				return
			farm.add_credits(-price())
			_put_on(farm, day)
			var names: Array = stickered(farm).map(func(id: String) -> String: return farm.instrument_name(id))
			farm.post_phone(line("phone_morning_none") % SP811.integer(price()) if names.is_empty()
				else line("phone_morning") % [SP811.integer(price()), ", ".join(names)])
			farm.certainty_changed.emit()


## Every overdue unit that is in use. Never a standard, and never one with a red tag on it.
static func _put_on(farm: Node, day: int) -> void:
	var state: Dictionary = farm.certainty_state
	var on: Dictionary = {}
	for id: String in farm.unit_ids():
		if farm.get_sensor(id).is_overdue(day) and not farm.is_tagged(id):
			on[id] = state.stickers.get(id, day)
			state.ever[id] = day
	state.stickers = on


## Dr. Lin says it once, the first time the exposure is past WOBBLY while the farm subscribes.
static func warn(farm: Node) -> void:
	if stage_of(farm) != "subscribed" or farm.certainty_state.warned or farm.exposure_tier < int(num("WARN_TIER")):
		return
	farm.certainty_state.warned = true
	farm.post_phone(line("lin_warning"))
	farm.certainty_changed.emit()


# --- What the players do (host) -----------------------------------------------------

static func _reply(ok: bool, said: String) -> Dictionary:
	return { "ok": ok, "line": said }


static func do_step(farm: Node, who: String, job: String) -> Dictionary:
	if FarmCommands.guest:
		return _reply(false, line("not_host"))
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return _reply(false, line("players_only"))
	if job not in JOBS:
		return _reply(false, line("no_such"))
	var stage: String = stage_of(farm)
	if stage == "":
		return _reply(false, line("not_yet"))
	var state: Dictionary = farm.certainty_state
	if job == "hear":
		if not state.heard:
			state.heard = true
			state[CollapseCase.HEARD_KEY] = GameClock.get_day_index()
			_changed(farm)
		return _reply(true, line("heard"))
	if stage == "called":
		return _reply(false, line("hear_first"))
	if job == "cancel":
		if stage != "subscribed":
			return _reply(true, line("already_off"))
		_end(farm, "phone_off")
		return _reply(true, line("cancelled"))
	if stage == "subscribed":
		return _reply(true, line("already_on"))
	if CollapseCase.stage_of(farm) != "":
		return _reply(false, line("collapse_company"))
	if farm.credits < price():
		return _reply(false, line("no_money") % SP811.integer(price()))
	state.subscribed = true
	farm.post_phone(line("phone_on") % SP811.integer(price()))
	_changed(farm)
	warn(farm)
	return _reply(true, line("subscribed"))


static func _changed(farm: Node) -> void:
	farm.certainty_changed.emit()
	farm.certainty_quests()


## The subscription stops and the stickers come off. The phone says what was under them.
static func _end(farm: Node, key: String) -> void:
	var under: Array[String] = under_the_stickers(farm)
	farm.certainty_state.subscribed = false
	farm.certainty_state.stickers = {}
	farm.post_phone(line(key) % (line("phone_off_none") if under.is_empty() else line("phone_off_some") % "; ".join(under)))
	farm.certainty_changed.emit()


## "Hygrometer: OVERDUE since day 4", from the sensors' own due days, the longest overdue first.
static func under_the_stickers(farm: Node) -> Array[String]:
	var out: Array[String] = []
	var ids: Array[String] = stickered(farm).filter(func(id: String) -> bool: return farm.get_sensor(id) != null)
	ids.sort_custom(func(a: String, b: String) -> bool:
		return [_overdue_key(farm.get_sensor(a)), a] < [_overdue_key(farm.get_sensor(b)), b])
	for id: String in ids:
		var sensor: DriftingSensor = farm.get_sensor(id)
		out.append(line("ui_under_row") % [farm.instrument_name(id), sensor.overdue_words(GameClock.get_day_index())
			if sensor.is_overdue(GameClock.get_day_index()) else "due " + sensor.due_words()])
	return out


## Where a unit sorts, earlier meaning more overdue: its due day, as ever. One past its distance
## counts as due the earlier of that day and today, less how far past it is in days of its interval.
static func _overdue_key(sensor: DriftingSensor) -> float:
	if not sensor.is_past_distance():
		return float(sensor.cal_due_day)
	var past: float = sensor.usage_since_cal / sensor.distance_limit() - 1.0
	return float(mini(sensor.cal_due_day, GameClock.get_day_index())) - past * sensor.cal_interval_days


## A red tag went on, so the sticker comes off: a tagged instrument is out of use.
static func tagged(farm: Node, id: String) -> void:
	if is_stickered(farm, id):
		farm.certainty_state.stickers.erase(id)
		farm.certainty_changed.emit()


# --- The audits ---------------------------------------------------------------------

## A regular audit has to accept the stickers: takes the instruments that wear one out of what is
## judged and returns them. One with a red tag has no sticker. The master audit never asks here.
static func accept(farm: Node, audited: Dictionary, suspects: Dictionary) -> Array[String]:
	var taken: Array[String] = []
	for id: String in stickered(farm):
		if audited.erase(id):
			suspects.erase(id)
			taken.append(id)
	return taken


## True if an audit left something unjudged, for a tag or a sticker. Such a pass is not a clean one.
static func left_unjudged(report: Dictionary) -> bool:
	for key: String in ["tagged", "stickered"]:
		var ids: Variant = report.get(key)
		if ids is Array and not (ids as Array).is_empty():
			return true
	return false


# --- As-founds under a sticker --------------------------------------------------------

## A traceable calibration takes the sticker off. Its row says that there was one, and the phone
## puts what the sticker said beside what was found.
static func peel(farm: Node, record: Dictionary) -> void:
	var id: String = record["instrument_id"]
	if not is_stickered(farm, id):
		return
	farm.certainty_state.stickers.erase(id)
	record["sticker"] = SOURCE
	farm.post_phone(line("phone_peeled") % [farm.instrument_name(id, true), record_text(farm, record)])
	farm.certainty_changed.emit()


## The rows of cal_log and job_log taken under a sticker, and traceable: an as-found against a
## standard that is overdue says nothing about the sticker.
static func records(farm: Node) -> Array[Dictionary]:
	return (farm.cal_log + farm.job_log).filter(func(row: Dictionary) -> bool:
		return row.get("sticker", "") == SOURCE and bool(row.get("traceable", false)))


## "Sticker: PRESUMED IN TOLERANCE. As-found: +6.10 percentage points, limit ±5.00 percentage points. Out of tolerance."
static func record_text(farm: Node, row: Dictionary) -> String:
	var found: String
	var limit: String
	if row.has("job_id"):
		found = SP811.signed(row.as_found, row.places) + str(row.unit)
		limit = SP811.number(row.mpe, row.places) + str(row.unit)
	else:
		var sensor: DriftingSensor = farm.get_sensor(row.instrument_id)
		found = sensor.format_value(row.as_found)
		limit = sensor.format_value(row.mpe).trim_prefix("+")
	var verdict: String = str(row.as_found_result if row.has("job_id") else row.result)
	return line("record") % [found, limit, line("record_" + verdict)]


# --- The job board --------------------------------------------------------------------

static func _spec(job_id: String) -> Dictionary:
	var found: Variant = DataManager.get_value(&"economy", "jobs/instruments/" + job_id, {})
	return found if found is Dictionary else {}


## The offer as a customer brings it with a sticker, for exactly the pay it was given.
static func _with_sticker(template: Dictionary, pay: int) -> Dictionary:
	var job: Dictionary = template.duplicate(true)
	job["item"] = line("job_item") % job.item
	job["pay"] = pay
	job["sticker"] = SOURCE
	return job


## One offer a day has been withdrawn, and another customer's takes its place, for exactly what
## the first one paid and in no more bench minutes. If the lab can do the first it can do the
## second. With nothing to put in its place, the same job comes back with a sticker on it.
## Nobody withdraws anything once the company has collapsed. A customer still has the sticker until
## the folder is full, so it can always be filled.
## Returns the phone's line, or "".
static func swap_offer(farm: Node, eligible: Array[Dictionary], day: int) -> String:
	var board: Array = farm.job_board
	var over: bool = CollapseCase.stage_of(farm) != ""
	if stage_of(farm) == "" or board.is_empty() or over and QuestEngine.is_done(farm, QUESTS[1]):
		return ""
	var on_board: Array = board.map(func(job: Dictionary) -> String: return str(job.id))
	var spare: Array[Dictionary] = eligible.filter(func(job: Dictionary) -> bool:
		return str(job.id) not in on_board and not _spec(str(job.id)).is_empty())
	for i: int in 0 if over else board.size():
		var slot: int = posmod(day + i, board.size())
		var gone: Dictionary = board[slot]
		var can_do: bool = farm.job_accept_problem(gone) == ""
		var fits: Array[Dictionary] = spare.filter(func(job: Dictionary) -> bool:
			return float(job.bench_minutes) <= float(gone.bench_minutes) and (not can_do or farm.job_accept_problem(job) == ""))
		if not fits.is_empty():
			board[slot] = _with_sticker(fits[posmod(day, fits.size())], int(gone.pay))
			return line("job_withdrawn") % [gone.customer, gone.item, SP811.integer(int(gone.pay)),
				board[slot].customer, board[slot].item, SP811.integer(int(board[slot].pay))]
	for i: int in board.size():
		var slot: int = posmod(day + i, board.size())
		if not _spec(str(board[slot].id)).is_empty() and farm.job_accept_problem(board[slot]) == "":
			board[slot] = _with_sticker(board[slot], int(board[slot].pay))
			break
	return ""


## The decimals that show every step of `resolution`: two for 0.25, one for 0.1.
static func places_for(resolution: float) -> int:
	var places: int = 0
	while places < 6 and not is_equal_approx(snappedf(resolution, pow(10.0, -places)), resolution):
		places += 1
	return places


## A customer's item with a sticker was calibrated: puts its as-found on the job's row. Drawn now
## and not before, so there is nothing to give away. Judged by the bench's own budget and rule.
static func note_job(farm: Node, job: Dictionary, result: Dictionary) -> void:
	if job.get("sticker", "") != SOURCE:
		return
	var spec: Dictionary = _spec(str(job.get("id", "")))
	if spec.is_empty():
		return
	var item := DriftingSensor.new()
	item.mpe = float(spec.tolerance)
	item.resolution = float(spec.resolution)
	item.standard_sensitivity = float(spec.standard_sensitivity)
	var u_op: float = item.mpe * DataManager.get_number(farm.DRIFT_TABLE, "calibration_uncertainty/operator_fraction_of_mpe", 0.0)
	var limit: float = CalUncertainty.budget(item, farm.get_sensor(result.standard_id), u_op, 0.0,
		farm.certificates.get(result.standard_id, {})).acceptance_limit
	var found: float = snappedf(farm.rng.randfn(0.0, num("SPREAD")) * item.mpe, item.resolution)
	var raw: String = str(spec.unit)
	result["sticker"] = SOURCE
	result["as_found"] = found
	result["mpe"] = item.mpe
	result["unit"] = " percentage points" if raw.contains("%") or raw.begins_with("percentage") else raw if raw == "°" else " " + raw
	result["places"] = places_for(item.resolution)
	result["as_found_result"] = CalUncertainty.classify(found, item.mpe, limit)


# --- Saves ----------------------------------------------------------------------------

static func _days_ok(raw: Variant) -> bool:
	if not raw is Dictionary or raw.size() > 1000:
		return false
	for id: Variant in raw:
		if not id is String or id == "" or id.length() > CoopSession.MAX_TEXT or not raw[id] is int or raw[id] < 0 or raw[id] > DAY_MAX:
			return false
	return true


## "" or why a saved certainty_state can't be.
static func problem(raw: Variant) -> String:
	const BAD: String = "'certainty_state' is not valid."
	if not raw is Dictionary:
		return BAD
	if raw.is_empty():
		return ""
	var later: Array[String] = LATER_KEYS.filter(func(key: String) -> bool: return raw.has(key))
	if raw.size() != KEYS.size() + later.size() or not raw.has_all(KEYS) or not raw.called is int or raw.called < 1 or raw.called > DAY_MAX:
		return BAD
	for key: String in ["heard", "subscribed", "warned"]:
		if not raw[key] is bool:
			return BAD
	if not _days_ok(raw.stickers) or not _days_ok(raw.ever):
		return BAD
	if raw.subscribed and not raw.heard or not raw.subscribed and not raw.stickers.is_empty():
		return BAD
	if raw.has(CollapseCase.HEARD_KEY) and (not raw.heard or not CollapseCase._day_ok(raw[CollapseCase.HEARD_KEY], raw.called)):
		return BAD
	if raw.has(CollapseCase.WAITED_KEY) and (not raw.heard or raw.has(CollapseCase.KEY) or not CollapseCase._day_ok(raw[CollapseCase.WAITED_KEY], 1)):
		return BAD
	if raw.has(CollapseCase.KEY) and not CollapseCase.is_ok(raw[CollapseCase.KEY], raw):
		return BAD
	if raw.has(OnBehalfCase.KEY) and not OnBehalfCase.is_ok(raw[OnBehalfCase.KEY], raw):
		return BAD
	if raw.has(ChetErrands.KEY) and not ChetErrands.is_ok(raw[ChetErrands.KEY], raw):
		return BAD
	return "" if raw.ever.has_all(raw.stickers.keys()) else BAD
