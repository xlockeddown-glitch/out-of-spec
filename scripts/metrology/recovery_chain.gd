class_name RecoveryChain
extends RefCounted
## The Long Recal (story acts, slices 7 and 8): the way back for a farm that let its
## calibrations lapse. Verify from the top of the chain down, then ask for an audit with
## no grace, and get the RETURNED TO SPEC stamp.
##
## The rules work on any list of instrument ids, so the colony's can be a second set. `farm`
## is a GameState, or anything with the same instruments, certificates and records.
##
## An instrument is verified when its own papers hold and everything its last traceable
## calibration rests on is verified too, up to OIRM. An instrument still in date does not
## have to be calibrated again: once its standard is back, the standard's as-found either
## leaves the old calibration standing or recalls it (GameState.recall).
##
## Nothing here reads a sensor's error or band but findings(), which is the audit itself. So
## no refusal, count or row can tell a player that something has drifted before a
## calibration has.
##
## Saved in GameState.recal_state (KEYS). The counts are worked out from the logs each time.
## Words: data/dialogue_dispatches.json, `long_recal`. Numbers: data/economy.json, `long_recal`.

const QUEST: String = "the_long_recal"
const QUESTS: Array[String] = [QUEST]
const DAY_MAX: int = 1000000000
const MAX_FOUND_TEXT: int = 400
## offered: the way back is open, until it is taken and passed. began: its day, or -1.
## set: the instruments it is about. one_fee_day: the day the standards went up for one fee,
## or -1. audit: the morning the strict audit is booked for, or -1. found: what the last one
## found, as { id, text, fine }. stamps: the days a strict audit found nothing.
const KEYS: Array[String] = ["offered", "began", "set", "one_fee_day", "audit", "found", "stamps"]


static func clean() -> Dictionary:
	return { "offered": false, "began": -1, "set": [], "one_fee_day": -1, "audit": -1, "found": [], "stamps": [] }


static func line(key: String) -> String:
	return str(DataManager.get_value(&"dialogue_dispatches", "long_recal/" + key, ""))


static func num(key: String, fallback: float) -> float:
	return DataManager.get_number(&"economy", "long_recal/" + key, fallback)


# --- The chain, for any instruments ---------------------------------------------

## What `id`'s present papers rest on: the standard of its last traceable calibration, or the
## one that certified it on the bench. "" for a certificate from OIRM or a maker.
static func rests_on(farm: Node, id: String) -> String:
	var sensor: DriftingSensor = farm.get_sensor(id)
	if sensor == null:
		return ""
	if sensor.role == "standard":
		return str((farm.certificates.get(id, {}) as Dictionary).get("reference_id", ""))
	return str((farm._last_traceable_record(id) as Dictionary).get("standard_id", ""))


## What is wrong with `id`'s own papers, to go after "is", or "". A tag is not among them.
static func paper_fault(farm: Node, id: String) -> String:
	var sensor: DriftingSensor = farm.get_sensor(id)
	if sensor == null:
		return line("fault_gone")
	if farm.at_oirm.has(id):
		return line("fault_away") % SP811.integer(int(farm.at_oirm[id]))
	if sensor.role == "standard" and not farm.certificates.has(id):
		return line("fault_no_certificate")
	if sensor.role != "standard" and (farm._last_traceable_record(id) as Dictionary).is_empty():
		return line("fault_no_record")
	if farm.suspect_units.has(id):
		return line("fault_suspect")
	if sensor.is_overdue(GameClock.get_day_index()):
		return line("fault_overdue")
	if farm._untraceable_since_cal.has(id):
		return line("fault_untraceable")
	return ""


## The first thing to put right for `id`, looking from the top of its chain down:
## { "id", "why" }, or {} when it is verified.
static func trouble(farm: Node, id: String, path: Array = []) -> Dictionary:
	var above: String = rests_on(farm, id)
	if above != "" and above != id and not above in path:
		var higher: Dictionary = trouble(farm, above, path + [id])
		if not higher.is_empty():
			return higher
	var why: String = paper_fault(farm, id)
	if why == "" and farm.is_tagged(id):
		why = line("fault_tagged")
	return {} if why == "" else { "id": id, "why": why }


static func is_verified(farm: Node, id: String) -> bool:
	return trouble(farm, id).is_empty()


## Why `id` must not be calibrated yet: the standard it would be calibrated against is itself
## in doubt. It names where to start. "" when the standard is verified, and where the bench
## has a plainer answer of its own (that standard is at OIRM, or only tagged).
static func reference_problem(farm: Node, id: String) -> String:
	var sensor: DriftingSensor = farm.get_sensor(id)
	if sensor == null or sensor.calibrated_by == "" or farm.get_sensor(sensor.calibrated_by) == null:
		return ""
	var reference: String = sensor.calibrated_by
	var found: Dictionary = trouble(farm, reference)
	if found.is_empty():
		return ""
	if found["id"] == reference:
		if farm.at_oirm.has(reference) or paper_fault(farm, reference) == "":
			return ""
		return line("start_higher") % [farm.instrument_name(id), farm.instrument_name(reference), found["why"]]
	return line("start_there") % [farm.instrument_name(id), farm.instrument_name(reference), farm.instrument_name(found["id"]), found["why"]]


