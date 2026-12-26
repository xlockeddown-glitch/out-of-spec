class_name MechRules
extends RefCounted
## Shared equipment condition and wear rates are [PLACEHOLDER].
const FULL: float = 100.0
const WARN_AT: float = 30.0
## Repair is refused at this condition and above. Below it, the bench will still take the job.
const GOOD_AT: float = 95.0
const ROVER_WEAR_PER_M: float = 0.001
const DIG_WEAR: float = 0.2
const SUIT_WEAR_PER_NODE: float = 1.0
const ROBOT_WEAR_PER_JOB: float = 0.5
const DEFAULT_CONDITION: Dictionary = {"rover": FULL, "suit": FULL, "robot": FULL}
## The equipment kind that is kept per rover (rover_condition, rover_repairs).
const ROVER_TARGET: String = "rover"


## Slice 380: each rover has its own condition. With a `rover_id`, the "rover" target reads
## that rover's entry in rover_condition. A rover with no entry yet (an old save, or a rover
## that never wore) reads the old shared gear_condition["rover"], so old saves keep their wear.
## Without a `rover_id`, and for "suit" and "robot", this is the shared gear_condition value.
static func condition(farm: Node, target: String, rover_id: String = "") -> float:
	var shared: float = float(farm.gear_condition.get(target, FULL))
	if target == ROVER_TARGET and rover_id != "":
		return float(farm.rover_condition.get(rover_id, shared))
	return shared


## Writes a condition where condition() reads it.
static func _set_condition(farm: Node, target: String, rover_id: String, value: float) -> void:
	if target == ROVER_TARGET and rover_id != "":
		farm.rover_condition[rover_id] = value
	else:
		farm.gear_condition[target] = value


static func wear(farm: Node, target: String, amount: float, rover_id: String = "") -> void:
	if FarmCommands.guest or amount <= 0.0 or condition(farm, target, rover_id) <= 0.0:
		return
	var factor: float = 1.0
	for id: String in farm.upgrades_done:
		var upgrade: Dictionary = DataManager.get_record(&"upgrades", id, "upgrades")
		if upgrade.get("target") == target:
			factor *= float(upgrade.wear_factor)
	var before: float = condition(farm, target, rover_id)
	var after: float = maxf(0.0, before - amount * factor)
	if is_equal_approx(after, before):
		return
	_set_condition(farm, target, rover_id, after)
	# A guest's bench listens for this. Driving wears every tick, so only a whole
	# percent is worth sending. The service warning sits on a whole percent, so
	# crossing it is the same check.
	if floori(before) != floori(after):
		farm.workshop_changed.emit()


## Pick the most advanced service for this category the player has unlocked.
## Every rover takes the same service, so `_rover_id` changes nothing here.
static func service(farm: Node, target: String, player_id: String, _rover_id: String = "") -> Dictionary:
	var level: int = farm.skill_level("mechanics", player_id)
	var best: Dictionary = {}
	for row: Dictionary in DataManager.get_records(&"upgrades", "repairs"):
		if row.target == target and int(row.min_level) <= level and int(row.min_level) > int(best.get("min_level", 0)):
			best = row
	return best


static func credit_cost(farm: Node, job: Dictionary, player_id: String, repair: bool) -> int:
	var factor: float = farm.skill_factor("repair_cost", player_id) * farm.npc_price_scale("bram") if repair else SkillPaths.factor(farm, "upgrade_cost", player_id)
	return ceili(float(job.credits) * factor)


static func problem(farm: Node, job: Dictionary, player_id: String, repair: bool, rover_id: String = "") -> String:
	if job.is_empty():
		return "No service available at your Mechanics level." if repair else "Unknown upgrade."
	if farm.skill_level("mechanics", player_id) < int(job.min_level):
		return "Requires Mechanics %d." % int(job.min_level)
	if repair and condition(farm, job.target, rover_id) >= GOOD_AT:
		return "Already in good shape."
	if not repair and farm.upgrades_done.has(job.id):
		return "Already installed."
	if farm.credits < credit_cost(farm, job, player_id, repair):
		return "Insufficient credits."
	for id: String in job.parts:
		if int(farm.parts.get(id, 0)) < int(job.parts[id]):
			return "Requires %d %s." % [int(job.parts[id]), FabRules.material_name(id)]
	return ""


