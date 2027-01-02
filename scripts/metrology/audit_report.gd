class_name AuditReport
extends RefCounted
## What a held audit says, in words: the page (AuditReportUI) and the phone's one line of what failed.
## It reads GameState.audit_log and changes nothing: no judging, no fine, nothing saved.
##
## An audit keeps its lines while it is one of the newest GameState.WHOLE_AUDITS. An older one keeps its
## day, verdict and total, and its page says so.
## The readings and due days are the audit's own. What the report does not hold is worked out as of now,
## and only on the newest report: the chains, the balance, and what is still to be done. All of it comes
## from papers (records, certificates, due days, tags), never from an instrument's true error, which
## nobody has measured since.
##
## Words are [PLACEHOLDER], except those the phone and the bench already used.

## How a verdict or a row is coloured. BAD, the red, is only for truly out of tolerance.
enum Tone { PLAIN, GOOD, WARN, BAD }

const MAX_NAMES: int = 3
const NO_FINE: String = "No fine"
const WAIVED: String = "WAIVED (one-time warning)"
const PHONE_FAILED: String = "VANCE: Written up: %s. The audit report, in the actions menu, says what to do about it."
const PHONE_EXCUSED: String = "VANCE: Overdue, but excused while the standard was at OIRM: %s. Calibrate before the day %s audit."
const NO_AUDIT: String = "No audit has been held yet. %s"
const NEXT_AUDIT: String = "The next one is due on day %s at 06:00."
const OLD_AUDIT: String = "Only the verdict and the total are left of this audit. The full lines are kept for the last %s audits."
const EARLIER: String = "This is an older audit. Open the latest report to see what you still have to do, and the calibration chains."


# --- Names and words ------------------------------------------------------------------