## `ids` from the top of the chain down: a standard after the one that calibrates it, then
## the units. Otherwise in the order given.
static func top_down(farm: Node, ids: Array) -> Array[String]:
	var layers: Dictionary = {}
	for id: String in ids:
		(layers.get_or_add(_depth(farm, id), []) as Array).append(id)
	var depths: Array = layers.keys()
	depths.sort()
	var out: Array[String] = []
	for depth: int in depths:
		out.append_array(layers[depth])
	return out


static func _depth(farm: Node, id: String) -> int:
	var sensor: DriftingSensor = farm.get_sensor(id)
	if sensor == null or sensor.role != "standard":
		return 1000
	var depth: int = 0
	var path: Array[String] = [id]
	while farm.has_bench_reference(path[-1]) and not str(farm.get_sensor(path[-1]).calibrated_by) in path:
		path.append(str(farm.get_sensor(path[-1]).calibrated_by))
		depth += 1
	return depth


## { "standards", "standards_ok", "units", "units_ok", "suspect" } over `ids`.
static func counts(farm: Node, ids: Array) -> Dictionary:
	var out: Dictionary = { "standards": 0, "standards_ok": 0, "units": 0, "units_ok": 0, "suspect": 0 }
	for id: String in ids:
		var kind: String = "standards" if farm.get_sensor(id).role == "standard" else "units"
		out[kind] += 1
		if is_verified(farm, id):
			out[kind + "_ok"] += 1
		if farm.suspect_units.has(id):
			out["suspect"] += 1
	return out


## A strict audit of `ids` on `day`: { "findings": [{ id, text, fine }], "fine": int }. The rules
## and the fines are the ordinary audit's (AuditEngine.evaluate) with no excuse for a standard
## that was away. Strict means that these are findings too, without a fine: a reading in the
## guard band, a tag, an instrument that is away, a chain that does not hold, and a recall from
## this same morning. It changes nothing on the farm.
static func findings(farm: Node, day: int, ids: Array) -> Dictionary:
	var found: Array[Dictionary] = []
	var judged: Dictionary = {}
	var suspects: Dictionary = {}
	for id: String in top_down(farm, ids):
		if farm.is_tagged(id):
			found.append(_finding(farm, id, line("found_tagged"), 0))
		elif farm.at_oirm.has(id):
			found.append(_finding(farm, id, line("found_away") % SP811.integer(int(farm.at_oirm[id])), 0))
		else:
			judged[id] = farm.get_sensor(id)
			if int(farm.suspect_units.get(id, day)) < day:
				suspects[id] = farm.suspect_units[id]
	var no_records: Array[Dictionary] = []
	var report: Dictionary = AuditEngine.evaluate(day, judged, farm.offence_counts, no_records, suspects)
	for row: Dictionary in report["lines"]:
		var id: String = row["instrument_id"]
		var sensor: DriftingSensor = farm.get_sensor(id)
		var said: PackedStringArray = []
		if row["band"] != DriftingSensor.Band.IN_BAND:
			said.append(line("found_reading") % [sensor.format_value(row["as_found"]), SP811.number(row["ratio"], 3), DriftingSensor.band_label(row["band"])])
		if row["overdue"]:
			said.append(sensor.overdue_words(day))
		if farm.suspect_units.has(id):
			said.append(line("found_suspect"))
		if said.is_empty():
			var broken: Dictionary = trouble(farm, id)
			# A standard of the set that is the cause has a finding of its own.
			if broken.is_empty() or (broken["id"] != id and broken["id"] in ids):
				continue
			said.append(line("found_own_chain") % broken["why"] if broken["id"] == id else line("found_chain") % [farm.instrument_name(broken["id"]), broken["why"]])
		found.append(_finding(farm, id, ", ".join(said), int(row["fine"])))
	return { "findings": found, "fine": int(report["total_fine"]) }


static func _finding(farm: Node, id: String, what: String, fine: int) -> Dictionary:
	var end: String = line("found_fine") % SP811.integer(fine) if fine > 0 else line("found_no_fine")
	return { "id": id, "text": "%s: %s. %s" % [farm.instrument_name(id), what, end], "fine": fine }


# --- The farm's own Long Recal --------------------------------------------------

## "" (nothing), "offered", "running", "clean" (the strict audit can be asked for), "asked"
## or "stamped".
static func stage_of(farm: Node) -> String:
	var state: Dictionary = farm.recal_state
	if int(state["began"]) >= 0:
		if int(state["audit"]) >= 0:
			return "asked"
		return "clean" if members(farm).all(func(id: String) -> bool: return is_verified(farm, id)) else "running"
	if state["offered"]:
		return "offered"
	return "" if (state["stamps"] as Array).is_empty() else "stamped"


static func is_running(farm: Node) -> bool:
	return int(farm.recal_state["began"]) >= 0


