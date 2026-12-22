class_name ReviewPlan
extends RefCounted
## The review plan (slice 441): acceptance sampling for robots that calibrate. A CALIBRATE card
## set to it lets the robot work alone and brings only some readings to a player. How many
## depends on how the last ones went, as in a lab's own sampling plans.
##
## The count is plain, per robot, with no dice: every nth calibration is the next look. The
## state lives in the robot's own record as robot["review"] (saved, and synced with the robots):
##   level      normal, tightened, reduced, or asks (the plan is lost: it asks every time)
##   since      calibrations it signed by itself since the last look
##   run        looks in a row that were accepted, and rightly
##   rejects    good rejections in a row while tightened
##   why        why the plan last switched (jig_lines plan_why), and the proposal it was about
##   last       the last looks, true for accepted
##   lost_log   cal_log's size when the plan was lost
## A robot that never had the plan has no such key, and one that has it starts at normal.
##
## What the robot flags itself, whatever the count: a reading inside the guard band, and one out
## of tolerance, before anything is adjusted. Neither moves the plan or the count. Whether a
## standard is good it checks before it reads: it refuses a bad one and says so on the phone.
## What it cannot see is its own worn hand: the wear that makes it stop early is also why the
## early reading looks finished to it. Only a person who reads the trace catches that, and that
## is what the looks are for. JigProposal.tells() judges both, with the game's one rule.

const NORMAL: String = "normal"
const TIGHTENED: String = "tightened"
const REDUCED: String = "reduced"
const ASKS: String = "asks"
const LEVELS: Array[String] = [NORMAL, TIGHTENED, REDUCED, ASKS]
## One look in this many calibrations [PLACEHOLDER].
const ONE_IN: Dictionary = { NORMAL: 5, TIGHTENED: 2, REDUCED: 10, ASKS: 1 }
const GOOD_TO_NORMAL: int = 5  # accepted in a row while tightened [PLACEHOLDER]
const GOOD_TO_REDUCED: int = 10  # accepted in a row while normal [PLACEHOLDER]
const REJECTS_TO_LOSE: int = 2  # good rejections in a row while tightened [PLACEHOLDER]
const KEEP_LAST: int = 10

## Why a proposal came to a player. Only LOOK_SAMPLE moves the plan.
const LOOK_SAMPLE: String = "sample"
const LOOK_GUARD_BAND: String = "guard_band"
const LOOK_FAIL: String = "fail"
const LOOK_SECOND: String = "second"
const LOOK_ASKS: String = "asks"
const LOOKS: Array[String] = [LOOK_SAMPLE, LOOK_GUARD_BAND, LOOK_FAIL, LOOK_SECOND, LOOK_ASKS]

const WHYS: Array[String] = ["", "rejected", "accepted", "lost", "calibrated"]
## The robot's own instruments that give a lost plan back once they are calibrated.
const OWN_MODELS: Array[String] = ["robot_grip_torque", "robot_joint_encoder"]

## How a CALIBRATE card signs, in the order the panel offers them.
const HOW_ASK: String = "ask"
const HOW_PLAN: String = "plan"
const HOW_ALONE: String = "alone"
const HOWS: Array[String] = [HOW_ASK, HOW_PLAN, HOW_ALONE]


static func how_of(card: Dictionary) -> String:
	return HOW_ASK if card.get("ask", false) else HOW_PLAN if card.get("plan", false) else HOW_ALONE


static func on_plan(card: Dictionary) -> bool:
	return card.get("job", "") == "calibrate" and how_of(card) == HOW_PLAN


static func in_force(robot: Dictionary) -> bool:
	return (robot.get("cards", []) as Array).any(on_plan)


static func fresh() -> Dictionary:
	return { "level": NORMAL, "since": 0, "run": 0, "rejects": 0, "why": "", "why_number": 0, "last": [], "lost_log": 0 }


## The robot's plan as it stands, to read. A robot without one is at the start of normal.
static func of(robot: Dictionary) -> Dictionary:
	return robot.get("review", fresh())


## How many calibrations until the next look: 1 is the very next one.
static func next_look(robot: Dictionary) -> int:
	var plan: Dictionary = of(robot)
	return maxi(1, int(ONE_IN[plan["level"]]) - int(plan["since"]))


# --- Words ------------------------------------------------------------------------------

## "normal, 1 in 5", or that it asks every time.
static func level_text(plan: Dictionary) -> String:
	return JigProposal.line("plan_level/" + str(plan["level"]), { "n": SP811.integer(int(ONE_IN[plan["level"]])) })


static func why_text(plan: Dictionary) -> String:
	return "" if plan["why"] == "" else JigProposal.line("plan_why/" + str(plan["why"]), {
		"number": SP811.integer(int(plan["why_number"])), "good": SP811.integer(GOOD_TO_NORMAL if plan["level"] == NORMAL else GOOD_TO_REDUCED) })


## The robots panel's lines: the plan and its next look, then why it last switched.
static func panel_lines(robot: Dictionary) -> Array[String]:
	var plan: Dictionary = of(robot)
	var lines: Array[String] = [JigProposal.line("plan_now_asks" if plan["level"] == ASKS else "plan_now",
		{ "level": level_text(plan), "next": SP811.integer(next_look(robot)) })]
	if plan["why"] != "":
		lines.append(JigProposal.line("plan_last_switch", { "why": why_text(plan) }))
	return lines


