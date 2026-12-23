class_name TransferCase
extends RefCounted
## Form T-4 (docs/design/story-acts, slice 21). Odalys's transfer request reaches the lab by
## mistake. Every player countersigns it, the thermometer she sends ahead is checked as found,
## and at 05:40 on the night before the next audit she is at the bench. After that she does one
## overdue instrument a night, and Dispatch is automated.
##
## It never works at audit time: the night bench does only what a player left out, against the
## lab's own standard. Numbers and lines: data/form_t4.json.

const TABLE: StringName = &"form_t4"
const QUEST: String = "form_t4"
const QUESTS: Array[String] = [QUEST]
## The quest whose end starts it: the first silk export.
const AFTER: String = "larder_export"
## The band the receiving lab needs (data/economy.json).
const BAND: String = "Accredited"
## How her calibrations are initialled in the log.
const INITIALS: String = "OB"
const STAGES: Array[String] = ["draft", "signed", "case", "certified", "arrived", "resident"]
const POINTS: Array[String] = ["ice", "gallium"]
## What a player may call OB-1, and the result each one names.
const CALLS: Dictionary = { "in": CalUncertainty.PASS, "unsure": CalUncertainty.INDETERMINATE, "out": CalUncertainty.FAIL }
const KEYS: Array[String] = ["stage", "signed", "signed_day", "reads", "cal_day", "arrive_day", "tonight", "nights"]
const DEFAULTS: Dictionary = { "ERROR": 0.02, "MPE": 0.05, "RES": 0.01, "U_REP": 0.002, "U_ICE": 0.002, "U_GALLIUM": 0.0005,
	"ICE": 0.0, "GALLIUM": 29.7646, "HOURS": 0.5, "ARRIVE_HOUR": 17.0 / 3.0, "YEARS": 6 }
const DAY_MAX: int = 1000000000
const SENDER: String = "[Odalys Brandt, BNH Dispatch]"
const SIGN_OFF: String = "Warmly, Dispatch."


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, float(DEFAULTS[key]))


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func lines(key: String) -> Array:
	var found: Variant = DataManager.get_value(TABLE, key, [])
	return found if found is Array else []


static func begin() -> Dictionary:
	return { "stage": "draft", "signed": [], "signed_day": -1, "reads": {}, "cal_day": -1,
		"arrive_day": -1, "tonight": "", "nights": 0 }


## "" until the form has come.
static func stage_of(farm: Node) -> String:
	return str(farm.transfer_state.get("stage", ""))


## True once she is in the dome.
static func is_here(farm: Node) -> bool:
	return stage_of(farm) in ["arrived", "resident"]


# --- The sums -----------------------------------------------------------------

static func point_value(point: String) -> float:
	return num("ICE" if point == "ice" else "GALLIUM")


static func reading_at(point: String) -> float:
	return snappedf(point_value(point) + num("ERROR"), num("RES"))


## Reading minus the fixed point.
static func error_of(point: String, reading: float) -> float:
	return reading - point_value(point)


## Expanded uncertainty of one as-found error, rounded up to 0.001 degC.
static func uncertainty(point: String) -> float:
	var res: float = CalUncertainty.resolution_to_standard(num("RES"))
	var rep: float = num("U_REP")
	var fixed: float = num("U_ICE" if point == "ice" else "U_GALLIUM")
	return ceilf(CalUncertainty.coverage_factor() * sqrt(res * res + rep * rep + fixed * fixed) * 1000.0 - 1e-6) / 1000.0


## Both points together: the biggest error, the widest uncertainty, the guard-banded limit,
## the TUR and the result. {} until both are read.
static func verdict(state: Dictionary) -> Dictionary:
	var reads: Dictionary = state.get("reads", {})
	if not reads.has_all(POINTS):
		return {}
	var worst: float = 0.0
	var u: float = 0.0
	for point: String in POINTS:
		var error: float = error_of(point, reads[point])
		if absf(error) > absf(worst):
			worst = error
		u = maxf(u, uncertainty(point))
	var limit: float = CalUncertainty.acceptance_limit(num("MPE"), u)
	return { "worst": worst, "u": u, "limit": limit, "tur": num("MPE") / u, "result": CalUncertainty.classify(worst, num("MPE"), limit) }


