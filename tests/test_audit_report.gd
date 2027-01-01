extends RefCounted
## The audit report's page (AuditReport, AuditReportUI) and the few lines an audit leaves on the phone.
## Farms here are their own GameState, or the player's own with everything put back.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const ROBOT: String = "TR-1"
const CR: String = " CR"


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Every standard the game has, so every instrument that needs no quest first, and a robot, all exact and in date
## on the morning of an audit, with yesterday's messages on the phone.
static func outfit(farm: Node, day: int = 60) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day - 1, 12.0)
	farm.audit_grace_used = true
	farm.lab_xp = 1000000
	for id: String in farm.all_standard_ids():
		if not farm.owned_standards.has(id):
			farm._take_standard(id)
			farm.get_sensor(id).cal_due_day = day + 30
			farm._issue_certificate(id, day - 1, null, 0.0, false, "the maker", "MKR")
			farm._put_units_in_service(id)
	farm.credits = 100000
	farm.crystal_ore = 100
	farm.optical_silk_spools = 3
	farm._spool_species.assign([&"a", &"b", &"c"])
	farm.build_robot("trellis")
	farm._finish_robot_builds(day)
	farm.robots[ROBOT]["state"] = "released"
	farm.credits = 5000
	for id: String in farm.standard_ids():
		farm.get_sensor(id).cal_due_day = day + 30
	for id: String in farm.unit_ids():
		farm.calibrate(id, farm.local_player_id)
	for id: String in farm.unit_ids() + farm.standard_ids():
		farm.get_sensor(id).error = 0.0
		farm.get_sensor(id).cal_due_day = maxi(farm.get_sensor(id).cal_due_day, day + 3)
	farm.phone_log.clear()
	for i: int in 6:
		farm.post_phone("FRIEND: message %d" % i)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 6.0)


## Runs `body` with such a farm.
func _farm(body: Callable) -> String:
	var elapsed: float = GameClock.elapsed_days
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(77)
	outfit(farm)
	var out: Variant = body.call(farm)
	farm.free()
	GameClock.elapsed_days = elapsed
	return out if out is String else "The test stopped early or did not return a String."


## The lines an audit on `day` put on the phone.
static func audit_lines(farm: Node, day: int) -> Array[String]:
	var from: int = farm.phone_count
	farm._run_audit(day)
	return farm.phone_log.slice(maxi(farm.phone_log.size() - (farm.phone_count - from), 0))


static func section(page: Dictionary, id: String) -> Array[String]:
	var out: Array[String] = []
	for one: Dictionary in page["sections"]:
		if one["id"] == id:
			for row: Dictionary in one["rows"]:
				out.append(" | ".join(row["cells"]))
	return out


static func latest(farm: Node) -> Dictionary:
	return AuditReport.page(farm, farm.audit_log.size() - 1)


## "" if one row has all of these words.
static func _has(rows: Array[String], words: Array) -> String:
	for row: String in rows:
		if words.all(func(word: String) -> bool: return row.contains(word)):
			return ""
	return "No row says %s: %s" % [words, rows]


