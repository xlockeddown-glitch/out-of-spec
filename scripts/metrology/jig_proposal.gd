class_name JigProposal
extends RefCounted
## Jig-2 proposes, you decide (story acts, slice 9). A CALIBRATE card set to ask first makes
## the robot read the unit and leave a proposal: what it read, against what, and its verdict.
## A player accepts it, and the real GameState.calibrate() runs and carries their signature, or
## rejects it, and the robot reads again.
##
## The robot is never wrong by dice. Three things can be wrong, and each shows on the card:
##   - guard band: Jig-2 compares with the MPE alone, so it calls a reading between the
##     acceptance limit and the MPE a pass.
##   - settling: a worn robot stops before the reading has settled, so the trace still climbs.
##   - standard: it went overdue, or was recalled, after the reading. Signing adjusts the unit
##     that day, so the standard must be good that day.
##
## GameState.robot_proposals holds what was read (saved and synced), never which of these it
## is: tells() works that out from the same figures the card prints, and only the host asks.
## The decision rule is CalUncertainty's. There is no second one here.
##
## A card on the review plan (ReviewPlan, slice 441) uses the same proposals for the readings a
## player looks at. Those carry "look", why they came, and differ in three ways: the robot uses the
## whole rule from the start, an unanswered one it signs itself, and one whose standard goes bad
## is taken back and the card gets its turn again.

const TABLE: StringName = &"jig_lines"
const OPEN: String = "open"
## Rejected: the robot reads again at `again_at`.
const READING: String = "reading"
## One a robot, and this many on the farm [PLACEHOLDER].
const MAX_ON_FARM: int = 6
const LAPSE_DAYS: float = 2.0  # [PLACEHOLDER]
const REREAD_MINUTES: float = 30.0  # [PLACEHOLDER]
## XP source in data/skills.json for rejecting a proposal that deserved it.
const REJECTION_XP: String = "reject_proposal"

## The trace: this many looks, from the hookup (0) to the reading, evenly spaced. The value
## closes on the settled one as 1 − e^(−t/τ) [PLACEHOLDER: one curve for every unit]. Few enough
## that the last step is always bigger than what is left to go, so a reading short by even one
## digit shows (test_an_early_reading_that_matters_always_shows).
const TRACE_POINTS: int = 5
## How long a careful robot waits, in time constants τ, and a worn one: from WORN_DWELL just
## under WORN_AT down to SPENT_DWELL at condition 0 [PLACEHOLDER].
const CAREFUL_DWELL: float = 14.0
const WORN_DWELL: float = 5.0
const SPENT_DWELL: float = 1.0
const WORN_AT: float = 60.0


# --- The reading (pure) ---------------------------------------------------------

## Decimals that give U two significant digits, as on a certificate. The as-found is rounded to
## the same place.
static func decimals_for(expanded: float) -> int:
	if expanded <= 0.0:
		return 3
	var decimals: int = maxi(0, 1 - floori(log(expanded) / log(10.0)))
	# 0.0996 rounds up to 0.10, which needs one fewer.
	var rounded: float = snappedf(expanded, pow(10.0, -decimals))
	return maxi(0, 1 - floori(log(rounded) / log(10.0) + 1e-9)) if rounded > 0.0 else decimals


static func dwell(condition: float) -> float:
	if condition >= WORN_AT:
		return CAREFUL_DWELL
	return lerpf(SPENT_DWELL, WORN_DWELL, clampf(condition / WORN_AT, 0.0, 1.0))


## What the robot sees from the hookup to when it stops, each look rounded as the card shows it.
## The last one is its as-found.
static func trace(settled: float, dwell_time: float, decimals: int) -> Array[float]:
	var step: float = pow(10.0, -decimals)
	var goal: float = snappedf(settled, step)
	var points: Array[float] = []
	for i: int in TRACE_POINTS:
		points.append(snappedf(goal * (1.0 - exp(-dwell_time * i / (TRACE_POINTS - 1))), step))
	return points


## Settled: the last two looks agree to the last digit shown.
static func has_settled(points: Array) -> bool:
	return points.size() >= 2 and is_equal_approx(float(points[-1]), float(points[-2]))


