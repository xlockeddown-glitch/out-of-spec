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
func _carry_dose(_farm: GameStateScript, commands: Node, days: float, who: String = HOST) -> String:
	var problem: String = _down_to(commands, who, 1)
	if problem != "":
		return problem
	GameClock.elapsed_days += days
	return commands.execute(who, &"report_place", [MOON, 0])


## A second traveller (OTHER) at the shelter on a moon trip, present in the session. Returns the
## players to put back with _leave_guest.
func _join_guest(farm: GameStateScript) -> Array[String]:
	farm.shuttle_trips[OTHER] = { "moon": MOON, "ends_at": GameClock.elapsed_days + 3.0, "expedition": true }
	farm._set_place(OTHER, MOON, 0)
	var held: Array[String] = CoopSession.players.duplicate()
	CoopSession.players.assign([HOST, OTHER])
	return held


func _leave_guest(held: Array[String]) -> void:
	CoopSession.players.assign(held)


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
			for good: Array in [[3]]:
				saved["lifts_repaired"] = { MOON: good }
				if SaveGame.data_problem({ "farm": saved, "clock": clock }) != "":
					problem = "A save with the moon lift %s must be valid." % str(good)
					break
			for bad: Array in [[4], [6], [3, 6], [3, 3], [7], ["3"]]:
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


# --- Review fixes: the carried dose is saved and ends with the trip ---------------------------

func test_the_carried_dose_is_saved_validated_and_cleared_on_a_new_game() -> String:
	return _with_moon(1, false, func(farm: GameStateScript, commands: Node) -> String:
		_tune_badge(farm, 0.0)
		var problem: String = _carry_dose(farm, commands, 0.01)
		if problem != "":
			return problem
		var carried: float = float(farm.badge_dose.get(HOST, 0.0))
		if carried <= 0.0:
			return "Climbing out must carry a dose up."
		var saved: Dictionary = farm.farm_to_dict()
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		other.badge_dose[OTHER] = 9.0  # stale: loading must replace it
		var result: String = other.farm_from_dict(saved)
		if result == "" and (absf(float(other.badge_dose.get(HOST, -1.0)) - carried) > 1e-6 or other.badge_dose.has(OTHER)):
			result = "A save and load must keep the carried dose and drop what was in memory: %s." % [other.badge_dose]
		if result == "":
			var clock: Dictionary = { "elapsed_days": GameClock.elapsed_days }
			saved["badge_dose"] = { HOST: 3.0 }
			if SaveGame.data_problem({ "farm": saved, "clock": clock }) != "":
				result = "A save with a carried dose must be valid."
			for bad: Variant in [{ HOST: -1.0 }, { HOST: "5" }, { 7: 1.0 }, { HOST: DoseRules.LIMIT + 1.0 }, { HOST: [1.0] }]:
				saved["badge_dose"] = bad
				if result == "" and SaveGame.data_problem({ "farm": saved, "clock": clock }) == "":
					result = "The save validator must reject the carried dose %s." % [bad]
			saved.erase("badge_dose")
			if result == "" and (other.farm_from_dict(saved) != "" or not other.badge_dose.is_empty()):
				result = "A save with no carried dose must load with none."
		other.free()
		if result != "":
			return result
		farm.new_farm()
		return "" if farm.badge_dose.is_empty() else "A new game must clear the carried dose."
	)


func test_the_end_of_a_moon_trip_clears_the_carried_dose() -> String:
	return _with_moon(1, false, func(farm: GameStateScript, commands: Node) -> String:
		_tune_badge(farm, 0.0)
		var problem: String = _carry_dose(farm, commands, 0.01)
		if problem != "" or not farm.badge_dose.has(HOST):
			return "The dose should be carried up: '%s'." % problem
		farm._return_traveller(HOST, "Home.")
		if farm.badge_dose.has(HOST):
			return "Going home must clear the unlogged dose."
		# And the flight home: a later trip cannot log it.
		farm.shuttle_trips[HOST] = { "moon": MOON, "ends_at": GameClock.elapsed_days + 3.0, "expedition": true }
		farm._set_place(HOST, MOON, 0)
		if str(farm.log_dose_badge(HOST).get("reason", "")) != Shuttle.text("moon_badge_none"):
			return "A new trip must have no dose to log."
		return ""
	)