# --- What time does -----------------------------------------------------------

## The form comes on the first morning after an audit that is itself after the export.
static func is_due(farm: Node, day: int) -> bool:
	var export: int = int((farm.quest_state.get(AFTER, {}) as Dictionary).get("done", -1))
	if export < 0:
		return false
	for report: Dictionary in farm.audit_log:
		var held: int = int(report.get("day", 0))
		if held > export and held < day:
			return true
	return false


## When she comes, on the game clock: 05:40 at the end of the day before the audit.
static func arrives_at(state: Dictionary) -> float:
	return GameClock.elapsed_at_hour(maxi(int(state.arrive_day) - 1, 1), num("ARRIVE_HOUR"))


## Host: looked at whenever time has passed. The signatures are looked at here too, so a player
## who leaves without signing holds nothing up.
static func tick(farm: Node) -> void:
	if FarmCommands.guest:
		return
	match stage_of(farm):
		"draft":
			if _all_signed(farm):
				_file(farm)
		"certified":
			# The quest's next step says that the light is on. After a night slept through, dawn()
			# says it again under the audit's lines.
			if GameClock.elapsed_days >= arrives_at(farm.transfer_state) - 1e-9:
				_move(farm, "arrived")


## Host: one morning. Returns the lines to post once the morning's own are out.
static func dawn(farm: Node, day: int) -> Array[String]:
	var said: Array[String] = []
	if FarmCommands.guest:
		return said
	var state: Dictionary = farm.transfer_state
	match stage_of(farm):
		"":
			if is_due(farm, day):
				farm.transfer_state = begin()
				farm.transfer_changed.emit()
		"signed":
			if day > int(state.signed_day):
				state.stage = "case"
				said.append(line("case_came"))
				farm.transfer_changed.emit()
		"arrived":
			if day == int(state.arrive_day):
				said.append(line("light_since"))
		"resident":
			var night: String = _night(farm)
			if night != "":
				said.append(night)
			var auto: Array = lines("auto_lines")
			if not auto.is_empty() and farm.next_audit_day(day) == day + 1 and not ZoneSign.is_up(farm):
				@warning_ignore("integer_division")
				var turn: int = day / farm.next_audit_day(0)
				said.append("%s %s %s" % [line("auto_sender"), auto[posmod(turn, auto.size())], line("auto_sign")])
	return said


static func _move(farm: Node, stage: String) -> void:
	farm.transfer_state.stage = stage
	farm.transfer_changed.emit()
	farm.transfer_quests()


# --- The host's commands --------------------------------------------------------

## Why `who` can't do a job that belongs to `stage`, or "".
static func _guard(farm: Node, who: String, stage: String) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	return "" if stage_of(farm) == stage else line("moved_on")


static func _no(said: String) -> Dictionary:
	return { "ok": false, "line": said }


static func _yes(said: String) -> Dictionary:
	return { "ok": true, "line": said }


## The players here who have not signed.
static func unsigned(farm: Node) -> Array[String]:
	var signed: Array = farm.transfer_state.get("signed", [])
	return farm.players_present().filter(func(id: String) -> bool: return id not in signed)


static func _all_signed(farm: Node) -> bool:
	return not (farm.transfer_state.signed as Array).is_empty() and unsigned(farm).is_empty()


static func sign_form(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who, "draft")
	if why == "" and farm.credibility_band_index() < farm._band_index_named(BAND):
		why = line("need_band") % farm.credibility_text()
	if why != "":
		return _no(why)
	if who not in farm.transfer_state.signed:
		farm.transfer_state.signed.append(who)
		farm.transfer_changed.emit()
	if _all_signed(farm):
		_file(farm)
		return _yes(line("ui_signed"))
	return _yes(line("signed_by_you"))


static func _file(farm: Node) -> void:
	farm.transfer_state.signed_day = GameClock.get_day_index()
	farm.post_phone(line("filed"))
	_move(farm, "signed")