## The verdict that the card's own figures support: the game's one rule.
static func right_verdict(proposal: Dictionary) -> String:
	return CalUncertainty.classify(proposal["as_found"], proposal["mpe"],
		CalUncertainty.acceptance_limit(proposal["mpe"], proposal["expanded_uncertainty"]))


## Jig-2's verdict. It knows the MPE and forgets U, until a rejection makes it careful.
static func jig_verdict(as_found: float, mpe: float, expanded: float, careful: bool) -> String:
	return CalUncertainty.classify(as_found, mpe, CalUncertainty.acceptance_limit(mpe, expanded) if careful else mpe)


## The trust grade a robot works at, from its own cards: 1 fetches, 2 asks, 3 calibrates by
## itself, on the review plan or with nobody looking.
static func grade(cards: Array) -> int:
	var found: int = 1
	for card: Dictionary in cards:
		if card.get("job", "") == "calibrate":
			if card.get("ask", false):
				return 2
			found = 3
	return found


static func grade_name(of_grade: int) -> String:
	return str(DataManager.get_value(TABLE, "grades/%d" % of_grade, ""))


static func grade_text(of_grade: int) -> String:
	return str(DataManager.get_value(TABLE, "grade_text/%d" % of_grade, ""))


## What the robots panel says a robot with these cards works as.
static func works_as(cards: Array) -> String:
	var of_grade: int = grade(cards)
	if of_grade == 3 and not cards.any(ReviewPlan.on_plan):
		return line("grade_text/alone")
	return grade_text(of_grade)


static func line(key: String, values: Dictionary = {}) -> String:
	var found: Variant = DataManager.get_value(TABLE, key, "")
	if found is Array:
		found = found[int(values.get("number", 0)) % (found as Array).size()] if not (found as Array).is_empty() else ""
	return str(found).format(values)


# --- What the card shows (host and guests alike) ----------------------------------

## The open proposal of a robot, or {}: one that no longer stands is not shown.
static func open_one(farm: Node, robot_id: String) -> Dictionary:
	var proposal: Dictionary = farm.robot_proposals.get(robot_id, {})
	return proposal if proposal.get("state", "") == OPEN and withdrawn_by(farm, proposal) == "" else {}


## The standard as it is today: its certificate, due day and today's day. An overdue one is for
## the reader to spot; anything else on file about it is said.
static func standard_text(farm: Node, proposal: Dictionary) -> String:
	var id: String = proposal["standard_id"]
	var sensor: DriftingSensor = farm.get_sensor(id)
	if sensor == null:
		return ""
	var today: int = GameClock.get_day_index()
	var certificate: String = "No certificate on file" if str(proposal["certificate"]) == "" \
		else "certificate %s" % proposal["certificate"]
	var text: String = "%s, %s, due day %s. Today is day %s." % [farm.instrument_name(id, true),
		certificate, SP811.integer(sensor.cal_due_day), SP811.integer(today)]
	if farm.at_oirm.has(id):
		text += " At OIRM until day %s." % SP811.integer(int(farm.at_oirm[id]))
	if farm.suspect_units.has(id):
		text += " Recall notice, day %s." % SP811.integer(int(farm.suspect_units[id]))
	if farm._untraceable_since_cal.has(id):
		text += " Adjusted since that certificate."
	return text


# --- On the host --------------------------------------------------------------------

## What is wrong with this proposal right now, from what its card shows: any of "guard_band",
## "settling" and "standard". Never stored and never sent.
static func tells(farm: Node, proposal: Dictionary) -> Array[String]:
	var found: Array[String] = []
	if proposal["verdict"] != right_verdict(proposal):
		found.append("guard_band")
	if not has_settled(proposal["trace"]):
		found.append("settling")
	if str(proposal["certificate"]) == "" or farm.standard_problem(proposal["standard_id"]) != "":
		found.append("standard")
	return found