## A repair of the "rover" target with a `rover_id` restores that rover alone and adds one
## to its lifetime repair count (rover_repairs), whoever did the work.
static func apply(farm: Node, job: Dictionary, player_id: String, repair: bool, rover_id: String = "") -> String:
	var refusal := problem(farm, job, player_id, repair, rover_id)
	if refusal != "":
		return refusal
	for id: String in job.parts:
		farm.parts[id] = int(farm.parts[id]) - int(job.parts[id])
	if repair:
		_set_condition(farm, job.target, rover_id, FULL)
		if job.target == ROVER_TARGET and rover_id != "":
			farm.rover_repairs[rover_id] = int(farm.rover_repairs.get(rover_id, 0)) + 1
	else:
		farm.upgrades_done[job.id] = true
	farm.add_credits(-credit_cost(farm, job, player_id, repair))
	farm._award_xp(job.source, player_id)
	farm.workshop_changed.emit()
	return ""


static func saved_problem(data: Dictionary) -> String:
	var conditions: Variant = data.get("gear_condition", {})
	if not conditions is Dictionary:
		return "Invalid equipment condition."
	for target: Variant in conditions:
		var value: Variant = conditions[target]
		if not target is String or not DEFAULT_CONDITION.has(target) or not _condition_number(value):
			return "Invalid equipment condition."
	# One entry per rover at most: every farm rover and the shared field rover.
	var per_rover: Variant = data.get("rover_condition", {})
	if not per_rover is Dictionary or (per_rover as Dictionary).size() > GameState.MAX_KNOWN_GUESTS + 2:
		return "Invalid rover condition."
	for rid: Variant in per_rover:
		if not _rover_key(rid) or not _condition_number(per_rover[rid]):
			return "Invalid rover condition."
	var repairs: Variant = data.get("rover_repairs", {})
	if not repairs is Dictionary or (repairs as Dictionary).size() > GameState.MAX_KNOWN_GUESTS + 2:
		return "Invalid rover repair count."
	for rid: Variant in repairs:
		if not _rover_key(rid) or typeof(repairs[rid]) != TYPE_INT or int(repairs[rid]) < 0:
			return "Invalid rover repair count."
	var grades: Variant = data.get("rover_grades", {})
	var owners: Variant = data.get("rover_owners", {})
	if not grades is Dictionary or not owners is Dictionary or grades.size() > GameState.MAX_KNOWN_GUESTS + 1:
		return "Invalid tractor grades."
	for rid: Variant in grades:
		if not _rover_key(rid) or rid == GameState.TUNNEL_ROVER or (rid != GameState.ROVER and not owners.has(rid)):
			return "Unknown graded tractor."
		var row: Variant = grades[rid]
		if not row is Dictionary or row.size() != 4 or not row.has_all(["first_grade", "graded_by", "graded_name", "overhaul"]):
			return "Invalid tractor setup."
		if not DriftingSensor.valid_grade_record(row) or row.graded_by != owners.get(rid, GameState.HOST_PLAYER_ID):
			return "Invalid tractor grade."
	var installed: Variant = data.get("upgrades_done", {})
	if not installed is Dictionary:
		return "Invalid workshop upgrade."
	for id: Variant in installed:
		var flag: Variant = installed[id]
		if not id is String or not DataManager.has_record(&"upgrades", id, "upgrades") or typeof(flag) != TYPE_BOOL or not flag:
			return "Invalid workshop upgrade."
	return ""


## A saved rover id, as rover_owners checks it. The shared field rover has an entry too.
static func _rover_key(rid: Variant) -> bool:
	return rid is String and rid != "" and (rid as String).length() <= CoopSession.MAX_TEXT


## A saved condition: a real number from 0 to 100. A bool is not a number here.
static func _condition_number(value: Variant) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var number: float = float(value)
	return is_finite(number) and number >= 0.0 and number <= FULL