## Everything the phone used to say of this audit, line by line, must be on its page.
static func missing(farm: Node, report: Dictionary, page: Dictionary) -> String:
	for line: Dictionary in report["lines"]:
		var id: String = line["instrument_id"]
		var words: Array = [farm.instrument_name(id)]
		if line["standard"]:
			words.append(str(farm.certificates.get(id, {}).get("id", "missing")))
		else:
			words.append_array([farm.get_sensor(id).format_value(line["as_found"]), DriftingSensor.band_label(line["band"]),
				farm.get_sensor(id).format_value(line["mpe"]).trim_prefix("+"), SP811.number(line["ratio"] * 100.0, 1) + " %"])
		words.append(SP811.integer(line["due_day"]))
		if line["overdue"]:
			words.append(DriftingSensor.overdue_text(line["due_day"]))
		if line["excused"]:
			words.append("EXCUSED")
		if line["suspect"]:
			words.append("SUSPECT CAL (recalled, not redone)")
		if line.get("waived", false):
			words.append("WAIVED (one-time warning)")
		elif line["violation"]:
			words.append("FINE %s CR" % SP811.integer(line["fine"]))
		var why: String = _has(section(page, "standards" if line["standard"] else "units"), words)
		if why != "":
			return why
		if line["violation"]:
			why = _has(section(page, "needs"), [farm.instrument_name(id), words[-1]])
			if why != "":
				return why
	for id: String in farm.unit_ids():
		if not farm.is_tagged(id):
			var chain: Dictionary = farm.traceability_chain(id)
			if not (("Chain: %s" if chain["traceable"] else "Chain BROKEN: %s") % chain["text"]) in section(page, "chains"):
				return "The chain of %s is not there: %s" % [id, section(page, "chains")]
	for id: String in report["tagged"]:
		if not "%s: TAGGED OUT. Not in use, not judged." % farm.instrument_name(id) in section(page, "not_judged"):
			return "The tag on %s is not there." % id
	for finding: Dictionary in report["interlocks"]:
		var why: String = _has(section(page, "needs"), [farm.robots[finding["robot_id"]]["name"], "interlock overridden",
			"WAIVED (one-time warning)" if finding.get("waived", false) else "FINE %s CR" % SP811.integer(finding["fine"])])
		if why != "":
			return why
	if report.has("tire_check") and section(page, "tires") != [farm._tire_check_line(report["tire_check"])]:
		return "The tires: %s" % [section(page, "tires")]
	var counted: String = _has(section(page, "money"), ["%s calibration record" % SP811.integer(report["cal_records"]), "%s found out of tolerance" % SP811.integer(report["cal_fails_found"])])
	if counted != "":
		return counted
	return _has(section(page, "money"), ["TOTAL FINE %s CR" % SP811.integer(report["total_fine"]) if report["total_fine"] > 0 else "No fine."])


# --- The phone ------------------------------------------------------------------------

func test_a_clean_audit_of_a_big_farm_is_a_few_lines() -> String:
	return _farm(func(farm: Node) -> String:
		farm.tier1_unlocked = true
		farm.traceable_lab = true
		farm.offence_counts[farm.STEERING_ID] = 2
		var said: Array[String] = audit_lines(farm, 60)
		var report: Dictionary = farm.audit_log[-1]
		if report["lines"].size() < 25 or not report.get("clean", false):
			return "It should be a clean audit of 25 instruments or more, not %d: %s" % [report["lines"].size(), report["passed"]]
		if said.size() > 4 or said[0] != "AUDIT DAY 60: Inspector Vance and AUD-1T have landed." or said[2] != "VANCE: Compliant. Repeat offenses cleared. I may keep a copy of this page.":
			return "At most four lines, the landing, the tires, Vance and the trust it earned: %s" % [said]
		if not said.any(func(line: String) -> bool: return line.begins_with("AUD-1T: Rover tires")):
			return "AUD-1T still says what it measured: %s" % [said]
		if not farm.offence_counts.is_empty():
			return "A clean audit should wipe repeat offenses."
		if farm.farm_from_dict(farm.farm_to_dict().duplicate(true)) != "" or not farm.offence_counts.is_empty():
			return "A clean page should clear repeat offenses across reload."
		return "" if farm.phone_log.has("FRIEND: message 0") else "Yesterday's messages are gone: %s" % [farm.phone_log])


func test_tagged_pass_keeps_the_record() -> String:
	return _farm(func(farm: Node) -> String:
		farm.offence_counts[farm.STEERING_ID] = 1
		farm.set_tag_out(farm.unit_ids()[3], true)
		var said: String = "\n".join(audit_lines(farm, 60))
		return "" if said.contains("tagged out. You pass") and not farm.offence_counts.is_empty() else "Wrong verdict: " + said)


func test_masa_warning_then_two_overdue_tools_on_both_phones() -> String:
	return _farm(func(host: Node) -> String:
		host.audit_grace_used = false
		host.credibility = 25
		var fine: int = AuditEngine.fine_for(0.0, false, true, 0)
		var notice: String = QuestEngine.phone_line("npcs/masa/quests/masa_audit_eve_done")
		if not notice.contains("you only get a warning. After that, overdue tools can cost %d CR each or more." % fine):
			return "MASA's notice disagrees with the overdue fine."
		var guest: GameStateScript = GameStateScript.new()
		guest.build_registry()
		var issue: String = ""
		for day: int in [60, 65]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 6.0)
			for id: String in host.unit_ids() + host.standard_ids():
				host.get_sensor(id).cal_due_day = day + 10
				host.get_sensor(id).error = 0.0
			for id: String in [host.HYGROMETER_ID, host.STEERING_ID]:
				host.get_sensor(id).cal_due_day = day - 1
			var before: int = host.credits
			host._run_audit(day)
			var opened: bool = SaveGame.farm_open
			var packet: PackedByteArray = FarmSync.capture(host)
			FarmCommands.guest = true
			issue = FarmSync.join(packet, guest) if day == 60 else FarmSync.update(packet, guest)
			FarmCommands.guest = false
			SaveGame.farm_open = opened
			if issue != "":
				break
			for farm: Node in [host, guest]:
				if farm.credits != before - (0 if day == 60 else 2 * fine) or farm.credibility != (25 if day == 60 else 15):
					issue = "Overdue fines are per tool and trust changes once per audit."
			if issue != "":
				break
		guest.free()
		return issue)