## Whether an ask-first card has to wait: its robot has a proposal out, the farm has all it may
## have, or the unit is tagged DO NOT USE. The card is not used up.
## A review plan card waits for its own unit alone: while that is tagged, while a proposal on it
## is out (any robot's), or while there is no place for a reading that has to be looked at.
## Cards that sign alone never wait here.
static func must_wait(farm: Node, robot_id: String, card: Dictionary) -> bool:
	# Under its own credential (FormC1) no card brings a sample: only the unit itself can hold it up.
	if FormC1.signs_alone(farm, robot_id) and (ReviewPlan.on_plan(card) or card.get("ask", false)):
		return _is_tagged(farm, card["target"]) or farm.robot_proposals.values().any(func(open: Dictionary) -> bool: return open["target"] == card["target"])
	if ReviewPlan.on_plan(card):
		var target: String = card["target"]
		if farm.is_interlock_overridden(robot_id):
			return false
		if _is_tagged(farm, target) or farm.robot_proposals.values().any(func(open: Dictionary) -> bool: return open["target"] == target):
			return true
		if has_place(farm, robot_id) or farm._robot_cal_problem(robot_id, target, card["added_by"]) != "" \
				or not farm._calibration_refusal(target, card["added_by"], true).is_empty():
			return false
		return not ReviewPlan.look_for(farm, robot_id, reading_of(farm, robot_id, target, card["added_by"])) in ["", ReviewPlan.LOOK_SAMPLE]
	if not card.get("ask", false):
		return false
	return farm.robot_proposals.has(robot_id) or farm.robot_proposals.size() >= MAX_ON_FARM \
		or _is_tagged(farm, card.get("target", ""))


## Whether this robot may leave a proposal now: one a robot, and so many on the farm.
static func has_place(farm: Node, robot_id: String) -> bool:
	return not farm.robot_proposals.has(robot_id) and farm.robot_proposals.size() < MAX_ON_FARM


## What the robot would read now, as calibrate() would find it: the same error, seen through the
## same standard and the same robot. It changes nothing. `careful` waits it out, and `whole_rule`
## gives a verdict that remembers U. Only for a unit that calibrate() would not refuse.
static func reading_of(farm: Node, robot_id: String, target: String, player_id: String, careful: bool = false,
		whole_rule: bool = true) -> Dictionary:
	var unit: DriftingSensor = farm.get_sensor(target)
	var budget: Dictionary = farm.calibration_budget(target, player_id, true)
	var standard: DriftingSensor = farm.get_sensor(budget["standard_id"])
	var settled: float = unit.error - (standard.error * unit.standard_sensitivity + farm._robot_cal_error(robot_id, unit.mpe))
	var decimals: int = decimals_for(budget["expanded_uncertainty"])
	var points: Array[float] = trace(settled,
		CAREFUL_DWELL if careful else dwell(MechRules.condition(farm, "robot")), decimals)
	var expanded: float = snappedf(budget["expanded_uncertainty"], pow(10.0, -decimals))
	return {
		"state": OPEN,
		"target": target,
		"programmed_by": player_id,
		"as_found": points[-1],
		"mpe": unit.mpe,
		"expanded_uncertainty": expanded,
		"k": float(budget["k"]),
		"decimals": decimals,
		"trace": Array(points, TYPE_NIL, &"", null),
		"verdict": jig_verdict(points[-1], unit.mpe, expanded, whole_rule),
		"standard_id": standard.instrument_id,
		"certificate": str(farm.certificates.get(standard.instrument_id, {}).get("id", "")),
		"read_at": GameClock.elapsed_days,
		"log_size": farm.cal_log.size(),
	}


## The robot reads the unit and leaves a proposal. It adjusts nothing. A `careful` reading, after
## a rejection, waits it out and uses the whole rule. `look` is why a reading on the review plan
## came. Returns "" or why not.
static func read(farm: Node, robot_id: String, target: String, player_id: String, careful: bool = false, look: String = "") -> String:
	var refusal: Dictionary = farm._calibration_refusal(target, player_id, true)
	if not refusal.is_empty():
		return str(refusal["reason"])
	var proposal: Dictionary = reading_of(farm, robot_id, target, player_id, careful, careful or look != "")
	var robot: Dictionary = farm.robots[robot_id]
	robot["proposals_made"] = int(robot.get("proposals_made", 0)) + 1
	proposal["number"] = robot["proposals_made"]
	if look != "":
		proposal["look"] = look
	farm.robot_proposals[robot_id] = proposal
	farm._wear_robot(robot_id, farm.JOB_CALIBRATE)
	if look == "":
		say(farm, robot_id, "proposed", proposal)
	else:
		say(farm, robot_id, "plan_look/" + look, proposal, 3)
	farm.robots_changed.emit()
	return ""