## The instruments it is about that are still in use, from the top down.
static func members(farm: Node) -> Array[String]:
	var here: Array[String] = farm.unit_ids() + farm.standard_ids()
	return top_down(farm, (farm.recal_state["set"] as Array).filter(func(id: String) -> bool: return id in here))


## The bench's refusal while it runs: GameState._calibration_refusal asks.
static func refusal(farm: Node, id: String) -> String:
	return reference_problem(farm, id) if is_running(farm) else ""


## Host: opens the way back once the farm is WONKY or worse. It stays open until it is taken.
## A tag hides an instrument from the tier but not from here, and a farm whose tier has only
## not dropped yet has nothing to come back from.
static func offer(farm: Node, day: int) -> void:
	var state: Dictionary = farm.recal_state
	var tier: int = int(num("offer_tier", 2.0))
	# A way back is for a farm that has been somewhere: one whose players have calibrated.
	if not (farm.cal_log as Array).any(func(row: Dictionary) -> bool: return bool(row.get("traceable", false)) and str(row.get("performed_by", "")) != farm.MANAGER_ID and str(row.get("programmed_by", "")) == ""):
		return
	if FarmCommands.guest or state["offered"] or is_running(farm) or farm.exposure_tier < tier \
			or DriftExposure.tier_for(DriftExposure.of(farm, day)["pct"]) < tier:
		return
	state["offered"] = true
	if QuestEngine.is_done(farm, QUEST):
		farm.post_phone(line("offered_again"))
	farm.recal_changed.emit()