func test_a_failed_audit_names_three_and_counts_the_rest() -> String:
	return _farm(func(farm: Node) -> String:
		var units: Array[String] = farm.unit_ids()
		for i: int in 5:
			farm.get_sensor(units[i]).error = farm.get_sensor(units[i]).mpe * 1.5
		var said: Array[String] = audit_lines(farm, 60)
		var report: Dictionary = farm.audit_log[-1]
		var failed: int = AuditReport.failed(farm, report).size()
		if said.size() > 8 or failed < 5:
			return "At most eight lines for %d failures: %s" % [failed, said]
		var line: String = said[1]
		for i: int in 3:
			if not line.contains("%s (out of tolerance)" % farm.instrument_name(units[i])):
				return "It names the first three: %s" % line
		if line.contains(farm.instrument_name(units[3]) + " (") or not line.contains("and %d more" % (failed - 3)):
			return "It counts the others: %s" % line
		var total: String = "TOTAL FINE %s CR. Balance %s CR." % [SP811.integer(report["total_fine"]), SP811.integer(farm.credits)]
		if not said.any(func(text: String) -> bool: return text.begins_with(total)):
			return "The total, with Vance's last word: %s" % [said]
		return "" if farm.phone_log.has("FRIEND: message 0") else "Yesterday's messages are gone.")


func test_several_waits_for_one_standard_are_one_line() -> String:
	return _farm(func(farm: Node) -> String:
		var units: Array[String] = farm.unit_ids()
		var waits: Dictionary = {}
		for i: int in 5:
			waits[units[i]] = 62
		var said: Array[String] = AuditReport.phone_waits(farm, waits)
		if said.size() != 1 or not said[0].contains("and 2 more (each)") or not said[0].contains("day 62") or not said[0].contains("day %d" % farm.next_audit_day(62)):
			return "One line: %s" % [said]
		return "" if AuditReport.phone_waits(farm, {}).is_empty() else "Nothing waits, nothing said.")


# --- The page -------------------------------------------------------------------------

func test_the_page_has_every_line_the_phone_had() -> String:
	return _farm(func(farm: Node) -> String:
		var units: Array[String] = farm.unit_ids()
		var standard: String = farm.standard_ids()[0]
		var clean: String = _audit_and_check(farm, 60, "a pass", "PASS, CLEAN")
		if clean != "":
			return clean
		# Out, overdue, out and overdue, recalled, a lapsed certificate, in the guard band, a tag, the tires.
		farm.get_sensor(units[0]).error = farm.get_sensor(units[0]).mpe * 1.004
		farm.get_sensor(units[1]).cal_due_day = 61
		farm.get_sensor(units[2]).error = -farm.get_sensor(units[2]).mpe * 3.0
		farm.get_sensor(units[2]).cal_due_day = 62
		farm.suspect_units[units[3]] = 63
		farm.get_sensor(standard).cal_due_day = 64
		farm.get_sensor(units[4]).error = farm.get_sensor(units[4]).mpe * 0.95
		farm.set_tag_out(units[5], true)
		farm.get_sensor(farm.TIRE_ID).error = 20.0
		var failed: String = _audit_and_check(farm, 65, "a fail", "FAIL")
		if failed != "":
			return failed
		if not section(latest(farm), "units").any(func(row: String) -> bool: return row.contains("100.4 %")):
			return "1.004 of the limit reads 100.4 %%: %s" % [section(latest(farm), "units")]
		# The one-time warning, for the same.
		farm.audit_grace_used = false
		farm.get_sensor(units[0]).error = farm.get_sensor(units[0]).mpe * 2.0
		farm.get_sensor(farm.TIRE_ID).error = 20.0
		var warned: String = _audit_and_check(farm, 70, "a warning", "WARNING ONLY")
		if warned != "":
			return warned
		return "" if latest(farm)["note"].contains(farm.audit_log[-1]["waived_names"]) else "The page says what the manager did.")