## Each tick, for a released robot: takes back a proposal that no longer stands, lets an old one
## lapse, reads again after a rejection, and signs everything while the interlock is overridden.
## One from the review plan that nobody answered it signs itself instead.
static func tick(farm: Node, robot_id: String) -> void:
	ReviewPlan.tick(farm, robot_id)
	var proposal: Dictionary = farm.robot_proposals.get(robot_id, {})
	if proposal.is_empty() or _take_back(farm, robot_id, proposal):
		return
	if proposal["state"] == READING:
		if GameClock.elapsed_days < float(proposal["again_at"]) or _stopped_by(farm, robot_id) != "":
			return
		farm.robot_proposals.erase(robot_id)
		var problem: String = farm._robot_cal_problem(robot_id, proposal["target"], proposal["programmed_by"])
		if problem == "":
			problem = read(farm, robot_id, proposal["target"], proposal["programmed_by"], true, str(proposal.get("look", "")))
		if problem != "":
			farm._post_robot_refusal(robot_id, proposal["target"], problem)
			say(farm, robot_id, "declined", {}, _grade_of(proposal))
			farm.robots_changed.emit()
	elif farm.is_interlock_overridden(robot_id):
		say(farm, robot_id, "overridden", {}, _grade_of(proposal))
		if _sign(farm, robot_id, proposal, str(farm.robots[robot_id].get("override_by", farm.local_player_id)), false) != "":
			farm.robot_proposals.erase(robot_id)
			farm.robots_changed.emit()
	elif proposal.has("look") and GameClock.elapsed_days - float(proposal["read_at"]) >= LAPSE_DAYS:
		_sign_unseen(farm, robot_id, proposal)


## The last moment of a day, before the clock goes on to 06:00. What waits for a look must not
## make a unit overdue that the robot alone would have done in time: a review plan's proposal
## whose unit or standard has its last good day today is signed now, and so is a card that found
## no place for one.
static func before_morning(farm: Node, robot_id: String) -> void:
	var today: int = GameClock.get_day_index()
	var proposal: Dictionary = farm.robot_proposals.get(robot_id, {})
	if proposal.has("look") and not _take_back(farm, robot_id, proposal):
		var unit: DriftingSensor = farm.get_sensor(proposal["target"])
		if unit.runs_out_today(today) or farm.get_sensor(unit.calibrated_by).cal_due_day <= today:
			_sign_unseen(farm, robot_id, proposal)
	for card: Dictionary in farm.robot_cards(robot_id):
		# The last card may have worn the joint encoder out of tolerance.
		if _stopped_by(farm, robot_id) != "":
			return
		if not ReviewPlan.on_plan(card) or not farm.is_in_service(card["target"]) or _is_tagged(farm, card["target"]) \
				or farm.robot_proposals.values().any(func(open: Dictionary) -> bool: return open["target"] == card["target"]):
			continue
		var unit: DriftingSensor = farm.get_sensor(card["target"])
		if (unit.runs_out_today(today) or farm.get_sensor(unit.calibrated_by).cal_due_day <= today) and farm._card_triggered(robot_id, card):
			# As by day: a sponsored Sora-7 whose own instruments are overdue is suspended here, and
			# this card then runs as any robot's on the review plan does.
			FormC1.signs_own(farm, robot_id)
			card["last_day"] = farm._latest_day_at(card["hour"])
			farm._robot_calibrate_alone(robot_id, card["target"], card["added_by"])