# --- Review fixes: the commands ----------------------------------------------------------------

func test_log_dose_badge_goes_through_the_commands_for_host_and_guest() -> String:
	if FarmCommands.problem(&"log_dose_badge", []) != "":
		return "log_dose_badge takes no arguments."
	if FarmCommands.problem(&"log_dose_badge", [HOST]) == "":
		return "log_dose_badge must refuse an extra argument (no logging for another player)."
	if FarmCommands.problem(&"report_place", [MOON, 0, OTHER]) == "":
		return "report_place must refuse an extra argument."
	return _with_moon(1, false, func(farm: GameStateScript, commands: Node) -> String:
		_tune_badge(farm, 0.0)
		var held: Array[String] = _join_guest(farm)
		var problem: String = _carry_dose(farm, commands, 0.01, HOST)
		if problem == "":
			problem = _carry_dose(farm, commands, 0.02, OTHER)
		if problem != "":
			_leave_guest(held)
			return problem
		var host_dose: float = float(farm.badge_dose.get(HOST, 0.0))
		var guest_dose: float = float(farm.badge_dose.get(OTHER, 0.0))
		var result: String = ""
		if host_dose <= 0.0 or guest_dose <= host_dose:
			result = "Each traveller carries their own dose up (%f, %f)." % [host_dose, guest_dose]
		elif bool((commands.execute(OTHER, &"log_dose_badge", [HOST]) as Dictionary).get("ok", true)):
			result = "The command must refuse an extra argument."
		elif not farm.badge_dose.has(OTHER) or not farm.badge_dose.has(HOST):
			result = "A refused command spends nothing."
		elif not bool((commands.execute(OTHER, &"log_dose_badge", []) as Dictionary).get("accepted", false)):
			result = "The guest's own log should run on the host."
		elif farm.badge_dose.has(OTHER):
			result = "A guest's log must use up the guest's own dose."
		elif absf(float(farm.badge_dose.get(HOST, 0.0)) - host_dose) > 1e-9:
			result = "A guest cannot use up or change the host's dose."
		elif not bool((commands.execute(HOST, &"log_dose_badge", []) as Dictionary).get("accepted", false)) or farm.badge_dose.has(HOST):
			result = "The host's own log should use up the host's dose."
		_leave_guest(held)
		return result
	)


# --- Review fixes: the badge's tolerance ---------------------------------------------------------

func test_the_badge_accepts_exactly_the_mpe_and_refuses_beyond_it() -> String:
	return _with_moon(1, false, func(farm: GameStateScript, commands: Node) -> String:
		var badge: DriftingSensor = farm.get_sensor(BADGE)
		var mpe: float = badge.mpe
		for error: float in [mpe * 1.01, -mpe * 1.01]:
			if _carry_dose(farm, commands, 0.0004) != "":
				return "The dose should be carried up."
			_tune_badge(farm, error)  # after the climb: the ice wears the badge
			var refused: Dictionary = farm.log_dose_badge(HOST)
			if bool(refused.get("accepted", true)) or not farm.badge_dose.has(HOST):
				return "An error of %f (just past the MPE) must be refused and keep the entry: %s." % [error, refused]
		_tune_badge(farm, -mpe)
		var low: Dictionary = farm.log_dose_badge(HOST)
		if not bool(low.get("accepted", false)) or float(low["reading"]) != 0.0:
			return "An error of exactly -MPE is accepted, and a negative reading clamps to 0: %s." % [low]
		if _carry_dose(farm, commands, 0.0004) != "":
			return "The dose should be carried up again."
		_tune_badge(farm, mpe)
		var high: Dictionary = farm.log_dose_badge(HOST)
		if not bool(high.get("accepted", false)) or absf(float(high["reading"]) - float(high["reference"]) - mpe) > 1e-6:
			return "An error of exactly +MPE is accepted: %s." % [high]
		return ""
	)