## One as-found reading at a fixed point. It takes bench time.
static func read_point(farm: Node, who: String, point: String) -> Dictionary:
	var why: String = _guard(farm, who, "case")
	if why == "" and point not in POINTS:
		why = line("moved_on")
	if why == "" and farm.transfer_state.reads.has(point):
		return _yes(line("read_already"))
	if why == "" and GameClock.waits_within(num("HOURS") / GameClock.HOURS_PER_DAY):
		why = GameState.NO_TIME_TONIGHT
	if why != "":
		return _no(why)
	var reading: float = reading_at(point)
	farm.transfer_state.reads[point] = reading
	GameClock.advance(num("HOURS") / GameClock.HOURS_PER_DAY)
	farm.transfer_changed.emit()
	return _yes(line("read_" + point) % SP811.number(reading, 2))


static func call_it(farm: Node, who: String, answer: String) -> Dictionary:
	var why: String = _guard(farm, who, "case")
	var found: Dictionary = verdict(farm.transfer_state)
	if why == "" and found.is_empty():
		why = line("need_both")
	if why == "" and CALLS.get(answer, "") != found.result:
		why = line("wrong") % [SP811.signed(found.worst, 3), SP811.number(num("MPE"), 2), SP811.number(found.limit, 3)]
	if why != "":
		return _no(why)
	var state: Dictionary = farm.transfer_state
	state.cal_day = GameClock.get_day_index()
	state.arrive_day = farm.next_audit_day(state.cal_day)
	farm.post_phone(line("certified_phone") % [SP811.signed(found.worst, 2), SP811.number(num("YEARS"), 0)])
	_move(farm, "certified")
	return _yes(line("certified"))


static func kettle(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who, "arrived")
	if why != "":
		return _no(why)
	_move(farm, "resident")
	farm.post_phone(line("night_open"))
	# With no first night behind them there is nothing for her to have moved.
	return _yes(line("kettle_grace" if farm.audit_grace_used else "kettle_plain"))


# --- The night bench ----------------------------------------------------------

## The lab's instruments that are overdue today, in the lab's order. The two that are proved where
## they stand, the fuel gauge and the pump's meter, never come to a bench.
static func overdue(farm: Node) -> Array[String]:
	var today: int = GameClock.get_day_index()
	return farm.unit_ids().filter(func(id: String) -> bool:
		return farm.get_sensor(id).is_overdue(today) and id not in [farm.FUEL_GAUGE_ID, farm.PUMP_METER_ID])


## Why `id` can't be done tonight, or "". `who` is the player who leaves it out: what they could
## not calibrate at the bench (the fuel gauge, the pump's meter), she can't either.
static func night_problem(farm: Node, id: String, who: String) -> String:
	if id not in farm.unit_ids():
		return line("no_unit")
	var name: String = farm.instrument_name(id, true)
	if not farm.get_sensor(id).is_overdue(GameClock.get_day_index()):
		return line("not_overdue") % name
	return _chain_problem(farm, id, who)


static func _chain_problem(farm: Node, id: String, who: String) -> String:
	var budget: Dictionary = farm.calibration_budget(id, who)
	if budget.is_empty():
		return line("no_standard") % farm.instrument_name(id, true)
	var refused: Dictionary = farm._calibration_refusal(id, who, false)
	if not refused.is_empty():
		return str(refused.reason)
	var fault: String = farm.standard_problem(budget.standard_id)
	return "" if fault == "" else line("standard_out") % [farm.instrument_name(budget.standard_id, true), fault]


## Leaves `id` out for tonight in place of what was there, or with "" takes that back.
static func leave_out(farm: Node, who: String, id: String) -> Dictionary:
	var why: String = _guard(farm, who, "resident")
	if why == "" and id == "" and farm.transfer_state.tonight == "":
		why = line("nothing_left")
	if why == "" and id != "":
		why = night_problem(farm, id, who)
	if why != "":
		return _no(why)
	farm.transfer_state.tonight = id
	farm.transfer_changed.emit()
	return _yes(line("taken_back") if id == "" else line("left") % farm.instrument_name(id, true))