## A review plan's proposal that nobody answered. The robot signs it like the rest, and the plan
## stays where it is: a look nobody took says nothing about the work. While the robot may not
## calibrate it goes on waiting, as its other cards do. When the calibration itself would be
## refused (its standard is tagged, at OIRM, or held up by the Long Recal) nothing is signed: the
## proposal is taken back and the look stays due. After a rejection there is no second reading to
## look at yet, so the robot says what became of it.
static func _sign_unseen(farm: Node, robot_id: String, proposal: Dictionary) -> void:
	if _stopped_by(farm, robot_id) != "":
		return
	var target: String = proposal["target"]
	var player: String = proposal["programmed_by"]
	var rejected: bool = proposal["state"] == READING
	var card: Dictionary = _card_for(farm, robot_id, target)
	var signs: bool = not card.is_empty() and not card.get("ask", false)
	if rejected and not signs:
		return  # its card no longer signs, so the second reading comes in the morning
	farm.robot_proposals.erase(robot_id)
	if not signs:
		say(farm, robot_id, "lapsed", proposal)
	else:
		var problem: String = farm._robot_cal_problem(robot_id, target, player)
		if problem == "":
			problem = str(farm._calibration_refusal(target, player, true).get("reason", ""))
		if problem != "":
			_give_back(farm, robot_id, proposal, "plan_refused")
			say(farm, robot_id, "plan_refused", proposal.merged({ "reason": problem }), 3)
		else:
			card["last_day"] = farm._latest_day_at(card["hour"])
			say(farm, robot_id, "plan_unseen_second" if rejected else "plan_unseen", proposal, 3)
			# A second reading is one more job; the first look's wear is already counted.
			farm._robot_calibrate_alone(robot_id, target, player, rejected)
	farm.robots_changed.emit()


## The robot's CALIBRATE card for this unit, to change, or {}.
static func _card_for(farm: Node, robot_id: String, target: String) -> Dictionary:
	for card: Dictionary in farm.robot_cards(robot_id):
		if card["job"] == farm.JOB_CALIBRATE and card["target"] == target:
			return card
	return {}


## A player's answer to proposal `number` of a robot. The first one counts. Returns "" or why not.
static func answer(farm: Node, robot_id: String, number: int, accept: bool, who: String) -> String:
	var problem: String = farm._robot_program_problem(robot_id)
	if problem != "":
		return problem
	var proposal: Dictionary = farm.robot_proposals.get(robot_id, {})
	if proposal.get("state", "") != OPEN or int(proposal["number"]) != number or _take_back(farm, robot_id, proposal):
		return line("closed")
	var earned: bool = not tells(farm, proposal).is_empty()
	var sampled: bool = proposal.get("look", "") == ReviewPlan.LOOK_SAMPLE
	var unit: DriftingSensor = farm.get_sensor(proposal["target"])
	# As for a calibration: no XP before half the interval has run.
	var half_run: bool = unit.last_cal_day < 0 or unit.has_run_half(GameClock.get_day_index() - unit.last_cal_day)
	var since: int = unit.last_cal_day  # accepting moves it
	var look_pays: bool = half_run and FormC1.look_unpaid(farm, unit)
	if accept:
		problem = _sign(farm, robot_id, proposal, who)
		if problem == "" and sampled:
			ReviewPlan.answered(farm, robot_id, number, true, earned)
			FormC1.looked(farm, robot_id, proposal["target"], since, look_pays and farm.last_cal_records[proposal["target"]]["traceable"])
			farm.robots_changed.emit()
		return problem
	farm.robot_proposals[robot_id] = {
		"state": READING, "number": number, "target": proposal["target"], "programmed_by": proposal["programmed_by"],
		"log_size": proposal["log_size"], "again_at": GameClock.elapsed_days + REREAD_MINUTES / 1440.0,
	}
	if proposal.has("look"):
		farm.robot_proposals[robot_id]["look"] = ReviewPlan.LOOK_SECOND
	# And once per unit until it is next calibrated.
	if earned and half_run and int(farm.rejection_paid.get(proposal["target"], -2)) != unit.last_cal_day:
		farm.rejection_paid[proposal["target"]] = unit.last_cal_day
		farm._award_xp(REJECTION_XP, who)
	if sampled and earned:
		say(farm, robot_id, "plan_rejected", proposal, 3)
	else:
		say(farm, robot_id, "rejected_well" if earned else "rejected", proposal)
	if sampled:
		ReviewPlan.answered(farm, robot_id, number, false, earned)
		FormC1.looked(farm, robot_id, proposal["target"], since, look_pays)
	farm.robots_changed.emit()
	return ""


