extends "res://tests/coop_net.gd"
## Slice 59: moon depths 5 and 6 (the hard gate: lab level 94 and the depth 3 lift), the lift repair
## and its saved flag, the sealed window at depth 6 (dose rate zero), the dose badge job and the two
## repeatable moon quests ("Core for the Lab" and "Count the Dose").

const HOST: String = GameState.HOST_PLAYER_ID
const OTHER: String = "player_2"
const MOON: String = MoonDepth.ZONE
const BADGE: String = GameState.DOSE_BADGE_ID


func _with_moon(level: int, repaired: bool, body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = 6.25
	var commands: Node = CommandsScript.new()
	var farm: GameStateScript = GameStateScript.new()
	commands.state = farm
	farm.build_registry()
	farm.local_player_id = HOST
	farm.set_world_seed(595959)
	farm.lab_xp = farm.xp_for_level(level)
	if repaired:
		farm.lifts_repaired[MOON] = [MoonDepth.LIFT_DEPTH]
	farm.shuttle_trips[HOST] = { "moon": MOON, "ends_at": GameClock.elapsed_days + 3.0, "expedition": true }
	farm._set_place(HOST, MOON, 0)
	var result: String = body.call(farm, commands)
	CoopWalkers.out.clear()
	commands.free()
	farm.free()
	GameClock.elapsed_days = held
	return result


func _down_to(commands: Node, who: String, depth: int) -> String:
	var farm: GameStateScript = commands.state
	for step: int in range(farm.depth_of(who) + 1, depth + 1):
		var problem: String = commands.execute(who, &"report_place", [MOON, step])
		if problem != "":
			return problem
	return ""


func _tune_badge(farm: GameStateScript, error: float) -> void:
	var badge: DriftingSensor = farm.get_sensor(BADGE)
	badge.error = error
	badge.cal_due_day = GameClock.get_day_index() + 5


## Down to depth 1, `days` of surface work, back up to the shelter: the badge now holds that dose.
func _carry_dose(_farm: GameStateScript, commands: Node, days: float) -> String:
	var problem: String = _down_to(commands, HOST, 1)
	if problem != "":
		return problem
	GameClock.elapsed_days += days
	_farm._set_place(HOST, MOON, 0)
	return ""


func _reach_moons(farm: GameStateScript) -> void:
	(farm.action_counts.get_or_add(HOST, {}) as Dictionary)["reached_" + MOON] = { "count": 1, "xp": 0 }
	farm.update_quests()


# --- The hard gate ------------------------------------------------------------------

func test_the_gate_refuses_under_the_lab_level() -> String:
	return _with_moon(MoonDepth.DEEP_LAB_LEVEL - 1, true, func(farm: GameStateScript, commands: Node) -> String:
		var why: String = _down_to(commands, HOST, 5)
		if why != Shuttle.text("moon_deep_level") % SP811.integer(MoonDepth.DEEP_LAB_LEVEL):
			return "Level 93 must be refused at the hatch to depth 5: '%s'." % why
		if farm.depth_of(HOST) != 4:
			return "A refused move must leave the player at depth 4."
		return ""
	)


func test_the_gate_refuses_without_the_lift_repair() -> String:
	return _with_moon(MoonDepth.DEEP_LAB_LEVEL, false, func(farm: GameStateScript, commands: Node) -> String:
		if _down_to(commands, HOST, 5) != Shuttle.text("moon_deep_lift") or farm.depth_of(HOST) != 4:
			return "Without the depth 3 lift the host must refuse depth 5."
		return ""
	)


func test_the_gate_opens_with_both_and_the_way_up_is_never_shut() -> String:
	return _with_moon(MoonDepth.DEEP_LAB_LEVEL, true, func(farm: GameStateScript, commands: Node) -> String:
		var why: String = _down_to(commands, HOST, MoonDepth.MAX_DEPTH)
		if why != "" or farm.depth_of(HOST) != 6:
			return "Level 94 with the lift should reach depth 6: '%s'." % why
		if commands.execute(HOST, &"report_place", [MOON, 7]) == "":
			return "There is no depth 7."
		farm.lab_xp = farm.xp_for_level(1)
		if commands.execute(HOST, &"report_place", [MOON, 5]) != "":
			return "A way up is never gated."
		return ""
	)


func test_the_gate_is_host_authoritative_a_guest_cannot_bypass_it() -> String:
	return _with_moon(MoonDepth.DEEP_LAB_LEVEL - 1, true, func(farm: GameStateScript, commands: Node) -> String:
		farm.shuttle_trips[OTHER] = { "moon": MOON, "ends_at": GameClock.elapsed_days + 3.0, "expedition": true }
		farm._set_place(OTHER, MOON, 0)
		var held_players: Array[String] = CoopSession.players.duplicate()
		CoopSession.players.assign([HOST, OTHER])
		var reach: String = _down_to(commands, OTHER, 4)
		if reach != "":
			CoopSession.players.assign(held_players)
			return "A guest should reach depth 4: '%s'." % reach
		if commands.execute(OTHER, &"report_place", [MOON, 5]) != Shuttle.text("moon_deep_level") % SP811.integer(MoonDepth.DEEP_LAB_LEVEL):
			CoopSession.players.assign(held_players)
			return "The host must refuse a guest's step to depth 5 under the lab level."
		if commands.execute(OTHER, &"report_place", [MOON, 6]) == "" or farm.depth_of(OTHER) != 4:
			CoopSession.players.assign(held_players)
			return "A guest cannot skip past depth 5."
		# Skipping the lift: no repair flag, no deep ice, whoever asks.
		farm.lab_xp = farm.xp_for_level(MoonDepth.DEEP_LAB_LEVEL)
		farm.lifts_repaired.clear()
		if commands.execute(OTHER, &"report_place", [MOON, 5]) != Shuttle.text("moon_deep_lift"):
			CoopSession.players.assign(held_players)
			return "A guest without the lift repaired must be refused."
		CoopSession.players.assign(held_players)
		return ""
	)


func test_the_gate_is_pure_and_never_touches_the_shallow_depths() -> String:
	for depth: int in range(1, MoonDepth.FIRST_DEEP):
		if MoonDepth.deep_gate_problem(depth, 1, false) != "":
			return "Depths above the deep ice are never gated."
	if MoonDepth.deep_gate_problem(5, 93, true) == "" or MoonDepth.deep_gate_problem(5, 94, false) == "":
		return "Both conditions are needed."
	if MoonDepth.deep_gate_problem(6, 94, true) != "":
		return "Level 94 with the lift opens the deep ice."
	return ""


# --- Depth 6, the lift and the deep finds -----------------------------------------

func test_depth_6_is_a_window_with_no_dose_and_the_deep_ice_has_cores() -> String:
	if MoonDepth.MAX_DEPTH != 6 or MoonDepth.WINDOW_DEPTH != 6:
		return "The moons go down to a window at depth 6."
	if DoseRules.rate(MoonDepth.WINDOW_DEPTH) != 0.0:
		return "The dose rate at the window must be zero."
	for depth: int in range(1, MoonDepth.WINDOW_DEPTH):
		if DoseRules.rate(depth) <= DoseRules.rate(depth + 1):
			return "The dose must fall at every step down (depth %d)." % depth
	for depth: int in [5, 6]:
		var layout: Dictionary = MoonDepth.layout(424242, depth, 5)
		if layout.is_empty() or not MoonDepth.is_deep_core((layout["finds"] as Array)[1], depth):
			return "Depth %d must hold a deep ice core." % depth
	return _with_moon(MoonDepth.DEEP_LAB_LEVEL, true, func(farm: GameStateScript, commands: Node) -> String:
		if _down_to(commands, HOST, 5) != "":
			return "Depth 5 should open."
		GameClock.elapsed_days += 0.01
		var at_five: float = farm.dose_of(HOST)
		if at_five <= 0.0:
			return "Depth 5 still has a dose."
		if _down_to(commands, HOST, 6) != "":
			return "Depth 6 should open."
		var folded: float = farm.dose_of(HOST)
		GameClock.elapsed_days += 1.0
		if farm.dose_of(HOST) != folded:
			return "The dose must not grow at depth 6."
		return ""
	)


func test_the_lift_repair_is_host_run_costs_once_and_opens_the_gate() -> String:
	return _with_moon(MoonDepth.DEEP_LAB_LEVEL, false, func(farm: GameStateScript, commands: Node) -> String:
		if commands.execute(HOST, &"repair_lift", []) != Shuttle.text("moon_lift_wrong"):
			return "There is no lift at the hub."
		_down_to(commands, HOST, 2)
		if commands.execute(HOST, &"repair_lift", []) != Shuttle.text("moon_lift_wrong"):
			return "The lift is at depth 3, not 2."
		_down_to(commands, HOST, 3)
		var cost: Vector2i = MoonDepth.lift_cost()
		farm.credits = 0
		farm.crystal_ore = 0
		if commands.execute(HOST, &"repair_lift", []) != Shuttle.text("moon_lift_short") % [SP811.integer(cost.x), SP811.integer(cost.y)]:
			return "A short wallet must not repair the lift."
		if farm.is_lift_repaired(MOON, 3):
			return "A refused repair must leave the lift broken."
		farm.credits = cost.x + 10
		farm.crystal_ore = cost.y
		if commands.execute(HOST, &"repair_lift", []) != "" or not farm.is_lift_repaired(MOON, 3):
			return "The repair should go through."
		if farm.credits != 10 or farm.crystal_ore != 0:
			return "The repair costs %d credits and %d ore, once." % [cost.x, cost.y]
		if commands.execute(HOST, &"repair_lift", []) != Shuttle.text("moon_lift_repaired"):
			return "A repaired lift is not repaired twice."
		if _down_to(commands, HOST, 6) != "":
			return "The repaired lift and the level should open the deep ice."
		return ""
	)


func test_the_repair_flag_round_trips_and_the_validator_checks_it() -> String:
	return _with_moon(MoonDepth.DEEP_LAB_LEVEL, true, func(farm: GameStateScript, _commands: Node) -> String:
		var saved: Dictionary = farm.farm_to_dict()
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		var problem: String = other.farm_from_dict(saved)
		if problem == "" and not other.is_lift_repaired(MOON, MoonDepth.LIFT_DEPTH):
			problem = "The moon lift repair must survive a save and load."
		if problem == "" and other.is_lift_repaired(MOON, 6):
			problem = "Only depth 3 was repaired."
		if problem == "":
			var old: Dictionary = saved.duplicate(true)
			old.erase("lifts_repaired")
			if other.farm_from_dict(old) != "" or other.is_lift_repaired(MOON, MoonDepth.LIFT_DEPTH):
				problem = "A save with no repair flag must load with the lift broken."
		if problem == "":
			var clock: Dictionary = { "elapsed_days": GameClock.elapsed_days }
			for good: Array in [[3], [3, 6]]:
				saved["lifts_repaired"] = { MOON: good }
				if SaveGame.data_problem({ "farm": saved, "clock": clock }) != "":
					problem = "A save with the moon lift %s must be valid." % str(good)
					break
			for bad: Array in [[4], [6], [3, 3], [7], ["3"]]:
				saved["lifts_repaired"] = { MOON: bad }
				if SaveGame.data_problem({ "farm": saved, "clock": clock }) == "":
					problem = "The save validator must reject the moon lifts %s." % str(bad)
					break
		other.free()
		return problem
	)


# --- The dose badge ---------------------------------------------------------------------

func test_the_badge_reads_the_true_dose_within_its_error() -> String:
	if GameState.badge_reading(40.0, 2.5) != 42.5 or GameState.badge_reading(1.0, -3.0) != 0.0 or GameState.badge_reading(99.0, 5.0) != DoseRules.LIMIT:
		return "The badge shows the dose plus its error, inside the scale."
	return _with_moon(1, false, func(farm: GameStateScript, commands: Node) -> String:
		_tune_badge(farm, 2.0)
		var days: float = 0.01
		var expected: float = DoseRules.RATE_PER_DAY[1] * days
		var problem: String = _carry_dose(farm, commands, days)
		if problem != "":
			return problem
		if farm.dose_of(HOST) != 0.0:
			return "The shelter must have cleared the dose."
		var result: Dictionary = farm.log_dose_badge(HOST)
		if not bool(result.get("accepted", false)):
			return "A badge in tolerance should be accepted: %s." % [result]
		if absf(float(result["reference"]) - expected) > 1e-3:
			return "The reference must be the dose truly taken (%f), got %f." % [expected, float(result["reference"])]
		var badge: DriftingSensor = farm.get_sensor(BADGE)
		if absf(float(result["reading"]) - float(result["reference"]) - badge.error) > 1e-3 or absf(float(result["reading"]) - float(result["reference"])) > badge.mpe:
			return "The badge must read the true dose within its stated error: %s." % [result]
		if farm.log_dose_badge(HOST).get("reason", "") != Shuttle.text("moon_badge_none"):
			return "A reading is used up once it is logged."
		return ""
	)


func test_a_drifted_badge_is_refused_and_keeps_the_reading() -> String:
	return _with_moon(1, false, func(farm: GameStateScript, commands: Node) -> String:
		var badge: DriftingSensor = farm.get_sensor(BADGE)
		_tune_badge(farm, badge.mpe * 3.0)
		var problem: String = _carry_dose(farm, commands, 0.01)
		if problem != "":
			return problem
		var xp: int = farm.skill_xp("calibration", HOST)
		var refused: Dictionary = farm.log_dose_badge(HOST)
		if bool(refused.get("accepted", true)) or str(refused.get("reason", "")) != Shuttle.text("moon_badge_off"):
			return "A badge out of tolerance must be refused: %s." % [refused]
		if farm.skill_xp("calibration", HOST) != xp:
			return "A refusal spends and gives nothing."
		_tune_badge(farm, 0.0)
		if not bool(farm.log_dose_badge(HOST).get("accepted", false)):
			return "Once calibrated, the same reading can be logged."
		return ""
	)


func test_the_badge_is_read_at_the_shelter_on_a_moon_trip_only() -> String:
	return _with_moon(1, false, func(farm: GameStateScript, commands: Node) -> String:
		_tune_badge(farm, 0.0)
		if str(farm.log_dose_badge(HOST).get("reason", "")) != Shuttle.text("moon_badge_none"):
			return "With no dose carried up there is nothing to log."
		_down_to(commands, HOST, 1)
		GameClock.elapsed_days += 0.01
		if str(farm.log_dose_badge(HOST).get("reason", "")) != Shuttle.text("moon_badge_wrong"):
			return "The badge is read at the shelter, not down in the ice."
		for action: StringName in [&"log_dose_badge"]:
			if not action in FarmCommands.ACTIONS or not action in FarmCommands.ON_A_MOON or not action in FarmCommands.BELOW_ONLY:
				return "%s must be a command allowed on a moon." % action
		return ""
	)


# --- The quests -----------------------------------------------------------------------

func test_count_the_dose_is_offered_completes_and_repeats() -> String:
	return _with_moon(1, false, func(farm: GameStateScript, commands: Node) -> String:
		farm.update_quests()
		if farm.quest_state.has(GameState.DOSE_QUEST):
			return "The job must wait until a moon has been reached."
		_reach_moons(farm)
		if not farm.quest_state.has(GameState.DOSE_QUEST):
			return "Reaching the moons should offer the job."
		for lap: int in 2:
			if lap > 0:
				GameClock.elapsed_days += 1.0
				farm.update_quests()
				if QuestEngine.is_done(farm, GameState.DOSE_QUEST) or not farm.quest_state.has(GameState.DOSE_QUEST):
					return "A paid job must be offered again the next morning."
			_tune_badge(farm, 1.0)
			var credits: int = farm.credits
			var problem: String = _carry_dose(farm, commands, 0.01)
			if problem != "":
				return problem
			if QuestEngine.is_done(farm, GameState.DOSE_QUEST):
				return "The job is not done before the badge is logged (lap %d)." % lap
			if not bool(farm.log_dose_badge(HOST).get("accepted", false)):
				return "The badge should log (lap %d)." % lap
			farm.update_quests()
			if not QuestEngine.is_done(farm, GameState.DOSE_QUEST):
				return "Logging the badge should finish the job (lap %d)." % lap
			if farm.credits <= credits:
				return "The job should pay credits (lap %d)." % lap
		return ""
	)


func test_core_for_the_lab_wants_a_core_from_depth_4_or_lower_and_repeats() -> String:
	return _with_moon(1, false, func(farm: GameStateScript, commands: Node) -> String:
		farm.credits = 500
		if commands.execute(HOST, &"buy_zone_gear", ["ice_cleats"]) != "" or not farm.has_gear("ice_cleats", HOST):
			return "The base shop must sell the cleats."
		_reach_moons(farm)
		if not farm.quest_state.has(GameState.CORE_QUEST):
			return "Reaching the moons should offer the core job."
		for lap: int in 2:
			if lap > 0:
				GameClock.elapsed_days += 1.0
				farm._set_place(HOST, MOON, 0)
				farm.cold_since.clear()
				farm._cold_kept.clear()
				farm.update_quests()
				if QuestEngine.is_done(farm, GameState.CORE_QUEST) or not farm.quest_state.has(GameState.CORE_QUEST):
					return "A paid core job must be offered again the next morning."
			var day: int = GameClock.get_day_index()
			if _down_to(commands, HOST, 3) != "":
				return "Depth 3 should open."
			var shallow: String = (MoonDepth.layout(farm.world_seed, 3, day)["finds"] as Array)[1]["id"]
			var shallow_reply: String = farm.take_moon_find(shallow, day, HOST)
			if shallow_reply != "":
				return "The depth 3 core should be takeable: %s id %s depth %d." % [shallow_reply, shallow, farm.depth_of(HOST)]
			farm.update_quests()
			if QuestEngine.is_done(farm, GameState.CORE_QUEST):
				return "A core from depth 3 is not deep enough (lap %d)." % lap
			if _down_to(commands, HOST, 4) != "":
				return "Depth 4 should open."
			var salt: String = (MoonDepth.layout(farm.world_seed, 4, day)["finds"] as Array)[0]["id"]
			if farm.take_moon_find(salt, day, HOST) != "":
				return "The depth 4 salts should be takeable."
			farm.update_quests()
			if QuestEngine.is_done(farm, GameState.CORE_QUEST):
				return "Salts are not a core (lap %d)." % lap
			var core: String = (MoonDepth.layout(farm.world_seed, 4, day)["finds"] as Array)[1]["id"]
			if farm.take_moon_find(core, day, HOST) != "":
				return "The depth 4 core should be takeable."
			farm.update_quests()
			if not QuestEngine.is_done(farm, GameState.CORE_QUEST):
				return "A core from depth 4 should finish the job (lap %d)." % lap
		return ""
	)