## Everything an audit wrote up, waived or not: { "name", "why" }, instruments first.
static func failed(farm: Node, report: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for line: Dictionary in report.get("lines", []):
		if line.get("violation", false):
			out.append({ "name": farm.instrument_name(line["instrument_id"]), "why": ", ".join(_reasons(line)) })
	if (report.get("tire_check", {}) as Dictionary).get("violation", false):
		out.append({ "name": "Rover tires", "why": "not at the set pressure" })
	for finding: Dictionary in report.get("interlocks", []):
		out.append({ "name": _robot_name(farm, finding["robot_id"]), "why": "interlock overridden" })
	return out


static func _reasons(line: Dictionary) -> PackedStringArray:
	var why: PackedStringArray = []
	if line.get("out_of_tolerance", false):
		why.append("out of tolerance")
	if line.get("overdue", false) and not line.get("excused", false):
		why.append("overdue")
	if line.get("suspect", false):
		why.append("suspect calibration")
	return why


static func _robot_name(farm: Node, robot_id: String) -> String:
	return str((farm.robots.get(robot_id, {}) as Dictionary).get("name", robot_id))


## "Steering, Soil probe, Tire gauge and 2 more"
static func names(all: Array) -> String:
	var text: String = ", ".join(all.slice(0, MAX_NAMES))
	return text if all.size() <= MAX_NAMES else "%s and %s more" % [text, SP811.integer(all.size() - MAX_NAMES)]


## The phone's one line of what this audit wrote up, or "".
static func phone_failed(farm: Node, report: Dictionary) -> String:
	var all: Array = failed(farm, report).map(func(one: Dictionary) -> String: return "%s (%s)" % [one["name"], one["why"]])
	return "" if all.is_empty() else PHONE_FAILED % names(all)


## The phone's lines for instruments recalled while their standard was at OIRM (`waits`: id -> the day it
## is back). One for each such day, however many wait for it.
static func phone_waits(farm: Node, waits: Dictionary) -> Array[String]:
	var by_day: Dictionary = {}
	for id: String in waits:
		(by_day.get_or_add(int(waits[id]), []) as Array).append(farm.instrument_name(id))
	var out: Array[String] = []
	for back: int in by_day:
		var who: String = names(by_day[back]) + (" (each)" if (by_day[back] as Array).size() > 1 else "")
		out.append(CollapseCase.line("audit_waits") % [who, SP811.integer(back), SP811.integer(farm.next_audit_day(back))])
	return out


## The phone's lines for the instruments this audit let be overdue (`excused`: id -> the day of the audit
## that won't). One for each such audit.
static func phone_excused(farm: Node, report: Dictionary, excused: Dictionary) -> Array[String]:
	var by_day: Dictionary = {}
	for line: Dictionary in report["lines"]:
		if line.get("excused", false):
			(by_day.get_or_add(int(excused[line["instrument_id"]]), []) as Array).append(farm.instrument_name(line["instrument_id"]))
	var out: Array[String] = []
	for day: int in by_day:
		out.append(PHONE_EXCUSED % [names(by_day[day]), SP811.integer(day)])
	return out


static func calibration_records(report: Dictionary) -> String:
	var count: int = int(report.get("cal_records", 0))
	return "Traceability: %s calibration %s since the audit before, %s found out of tolerance." % [
		SP811.integer(count), "record" if count == 1 else "records", SP811.integer(int(report.get("cal_fails_found", 0)))]


static func _fine(entry: Dictionary) -> String:
	if entry.get("waived", false):
		return WAIVED
	return "FINE %s CR" % SP811.integer(int(entry.get("fine", 0)))


## The verdict and its tone: { "text", "tone" }.
static func verdict(report: Dictionary) -> Dictionary:
	if report.get("warning", false):
		return { "text": "WARNING ONLY", "tone": Tone.WARN }
	if not report.get("passed", true):
		var out: bool = (report.get("lines", []) as Array).any(func(line: Dictionary) -> bool: return line.get("out_of_tolerance", false))
		return { "text": "FAIL", "tone": Tone.BAD if out else Tone.WARN }
	if CertaintyCase.left_unjudged(report):
		return { "text": "PASS, NOT A CLEAN AUDIT", "tone": Tone.WARN }
	return { "text": "PASS, CLEAN", "tone": Tone.GOOD }


# --- The page -------------------------------------------------------------------------

## The page of audit_log[index]: { "title", "verdict", "tone", "note", "sections" }. A section is
## { "id", "title", "note", "head", "rows" }, a row { "cells", "tone" }, with a cell for each head.
## Without audits, or with an index that is none, only the title and the note.
static func page(farm: Node, index: int) -> Dictionary:
	var log: Array = farm.audit_log
	if index < 0 or index >= log.size():
		return { "title": "AUDIT REPORT", "verdict": "", "tone": Tone.PLAIN, "sections": [],
			"note": NO_AUDIT % (ZoneSign.line("no_audits") if ZoneSign.is_up(farm)
				else NEXT_AUDIT % SP811.integer(farm.next_audit_day(GameClock.get_day_index()))) }
	var report: Dictionary = log[index]
	var said: Dictionary = verdict(report)
	var out: Dictionary = { "title": "AUDIT REPORT // DAY %s" % SP811.integer(int(report.get("day", 0))),
		"verdict": said["text"], "tone": said["tone"], "note": "", "sections": [] }
	var latest: bool = index == log.size() - 1
	if not report.has("lines"):
		out["note"] = OLD_AUDIT % SP811.integer(farm.WHOLE_AUDITS)
		out["sections"] = [_money(farm, report, false)]
		return out
	if report.get("warning", false):
		out["note"] = "Your manager %s before Vance got in. One time only: next time it's a fine." % report.get("waived_names", "stepped in")
	if not latest:
		out["note"] = (out["note"] + " " + EARLIER).strip_edges()
	var sections: Array[Dictionary] = [_needs_you(farm, report, latest), _units(farm, report), _standards(farm, report)]
	if latest:
		sections.append(_chains(farm))
	sections.append(_not_judged(farm, report))
	if report.has("tire_check"):
		sections.append(_section("tires", "TIRES", [], [_row([farm._tire_check_line(report["tire_check"])], _tone_of(report["tire_check"]))]))
	sections.append(_money(farm, report, latest))
	out["sections"] = sections.filter(func(section: Dictionary) -> bool: return not section.is_empty())
	return out


static func _section(id: String, title: String, head: Array, rows: Array, note: String = "") -> Dictionary:
	return { "id": id, "title": title, "head": head, "rows": rows, "note": note }


static func _row(cells: Array, tone: Tone = Tone.PLAIN) -> Dictionary:
	return { "cells": cells, "tone": tone }


static func _tone_of(entry: Dictionary) -> Tone:
	if entry.get("out_of_tolerance", false):
		return Tone.BAD
	return Tone.WARN if entry.get("violation", false) else Tone.PLAIN


## What Vance wrote up, each with its fine, and on the latest report what to do about it. There the
## broken chains follow, of instruments not already in the list: they cost nothing, yet.
static func _needs_you(farm: Node, report: Dictionary, latest: bool) -> Dictionary:
	var rows: Array[Dictionary] = []
	var listed: Array[String] = []
	for line: Dictionary in report["lines"]:
		if not line.get("violation", false):
			continue
		var id: String = line["instrument_id"]
		listed.append(id)
		rows.append(_finding("%s: %s" % [farm.instrument_name(id), ", ".join(_reasons(line))], _fine(line),
			_next_step(farm, id, line) if latest else "", _tone_of(line)))
	for finding: Dictionary in report.get("interlocks", []):
		var robot: String = finding["robot_id"]
		var step: String = "Armed again, so there is nothing more to do."
		if farm.robots.has(robot) and farm.is_interlock_overridden(robot):
			step = "Calibrate the sensor it stopped for, then arm the interlock on the robots' page at Bram's bay."
		rows.append(_finding("%s: interlock overridden" % _robot_name(farm, robot), _fine(finding), step if latest else "", Tone.WARN))
	var tire: Dictionary = report.get("tire_check", {})
	if tire.get("violation", false):
		var step: String = "Calibrate the tire gauge: the tires are filled to what it reads."
		if tire.get("waived", false) or _calibrated_since(farm, farm.TIRE_ID):
			step = "The tire gauge was calibrated. There is nothing more to do."
		rows.append(_finding("Rover tires: not at the set pressure", _fine(tire), step if latest else "", Tone.WARN))
	if latest:
		# A standard that ran out, or was recalled, since the audit: everything it calibrated hangs on it.
		for id: String in farm.standard_ids():
			if id in listed or farm.is_tagged(id) or farm.at_oirm.has(id):
				continue
			var fault: String = RecoveryChain.paper_fault(farm, id)
			if fault != "":
				rows.append(_finding("%s: %s" % [farm.instrument_name(id), fault], NO_FINE, _how_to_calibrate(farm, id), Tone.WARN))
		for id: String in farm.unit_ids():
			if id in listed or farm.is_tagged(id) or farm.traceability_chain(id)["traceable"]:
				continue
			rows.append(_finding("%s: broken chain" % farm.instrument_name(id), NO_FINE, _how_to_calibrate(farm, id), Tone.WARN))
	var title: String = "WHAT NEEDS YOU" if latest else "WHAT VANCE WROTE UP"
	if rows.is_empty():
		return _section("needs", title, [], [_row(["Nothing needs your attention." if latest else "Vance wrote up nothing in this audit."], Tone.GOOD)])
	return _section("needs", title, ["What", "Fine", "What to do"] if latest else ["What", "Fine"], rows)


static func _finding(what: String, fine: String, step: String, tone: Tone) -> Dictionary:
	return _row([what, fine] if step == "" else [what, fine, step], tone)


## What is left to do about an instrument the latest audit wrote up. Judged by its papers: a standard's
## are its certificate, a unit's its traceable calibrations.
static func _next_step(farm: Node, id: String, line: Dictionary) -> String:
	if farm.is_tagged(id):
		return "Tagged out now, so it won't be judged. Calibrate it before you use it again."
	if farm.get_sensor(id) != null and RecoveryChain.paper_fault(farm, id) == "":
		if line.get("standard", false):
			return "It has a certificate in date again. There is nothing more to do."
		if line.get("waived", false):
			return "Your manager calibrated it. There is nothing more to do."
		if _calibrated_since(farm, id):
			return "Calibrated since the audit. There is nothing more to do."
	return _how_to_calibrate(farm, id)


## True if this unit has had a traceable calibration since the latest audit.
static func _calibrated_since(farm: Node, id: String) -> bool:
	return farm.cal_log.slice(farm._cal_index_at_last_audit).any(func(record: Dictionary) -> bool:
		return record.get("instrument_id", "") == id and record.get("traceable", false) and not record.get("suspect", false))


static func _how_to_calibrate(farm: Node, id: String) -> String:
	var sensor: DriftingSensor = farm.get_sensor(id)
	if sensor == null:
		return "It is no longer here."
	if farm.at_oirm.has(id):
		return "It is at OIRM until day %s." % SP811.integer(int(farm.at_oirm[id]))
	var higher: String = RecoveryChain.reference_problem(farm, id)
	if higher != "":
		return higher
	var by: String = sensor.calibrated_by
	if farm.at_oirm.has(by):
		return "Calibrate it when its reference, the %s, is back from OIRM on day %s." % [farm.instrument_name(by), SP811.integer(int(farm.at_oirm[by]))]
	var here: bool = by != "" and farm.owned_standards.has(by)
	if sensor.role != "standard":
		return "Calibrate it against the %s." % farm.instrument_name(by) if here else "Calibrate it."
	if sensor.relay_disciplined:
		return "Drive a rover to where it has a clear view of the relay. The relay signal then renews this certificate."
	return "Certify it at the bench against the %s, or send it to OIRM." % farm.instrument_name(by) if here else "Send it to OIRM from the calibration bench."


static func _units(farm: Node, report: Dictionary) -> Dictionary:
	var rows: Array[Dictionary] = []
	for line: Dictionary in report["lines"]:
		if line.get("standard", false):
			continue
		var sensor: DriftingSensor = farm.get_sensor(line["instrument_id"])
		var found: String = "?"
		var limit: String = "?"
		if sensor != null and line.get("as_found") != null:
			found = sensor.format_value(float(line["as_found"]))
			limit = "±" + sensor.format_value(float(line.get("mpe", sensor.mpe))).trim_prefix("+")
		var band: int = int(line.get("band", DriftingSensor.Band.IN_BAND))
		rows.append(_row([farm.instrument_name(line["instrument_id"]), found, limit, share_text(float(line.get("ratio", 0.0))),
			_due(line), ", ".join([DriftingSensor.band_label(band)] + _marks(line, int(report.get("day", 0))))], _unit_tone(line, band)))
	if rows.is_empty():
		return _section("units", "UNITS", [], [_row(["Vance judged no units in this audit."])])
	return _section("units", "UNITS", ["Instrument", "As-found error", "Limit (MPE)", "Share of limit", "Due day", "Result"], rows)


static func _unit_tone(line: Dictionary, band: int) -> Tone:
	if band == DriftingSensor.Band.OUT_OF_TOLERANCE:
		return Tone.BAD
	return Tone.WARN if line.get("violation", false) or band == DriftingSensor.Band.GUARDBAND else Tone.GOOD


## The as-found error as a share of the MPE: "100.4 %". A share close to the limit takes more decimals,
## so that nothing out of tolerance reads as "100.0 %".
static func share_text(ratio: float) -> String:
	if not is_finite(ratio):
		return "?"
	var places: int = 1
	while places < 4 and not is_equal_approx(ratio, 1.0) and is_equal_approx(snappedf(ratio * 100.0, pow(10.0, -places)), 100.0):
		places += 1
	return SP811.number(ratio * 100.0, places) + " %"


static func _due(line: Dictionary) -> String:
	return SP811.integer(int(line.get("due_day", 0)))


## What a line carries besides its band, in the phone's words, the fine last.
static func _marks(line: Dictionary, day: int) -> Array[String]:
	var out: Array[String] = []
	if line.get("overdue", false):
		var due: int = int(line.get("due_day", 0))
		# Overdue before its due day: a gauge that comes due by distance too.
		out.append(DriftingSensor.overdue_text(due) if due < day else "OVERDUE by distance")
	if line.get("excused", false):
		out.append("EXCUSED")
	if line.get("suspect", false):
		out.append("SUSPECT CAL (recalled, not redone)")
	if line.get("violation", false):
		out.append(_fine(line))
	return out


static func _standards(farm: Node, report: Dictionary) -> Dictionary:
	var rows: Array[Dictionary] = []
	for line: Dictionary in report["lines"]:
		if not line.get("standard", false):
			continue
		var marks: Array[String] = _marks(line, int(report.get("day", 0)))
		var certificate: String = str(line["certificate"]) if line.has("certificate") else certificate_at(
			farm, line["instrument_id"], int(report.get("day", 0)), int(line.get("due_day", 0)))
		rows.append(_row([farm.instrument_name(line["instrument_id"]), certificate,
			_due(line), "IN DATE" if marks.is_empty() else ", ".join(marks)], Tone.WARN if line.get("violation", false) else Tone.GOOD))
	if rows.is_empty():
		return {}
	return _section("standards", "STANDARDS", ["Standard", "Certificate", "Due day", "Result"], rows,
		"Vance checks that a standard's certificate is in date. Its error only shows when it is calibrated itself.")


## The certificate a standard had at the audit: the latest up to that day, the one with the due day the
## audit read if there is one (a bench may have issued another later that day; the relay's lock moves a
## due day and issues none).
static func certificate_at(farm: Node, id: String, day: int, due_day: int) -> String:
	var latest: String = ""
	for i: int in range(farm.certificate_log.size() - 1, -1, -1):
		var cert: Dictionary = farm.certificate_log[i]
		if str(cert.get("standard_id", "")) != id or int(cert.get("day", 0)) > day:
			continue
		if int(cert.get("due_day", -1)) == due_day:
			return str(cert.get("id", "missing"))
		if latest == "":
			latest = str(cert.get("id", "missing"))
	return latest if latest != "" else "missing"


## As the bench writes them, and as of now: the report holds none.
static func _chains(farm: Node) -> Dictionary:
	var rows: Array[Dictionary] = []
	for id: String in farm.unit_ids():
		if farm.is_tagged(id):
			continue
		var chain: Dictionary = farm.traceability_chain(id)
		rows.append(_row([("Chain: %s" if chain["traceable"] else "Chain BROKEN: %s") % chain["text"]], Tone.PLAIN if chain["traceable"] else Tone.WARN))
	if rows.is_empty():
		return {}
	return _section("chains", "CALIBRATION CHAINS TODAY", [], rows, "This is how things stand on day %s, with everything calibrated since the audit. A chain links an instrument, through its standard, to a certificate." % SP811.integer(GameClock.get_day_index()))


static func _not_judged(farm: Node, report: Dictionary) -> Dictionary:
	var rows: Array[Dictionary] = []
	var day: int = int(report.get("day", 0))
	for id: Variant in report.get("tagged", []):
		rows.append(_row(["%s: TAGGED OUT. Not in use, not judged." % farm.instrument_name(str(id))]))
	# The report has one list for a sticker and for what the collapse left waiting. No sticker is
	# left once the collapse has come.
	var collapsed: bool = CollapseCase.stage_of(farm) != "" and day >= CollapseCase.began(farm)
	var waits: Dictionary = CollapseCase.waits(farm, day) if collapsed else {}
	for key: Variant in report.get("stickered", []):
		var id: String = str(key)
		var name: String = farm.instrument_name(id)
		if not collapsed:
			rows.append(_row([CertaintyCase.line("audit_unit") % name]))
		elif waits.has(id) and ZoneSign.is_up(farm):
			rows.append(_row([ZoneSign.line("waits") % [name, SP811.integer(int(waits[id])), ZoneSign.line("no_audits")]]))
		elif waits.has(id):
			rows.append(_row([CollapseCase.line("audit_waits") % [name, SP811.integer(int(waits[id])), SP811.integer(farm.next_audit_day(int(waits[id])))]]))
		else:
			rows.append(_row(["%s: not judged, because it couldn't be calibrated while its standard was at OIRM. You have calibrated it since." % name]))
	var excused: Dictionary = {}
	for line: Dictionary in report["lines"]:
		if not line.get("excused", false):
			continue
		if excused.is_empty():
			excused = farm._excused_units(day)
		var id: String = line["instrument_id"]
		# Once it has been calibrated its papers no longer say which trip it waited for.
		var until: String = ("calibrated since" if not excused.has(id) else ZoneSign.line("excused") if ZoneSign.is_up(farm)
			else "calibrate before the day %s audit" % SP811.integer(int(excused[id])))
		rows.append(_row(["%s: overdue but EXCUSED, because its standard was at OIRM when it fell due (%s)." % [farm.instrument_name(id), until]]))
	return {} if rows.is_empty() else _section("not_judged", "NOT JUDGED", [], rows)


static func _money(farm: Node, report: Dictionary, latest: bool) -> Dictionary:
	var rows: Array[Dictionary] = []
	if report.has("cal_records"):
		rows.append(_row([calibration_records(report)]))
	var total: int = int(report.get("total_fine", 0))
	rows.append(_row(["TOTAL FINE %s CR." % SP811.integer(total) if total > 0 else "No fine."], Tone.WARN if total > 0 else Tone.PLAIN))
	if latest:
		rows.append(_row(["Balance now %s CR." % SP811.integer(farm.credits)]))
	return _section("money", "FINES", [], rows)