## Runs the real calibration to the program the card's U was worked out for, and puts the
## signature of whoever accepted on its record. What calibrate() finds is what is recorded,
## whatever the card said. Returns "" or why not; then the proposal still stands.
## `accepted` is false when it signs itself under an override: then nobody supervised it.
static func _sign(farm: Node, robot_id: String, proposal: Dictionary, who: String, accepted: bool = true) -> String:
	var target: String = proposal["target"]
	var player: String = proposal["programmed_by"]
	var problem: String = _stopped_by(farm, robot_id)
	# Not standard_problem(): signing against a bad standard is the player's mistake to make.
	if problem == "":
		problem = farm._robot_target_problem(robot_id, target, player)
	if problem == "":
		problem = str(farm._calibration_refusal(target, player, true).get("reason", ""))
	if problem != "":
		return problem
	farm.robot_proposals.erase(robot_id)
	if proposal.has("look"):
		# The card's turn is done, also one that came up while the proposal waited.
		var card: Dictionary = _card_for(farm, robot_id, target)
		if not card.is_empty():
			card["last_day"] = farm._latest_day_at(card["hour"])
	var record: Dictionary = farm.calibrate(target, player, true, 0.0, robot_id)
	record["signed_by"] = who
	if accepted:
		FormC1.supervised(farm, robot_id, record, who)
	farm._report_robot_calibration(robot_id, record, player)
	say(farm, robot_id, "accepted", {}, _grade_of(proposal))
	if record["result"] != proposal["verdict"]:
		say(farm, robot_id, "differs", { "result": str(record["result"]).to_upper(), "verdict": str(proposal["verdict"]).to_upper() }, _grade_of(proposal))
	farm.robots_changed.emit()
	return ""


## Why the robot itself calibrates nothing now, or "": its interlock holds it, or a sensor it
## calibrates with is tagged DO NOT USE.
static func _stopped_by(farm: Node, robot_id: String) -> String:
	var name: String = farm.robots[robot_id]["name"]
	if farm.is_robot_holding(robot_id):
		return "%s: %s out of tolerance, so it has stopped work." % [name, farm.robot_bad_sensor_names(robot_id)]
	for model: String in farm.JOB_WEARS[farm.JOB_CALIBRATE]:
		if _is_tagged(farm, "%s@%s" % [model, robot_id]):
			return "%s waits: a sensor it calibrates with is tagged DO NOT USE." % name  # [PLACEHOLDER]
	return ""


## Ends a proposal that no longer stands, and says so once. True if it did.
static func _take_back(farm: Node, robot_id: String, proposal: Dictionary) -> bool:
	var why: String = withdrawn_by(farm, proposal)
	if why == "" and proposal["state"] == OPEN and not proposal.has("look") and GameClock.elapsed_days - float(proposal["read_at"]) >= LAPSE_DAYS:
		why = "lapsed"
	if why == "":
		return false
	farm.robot_proposals.erase(robot_id)
	if proposal.has("look"):
		_give_back(farm, robot_id, proposal, why)
	say(farm, robot_id, why, proposal)
	farm.robots_changed.emit()
	return true


## A review plan's reading went before anyone looked: the next calibration is the look instead,
## and if the unit still needs calibrating its card gets this turn again.
static func _give_back(farm: Node, robot_id: String, proposal: Dictionary, why: String) -> void:
	if proposal.get("look", "") == ReviewPlan.LOOK_SAMPLE:
		ReviewPlan.look_lost(farm, robot_id)
	var card: Dictionary = _card_for(farm, robot_id, proposal["target"])
	if not card.is_empty() and not why in ["withdrawn_gone", "withdrawn_unit", "withdrawn_robot"]:
		card["last_day"] = farm._latest_day_at(card["hour"]) - (int(card["every_days"]) if card["trigger"] == "clock" else 1)


## The line that takes a proposal back, or "": its unit left service, was tagged, or was
## calibrated or zeroed since the reading, or its standard has another certificate or is no longer the unit's.
## For the review plan also: its standard went bad, so nobody should sign against it.
static func withdrawn_by(farm: Node, proposal: Dictionary) -> String:
	var target: String = proposal["target"]
	if not farm.is_in_service(target):
		return "withdrawn_gone"
	if _is_tagged(farm, target):
		return "withdrawn_tagged"
	for i: int in range(int(proposal["log_size"]), farm.cal_log.size()):
		if farm.cal_log[i]["instrument_id"] == target:
			return "withdrawn_robot" if farm.robots.has(farm.cal_log[i].get("performed_by", "")) else "withdrawn_unit"
	if proposal["state"] == OPEN and str(farm.certificates.get(proposal["standard_id"], {}).get("id", "")) != proposal["certificate"]:
		return "withdrawn_standard"
	# Accepting calibrates against the unit's standard as it is now: a proposal that names another kit is stale.
	if proposal["state"] == OPEN and farm.get_sensor(target).calibrated_by != proposal["standard_id"]:
		return "withdrawn_changed"
	if proposal["state"] == OPEN and proposal.has("look") and farm.standard_problem(proposal["standard_id"]) != "":
		return "withdrawn_bad_standard"
	return ""