## The master audit's credited note on the plans in force, or "".
static func audit_note(farm: Node) -> String:
	var parts: PackedStringArray = []
	for id: Variant in farm.robots:
		var robot: Dictionary = farm.robots[id]
		if robot["state"] != "released" or not in_force(robot):
			continue
		var plan: Dictionary = of(robot)
		var last: Array = plan["last"]
		parts.append(JigProposal.line("plan_audit_none" if last.is_empty() else "plan_audit_robot", {
			"robot": robot["name"], "level": level_text(plan), "accepted": SP811.integer(last.count(true)), "looks": SP811.integer(last.size()) }))
	return "" if parts.is_empty() else JigProposal.line("plan_audit", { "plans": " ".join(parts) })


# --- On the host ------------------------------------------------------------------------

## The robot's own plan, to change.
static func _open(farm: Node, robot_id: String) -> Dictionary:
	return (farm.robots[robot_id] as Dictionary).get_or_add("review", fresh())


## Why this reading has to come to a player, or "": the plan is lost, the reading is inside the
## guard band or out of tolerance, or it is the one whose turn it is. One reading, one reason.
static func look_for(farm: Node, robot_id: String, reading: Dictionary) -> String:
	if of(farm.robots[robot_id])["level"] == ASKS:
		return LOOK_ASKS
	match JigProposal.right_verdict(reading):
		CalUncertainty.INDETERMINATE:
			return LOOK_GUARD_BAND
		CalUncertainty.FAIL:
			return LOOK_FAIL
	return LOOK_SAMPLE if next_look(farm.robots[robot_id]) == 1 else ""


## It signed one by itself. A look that was due stays due: all the places for one were taken.
static func signed_alone(farm: Node, robot_id: String) -> void:
	var plan: Dictionary = _open(farm, robot_id)
	plan["since"] = mini(int(plan["since"]) + 1, int(ONE_IN[plan["level"]]) - 1)


static func look_taken(farm: Node, robot_id: String) -> void:
	_open(farm, robot_id)["since"] = 0


## A sample that went before anyone could look: the next calibration is the look instead.
static func look_lost(farm: Node, robot_id: String) -> void:
	var plan: Dictionary = _open(farm, robot_id)
	plan["since"] = int(ONE_IN[plan["level"]]) - 1


## A player answered a sample. `wrong` is whether it deserved to be rejected.
## A needless rejection costs the second reading and nothing more.
static func answered(farm: Node, robot_id: String, number: int, accepted: bool, wrong: bool) -> void:
	var plan: Dictionary = _open(farm, robot_id)
	(plan["last"] as Array).append(accepted)
	if (plan["last"] as Array).size() > KEEP_LAST:
		(plan["last"] as Array).pop_front()
	if accepted:
		plan["rejects"] = 0
		plan["run"] = 0 if wrong else mini(int(plan["run"]) + 1, GOOD_TO_REDUCED)
		if plan["level"] == TIGHTENED and plan["run"] >= GOOD_TO_NORMAL:
			_switch(farm, robot_id, NORMAL, "accepted", number)
		elif plan["level"] == NORMAL and plan["run"] >= GOOD_TO_REDUCED:
			_switch(farm, robot_id, REDUCED, "accepted", number)
	elif wrong:
		plan["run"] = 0
		match str(plan["level"]):
			NORMAL:
				_switch(farm, robot_id, TIGHTENED, "rejected", number)
			REDUCED:
				_switch(farm, robot_id, NORMAL, "rejected", number)
			TIGHTENED:
				plan["rejects"] = int(plan["rejects"]) + 1
				if plan["rejects"] >= REJECTS_TO_LOSE:
					plan["lost_log"] = farm.cal_log.size()
					_switch(farm, robot_id, ASKS, "lost", number)


static func _switch(farm: Node, robot_id: String, level: String, why: String, number: int) -> void:
	var plan: Dictionary = _open(farm, robot_id)
	plan.merge({ "level": level, "since": mini(int(plan["since"]), int(ONE_IN[level]) - 1), "run": 0, "rejects": 0,
		"why": why, "why_number": number }, true)
	JigProposal.say(farm, robot_id, "plan_lost" if level == ASKS else "plan_switched",
		{ "level": level_text(plan), "why": why_text(plan) }, 3)
	farm.robots_changed.emit()


## A lost plan comes back, tightened, once the robot's own grip and encoder were calibrated.
static func tick(farm: Node, robot_id: String) -> void:
	var plan: Dictionary = of(farm.robots[robot_id])
	if plan["level"] != ASKS:
		return
	var done: Dictionary = {}
	for i: int in range(int(plan["lost_log"]), farm.cal_log.size()):
		if farm.cal_log[i].get("traceable", false):
			done[farm.cal_log[i]["instrument_id"]] = true
	if OWN_MODELS.all(func(model: String) -> bool: return done.has("%s@%s" % [model, robot_id])):
		_switch(farm, robot_id, TIGHTENED, "calibrated", int(plan["why_number"]))


# --- Saves ------------------------------------------------------------------------------

## Whether a save's robot["review"] is one. `logged` is the size of the same save's cal_log.
static func is_plan(plan: Variant, logged: int = -1) -> bool:
	if typeof(plan) != TYPE_DICTIONARY or (plan as Dictionary).size() != fresh().size():
		return false
	for key: String in ["since", "run", "rejects", "why_number", "lost_log"]:
		if typeof(plan.get(key)) != TYPE_INT or int(plan[key]) < 0:
			return false
	if typeof(plan.get("level")) != TYPE_STRING or not plan["level"] in LEVELS \
			or typeof(plan.get("why")) != TYPE_STRING or not plan["why"] in WHYS:
		return false
	var last: Variant = plan.get("last")
	return last is Array and (last as Array).size() <= KEEP_LAST \
		and (last as Array).all(func(look: Variant) -> bool: return typeof(look) == TYPE_BOOL) \
		and (logged < 0 or int(plan["lost_log"]) <= logged)