static func _audit_and_check(farm: Node, day: int, what: String, verdict: String) -> String:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 6.0)
	for id: String in farm.unit_ids() + farm.standard_ids():
		if what == "a pass":
			farm.get_sensor(id).cal_due_day = 200
	farm._run_audit(day)
	var page: Dictionary = latest(farm)
	if page["verdict"] != verdict:
		return "%s reads %s." % [what, page["verdict"]]
	var why: String = missing(farm, farm.audit_log[-1], page)
	return "" if why == "" else "%s: %s" % [what, why]


func test_a_sticker_and_an_overridden_interlock_are_on_the_page() -> String:
	return _farm(func(farm: Node) -> String:
		var id: String = farm.unit_ids()[0]
		farm.audit_log.append(AuditEngine.evaluate(60, {}, {}, [] as Array[Dictionary]))
		var report: Dictionary = farm.audit_log[-1]
		report.merge({ "tagged": [], "stickered": [id], "interlocks": [{ "robot_id": ROBOT, "fine": 100 }], "passed": false, "total_fine": 100 }, true)
		farm.robots[ROBOT]["override"] = true
		var page: Dictionary = latest(farm)
		if section(page, "not_judged") != [CertaintyCase.line("audit_unit") % farm.instrument_name(id)]:
			return "The sticker: %s" % [section(page, "not_judged")]
		var overridden: String = _has(section(page, "needs"), [farm.robots[ROBOT]["name"] + ": interlock overridden", "FINE 100 CR", "arm the interlock"])
		if overridden != "":
			return overridden
		farm.robots[ROBOT]["override"] = false
		return _has(section(latest(farm), "needs"), [farm.robots[ROBOT]["name"], "Armed again"]))


func test_an_excused_instrument_says_until_when() -> String:
	return _farm(func(farm: Node) -> String:
		var id: String = farm.STEERING_ID
		var standard: String = farm.get_sensor(id).calibrated_by
		farm.oirm_trips.append({ "standard_id": standard, "sent_day": 55, "return_day": 62, "courier": true })
		farm.at_oirm[standard] = 62
		farm.get_sensor(id).cal_due_day = 58
		var said: Array[String] = audit_lines(farm, 60)
		var report: Dictionary = farm.audit_log[-1]
		if not report["lines"].any(func(line: Dictionary) -> bool: return line["excused"]):
			return "It should be excused: %s" % [report["lines"]]
		if said.any(func(line: String) -> bool: return line.contains("Written up")):
			return "Nothing failed: %s" % [said]
		if _has(said, ["excused", farm.instrument_name(id), "before the day 65 audit"]) != "":
			return "The phone must say until when: %s" % [said]
		var gone: String = missing(farm, report, latest(farm))
		if gone != "":
			return gone
		return _has(section(latest(farm), "not_judged"), [farm.instrument_name(id), "EXCUSED", "its standard was at OIRM when it fell due", "calibrate before the day 65 audit"]))


## A lost chain cost nothing at the audit, so nothing on the phone says it. The page does, first.
func test_a_broken_chain_is_among_what_needs_you() -> String:
	return _farm(func(farm: Node) -> String:
		farm._untraceable_since_cal[farm.STEERING_ID] = true
		farm._run_audit(60)
		if not farm.audit_log[-1]["passed"]:
			return "The audit passes."
		return _has(section(latest(farm), "needs"), [farm.instrument_name(farm.STEERING_ID) + ": broken chain", "No fine", "Calibrate it against the"]))


## Nothing was wrong at the audit. A standard that runs out or is recalled after it is listed, one at OIRM isn't.
func test_a_standard_that_lapsed_since_is_among_what_needs_you() -> String:
	return _farm(func(farm: Node) -> String:
		farm._run_audit(60)
		var ids: Array[String] = farm.standard_ids()
		farm.get_sensor(ids[0]).cal_due_day = 59
		farm.suspect_units[ids[1]] = 60
		farm.get_sensor(ids[2]).cal_due_day = 59
		farm.at_oirm[ids[2]] = 62
		var needs: Array[String] = section(latest(farm), "needs")
		if needs.any(func(row: String) -> bool: return row.begins_with(farm.instrument_name(ids[2]) + ": ")):
			return "It is at OIRM already: %s" % [needs]
		var said: String = _has(needs, [farm.instrument_name(ids[0]) + ": overdue", "No fine"])
		return said if said != "" else _has(needs, [farm.instrument_name(ids[1]) + ": suspect", "No fine"]))