## Tag Out (slice 410) gives GameState is_tagged(). Until it is merged no unit is tagged.
static func _is_tagged(farm: Node, instrument_id: String) -> bool:
	return farm.has_method(&"is_tagged") and farm.call(&"is_tagged", instrument_id)


## The grade a robot speaks as about this proposal: Jig-3 when the review plan brought it.
static func _grade_of(proposal: Dictionary) -> int:
	return 3 if proposal.has("look") else 2


## One line on the phone, as "JIG-2 (TR-1): ...". A robot on the review plan speaks as Jig-3.
static func say(farm: Node, robot_id: String, key: String, values: Dictionary = {}, of_grade: int = 2) -> void:
	if values.has("look"):
		of_grade = 3
	var filled: Dictionary = values.duplicate()
	if values.has("target"):
		filled["unit"] = farm.instrument_name(values["target"], true)
	if values.has("standard_id"):
		filled["standard"] = farm.instrument_name(values["standard_id"], true)
	if values.has("verdict"):
		filled["verdict"] = str(values["verdict"]).to_upper()
	farm.post_phone("%s (%s): %s" % [grade_name(of_grade).to_upper(), farm.robots[robot_id]["name"], line(key, filled)])


# --- Saves ---------------------------------------------------------------------------

## Why a save's proposals can't load, or "". `robots` is the same save's.
static func table_problem(saved: Dictionary, robots: Dictionary, sensors: Dictionary = {}) -> String:
	if saved.size() > MAX_ON_FARM:
		return "'robot_proposals' has too many entries."
	for id: Variant in saved:
		if typeof(id) != TYPE_STRING or not robots.has(id):
			return "'robot_proposals' names a robot that does not exist."
		var proposal: Variant = saved[id]
		if typeof(proposal) != TYPE_DICTIONARY or not _is_proposal(proposal):
			return "'robot_proposals' has a bad proposal for '%s'." % id
		if not sensors.is_empty():
			for key: String in ["target", "standard_id"]:
				if proposal.has(key) and not sensors.has(proposal[key]):
					return "'robot_proposals' names a %s that does not exist." % key.replace("_id", "")
	return ""


static func _is_proposal(proposal: Dictionary) -> bool:
	var texts: Array[String] = ["state", "target", "programmed_by"]
	var counts: Array[String] = ["number", "log_size"]
	var figures: Array[String] = []
	if proposal.get("state") is String and proposal["state"] == OPEN:
		texts.append_array(["verdict", "standard_id", "certificate"] as Array[String])
		counts.append("decimals")
		figures = ["as_found", "mpe", "expanded_uncertainty", "k", "read_at"]
	elif proposal.get("state") is String and proposal["state"] == READING:
		figures = ["again_at"]
	else:
		return false
	for key: String in texts:
		if typeof(proposal.get(key)) != TYPE_STRING:
			return false
	for key: String in counts:
		if typeof(proposal.get(key)) != TYPE_INT or int(proposal[key]) < 0:
			return false
	if proposal.has("look") and not (proposal["look"] is String and proposal["look"] in ReviewPlan.LOOKS):
		return false
	for key: String in figures:
		if typeof(proposal.get(key)) != TYPE_FLOAT or not is_finite(proposal[key]):
			return false
	if proposal["state"] == READING:
		return true
	var points: Variant = proposal.get("trace")
	return points is Array and (points as Array).size() == TRACE_POINTS \
		and (points as Array).all(func(point: Variant) -> bool: return typeof(point) == TYPE_FLOAT and is_finite(point)) \
		and proposal["verdict"] in [CalUncertainty.PASS, CalUncertainty.INDETERMINATE, CalUncertainty.FAIL] \
		and int(proposal["decimals"]) <= 9
