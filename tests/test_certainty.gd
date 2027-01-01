extends RefCounted
## Certainty Plus: when it calls, the stickers, what they leave alone, the audits, the job board,
## the folder and saves.

const Base: GDScript = preload("res://tests/test_form_t4.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const HYGRO: String = "hygrometer"

var _base: Base = Base.new()


## A farm in the Trusted band on day 6, with every instrument in date and reading true.
func _with_farm(body: Callable) -> String:
	return _base._with_farm(func(farm: Node) -> String:
		Base.set_day(6)
		farm.credibility = 40
		farm.credits = 1000
		farm.lab_xp = 1000000
		_in_date(farm)
		return body.call(farm))


static func _in_date(farm: Node) -> void:
	for id: String in farm.unit_ids() + farm.standard_ids():
		farm.get_sensor(id).cal_due_day = GameClock.get_day_index() + 60
		farm.get_sensor(id).error = 0.0


static func chet_done(farm: Node, day: int) -> void:
	farm.quest_state[CertaintyCase.AFTER] = { "accepted": 1, "steps_done": ["call"], "base": {}, "shown": {}, "players": [], "done": day }


## The company has called, and by `stage` the farm has answered or subscribed.
static func reach(farm: Node, stage: String) -> void:
	chet_done(farm, 1)
	farm.certainty_state = CertaintyCase.begin(GameClock.get_day_index())
	farm.certainty_changed.emit()
	for job: String in { "called": [], "heard": ["hear"], "subscribed": ["hear", "subscribe"] }[stage]:
		farm.certainty_step(job)


## Overdue, and drifted to twice its limit.
static func let_go(farm: Node, id: String, days: int = 2) -> void:
	farm.get_sensor(id).cal_due_day = GameClock.get_day_index() - days
	farm.get_sensor(id).error = farm.get_sensor(id).mpe * 2.0


static func _said(farm: Node, from: int, what: String) -> bool:
	return Base.lines_since(farm, from).any(func(text: String) -> bool: return text.contains(what))


# --- When it calls --------------------------------------------------------------

func test_it_calls_a_trusted_farm_some_mornings_after_chet() -> String:
	return _with_farm(func(farm: Node) -> String:
		Base.sleep(farm)
		if farm.certainty_state != {} or farm.certainty_step("hear").ok or farm.quest_state.has("all_gauges_are_fine"):
			return "Nobody calls before Chet's quest is done."
		chet_done(farm, 7)
		farm.hut_state.done = 7  # His three shifts too: the next test is about those.
		Base.sleep(farm)
		if farm.certainty_stage != "":
			return "The next morning is too soon."
		farm.credibility = 0
		Base.sleep(farm, 3)
		if farm.certainty_stage != "":
			return "The farm isn't Trusted."
		farm.credibility = 40
		Base.sleep(farm, 7)
		if farm.certainty_stage != "":
			return "Chet's storm lasts to day %d, and it called on day %d." % [7 + int(ChetCase.storm("MAX")), GameClock.get_day_index()]
		var said: Array[String] = Base.sleep(farm)
		if int(CertaintyCase.num("DAYS_AFTER")) <= int(ChetCase.storm("MAX")):
			return "It should call after the storm is over."
		if farm.certainty_stage != "called" or int(farm.certainty_state.called) != GameClock.get_day_index():
			return "It should call now: %s" % farm.certainty_state
		return "" if said.any(func(text: String) -> bool: return text.contains("I've been bought")) else "The phone should say so: %s" % [said])


## His three shifts come first: the call waits while they are offered or under way, not for ever.
func test_it_waits_for_his_three_shifts() -> String:
	return _with_farm(func(farm: Node) -> String:
		chet_done(farm, 7)
		var first: int = 7 + int(CertaintyCase.num("DAYS_AFTER"))
		var last: int = first + int(CertaintyCase.num("HUT_WAIT"))
		if last != first + 10:
			return "It waits 10 days more at most."
		for begun: bool in [false, true]:
			farm.hut_state = HutCase.clean()
			farm.hut_state.begun = begun
			if farm.hut_stage != ("soup" if begun else "ready"):
				return "The hut should be open: %s" % farm.hut_stage
			for day: int in range(7, last + 3):
				if CertaintyCase.is_due(farm, day) != (day >= last):
					return "Begun %s: day %d is wrong." % [begun, day]
		farm.hut_state.done = first + 2
		if CertaintyCase.is_due(farm, first - 1) or not CertaintyCase.is_due(farm, first) or not CertaintyCase.is_due(farm, first + 3):
			return "With the shifts done it calls from day %d on, as before." % first
		return "")


func test_the_steps_in_order_and_who_may_take_them() -> String:
	return _with_farm(func(farm: Node) -> String:
		reach(farm, "called")
		for who: String in [farm.MANAGER_ID, "player_9", ""]:
			if farm.certainty_step("hear", who).ok:
				return "'%s' isn't a player here." % who
		if farm.certainty_step("subscribe").ok or farm.certainty_step("nothing").ok or farm.certainty_stage != "called":
			return "The call comes first."
		if not farm.certainty_step("hear").ok or farm.certainty_stage != "heard" or not QuestEngine.is_done(farm, "all_gauges_are_fine"):
			return "Hearing it is the whole quest."
		if not farm.quest_state.has("presumed_innocent"):
			return "The folder opens for a farm that hasn't subscribed."
		farm.credits = CertaintyCase.price() - 1
		if farm.certainty_step("subscribe").ok:
			return "It can't be had on credit."
		farm.credits = 500
		if not farm.certainty_step("subscribe").ok or farm.certainty_stage != "subscribed" or farm.credits != 500:
			return "Nothing is charged on the day itself."
		FarmCommands.guest = true
		var guest: Dictionary = farm.certainty_step("cancel")
		FarmCommands.guest = false
		if guest.ok or farm.certainty_stage != "subscribed":
			return "Only the host's farm decides."
		return "" if farm.certainty_step("cancel").ok and farm.certainty_stage == "heard" and farm.credits == 500 else "It stops on any day, for nothing.")


# --- The stickers -----------------------------------------------------------------

func test_overdue_units_get_one_and_nothing_else_does() -> String:
	return _with_farm(func(farm: Node) -> String:
		reach(farm, "subscribed")
		var standard: String = farm.standard_ids()[0]
		var tagged: String = farm.STEERING_ID
		for id: String in [HYGRO, standard, tagged]:
			let_go(farm, id)
		farm.set_tag_out(tagged, true)
		if CertaintyCase.is_stickered(farm, HYGRO):
			return "They go on in the morning."
		var before: int = farm.credits
		var from: int = farm.phone_count
		Base.sleep(farm)
		if CertaintyCase.stickered(farm) != ([HYGRO] as Array[String]):
			return "Stickers on %s." % [CertaintyCase.stickered(farm)]
		if farm.credits != before - CertaintyCase.price() or not _said(farm, from, farm.instrument_name(HYGRO)):
			return "%d CR from %d." % [farm.credits, before]
		var text: String = TagOut.sticker(farm, HYGRO, GameClock.get_day_index())
		if text != CertaintyCase.line("sticker") or not text.begins_with("Sticker says"):
			return "The panel says '%s'." % text
		return "" if TagOut.sticker(farm, standard, GameClock.get_day_index()).begins_with("Overdue") else "A standard never gets one.")


func test_what_a_sticker_leaves_alone() -> String:
	return _with_farm(func(farm: Node) -> String:
		reach(farm, "subscribed")
		for id: String in farm.unit_ids():
			let_go(farm, id, 6)
		farm._note_exposure(false, GameClock.get_day_index())
		var seen: Array = []
		for on: bool in [false, true]:
			if on:
				CertaintyCase._put_on(farm, GameClock.get_day_index())
				if CertaintyCase.stickered(farm).size() != farm.unit_ids().size():
					return "Every unit is overdue."
			var day: int = GameClock.get_day_index()
			var glitches: Dictionary = Glitches.of(farm, day)
			var now: Array = [DriftExposure.of(farm, day, farm.tagged_out()), farm.exposure_text(), farm.exposure_tier, glitches,
				farm.sensors_to_dict(), farm.is_molt_paused(), Pairing.instrument_problem(farm, "humidity"), farm.suspect_units.duplicate(), farm.tagged_out().duplicate()]
			for id: String in farm.unit_ids():
				now.append(farm.traceability_chain(id))
				now.append(farm.get_sensor(id).cal_due_day)
			seen.append(var_to_bytes(now))
			if on and not str(farm.traceability_chain(HYGRO).text).contains("OVERDUE") and not str(farm.traceability_chain(HYGRO).text).contains("no traceable"):
				return "The chain should give the reason: %s" % farm.traceability_chain(HYGRO)
		return "" if seen[0] == seen[1] else "A sticker changed something it only covers.")


func test_the_days_drift_the_same_with_and_without() -> String:
	var after: Array = []
	for stage: String in ["heard", "subscribed"]:
		var why: String = _with_farm(func(farm: Node) -> String:
			reach(farm, stage)
			for id: String in farm.unit_ids():
				farm.get_sensor(id).cal_due_day = 5
			Base.sleep(farm, 3)  # No audit before day 10.
			var day: int = GameClock.get_day_index()
			after.append(var_to_bytes([DriftExposure.of(farm, day), farm.exposure_tier, farm.exposure_calm_mornings, Glitches.of(farm, day), farm.sensors_to_dict()]))
			return "" if (stage == "subscribed") == (not CertaintyCase.stickered(farm).is_empty()) else "Stickers at %s: %s" % [stage, CertaintyCase.stickered(farm)])
		if why != "":
			return why
	return "" if after[0] == after[1] else "Three days with the subscription aren't the same three days."


func test_calibrate_cancel_tag_and_an_empty_wallet_take_it_off() -> String:
	return _with_farm(func(farm: Node) -> String:
		reach(farm, "subscribed")
		let_go(farm, HYGRO)
		var due: int = farm.hygrometer.cal_due_day
		for way: String in ["zero", "calibrate", "cancel", "tag", "broke"]:
			if farm.certainty_stage != "subscribed":
				farm.credits = 1000
				farm.certainty_step("subscribe")
			farm.set_tag_out(HYGRO, false)
			farm.hygrometer.cal_due_day = due
			CertaintyCase._put_on(farm, GameClock.get_day_index())
			var row: Dictionary = {}
			match way:
				"zero":
					row = farm.calibrate(HYGRO, "", false)
				"calibrate":
					row = farm.calibrate(HYGRO)
				"cancel":
					farm.certainty_step("cancel")
				"tag":
					farm.set_tag_out(HYGRO, true)
				"broke":
					farm.credits = CertaintyCase.price() - 1
					var from: int = farm.phone_count
					CertaintyCase.dawn(farm, GameClock.get_day_index())
					if farm.credits != CertaintyCase.price() - 1 or farm.certainty_stage != "heard" or not _said(farm, from, "nothing owed"):
						return "It ends without a debt: %d CR, %s." % [farm.credits, farm.certainty_stage]
			if way == "zero":
				if not CertaintyCase.is_stickered(farm, HYGRO) or row.has("sticker"):
					return "An untraceable zero is no calibration."
				continue
			if CertaintyCase.is_stickered(farm, HYGRO):
				return "%s: the sticker is still on." % way
			var text: String = TagOut.sticker(farm, HYGRO, GameClock.get_day_index())
			if way == "calibrate":
				if row.get("sticker", "") != CertaintyCase.SOURCE or not text.begins_with("Due day") or farm.hygrometer.cal_due_day <= GameClock.get_day_index():
					return "Calibrated: %s, '%s'" % [row, text]
			elif farm.hygrometer.cal_due_day != due or text != "Overdue %s" % Shuttle.days_text(str(GameClock.get_day_index() - due)):
				return "%s: '%s', due day %d for %d." % [way, text, farm.hygrometer.cal_due_day, due]
		return "")


func test_lin_speaks_up_once() -> String:
	return _with_farm(func(farm: Node) -> String:
		var tier: int = int(CertaintyCase.num("WARN_TIER"))
		if DriftExposure.tier_name(tier - 1) != "WOBBLY":
			return "It is meant to be the first tier past WOBBLY."
		reach(farm, "heard")
		farm.exposure_tier = tier
		CertaintyCase.warn(farm)
		if farm.certainty_state.warned:
			return "Without the subscription it's the phone's own business."
		farm.exposure_tier = tier - 1
		farm.certainty_step("subscribe")
		CertaintyCase.warn(farm)
		if farm.certainty_state.warned:
			return "WOBBLY isn't past WOBBLY."
		for id: String in farm.unit_ids() + farm.standard_ids():
			let_go(farm, id, 40)
		var from: int = farm.phone_count
		for i: int in 2:
			farm._note_exposure(false, GameClock.get_day_index())
		var count: int = Base.lines_since(farm, from).filter(func(text: String) -> bool: return text == CertaintyCase.line("lin_warning")).size()
		return "" if count == 1 else "She said it %d times, at tier %d." % [count, farm.exposure_tier])


# --- Audits -------------------------------------------------------------------------

## What a regular audit made of an overdue, drifted hygrometer, by `how` it was left.
func _audit(how: String) -> Dictionary:
	var out: Dictionary = {}
	var why: String = _with_farm(func(farm: Node) -> String:
		reach(farm, "subscribed")
		farm.audit_grace_used = true
		farm.clean_audit_streak = 1
		farm.offence_counts[HYGRO] = 1
		let_go(farm, HYGRO)
		if how == "sticker":
			CertaintyCase._put_on(farm, GameClock.get_day_index())
		elif how == "tag":
			farm.set_tag_out(HYGRO, true)
		elif how == "clean":
			_in_date(farm)
		elif how == "standard":
			_in_date(farm)
			let_go(farm, farm.standard_ids()[0])
			CertaintyCase._put_on(farm, GameClock.get_day_index())
		var trust: int = farm.credibility
		var credits: int = farm.credits
		var from: int = farm.phone_count
		farm._run_audit(GameClock.get_day_index())
		var report: Dictionary = farm.audit_log[-1]
		out.merge({ "passed": report.passed, "clean": report.get("clean", false), "paid": credits - farm.credits, "trust": farm.credibility - trust,
			"streak": farm.clean_audit_streak, "offences": farm.offence_counts.duplicate(),
			"judged": report.lines.any(func(row: Dictionary) -> bool: return row.instrument_id == HYGRO),
			"wall": CertificateWall.earned_from(farm).size(), "tier1": farm.tier1_unlocked })
		out["vance"] = _said(farm, from, CertaintyCase.line("audit_verdict"))
		return "")
	return out if why == "" else { "problem": why }


func test_a_sticker_passes_a_regular_audit_exactly_as_a_tag_does() -> String:
	var bare: Dictionary = _audit("nothing")
	var sticker: Dictionary = _audit("sticker")
	var tag: Dictionary = _audit("tag")
	if bare.get("passed", true) or bare.paid <= 0:
		return "With neither it's a fine: %s" % bare
	if not sticker.get("passed", false) or sticker.paid != 0 or sticker.trust != 0 or sticker.streak != 1 or sticker.clean or sticker.judged \
			or sticker.wall != 0 or sticker.tier1 or not sticker.vance or sticker.offences != { HYGRO: 1 }:
		return "The sticker: %s" % sticker
	tag.vance = true
	return "" if tag == sticker else "The tag: %s, the sticker: %s" % [tag, sticker]


func test_a_subscriber_with_nothing_overdue_can_still_have_a_clean_audit() -> String:
	var clean: Dictionary = _audit("clean")
	return "" if clean.get("clean", false) and clean.streak == 2 and clean.trust > 0 and not clean.vance else str(clean)


func test_an_overdue_standard_is_still_fined() -> String:
	var found: Dictionary = _audit("standard")
	return "" if not found.get("passed", true) and found.paid > 0 else str(found)


func test_a_sticker_put_on_at_dawn_counts_at_that_mornings_audit() -> String:
	return _with_farm(func(farm: Node) -> String:
		Base.set_day(9)
		reach(farm, "subscribed")
		farm.audit_grace_used = true
		_in_date(farm)
		farm.hygrometer.cal_due_day = 9
		Base.sleep(farm)
		var report: Dictionary = farm.audit_log[-1]
		return "" if report.day == 10 and report.passed and report.get("stickered", []) == [HYGRO] else "Day 10: %s" % report)


## AUD-1T measures the tires, not the gauge that filled them: a sticker puts no air in a tire.
func test_the_tires_are_still_measured() -> String:
	return _with_farm(func(farm: Node) -> String:
		for id: String in farm.all_standard_ids():
			if not farm.owned_standards.has(id):
				farm._grant_found_standard(id)
		reach(farm, "subscribed")
		farm.audit_grace_used = true
		_in_date(farm)
		let_go(farm, farm.TIRE_ID)
		farm.get_sensor(farm.TIRE_ID).error = 20.0
		CertaintyCase._put_on(farm, GameClock.get_day_index())
		farm._run_audit(GameClock.get_day_index())
		var report: Dictionary = farm.audit_log[-1]
		return "" if report.get("stickered", []) == [farm.TIRE_ID] and not report.passed and report.total_fine == report.tire_check.fine and report.tire_check.fine > 0 else str(report))


func test_the_master_audit_sees_through_it() -> String:
	return _with_farm(func(farm: Node) -> String:
		reach(farm, "subscribed")
		var heard: Array = []
		for on: bool in [false, true]:
			let_go(farm, HYGRO)
			if on:
				CertaintyCase._put_on(farm, GameClock.get_day_index())
			farm.master_audit = { "status": "booked", "start_day": GameClock.get_day_index(), "days_done": 0, "cooldown_until": 0, "passed_day": -1 }
			var from: int = farm.phone_count
			farm._run_master_audit(GameClock.get_day_index())
			heard.append(Base.lines_since(farm, from))
		if not heard[1].any(func(text: String) -> bool: return text.contains("Finding") and text.contains(farm.instrument_name(HYGRO))):
			return "It should be found: %s" % [heard[1]]
		return "" if heard[0] == heard[1] else "With a sticker it said something else: %s / %s" % heard)


# --- The job board --------------------------------------------------------------------

func _board(farm: Node, day: int) -> Array:
	farm.refresh_job_board(day)
	return farm.job_board.duplicate(true)


func test_one_offer_is_withdrawn_and_one_for_the_same_pay_takes_its_place() -> String:
	return _with_farm(func(farm: Node) -> String:
		for id: String in farm.all_standard_ids():
			if not farm.owned_standards.has(id):
				farm._grant_found_standard(id)
		_in_date(farm)
		var gone: int = 0
		for trust: int in [40, 100]:
			farm.credibility = trust
			for day: int in range(7, 47):
				farm.certainty_state = {}
				var plain: Array = _board(farm, day)
				if plain.any(func(job: Dictionary) -> bool: return job.has("sticker")):
					return "Before the call the board is as it was."
				farm.certainty_state = CertaintyCase.begin(6)
				var from: int = farm.phone_count
				var now: Array = _board(farm, day)
				var changed: Array = range(plain.size()).filter(func(i: int) -> bool: return plain[i] != now[i])
				if now.size() != plain.size() or changed.size() != 1:
					return "Day %d: %d offers changed." % [day, changed.size()]
				var old: Dictionary = plain[changed[0]]
				var new: Dictionary = now[changed[0]]
				if new.get("sticker", "") != CertaintyCase.SOURCE or not str(new.item).contains("sticker"):
					return "Day %d: %s" % [day, new]
				if int(new.pay) != int(old.pay) or float(new.bench_minutes) > float(old.bench_minutes):
					return "Day %d: %s CR for %s CR." % [day, new.pay, old.pay]
				if farm.job_accept_problem(old) == "" and farm.job_accept_problem(new) != "":
					return "Day %d: the lab could do the first and not the second." % day
				if new.id != old.id and not (_said(farm, from, "WITHDRAWN: %s" % old.customer) and GameState.is_quest_or_job_notice("WITHDRAWN: x")):
					return "Day %d: the phone should say who withdrew." % day
				if now.map(func(job: Dictionary) -> String: return job.id).count(new.id) != 1:
					return "Day %d: the same job twice." % day
				gone += int(new.id != old.id)
		return "" if gone >= 60 else "Only %d of 80 mornings had something withdrawn." % gone)


func test_the_board_pays_the_same_with_and_without_the_call() -> String:
	return _with_farm(func(farm: Node) -> String:
		for id: String in farm.all_standard_ids():
			if not farm.owned_standards.has(id):
				farm._grant_found_standard(id)
		_in_date(farm)
		var plain_total: int = 0
		var called_total: int = 0
		var same: int = 0
		for trust: int in [40, 100]:
			farm.credibility = trust
			for day: int in range(7, 57):
				farm.certainty_state = {}
				plain_total += _board(farm, day).reduce(func(sum: int, job: Dictionary) -> int: return sum + int(job.pay), 0)
				farm.certainty_state = CertaintyCase.begin(6)
				var now: Array = _board(farm, day)
				called_total += now.reduce(func(sum: int, job: Dictionary) -> int: return sum + int(job.pay), 0)
				same += int(now.any(func(job: Dictionary) -> bool: return job.has("sticker")))
		if plain_total != called_total:
			return "The board offered %d CR, and %d CR with the call." % [plain_total, called_total]
		return "" if same == 100 else "Only %d of 100 mornings had a stickered offer." % same)


func test_a_job_that_comes_back_with_a_sticker_is_the_same_job_for_the_same_pay() -> String:
	return _with_farm(func(farm: Node) -> String:
		reach(farm, "heard")
		var day: int = GameClock.get_day_index()
		farm.certainty_state = {}
		var plain: Array = _board(farm, day)
		farm.certainty_state = CertaintyCase.begin(6)
		var eligible: Array[Dictionary] = []
		# Nothing spare to put in its place: the first job the lab can do returns with a sticker.
		CertaintyCase.swap_offer(farm, eligible, day)
		var back: Array = farm.job_board.filter(func(job: Dictionary) -> bool: return job.has("sticker"))
		if back.size() != 1 or plain.is_empty():
			return "One job should come back with a sticker: %s" % [back]
		var was: Dictionary = plain.filter(func(job: Dictionary) -> bool: return job.id == back[0].id)[0]
		return "" if int(was.pay) == int(back[0].pay) and was.bench_minutes == back[0].bench_minutes else "%s for %s." % [back[0].pay, was.pay])


func test_a_new_farms_standards_still_find_a_stickered_job() -> String:
	return _with_farm(func(farm: Node) -> String:
		reach(farm, "heard")
		var days: int = 0
		for day: int in range(7, 27):
			if _board(farm, day).any(func(job: Dictionary) -> bool: return job.has("sticker") and farm.job_accept_problem(job) == ""):
				days += 1
		return "" if days >= 16 else "Only %d mornings of 20 had one the lab can do." % days)


func test_a_stickered_job_uses_the_gauges_current_certificate() -> String:
	return _with_farm(func(farm: Node) -> String:
		var job: Dictionary = {"id": "rick_river_gauge", "sticker": CertaintyCase.SOURCE}
		var standard: String = "reference_gauge"
		var cert: Dictionary = farm._issue_certificate(standard, 6, 0.0, 0.0, false, farm.IN_HOUSE)
		cert.expanded_uncertainty = 0.28
		# A reading near 0.60 kPa passes with the catalogue U but falls in the measured guard band.
		farm.rng.seed = 912
		for i: int in 256:
			var row: Dictionary = {"standard_id": standard}
			CertaintyCase.note_job(farm, job, row)
			if absf(row.as_found) >= 0.57 and absf(row.as_found) <= 0.62:
				return "" if row.as_found_result == CalUncertainty.INDETERMINATE else "The stickered gauge used the wrong limit: %s" % row
		return "No borderline reading for the stickered gauge.")


## Takes and does the stickered job of the day. "" or why not.
func _do_job(farm: Node) -> String:
	for i: int in farm.job_board.size():
		if farm.job_board[i].has("sticker"):
			var offer: Dictionary = farm.job_board[i]
			for key: String in ["as_found", "as_found_result"]:
				if offer.has(key):
					return "The offer gives the as-found away."
			var why: String = farm.accept_job(i)
			if why != "":
				return why
			var result: Dictionary = farm.complete_job(farm.active_jobs[-1].job_id)
			return "" if result.ok else result.reason
	return "No stickered job today."


func test_the_folder_fills_without_ever_subscribing() -> String:
	return _with_farm(func(farm: Node) -> String:
		reach(farm, "heard")
		var results: Dictionary = {}
		var mornings: int = 0
		while not QuestEngine.is_done(farm, "presumed_innocent") and mornings < 30:
			mornings += 1
			_in_date(farm)
			GameClock.elapsed_days += 1.0
			_board(farm, GameClock.get_day_index())
			var why: String = _do_job(farm)
			if why != "":
				continue
			farm.update_quests()
			var row: Dictionary = farm.job_log[-1]
			var limit: String = SP811.number(row.mpe, row.places)
			if row.sticker != CertaintyCase.SOURCE or not farm.job_result_text(row).contains("Sticker: PRESUMED IN TOLERANCE. As-found: ") \
					or not farm.job_result_text(row).contains("±" + limit):
				return "The row: %s" % farm.job_result_text(row)
			var over: bool = absf(row.as_found) > row.mpe
			if over != (row.as_found_result == CalUncertainty.FAIL):
				return "%s was called %s." % [row.as_found, row.as_found_result]
			results[row.as_found_result] = true
			var count: int = CertaintyCase.records(farm).size()
			if count != farm.job_log.size() or QuestEngine.is_done(farm, "presumed_innocent") != (count >= 8):
				return "%d in the folder after %d jobs." % [count, farm.job_log.size()]
		if not QuestEngine.is_done(farm, "presumed_innocent") or farm.certainty_state.subscribed:
			return "Not finished after %d mornings, %d in the folder." % [mornings, CertaintyCase.records(farm).size()]
		return "" if results.has(CalUncertainty.PASS) and results.has(CalUncertainty.FAIL) else "A sticker says nothing either way: %s" % results)


func test_own_as_founds_count_once_and_only_from_under_a_sticker() -> String:
	return _with_farm(func(farm: Node) -> String:
		reach(farm, "subscribed")
		farm.calibrate(HYGRO)
		if not CertaintyCase.records(farm).is_empty():
			return "There was no sticker on it."
		let_go(farm, HYGRO)
		CertaintyCase._put_on(farm, GameClock.get_day_index())
		var from: int = farm.phone_count
		var row: Dictionary = farm.calibrate(HYGRO)
		farm.calibrate(HYGRO)
		if CertaintyCase.records(farm) != ([row] as Array[Dictionary]) or farm.certainty_log != CertaintyCase.records(farm):
			return "It counts once: %s" % [CertaintyCase.records(farm)]
		if not _said(farm, from, "Sticker: PRESUMED IN TOLERANCE. As-found: %s" % farm.hygrometer.format_value(row.as_found)) or not _said(farm, from, "Out of tolerance."):
			return "The phone should put both side by side: %s" % [Base.lines_since(farm, from)]
		return "" if row.as_found_in_tolerance == false else "It had drifted to twice its limit.")


func test_a_job_with_an_overdue_standard_is_no_evidence() -> String:
	return _with_farm(func(farm: Node) -> String:
		reach(farm, "heard")
		_board(farm, GameClock.get_day_index())
		for i: int in farm.job_board.size():
			if farm.active_jobs.is_empty() and farm.job_board[i].has("sticker"):
				farm.accept_job(i)
		if farm.active_jobs.is_empty():
			return "No stickered job today."
		for id: String in farm.standard_ids():
			farm.get_sensor(id).cal_due_day = 1
		farm.complete_job(farm.active_jobs[-1].job_id)
		farm.update_quests()
		var step: Dictionary = QuestEngine.quests().filter(func(one: Dictionary) -> bool: return one.id == "presumed_innocent")[0].steps[0]
		if not farm.job_log[-1].has("as_found") or farm.job_log[-1].traceable:
			return "It should be done, and not traceable: %s" % farm.job_log[-1]
		return "" if CertaintyCase.records(farm).is_empty() and QuestEngine.check_value(farm, step, [HOST] as Array[String]) == 0 else "It counted.")


func test_an_as_found_shows_every_step_of_its_resolution() -> String:
	for row: Array in [[1.0, 0], [0.5, 1], [0.1, 1], [0.25, 2], [0.05, 2], [0.01, 2], [0.001, 3]]:
		if CertaintyCase.places_for(row[0]) != row[1]:
			return "%s takes %d decimals." % [row[0], CertaintyCase.places_for(row[0])]
	return ""


# --- For the collapse, and saves --------------------------------------------------------

func test_touched_is_what_nobody_has_calibrated_since() -> String:
	return _with_farm(func(farm: Node) -> String:
		if not CertaintyCase.touched(farm).is_empty():
			return "Nothing yet."
		reach(farm, "subscribed")
		for id: String in [HYGRO, farm.STEERING_ID]:
			let_go(farm, id)
		Base.sleep(farm)
		farm.certainty_step("cancel")
		if CertaintyCase.touched(farm).size() != 2:
			return "Both, also after a cancel: %s" % [CertaintyCase.touched(farm)]
		farm.calibrate(HYGRO)
		return "" if CertaintyCase.touched(farm) == ([farm.STEERING_ID] as Array[String]) else "One has been calibrated since: %s" % [CertaintyCase.touched(farm)])


func test_saves_at_every_stage_and_old_ones() -> String:
	return _with_farm(func(farm: Node) -> String:
		for stage: String in ["called", "heard", "subscribed"]:
			reach(farm, stage)
			if stage == "subscribed":
				let_go(farm, HYGRO)
				CertaintyCase._put_on(farm, GameClock.get_day_index())
				farm.calibrate(HYGRO)
				let_go(farm, HYGRO)
				CertaintyCase._put_on(farm, GameClock.get_day_index())
				_board(farm, GameClock.get_day_index())
				_do_job(farm)
			var before: Dictionary = farm.certainty_state.duplicate(true)
			var rows: Array = CertaintyCase.records(farm).duplicate(true)
			var why: String = _base._reload(farm)
			if why != "" or farm.certainty_state != before or farm.certainty_stage != stage or CertaintyCase.records(farm) != rows:
				return "%s: %s %s" % [stage, why, farm.certainty_state]
		var good: Dictionary = farm.certainty_state.duplicate(true)
		for change: Dictionary in [{ "called": 0 }, { "called": 1.0 }, { "heard": 1 }, { "heard": false }, { "subscribed": false }, { "warned": null },
				{ "stickers": [] }, { "stickers": { HYGRO: "a" } }, { "stickers": { 3: 3 } }, { "ever": {} }, { "ever": { HYGRO: -1 } }, { "more": 1 }]:
			var bad: Dictionary = good.merged(change, true)
			if CertaintyCase.problem(bad) == "" or _base._reload(farm, func(saved: Dictionary) -> void: saved.certainty_state = bad) == "":
				return "%s loads." % change
		if CertaintyCase.problem([]) == "" or farm.certainty_state != good:
			return "A refused save changes nothing."
		var old: String = _base._reload(farm, func(saved: Dictionary) -> void:
			saved.erase("certainty_state")
			saved.quest_state.erase("all_gauges_are_fine")
			saved.quest_state.erase("presumed_innocent"))
		return "" if old == "" and farm.certainty_state == {} and not farm.quest_state.has("all_gauges_are_fine") else "An older save: %s %s" % [old, farm.certainty_state])


func test_every_line_is_there() -> String:
	var source: String = ""
	for path: String in ["quest/certainty_case", "ui/certainty_ui", "ui/field_phone_hud", "dome/chet_radio", "dome/dome_interior", "autoload/GameState", "autoload/FarmCommands", "metrology/tag_out"]:
		source += FileAccess.get_file_as_string("res://scripts/%s.gd" % path)
	var found := RegEx.create_from_string("(?:CertaintyCase\\.|CertaintyUI\\.|[^.\\w])lines?\\(\"([a-z_]+)\"")
	var own: String = FileAccess.get_file_as_string("res://scripts/quest/certainty_case.gd") + FileAccess.get_file_as_string("res://scripts/ui/certainty_ui.gd")
	for one: RegExMatch in found.search_all(own) + RegEx.create_from_string("CertaintyCase\\.line\\(\"([a-z_]+)\"").search_all(source):
		var key: String = one.get_string(1)
		if DataManager.get_value(CertaintyCase.TABLE, key) == null and not key.ends_with("_"):
			return "There is no line '%s'." % key
	for key: String in ["record_pass", "record_indeterminate", "record_fail", "count_one", "count_many", "found_one", "found_many", "ui_folder", "ui_notebook", "ui_close", "verb_answer", "verb_open"]:
		if CertaintyCase.line(key) == "":
			return "There is no line '%s'." % key
	return ""