## Host: her night's work, done as the grace calibration is (MANAGER_ID: no player's XP, trust or
## score), so the chain, the interval rule and the as-found are the real ones. Returns her note.
static func _night(farm: Node) -> String:
	var state: Dictionary = farm.transfer_state
	var id: String = state.tonight
	if id == "":
		return ""
	state.tonight = ""
	farm.transfer_changed.emit()
	if id not in farm.unit_ids():
		return line("night_refused") % [farm.instrument_name(id, true), line("no_unit")]
	var name: String = farm.instrument_name(id, true)
	if not farm.get_sensor(id).is_overdue(GameClock.get_day_index()):
		return line("night_already") % name
	var why: String = _chain_problem(farm, id, farm.MANAGER_ID)
	var record: Dictionary = farm.calibrate(id, farm.MANAGER_ID) if why == "" else {}
	if why == "" and (record.is_empty() or record.get("refused", false)):
		why = str(record.get("reason", ""))
	if why != "":
		return line("night_refused") % [name, why]
	record["cal_initials"] = INITIALS
	state.nights += 1
	if record.result == CalUncertainty.PASS:
		return line("night_done") % name
	return line("night_close" if record.result == CalUncertainty.INDETERMINATE else "night_found_out") % [
		name, farm.get_sensor(id).format_value(record.as_found)]


# --- Dispatch without her -----------------------------------------------------

## A phone line as it goes out once she lives here: Dispatch's own are signed by the machine, and
## hers by her. Anyone else's line is left alone, even one that quotes the old sign-off.
static func signed_off(farm: Node, text: String) -> String:
	if stage_of(farm) != "resident":
		return text
	if text.begins_with("ODALYS:"):
		return hers(text)
	if text.begins_with(SENDER) or text.begins_with("DAY "):
		return text.replace(SENDER, line("auto_sender")).replace(SIGN_OFF, line("auto_sign"))
	return text


## A quest line of hers with her own sign-off.
static func hers(text: String) -> String:
	return text.replace(SIGN_OFF, "O.")


## Her line at the bench: one a day, the same for everyone.
static func talk_line(day: int) -> String:
	var all: Array = lines("talk")
	return "" if all.is_empty() else str(all[posmod(day, all.size())])


# --- Saves --------------------------------------------------------------------

static func _day_ok(value: Variant) -> bool:
	return value is int and value >= -1 and value <= DAY_MAX


## "" or why a saved transfer_state can't be. Tuning a [PLACEHOLDER] must not turn a save away.
static func problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'transfer_state' is not a dictionary."
	var state: Dictionary = raw
	if state.is_empty():
		return ""
	if state.size() != KEYS.size() or not state.has_all(KEYS):
		return "'transfer_state' has the wrong keys."
	if not state.stage is String or state.stage not in STAGES:
		return "'transfer_state' has an unknown stage."
	if not state.signed is Array or state.signed.size() > 1000:
		return "'transfer_state' has bad signatures."
	for who: Variant in state.signed:
		if not who is String or who == "" or who.length() > CoopSession.MAX_TEXT:
			return "'transfer_state' has bad signatures."
	if not _day_ok(state.signed_day) or not _day_ok(state.cal_day) or not _day_ok(state.arrive_day) or not _day_ok(state.nights):
		return "'transfer_state' has a bad day."
	if not state.reads is Dictionary or state.reads.size() > POINTS.size():
		return "'transfer_state' has bad readings."
	for point: Variant in state.reads:
		if point not in POINTS or not state.reads[point] is float or not is_finite(state.reads[point]) or absf(state.reads[point]) > 1000.0:
			return "'transfer_state' has bad readings."
	if not state.tonight is String or state.tonight.length() > CoopSession.MAX_TEXT:
		return "'transfer_state' has a bad night bench."
	var at: int = STAGES.find(state.stage)
	if at >= STAGES.find("signed") and (state.signed.is_empty() or state.signed_day < 1):
		return "'transfer_state' is past the form with nobody's name on it."
	if at >= STAGES.find("certified") and (state.reads.size() < POINTS.size() or state.arrive_day < 1):
		return "'transfer_state' is past the thermometer with no readings."
	return ""
