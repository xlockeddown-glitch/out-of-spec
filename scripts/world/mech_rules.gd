class_name MechRules
extends RefCounted
## Shared equipment condition and wear rates are [PLACEHOLDER].
const FULL: float = 100.0
const WARN_AT: float = 30.0
const ROVER_WEAR_PER_M: float = 0.001
const DIG_WEAR: float = 0.2
const SUIT_WEAR_PER_NODE: float = 1.0
const ROBOT_WEAR_PER_JOB: float = 0.5
const DEFAULT_CONDITION: Dictionary = {"rover": FULL, "suit": FULL, "robot": FULL}


static func condition(farm: Node, target: String) -> float:
	return float(farm.gear_condition.get(target, FULL))


static func wear(farm: Node, target: String, amount: float) -> void:
	if FarmCommands.guest or amount <= 0.0 or condition(farm, target) <= 0.0:
		return
	var factor: float = 1.0
	for id: String in farm.upgrades_done:
		var upgrade: Dictionary = DataManager.get_record(&"upgrades", id, "upgrades")
		if upgrade.get("target") == target:
			factor *= float(upgrade.wear_factor)
	farm.gear_condition[target] = maxf(0.0, condition(farm, target) - amount * factor)


## Pick the most advanced service for this category the player has unlocked.
static func service(farm: Node, target: String, player_id: String) -> Dictionary:
	var level: int = farm.skill_level("mechanics", player_id)
	var best: Dictionary = {}
	for row: Dictionary in DataManager.get_records(&"upgrades", "repairs"):
		if row.target == target and int(row.min_level) <= level and int(row.min_level) > int(best.get("min_level", 0)):
			best = row
	return best


static func credit_cost(farm: Node, job: Dictionary, player_id: String, repair: bool) -> int:
	var factor: float = farm.skill_factor("repair_cost", player_id) if repair else 1.0
	return ceili(float(job.credits) * factor)


static func problem(farm: Node, job: Dictionary, player_id: String, repair: bool) -> String:
	if job.is_empty():
		return "No service available at your Mechanics level." if repair else "Unknown upgrade."
	if farm.skill_level("mechanics", player_id) < int(job.min_level):
		return "Requires Mechanics %d." % int(job.min_level)
	if repair and condition(farm, job.target) >= FULL:
		return "Already at full condition."
	if not repair and farm.upgrades_done.has(job.id):
		return "Already installed."
	if farm.credits < credit_cost(farm, job, player_id, repair):
		return "Insufficient credits."
	for id: String in job.parts:
		if int(farm.parts.get(id, 0)) < int(job.parts[id]):
			return "Requires %d %s." % [int(job.parts[id]), FabRules.material_name(id)]
	return ""


static func apply(farm: Node, job: Dictionary, player_id: String, repair: bool) -> String:
	var refusal := problem(farm, job, player_id, repair)
	if refusal != "":
		return refusal
	for id: String in job.parts:
		farm.parts[id] = int(farm.parts[id]) - int(job.parts[id])
	if repair:
		farm.gear_condition[job.target] = FULL
	else:
		farm.upgrades_done[job.id] = true
	farm.add_credits(-credit_cost(farm, job, player_id, repair))
	farm._award_xp(job.source, player_id)
	farm.workshop_changed.emit()
	return ""


static func saved_problem(data: Dictionary) -> String:
	var conditions: Dictionary = data.get("gear_condition", {})
	for target: Variant in conditions:
		var value: Variant = conditions[target]
		if not DEFAULT_CONDITION.has(target) or not (value is int or value is float) or value < 0 or value > FULL:
			return "Invalid equipment condition."
	var installed: Dictionary = data.get("upgrades_done", {})
	for id: Variant in installed:
		if not id is String or not DataManager.has_record(&"upgrades", id, "upgrades") or not installed[id] is bool or not installed[id]:
			return "Invalid workshop upgrade."
	return ""