func test_what_is_done_since_says_so() -> String:
	return _farm(func(farm: Node) -> String:
		var id: String = farm.STEERING_ID
		farm.get_sensor(id).error = farm.get_sensor(id).mpe * 2.0
		farm._run_audit(60)
		var before: String = _has(section(latest(farm), "needs"), [farm.instrument_name(id), "Calibrate it against the"])
		if before != "":
			return before
		GameClock.elapsed_days += 0.2
		farm.calibrate(id, farm.local_player_id)
		return _has(section(latest(farm), "needs"), [farm.instrument_name(id), "Calibrated since the audit."]))


## An error nobody has measured since the audit must not show, whatever it is.
func test_nothing_on_the_page_depends_on_hidden_drift() -> String:
	return _farm(func(farm: Node) -> String:
		farm.get_sensor(farm.STEERING_ID).error = 9.0
		farm._run_audit(60)
		var before: String = str(latest(farm))
		for id: String in farm.sensors:
			farm.get_sensor(id).error = farm.get_sensor(id).mpe * 40.0
		return "" if str(latest(farm)) == before else "The page changed with the drift.")


func test_an_older_audit_shows_its_verdict_and_says_so() -> String:
	return _farm(func(farm: Node) -> String:
		for day: int in [60, 65, 70]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 6.0)
			farm._run_audit(day)
		var old: Dictionary = AuditReport.page(farm, 0)
		var earlier: Dictionary = AuditReport.page(farm, 1)
		if old["title"] != "AUDIT REPORT // DAY 60" or old["verdict"] != "PASS, CLEAN" or old["sections"].size() != 1 or not old["note"].contains("for the last 2 audits"):
			return "The oldest: %s" % [old]
		if section(earlier, "units").is_empty() or not section(earlier, "chains").is_empty() or not earlier["note"].contains("an older audit"):
			return "The one before the latest is whole, but for what is true only now: %s" % [earlier]
		if section(latest(farm), "chains").is_empty() or latest(farm)["note"] != "":
			return "The latest has it all."
		var none: Dictionary = AuditReport.page(farm, 9)
		return "" if none["sections"].is_empty() and none["note"].contains("day 75") else "No such audit: %s" % [none])


func test_a_share_just_past_the_limit_does_not_read_as_the_limit() -> String:
	for pair: Array in [[0.5, "50.0 %"], [1.004, "100.4 %"], [1.0003, "100.03 %"], [1.0, "100.0 %"], [0.0, "0.0 %"]]:
		if AuditReport.share_text(pair[0]) != pair[1]:
			return "%s reads %s, not %s." % [pair[0], AuditReport.share_text(pair[0]), pair[1]]
	return ""


func test_one_record_is_not_records() -> String:
	var one: String = AuditReport.calibration_records({ "cal_records": 1, "cal_fails_found": 0 })
	var two: String = AuditReport.calibration_records({ "cal_records": 2, "cal_fails_found": 1 })
	return "" if one.contains("1 calibration record since") and two.contains("2 calibration records since") else "%s / %s" % [one, two]


## A gauge can come due by the metres driven, before its day.
func test_overdue_before_its_day_does_not_name_the_day() -> String:
	var line: Dictionary = { "overdue": true, "due_day": 70, "violation": true, "fine": 50 }
	var early: Array[String] = AuditReport._marks(line, 65)
	var late: Array[String] = AuditReport._marks(line, 75)
	return "" if early == ["OVERDUE by distance", "FINE 50 CR"] and late == ["OVERDUE since day 71", "FINE 50 CR"] else "%s / %s" % [early, late]


func test_a_report_from_an_old_save_opens() -> String:
	return _farm(func(farm: Node) -> String:
		farm.audit_log.append({ "day": 5, "passed": false, "lines": [{ "instrument_id": "hygrometer" }, { "instrument_id": "gone", "violation": true }] })
		var page: Dictionary = latest(farm)
		return "" if page["verdict"] == "FAIL" and section(page, "units").size() == 2 else "%s" % [page])