func test_an_overdue_badge_in_tolerance_is_refused_and_keeps_the_entry() -> String:
	return _with_moon(1, false, func(farm: GameStateScript, commands: Node) -> String:
		_tune_badge(farm, 0.0)
		farm.get_sensor(BADGE).cal_due_day = GameClock.get_day_index() - 1
		if _carry_dose(farm, commands, 0.01) != "":
			return "The dose should be carried up."
		var xp: int = farm.skill_xp("calibration", HOST)
		var refused: Dictionary = farm.log_dose_badge(HOST)
		if bool(refused.get("accepted", true)) or str(refused.get("reason", "")) != Shuttle.text("moon_badge_off"):
			return "An overdue badge must be refused even at zero error: %s." % [refused]
		if not farm.badge_dose.has(HOST) or farm.skill_xp("calibration", HOST) != xp:
			return "A refusal keeps the entry and gives nothing."
		farm.get_sensor(BADGE).cal_due_day = GameClock.get_day_index() + 5
		return "" if bool(farm.log_dose_badge(HOST).get("accepted", false)) else "Calibrated again, the reading logs."
	)


# --- Review fixes: co-op lift repair, service gating, quest repeat -----------------------------------

func test_a_guest_repairs_the_lift_on_the_host_and_a_second_repair_is_not_charged() -> String:
	return _with_moon(MoonDepth.DEEP_LAB_LEVEL, false, func(farm: GameStateScript, commands: Node) -> String:
		var held: Array[String] = _join_guest(farm)
		var result: String = ""
		var cost: Vector2i = MoonDepth.lift_cost()
		if _down_to(commands, OTHER, 3) != "" or _down_to(commands, HOST, 3) != "":
			result = "Both should reach depth 3."
		else:
			farm.credits = cost.x + 10
			farm.crystal_ore = cost.y
			if commands.execute(OTHER, &"repair_lift", []) != "" or not farm.is_lift_repaired(MOON, 3):
				result = "A guest's repair runs on the host and mends the lift."
			elif farm.credits != 10 or farm.crystal_ore != 0:
				result = "The repair is charged to the farm once."
			elif commands.execute(HOST, &"repair_lift", []) != Shuttle.text("moon_lift_repaired"):
				result = "The host's second repair must be refused as already repaired."
			elif farm.credits != 10 or farm.crystal_ore != 0:
				result = "A double repair must not be charged again."
		_leave_guest(held)
		return result
	)


func test_the_dose_badge_is_a_bench_unit_only_once_the_job_is_offered_and_it_is_calibrated() -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	var badge: DriftingSensor = farm.get_sensor(BADGE)
	farm.owned_standards[badge.calibrated_by] = true
	var result: String = ""
	if farm.dose_badge_in_service() or BADGE in farm.unit_ids():
		result = "With no job offered the badge is not on the bench."
	else:
		farm.quest_state[GameState.DOSE_QUEST] = { "done": -1 }
		badge.last_cal_day = -1
		if farm.dose_badge_in_service() or BADGE in farm.unit_ids():
			result = "A badge never calibrated is not in service."
		else:
			badge.last_cal_day = 0
			if not farm.dose_badge_in_service() or not BADGE in farm.unit_ids():
				result = "An offered job and a first calibration put the badge on the bench."
	farm.free()
	return result


func test_a_quest_that_is_not_repeatable_stays_completed_the_next_morning() -> String:
	return _with_moon(1, false, func(farm: GameStateScript, _commands: Node) -> String:
		var id: String = "every_sticker_counts"
		for quest: Dictionary in QuestEngine.quests():
			if str(quest["id"]) == id and bool(quest.get("repeatable", false)):
				return "The test quest must not be repeatable."
		farm.tier1_unlocked = true
		farm.audit_log.append({ "day": 1 })  # It comes with the first audit.
		farm.update_quests()
		if not QuestEngine.is_done(farm, id):
			return "The quest should be done once its flag is set."
		GameClock.elapsed_days += 1.0
		farm.update_quests()
		if not farm.quest_state.has(id) or not QuestEngine.is_done(farm, id):
			return "A one-off quest must stay completed the next morning."
		return ""
	)