## The calibrations nothing can vouch for once `standard_id` has been adjusted without a traceable
## one: those made with it on `certificate`, the one it held then, and what was made on the
## certificates that came of them. Its next as-found says nothing about the time before the
## adjustment, so no recall could ever clear or catch these: they are suspect as they stand.
## A certificate comes before the work done on it, so one pass through the log follows the chain.
static func unproven(farm: Node, standard_id: String, certificate: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if certificate.is_empty():
		return out
	var lost: Array[String] = [str(certificate["id"])]
	for record: Dictionary in farm.cal_log:
		if not farm._is_judgeable_cal_record(record) or not record.get("traceable", false):
			continue
		var on: String = str(record.get("standard_certificate", ""))
		# A record too old to name its certificate goes by its day, as in GameState.recall().
		if on in lost or (on == "" and record["standard_id"] == standard_id and int(record["day"]) >= int(certificate["day"])):
			out.append(record)
			if str(record.get("certificate", "")) != "":
				lost.append(record["certificate"])
	return out


## The instruments whose present papers are one of these `records`, in service or not. One that
## has been calibrated since is not among them.
static func resting_on(farm: Node, records: Array[Dictionary]) -> Array[String]:
	var latest: Dictionary = {}
	for record: Dictionary in records:
		latest[record["instrument_id"]] = record
	var out: Array[String] = []
	for id: String in latest:
		var sensor: DriftingSensor = farm.get_sensor(id)
		if sensor == null:
			continue
		if is_same(farm._last_traceable_record(id), latest[id]) if sensor.role != "standard" \
				else (farm.certificates.get(id, {}) as Dictionary).get("id", "") == latest[id].get("certificate"):
			out.append(id)
	return out


## What rests on a standard that is adjusted like that now, and is not suspect yet.
static func no_evidence(farm: Node) -> Array[String]:
	var lost: Array[Dictionary] = []
	for id: String in farm.standard_ids():
		if farm._untraceable_since_cal.has(id):
			lost.append_array(unproven(farm, id, farm.certificates.get(id, {})))
	var resting: Array[String] = resting_on(farm, lost)
	return (farm.unit_ids() + farm.standard_ids()).filter(func(id: String) -> bool:
		return id in resting and not farm.suspect_units.has(id))


## What accepting hangs a tag on: everything overdue or suspect.
static func to_tag(farm: Node) -> Array[String]:
	var today: int = GameClock.get_day_index()
	var lost: Array[String] = no_evidence(farm)
	return top_down(farm, farm.unit_ids() + farm.standard_ids()).filter(func(id: String) -> bool:
		return (farm.get_sensor(id).is_overdue(today) or farm.suspect_units.has(id) or id in lost) \
			and not farm.is_tagged(id) and not farm.at_oirm.has(id))


## The standards that have to go up: their own papers do not hold, or will not by the
## morning after they are back. One that gets its time over the relay never goes.
static func to_send(farm: Node) -> Array[String]:
	var soon: int = GameClock.get_day_index() + 2
	return members(farm).filter(func(id: String) -> bool:
		var sensor: DriftingSensor = farm.get_sensor(id)
		return sensor.role == "standard" and not sensor.relay_disciplined and not farm.at_oirm.has(id) \
			and (paper_fault(farm, id) != "" or sensor.is_overdue(soon)))


## OIRM's price for sending `count` standards: one fee for all of them the first time, and
## afterwards one fee for each, as on the drop pod.
static func trip_fee(farm: Node, count: int) -> int:
	return farm.oirm_fee() * (1 if int(farm.recal_state["one_fee_day"]) < 0 else count)


## The morning a strict audit asked for now is held: the next one with no regular audit.
static func audit_day(farm: Node) -> int:
	var day: int = GameClock.get_day_index() + 1
	var cadence: int = maxi(int(farm._schedule("cadence_days", 5.0)), 1)
	var regular: bool = farm.audit_held_day < 0 or (farm.audit_held_day == 0 and day % cadence == 0)
	return day + 1 if regular else day


## Why the strict audit can't be asked for now, or "". It says nothing a sticker does not.
static func ask_problem(farm: Node) -> String:
	if not is_running(farm):
		return line("not_running")
	if int(farm.recal_state["audit"]) >= 0:
		return line("asked_already") % SP811.integer(int(farm.recal_state["audit"]))
	var day: int = audit_day(farm)
	for id: String in members(farm):
		var found: Dictionary = trouble(farm, id)
		if not found.is_empty():
			return line("not_yet") % [farm.instrument_name(found["id"], true), found["why"]]
	for id: String in members(farm):
		var sensor: DriftingSensor = farm.get_sensor(id)
		if sensor.is_overdue(day) and not farm.is_relay_locked(id):
			return line("due_before") % [farm.instrument_name(id, true), SP811.integer(sensor.cal_due_day), SP811.integer(day)]
	return ""


# --- The host's commands ----------------------------------------------------------

static func _guard(farm: Node, who: String) -> String:
	if FarmCommands.guest:
		return line("not_host")
	return line("players_only") if who == farm.MANAGER_ID or farm.robots.has(who) or not who in farm.players_present() else ""


static func _no(said: String) -> Dictionary:
	return { "ok": false, "line": said }


static func _yes(farm: Node, said: String) -> Dictionary:
	farm.recal_changed.emit()
	farm.recal_quests()
	return { "ok": true, "line": said }


## `ids` as a command's list, which holds only MAX_PLAYERS texts of MAX_TEXT letters: several ids
## share a text, with commas between. What does not fit is left out.
static func pack(ids: Array[String]) -> Array:
	var texts: Array = []
	for id: String in ids:
		if not texts.is_empty() and (texts[-1] as String).length() + 1 + id.length() <= CoopSession.MAX_TEXT:
			texts[-1] += "," + id
		elif texts.size() < CoopSession.MAX_PLAYERS:
			texts.append(id)
	return texts


static func unpack(texts: Array) -> Array[String]:
	var ids: Array[String] = []
	for text: Variant in texts:
		for id: String in str(text).split(",", false):
			ids.append(id)
	return ids


## Takes it on: everything overdue or suspect gets its tag at once, but for `left_in_use`.
static func start(farm: Node, who: String, left_in_use: Array) -> Dictionary:
	var why: String = _guard(farm, who)
	if why == "" and stage_of(farm) != "offered":
		why = line("not_offered")
	if why != "":
		return _no(why)
	var left: Array[String] = unpack(left_in_use)
	var tags: Array[String] = to_tag(farm).filter(func(id: String) -> bool: return not id in left)
	var lost: Array[String] = no_evidence(farm)
	for id: String in lost:
		farm.suspect_units[id] = GameClock.get_day_index()
	var state: Dictionary = farm.recal_state
	state["began"] = GameClock.get_day_index()
	state["set"] = Array(top_down(farm, farm.unit_ids() + farm.standard_ids()), TYPE_NIL, &"", null)
	state["audit"] = -1
	state["found"] = []
	farm.tagged_instruments.append_array(tags)
	for id: String in tags:
		CertaintyCase.tagged(farm, id)
	farm.post_phone(line("began") % SP811.integer(tags.size()))
	if not lost.is_empty():
		farm.post_phone(line("no_evidence") % ", ".join(lost.map(func(id: String) -> String: return farm.instrument_name(id))))
	farm._note_exposure(false, GameClock.get_day_index())
	ZoneSign.down(farm)
	return _yes(farm, line("said_began"))


## Every standard that needs it goes up together and is back the next morning. OIRM bills the
## farm, so an empty wallet is no dead end: the balance may go below zero, as with a fine.
static func send(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who)
	if why == "" and not is_running(farm):
		why = line("not_running")
	if why != "":
		return _no(why)
	var ids: Array[String] = to_send(farm)
	if ids.is_empty():
		return _no(line("nothing_to_send"))
	var today: int = GameClock.get_day_index()
	var fee: int = trip_fee(farm, ids.size())
	if int(farm.recal_state["one_fee_day"]) < 0:
		farm.recal_state["one_fee_day"] = today
	farm.add_credits(-fee)
	var names: PackedStringArray = []
	for id: String in ids:
		farm.at_oirm[id] = today + 1
		farm.oirm_trips.append({ "standard_id": id, "sent_day": today, "return_day": today + 1, "courier": true, "recal": true })
		names.append(farm.instrument_name(id))
	farm.post_phone(line("sent") % [", ".join(names), SP811.integer(fee), SP811.integer(today + 1)])
	farm.oirm_changed.emit()
	return _yes(farm, line("said_sent") % SP811.integer(today + 1))


static func ask(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who)
	if why == "":
		why = ask_problem(farm)
	if why != "":
		return _no(why)
	var day: int = audit_day(farm)
	farm.recal_state["audit"] = day
	farm.post_phone(line("asked") % SP811.integer(day))
	return _yes(farm, line("said_asked") % SP811.integer(day))


## Calls it off: the bench goes by its ordinary rules again. Tags stay on, and the way back
## stays open.
static func stop(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who)
	if why == "" and not is_running(farm):
		why = line("not_running")
	if why != "":
		return _no(why)
	_end(farm)
	farm.recal_state["offered"] = true
	farm.post_phone(line("stopped"))
	return _yes(farm, line("said_stopped"))


static func _end(farm: Node) -> void:
	farm.recal_state.merge({ "offered": false, "began": -1, "set": [], "audit": -1, "found": [] }, true)


## What went into service since it began joins it the next morning: a stamp covers the whole lab.
## Not once the audit is booked, so the list that was in order stays the list that is judged.
static func _let_in(farm: Node) -> void:
	var inside: Array = farm.recal_state["set"]
	var fresh: Array[String] = (farm.unit_ids() + farm.standard_ids()).filter(func(id: String) -> bool: return not id in inside)
	if fresh.is_empty():
		return
	inside.append_array(fresh)
	farm.recal_changed.emit()


# --- The strict audit -------------------------------------------------------------

## Host, each morning after the regular audits. A regular audit that morning goes first, and
## the strict one waits a day; so it does with nobody on the farm. It never touches the grace,
## the clean streak, the repeat offences, trust, the drop pod or the audit log.
static func dawn(farm: Node, day: int) -> void:
	var state: Dictionary = farm.recal_state
	if FarmCommands.guest or not is_running(farm):
		return
	if int(state["audit"]) < 0:
		_let_in(farm)
		return
	if day < int(state["audit"]):
		return
	var regular_today: bool = not farm.audit_log.is_empty() and int(farm.audit_log[-1].get("day", -1)) == day
	if regular_today or farm._everyone_away():
		state["audit"] = day + 1
		farm.post_phone(line("waits_regular" if regular_today else "waits_away") % SP811.integer(day + 1))
		farm.recal_changed.emit()
		return
	farm.post_phone(line("lands") % SP811.integer(day))
	var ids: Array[String] = members(farm)
	var result: Dictionary = findings(farm, day, ids)
	state["audit"] = -1
	state["found"] = Array(result["findings"], TYPE_NIL, &"", null)
	for finding: Dictionary in result["findings"]:
		farm.post_phone(finding["text"])
	if (result["findings"] as Array).is_empty():
		_end(farm)
		(state["stamps"] as Array).append(day)
		farm.post_phone(line("passed") % SP811.integer(ids.size()))
		farm.post_phone(line("stamp_phone") % [stamp_text(day), SP811.integer((state["stamps"] as Array).size())])
	else:
		if int(result["fine"]) > 0:
			farm.add_credits(-int(result["fine"]))
			farm.post_phone(line("fined") % [SP811.integer(int(result["fine"])), SP811.integer(farm.credits)])
		farm.post_phone(line("failed") % SP811.integer((result["findings"] as Array).size()))
	farm.recal_changed.emit()


# --- The stamp ----------------------------------------------------------------------

## The day of the latest stamp, or -1.
static func stamp_day(farm: Node) -> int:
	var stamps: Array = farm.recal_state["stamps"]
	return -1 if stamps.is_empty() else int(stamps[-1])


## The stamp day a certificate made now carries, or -1. Not while the lab has slid again: the
## mark is about the lab that signs, so it waits until the lab is back.
static func certificate_day(farm: Node) -> int:
	return -1 if farm.recal_state["offered"] or is_running(farm) else stamp_day(farm)


## "LAB RETURNED TO SPEC, day 212": it says whose return it is, on a certificate for something else.
static func certificate_text(day: int) -> String:
	return line("stamp_certificate") % SP811.integer(day)


## "RETURNED TO SPEC, day 212"
static func stamp_text(day: int) -> String:
	return line("stamp") % SP811.integer(day)


## The recovery job a stamped lab is offered next, or {}. Each is done once in a farm's life,
## however many stamps it has, so letting the farm slide again earns no more of them.
## The stamp for putting the colony's three right (OnBehalfCase) opens the same ones, for a clean lab too.
static func next_job(farm: Node) -> Dictionary:
	if stamp_day(farm) < 0 and OnBehalfCase.stage_of(farm) != "done":
		return {}
	var over: Array = farm.job_log.map(func(row: Dictionary) -> String: return str(row.get("recovery", "")))
	over.append_array(farm._board_taken)
	over.append_array(farm.active_jobs.map(func(job: Dictionary) -> String: return str(job.get("id", ""))))
	var jobs: Variant = DataManager.get_value(&"economy", "jobs/recovery", [])
	for job: Variant in (jobs if jobs is Array else []):
		if job is Dictionary and not str(job.get("id", "")) in over \
				and farm._band_index_named(str(job.get("min_band", ""))) <= farm.credibility_band_index():
			return (job as Dictionary).duplicate(true)
	return {}


# --- On screen ------------------------------------------------------------------------

## What each row still needs that only time brings. Such a row never hides one that can be done now.
const WAITS: Array[String] = ["away", "wait", "fuel_wait", "late"]
## Fuel kept over what the prover can takes, so the pump never refuses for a drop, L [PLACEHOLDER].
const FUEL_SPARE_L: float = 1.0


## Each instrument gets one place in the count, even if it takes two visits.
## Taking the job, asking and passing are the other three steps. {} with none under way.
static func next_step(farm: Node) -> Dictionary:
	var stage: String = stage_of(farm)
	if stage in ["", "stamped"]:
		return {}
	if stage == "offered":
		return _step("take", "cal_lab", 1, farm.unit_ids().size() + farm.standard_ids().size() + 3)
	var rows: Dictionary = work(farm)
	var total: int = rows.size() + 3
	var number: int = 2 + rows.values().count("done")
	# What can be done now, then what needs credits first, and only then a wait.
	for id: String in rows:
		if not rows[id] in WAITS and rows[id] != "done" and not str(rows[id]).begins_with("earn"):
			return _do(farm, id, rows[id], number, total)
	for id: String in rows:
		if str(rows[id]).begins_with("earn"):
			return _do(farm, id, rows[id], number, total)
	if stage == "asked":
		return _step("audit", "", total, total, "", [SP811.integer(farm.recal_state.audit)])
	for wait: String in WAITS:
		var id: Variant = rows.find_key(wait)
		if id == null:
			continue
		if wait == "away":
			return _step("away", "", number, total, id, [SP811.integer(farm.at_oirm[id])])
		if wait == "fuel_wait":
			return _step(wait, "", number, total, id)
		var above: String = _blocker(farm, id)
		if farm.at_oirm.has(above):
			return _step("away", "", number, total, above, [SP811.integer(farm.at_oirm[above])])
		return _step("wait", "", number, total, id, [farm.instrument_name(above)])
	return _step("ask", "cal_lab", total - 1, total)


static func _do(farm: Node, id: String, action: String, number: int, total: int) -> Dictionary:
	match action:
		"dip", "relay", "take_can":
			return _step(action, "tractor", number, total, id)
		"gauge":
			return _step(action, "dipped_tractor", number, total, id)
		"prove", "adjust", "pour", "order":
			return _step(action, "fuel_pump", number, total, id)
		"buy_can":
			return _step(action, "bram_bay", number, total, id)
		"earn_can":
			return _step(action, "", number, total, id, [SP811.integer(RoverFuel.CAN_PRICE_CR)])
		"earn_level":
			return _step(action, "", number, total, id, [SP811.integer(farm.lab_gate_level("oirm_account")), farm.instrument_name(id)])
		"earn_trip":
			return _step(action, "", number, total, id, [SP811.integer(farm.oirm_trip_fee())])
		"send":
			return _step(action, "cal_lab", number, total, id)
	return _step(action, "cal_lab", number, total, id, [farm.instrument_name(id)])


static func _step(key: String, place: String, number: int, total: int, id: String = "", args: Array = []) -> Dictionary:
	# A short line needn't say all that the long one does.
	var brief: String = line("short_%s" % key)
	return { "action": key, "text": line("next_%s" % key) % args, "short": brief % args.slice(0, brief.count("%s")),
		"place": place, "instrument": id, "step": number, "of": total }


## Whether the last strict audit read `id` out of its band and it hasn't been calibrated since. Its
## papers may hold all the same. The list of findings is public, so this tells no secret.
static func failed_reading(farm: Node, id: String) -> bool:
	if farm.is_relay_locked(id):
		return false
	var mark: String = line("found_reading").get_slice("%s", 2)
	return (farm.recal_state["found"] as Array).any(func(row: Dictionary) -> bool: return row["id"] == id and mark in row["text"])


## Host: `id` was calibrated traceably, so what the last strict audit found on it is put right.
static func settle(farm: Node, id: String) -> void:
	var found: Array = farm.recal_state["found"]
	var left: Array = found.filter(func(row: Dictionary) -> bool: return row["id"] != id)
	if left.size() == found.size():
		return
	farm.recal_state["found"] = left
	farm.recal_changed.emit()


## An old record may still stand once its standard comes back. For a new
## calibration it is today's reference that must be in order. A standard that isn't
## in service here is nothing to wait for.
static func _blocker(farm: Node, id: String) -> String:
	var here: Array[String] = farm.standard_ids()
	var old: Dictionary = trouble(farm, id)
	if not old.is_empty() and old.id != id and paper_fault(farm, id) == "" and old.id in here:
		return old.id
	var reference: String = farm.get_sensor(id).calibrated_by
	if not reference in here:
		return ""
	var above: String = trouble(farm, reference).get("id", "")
	if above == "" and failed_reading(farm, reference):
		return reference
	return above if above in here else ""


## The tractor on the farm whose tank was dipped today, one's own first, or "".
static func dipped_rover(farm: Node) -> String:
	var today: int = GameClock.get_day_index()
	for rid: String in [farm.rover_for(farm.local_player_id)] + farm.farm_rover_ids():
		if farm._fuel_dips.get(farm._tank_id(rid), -1) == today and not farm.rover_is_away(rid):
			return rid
	return ""


static func first_done(farm: Node, id: String) -> bool:
	if id == farm.FUEL_GAUGE_ID:
		return dipped_rover(farm) != ""
	return id == farm.PUMP_METER_ID and farm.farm_fuel_proving.get("day", -1) == GameClock.get_day_index()


## What of the fuel changes the next step. Driving changes the rest all the time.
static func fuel_marks(farm: Node) -> Array:
	return [dipped_rover(farm), farm.fuel_can_in_hand(farm.local_player_id) > 0.0,
		farm.fuel_can_on_rover(farm.rover_for(farm.local_player_id)) > 0.0]


## The pump meter's first half: the test needs fuel in the farm tank, reckoned for the coldest hour.
static func _meter_step(farm: Node) -> String:
	var who: String = farm.local_player_id
	var need: float = maxf(FarmFuel.PROVER_MIN_TANK_L,
		FarmFuel.liters_at_15_from_temp(FarmFuel.PROVER_NOMINAL_L, FarmFuel.TEMP_MIN_C)) + FUEL_SPARE_L
	if farm.farm_fuel_tank >= need:
		return "prove"
	if farm.fuel_can_in_hand(who) > 0.0:
		return "pour"
	if farm.fuel_can_on_rover(farm.rover_for(who)) > 0.0:
		return "take_can"
	# A load ordered now comes tomorrow morning: too late for an audit then.
	var audit: int = int(farm.recal_state["audit"])
	var in_time: bool = audit < 0 or audit > GameClock.get_day_index() + 1
	var coming: bool = farm.farm_fuel_pending > FarmFuel.RESIDUE
	if in_time and coming:
		return "fuel_wait"
	if in_time and farm.credits >= FarmFuel.BULK_ORDER_PRICE_CR:
		return "order"
	if farm.credits >= RoverFuel.CAN_PRICE_CR or farm.free_can_problem(who) == "":
		return "buy_can"
	return "fuel_wait" if coming else "earn_can"


## A standard whose papers hold but that failed the strict audit. The pick-up for all of them
## doesn't take it, so it goes up the ordinary way, unless an audit is booked and it can't go now.
static func _trip_step(farm: Node, sensor: DriftingSensor) -> String:
	var no_account: bool = sensor.tier >= 1 and not farm.has_oirm_account() and not farm.lab_gate_open("oirm_account")
	# With the audit booked, a standard that can go now is better away: that costs no fine.
	# One that can't go before the audit is too late to earn for.
	if stage_of(farm) == "asked" and (no_account or farm.credits < farm.oirm_trip_fee()):
		return "late"
	if no_account:
		return "earn_level"
	return "send_one" if farm.credits >= farm.oirm_trip_fee() else "earn_trip"


## The guide and the bench group the same rows. A tag alone needs lifting,
## but a calibration or OIRM return already takes care of its own tag.
## With the audit booked they are judged for its day.
static func work(farm: Node) -> Dictionary:
	var rows: Dictionary = {}
	var day: int = int(farm.recal_state["audit"]) if stage_of(farm) == "asked" else audit_day(farm)
	var sending: Array[String] = to_send(farm)
	for id: String in members(farm):
		var sensor: DriftingSensor = farm.get_sensor(id)
		var again: bool = failed_reading(farm, id) or (sensor.is_overdue(day) and not farm.is_relay_locked(id))
		if farm.at_oirm.has(id):
			rows[id] = "away"
		elif is_verified(farm, id) and not again:
			rows[id] = "done"
		elif id in sending:
			rows[id] = "send"
		elif not again and paper_fault(farm, id) == "" and trouble(farm, id).id == id:
			rows[id] = "tag"
		elif _blocker(farm, id) != "":
			rows[id] = "wait"
		elif sensor.relay_disciplined:
			rows[id] = "relay"
		elif id == farm.FUEL_GAUGE_ID:
			rows[id] = "gauge" if first_done(farm, id) else "dip"
		elif id == farm.PUMP_METER_ID:
			rows[id] = "adjust" if first_done(farm, id) else _meter_step(farm)
		elif sensor.role == "standard" and not farm.has_bench_reference(id):
			rows[id] = _trip_step(farm, sensor)
		else:
			rows[id] = "bench"
	return rows


## The phone's one line, or "". It is worked out again each time and never posted.
static func phone_text(farm: Node) -> String:
	var stage: String = stage_of(farm)
	if stage == "offered":
		return line("phone_offered")
	if not is_running(farm):
		return ""
	var now: Dictionary = counts(farm, members(farm))
	var top: String = line("phone_standards_ok") if now["standards_ok"] == now["standards"] \
		else line("phone_standards") % [SP811.integer(now["standards_ok"]), SP811.integer(now["standards"])]
	var audit: String = line("phone_asked") % SP811.integer(int(farm.recal_state["audit"])) if stage == "asked" else line("phone_not_asked")
	return line("phone_running") % [top, SP811.integer(now["units_ok"]), SP811.integer(now["units"]), SP811.integer(now["suspect"]), audit]


## What is wrong with `id`, for its row in the offer: its due-date sticker, or what a green one hides.
static func offer_text(farm: Node, id: String) -> String:
	if CertaintyCase.is_stickered(farm, id) and paper_fault(farm, id) != "":
		return line("ui_under_sticker") % paper_fault(farm, id)
	return TagOut.sticker(farm, id, GameClock.get_day_index())


## What to do about `id` now, for its row in the panel.
static func row_text(farm: Node, id: String, action: String = "") -> String:
	var words: String = line("row_holds") if action == "done" else _papers(farm, id)
	if not action in ["", "done", "away", "send"] and failed_reading(farm, id):
		words = line("row_failed_wait") % farm.instrument_name(_blocker(farm, id)) if action == "wait" \
			else line("row_failed_late" if action == "late" else "row_failed_send" if action in ["send_one", "earn_trip", "earn_level"] else "row_failed")
	elif not action in ["", "done", "away", "send", "wait", "tag"] and is_verified(farm, id):
		words = line("row_renew")
	if id in [farm.FUEL_GAUGE_ID, farm.PUMP_METER_ID]:
		var steps: String = line("row_gauge" if id == farm.FUEL_GAUGE_ID else "row_meter")
		var finished: bool = action == "done" and farm._last_traceable_record(id).get("day", -1) == GameClock.get_day_index()
		var first: String = line("row_done") if finished or first_done(farm, id) else ""
		var again: bool = action != "done" and first == ""
		var fuel: String = ""
		if action in ["pour", "take_can", "order", "buy_can", "earn_can"]:
			fuel = line("row_fuel")
		elif action == "fuel_wait":
			fuel = line("row_fuel_wait")
		return words + "." + fuel + "\n" + (steps % [first, line("row_done") if finished else ""]) + (line("row_dawn") if again else "")
	return words


static func _papers(farm: Node, id: String) -> String:
	var found: Dictionary = trouble(farm, id)
	var sensor: DriftingSensor = farm.get_sensor(id)
	if found.is_empty():
		return line("row_holds_due") % SP811.integer(sensor.cal_due_day) if id in to_send(farm) else line("row_holds")
	if farm.at_oirm.has(id):
		return line("row_away") % SP811.integer(int(farm.at_oirm[id]))
	if found["id"] != id and paper_fault(farm, id) == "":
		return line("row_waits") % [farm.instrument_name(found["id"]), found["why"]]
	var why: String = paper_fault(farm, id)
	if why == "":
		return line("row_tagged")
	if sensor.role == "standard":
		var here: bool = farm.has_bench_reference(id) and is_verified(farm, sensor.calibrated_by)
		return line("row_relay" if sensor.relay_disciplined else "row_send_or_bench" if here else "row_send") % why
	var next: Dictionary = trouble(farm, sensor.calibrated_by)
	if not next.is_empty():
		return line("row_waits_own") % [why, farm.instrument_name(next["id"])]
	return line("row_field" if id in [farm.FUEL_GAUGE_ID, farm.PUMP_METER_ID] else "row_bench") % why


# --- Saves ------------------------------------------------------------------------------

static func _day_ok(value: Variant, least: int = -1) -> bool:
	return value is int and value >= least and value <= DAY_MAX


## "" or why a saved recal_state can't be.
static func problem(raw: Variant) -> String:
	if not raw is Dictionary or (raw as Dictionary).size() != KEYS.size() or not (raw as Dictionary).has_all(KEYS):
		return "'recal_state' has the wrong keys."
	var state: Dictionary = raw
	if not state["offered"] is bool or not _day_ok(state["began"]) or not _day_ok(state["one_fee_day"]) or not _day_ok(state["audit"]):
		return "'recal_state' has a bad day."
	for key: String in ["set", "found", "stamps"]:
		if not state[key] is Array or (state[key] as Array).size() > 1000:
			return "'recal_state' has a bad list."
	for id: Variant in state["set"]:
		if not id is String or id == "" or (id as String).length() > CoopSession.MAX_TEXT:
			return "'recal_state' has a bad instrument."
	for day: Variant in state["stamps"]:
		if not _day_ok(day, 0):
			return "'recal_state' has a bad stamp."
	for finding: Variant in state["found"]:
		if not finding is Dictionary or not finding.get("id") is String or not finding.get("fine") is int or finding["fine"] < 0 \
				or not finding.get("text") is String or (finding["text"] as String).length() > MAX_FOUND_TEXT:
			return "'recal_state' has a bad finding."
	if state["began"] < 0 and (state["audit"] >= 0 or not (state["set"] as Array).is_empty()):
		return "'recal_state' has an audit with nothing under way."
	if state["began"] >= 0 and (state["set"] as Array).is_empty():
		return "'recal_state' has a recal of nothing."
	return ""