# --- A guest, the certificate wall and the panel ----------------------------------------

func test_a_guest_reads_the_same_page() -> String:
	return _farm(func(host: Node) -> String:
		host.get_sensor(host.STEERING_ID).error = 9.0
		host.set_tag_out(host.unit_ids()[3], true)
		host._run_audit(60)
		var guest: GameStateScript = GameStateScript.new()
		guest.build_registry()
		FarmCommands.guest = true
		var problem: String = FarmSync.join(FarmSync.capture(host), guest)
		FarmCommands.guest = false
		if problem == "" and str(latest(guest)) != str(latest(host)):
			problem = "The guest reads %s, the host %s." % [latest(guest), latest(host)]
		guest.free()
		return problem)


func test_only_an_audits_certificate_opens_a_report() -> String:
	for pair: Array in [["audit_60_7", 7], ["quest_audit_1", -1], ["master_audit", -1], ["stamp_12", -1], ["", -1]]:
		if CertificateWall.audit_index({ "id": pair[0] }) != pair[1]:
			return "%s is for audit %d." % [pair[0], CertificateWall.audit_index({ "id": pair[0] })]
	return ""


## Opens the page on the player's own farm, outfitted, and puts it all back.
func _on_screen(body: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot().duplicate(true)
	outfit(GameState)
	var first: DriftingSensor = GameState.get_sensor(GameState.STEERING_ID)
	first.error = first.mpe * 2.0
	GameState._run_audit(60)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(65, 6.0)
	GameState._run_audit(65)
	var from := Control.new()
	_tree().root.add_child(from)
	var blocked: bool = RoverController.input_blocked
	RoverController.input_blocked = false
	var problem: String = ""
	if not AuditReportUI.open_for(from):
		problem = "It should open."
	else:
		var page: AuditReportUI = _tree().get_first_node_in_group(AuditReportUI.GROUP)
		for i: int in 3:
			await _tree().process_frame
		var out: Variant = await body.call(page)
		problem = out if out is String else "The test stopped early or did not return a String."
		if is_instance_valid(page):
			page.close()
		await _tree().process_frame
		if problem == "" and RoverController.input_blocked:
			problem = "Closed, it frees the rover."
	RoverController.input_blocked = blocked
	from.queue_free()
	await _tree().process_frame
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func _press(page: AuditReportUI, action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	page._input(event)


func test_keys_and_pad_reach_every_section_and_the_other_audit() -> String:
	return await _on_screen(func(page: AuditReportUI) -> String:
		if page.index != 1 or not page._close.has_focus() or not RoverController.input_blocked:
			return "It opens at the latest, on CLOSE, and holds the rover."
		var unseen: Array = page._sections.get_children()
		for i: int in 400:
			var view: Rect2 = page._scroll.get_global_rect()
			unseen = unseen.filter(func(one: Control) -> bool: return not view.has_point(one.global_position + Vector2(20, 8)))
			var at: int = page._scroll.scroll_vertical
			_press(page, &"ui_down")
			await _tree().process_frame
			if page._scroll.scroll_vertical == at:
				break
		if not unseen.is_empty() or page._scroll.scroll_vertical == 0:
			return "Down goes past every section, not past %s." % [unseen]
		_press(page, &"ui_right")
		if not page._close.has_focus():
			return "CLOSE is the last: NEWER is grey."
		_press(page, &"ui_left")
		if not page._older.has_focus():
			return "Left goes to OLDER, over the grey NEWER."
		_press(page, &"ui_accept")
		if page.index != 0 or page.shown()["title"] != "AUDIT REPORT // DAY 60" or page._scroll.scroll_vertical != 0 or not page._close.has_focus():
			return "OLDER shows the one before from its top, and leaves the grey button."
		_press(page, &"ui_cancel")
		return "" if page.is_queued_for_deletion() else "Cancel closes it.")


func test_it_fits_a_small_window_and_redraws_in_place() -> String:
	return await _on_screen(func(page: AuditReportUI) -> String:
		var room: Vector2 = page._shade.size
		if page._panel.size.x > room.x or page._panel.size.y > room.y:
			return "%s in a window of %s." % [page._panel.size, room]
		_press(page, &"ui_down")
		await _tree().process_frame
		var at: int = page._scroll.scroll_vertical
		GameState.calibrate(GameState.STEERING_ID, GameState.local_player_id)
		await _tree().process_frame
		return "" if at > 0 and page._scroll.scroll_vertical == at else "A calibration redraws it where it was: %d, %d." % [at, page._scroll.scroll_vertical])


func test_the_actions_menu_opens_it() -> String:
	var held: Dictionary = SaveGame.snapshot().duplicate(true)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(5, 9.0)
	var menu := ActionsMenuUI.new(ActionsMenuUI.PANEL_ACTIONS)
	_tree().root.add_child(menu)
	menu.open()
	var problem: String = "The menu has the row."
	for button: Button in menu.buttons():
		if button.get_meta(&"action") == ActionsMenuUI.AUDIT_REPORT:
			button.pressed.emit()
			var page: AuditReportUI = _tree().get_first_node_in_group(AuditReportUI.GROUP)
			problem = "" if page != null and not menu.visible else "The row opens the page over a closed menu."
			if page != null:
				page.free()
			break
	menu.free()
	RoverController.input_blocked = false
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func test_a_click_on_an_audits_certificate_opens_that_report() -> String:
	var held: Dictionary = SaveGame.snapshot().duplicate(true)
	GameState.lab_xp = 1000000
	GameState.audit_log.assign([{ "day": 5, "passed": false, "total_fine": 50 }, { "day": 10, "passed": true, "total_fine": 0, "lines": [] },
		{ "day": 15, "passed": false, "total_fine": 50, "lines": [] }])
	var wall := CertificateWall.new()
	_tree().root.add_child(wall)
	var problem: String = "The clean audit of day 10 hangs on the wall."
	for node: Node in wall.find_children("*", "Area3D", true, false):
		if node is Clickable and (node as Clickable).hint.begins_with("Clean Audit (Day 10)"):
			(node as Clickable).clicked.emit()
			var page: AuditReportUI = _tree().get_first_node_in_group(AuditReportUI.GROUP)
			problem = "" if page != null and page.shown()["title"] == "AUDIT REPORT // DAY 10" else "The click opens its report."
			if page != null:
				page.free()
	wall.free()
	RoverController.input_blocked = false
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func test_an_excused_instrument_has_no_day_under_the_compliance_sign() -> String:
	return _farm(func(farm: Node) -> String:
		var id: String = farm.STEERING_ID
		var standard: String = farm.get_sensor(id).calibrated_by
		farm.oirm_trips.append({ "standard_id": standard, "sent_day": 55, "return_day": 62, "courier": true })
		farm.at_oirm[standard] = 62
		farm.get_sensor(id).cal_due_day = 58
		audit_lines(farm, 60)
		for up: bool in [true, false]:
			farm.burrow_end_state["sign"] = 60 if up else 0
			var rows: String = " ".join(section(latest(farm), "not_judged"))
			if rows.contains("the day 65 audit") == up or rows.contains(ZoneSign.line("excused")) != up:
				return "Sign %s: %s" % [up, rows]
		return "")


func test_a_later_certificate_with_the_same_due_day_stays_off_the_report() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var id: String = "rotary_table"
		var first: Dictionary = farm.oirm_calibrate(id, 60)
		farm._run_audit(60)
		var second: Dictionary = farm.oirm_calibrate(id, 60)
		var rows: String = "\n".join(section(latest(farm), "standards"))
		if first["due_day"] != second["due_day"] or not rows.contains(first["id"]) or rows.contains(second["id"]):
			return "The report must keep the certificate Vance saw: " + rows
		return "")


func test_the_manager_names_zeros_separately_from_calibrations() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var zero: String = farm.HYGROMETER_ID
		var calibrated: String = farm.STEERING_ID
		farm.at_oirm[farm.get_sensor(zero).calibrated_by] = 65
		var report: Dictionary = { "lines": [
			{ "instrument_id": zero, "violation": true }, { "instrument_id": calibrated, "violation": true }] }
		farm._apply_audit_grace(report)
		var text: String = report["waived_names"]
		if farm.last_cal_records[zero]["traceable"] or not farm.last_cal_records[calibrated]["traceable"] \
				or not text.contains("zeroed the " + GameStateScript._mid_sentence(farm.instrument_name(zero))) \
				or not text.contains("recalibrated the " + GameStateScript._mid_sentence(farm.instrument_name(calibrated))):
			return "The manager's summary does not match the records: " + text
		return "")
