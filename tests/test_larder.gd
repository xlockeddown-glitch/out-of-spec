extends "res://tests/coop_net.gd"
## Slices 62–63: the Larder quest, farm state, co-op sync, and Phobos wing.
## larder_state loads with defaults from an old save and is validated, the host-run larder_crate seals the
## colony only in tolerance and keeps its own count, guests get larder_state through FarmSync.SHOWN_BY,
## the `larder` quest's steps advance, and the Silk-Spinner has a climate band. Every node is freed.

const Unset: GDScript = preload("res://tests/helpers/unset_species.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const OTHER: String = "player_2"
const SPECIES: StringName = &"orbital_silk_spinner"
const QUEST_ID: String = "larder"
const BENCH_SCENE: PackedScene = preload("res://ui/cal_bench_ui.tscn")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")


func _with_farm(body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	var held_guest: bool = FarmCommands.guest
	GameClock.elapsed_days = 6.25
	FarmCommands.guest = false
	var commands: Node = CommandsScript.new()
	var farm: GameStateScript = GameStateScript.new()
	commands.state = farm
	farm.build_registry()
	farm.local_player_id = HOST
	farm.set_world_seed(626262)
	farm.reset_credibility()
	var week: Dictionary = preload("res://tests/helpers/no_first_week.gd").off()
	var result: String = body.call(farm, commands)
	preload("res://tests/helpers/no_first_week.gd").back(week)
	CoopWalkers.out.clear()
	commands.free()
	farm.free()
	FarmCommands.guest = held_guest
	GameClock.elapsed_days = held
	return result


## Lab level 56: Odalys's quest is on the books.
func _open(farm: GameStateScript) -> void:
	farm.lab_xp = farm.xp_for_level(56)
	farm.update_quests()


## Six whole spools and a dome in tolerance, and Odalys's quest accepted.
func _colony(farm: GameStateScript, size: int = GameState.LARDER_COLONY_SIZE) -> void:
	_open(farm)
	for i: int in size:
		farm._add_spool(SPECIES, false)
	_climate(farm, 0.0)


func _climate(farm: GameStateScript, error: float) -> void:
	farm.hygrometer.error = error
	if farm.is_in_service(GameState.THERMOMETER_ID):
		farm.get_sensor(GameState.THERMOMETER_ID).error = error


func test_the_default_state_and_an_old_save_load() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		if farm.larder_state != { "stage": 0, "crate": "none", "crate_count": 0, "calibrated": [], "released_day": -1, "harvests_taken": 0, "harvest_announced": false }:
			return "The default larder_state is wrong: %s." % [farm.larder_state]
		if not "larder_state" in GameStateScript.SAVED_LATER:
			return "larder_state must be in SAVED_LATER so old saves load."
		farm.larder_state["crate"] = "sealed"
		farm.larder_state["crate_count"] = 6
		var saved: Dictionary = farm.farm_to_dict()
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		other.local_player_id = HOST
		var problem: String = other.farm_from_dict(saved)
		if problem == "" and (other.larder_state["crate"] != "sealed" or other.larder_state["crate_count"] != 6):
			problem = "The sealed crate must round-trip: %s." % [other.larder_state]
		if problem == "":
			var old: Dictionary = saved.duplicate(true)
			old.erase("larder_state")
			if other.farm_dict_problem(old) != "":
				problem = "A save from before the Larder must be accepted: %s." % other.farm_dict_problem(old)
			elif other.farm_from_dict(old) != "" or other.larder_state["crate"] != "none" or other.larder_state["stage"] != 0 \
					or other.larder_state["released_day"] != -1 or not (other.larder_state["calibrated"] as Array).is_empty():
				problem = "A save from before the Larder must load the defaults: %s." % [other.larder_state]
		if problem == "" and SaveGame.VERSION != 1:
			problem = "SaveGame.VERSION stays 1."
		other.free()
		return problem
	)


func test_the_validator_refuses_bad_larder_states() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		var saved: Dictionary = farm.farm_to_dict()
		if farm.farm_dict_problem(saved) != "":
			return "The default farm must validate: %s." % farm.farm_dict_problem(saved)
		var good: Dictionary = { "stage": 2, "crate": "sealed", "crate_count": 6, "calibrated": ["gauge"], "released_day": -1, "harvests_taken": 0 }
		if farm.larder_dict_problem(good) != "":
			return "A good state was refused: %s." % farm.larder_dict_problem(good)
		var bads: Array[Dictionary] = [
			{ "stage": 8 }, { "stage": -1 }, { "stage": "2" }, { "stage": 1.5 }, { "crate": "lost" }, { "crate": 3 },
			{ "crate_count": -1 }, { "crate_count": 999 }, { "crate_count": 0 }, { "calibrated": ["gauge", "gauge"] },
			{ "calibrated": ["laser"] }, { "calibrated": "gauge" }, { "calibrated": [3] }, { "released_day": -2 },
			{ "released_day": 1.0 }, { "harvests_taken": -1 }, { "harvests_taken": 10000000 },
			{ "crate": "none", "crate_count": 3 }, { "crate": "at_dock", "crate_count": 0 },
			{ "released_day": GameStateScript.BELT_SPIDER_DAY_MAX + 1 },
		]
		for bad: Dictionary in bads:
			var state: Dictionary = good.duplicate(true)
			state.merge(bad, true)
			if farm.larder_dict_problem(state) == "":
				return "%s must be refused." % [bad]
			var broken: Dictionary = saved.duplicate(true)
			broken["larder_state"] = state
			if farm.farm_dict_problem(broken) == "":
				return "A save with %s must be refused." % [bad]
		var renamed: Dictionary = good.duplicate(true)
		renamed.erase("harvests_taken")
		renamed["harvest_taken"] = 0
		if farm.larder_dict_problem(renamed) == "":
			return "A wrong key name must be refused."
		for count: int in [0, 6]:
			var spent: Dictionary = good.duplicate(true)
			spent["crate"] = "consumed"
			spent["crate_count"] = count
			if farm.larder_dict_problem(spent) != "":
				return "A consumed crate with count %d must be accepted: %s." % [count, farm.larder_dict_problem(spent)]
		var missing: Dictionary = good.duplicate(true)
		missing.erase("harvests_taken")
		var extra: Dictionary = good.duplicate(true)
		extra["bonus"] = 1
		for odd: Variant in [missing, extra, [], "x", 3]:
			if farm.larder_dict_problem(odd) == "":
				return "%s must be refused." % [odd]
		return ""
	)


func test_larder_crate_seals_a_colony_in_tolerance_and_keeps_its_own_count() -> String:
	return _with_farm(func(farm: GameStateScript, commands: Node) -> String:
		if &"larder_crate" not in CommandsScript.ACTIONS:
			return "larder_crate must be a farm command."
		_colony(farm)
		var phone: int = _lin_lines(farm)
		var spools: int = farm.optical_silk_spools
		if commands.execute(HOST, &"larder_crate", []) != "":
			return "A colony of six in tolerance must be crated: %s." % [farm.larder_state]
		var crate: Dictionary = farm.larder_state
		if crate["crate"] != "sealed" or crate["crate_count"] != GameStateScript.LARDER_COLONY_SIZE or crate["stage"] != 2:
			return "The sealed crate has its own count and stage 2: %s." % [crate]
		if farm.whole_spools_of(SPECIES) != GameStateScript.LARDER_COLONY_SIZE or farm.optical_silk_spools != spools:
			return "The crate keeps its own count: the farm's colony stays where it was."
		if _lin_lines(farm) <= phone:
			return "Lin must log the sealing."
		if commands.execute(HOST, &"larder_crate", []) != "The colony is already crated.":
			return "A second crate while one is sealed must be refused."
		farm.larder_state["crate"] = "consumed"
		if commands.execute(HOST, &"larder_crate", []) != "The Larder already has its colony.":
			return "A consumed crate refuses a new one."
		return ""
	)


func test_larder_crate_refuses_cleanly_and_changes_nothing() -> String:
	return _with_farm(func(farm: GameStateScript, commands: Node) -> String:
		var before: Dictionary = farm.larder_state.duplicate(true)
		var phone: int = _lin_lines(farm)
		var unasked: Variant = commands.execute(HOST, &"larder_crate", [])
		if unasked != "Odalys has not asked for a colony yet.":
			return "Without Odalys's quest the crate is refused: %s." % [unasked]
		if farm.larder_state != before or _lin_lines(farm) != phone:
			return "The unasked refusal must change nothing."
		if farm.larder_crate_open():
			return "No quest, no open crate."
		_open(farm)
		if not farm.larder_crate_open():
			return "At lab 60 Odalys's quest is on the books."
		# Reaching lab 60 posts other lines (other quests' offers); only the refusals must post none.
		phone = _lin_lines(farm)
		var small: Variant = commands.execute(HOST, &"larder_crate", [])
		if not small is String or not str(small).contains("needs 6 Orbital Silk-Spinner spools"):
			return "No colony must be refused with the size: %s." % [small]
		if farm.larder_state != before or _lin_lines(farm) != phone:
			return "The no-colony refusal must change nothing: %s, Lin lines %d -> %d." % [farm.larder_state, phone, _lin_lines(farm)]
		_colony(farm, 5)
		if commands.execute(HOST, &"larder_crate", []) == "":
			return "Five is not a colony."
		if farm.larder_state != before or _lin_lines(farm) != phone:
			return "The five-spool refusal must change nothing."
		farm._add_spool(SPECIES, true)
		if commands.execute(HOST, &"larder_crate", []) == "":
			return "A damaged spool does not count towards the colony."
		if farm.larder_state != before or _lin_lines(farm) != phone:
			return "The damaged-spool refusal must change nothing."
		farm._add_spool(SPECIES, false)
		_climate(farm, 5.0)
		var cold: Variant = commands.execute(HOST, &"larder_crate", [])
		if not cold is String or not str(cold).contains("climate band"):
			return "A colony out of tolerance must be refused: %s." % [cold]
		if farm.larder_state != before or _lin_lines(farm) != phone:
			return "The out-of-tolerance refusal must change nothing."
		_climate(farm, 0.0)
		farm._set_place(HOST, Shuttle.PHOBOS, 0)
		if commands.execute(HOST, &"larder_crate", []) == "":
			return "A player away on Phobos cannot ask Lin to seal a crate."
		if farm.larder_state != before or _lin_lines(farm) != phone:
			return "The Phobos refusal must change nothing."
		farm._set_place(HOST, ZonePresence.FARM, 0)
		var docked: Dictionary = before.duplicate(true)
		docked["crate"] = "at_dock"
		docked["crate_count"] = 6
		farm.larder_state = docked.duplicate(true)
		if commands.execute(HOST, &"larder_crate", []) != "The colony is already crated.":
			return "A crate at the dock refuses a new one."
		if farm.larder_state != docked or _lin_lines(farm) != phone:
			return "The at_dock refusal must keep the crate at_dock with 6: %s." % [farm.larder_state]
		farm.larder_state = before.duplicate(true)
		FarmCommands.guest = true
		var guest: String = farm.larder_crate(HOST)
		FarmCommands.guest = false
		if guest == "" or farm.larder_state != before:
			return "A guest's own game never seals the crate."
		return ""
	)


func test_larder_crate_takes_no_arguments() -> String:
	return _with_farm(func(farm: GameStateScript, commands: Node) -> String:
		_colony(farm)
		if commands.problem(&"larder_crate", []) != "":
			return "larder_crate takes no arguments."
		for extra: Array in [[HOST], [OTHER], [1], [HOST, OTHER]]:
			if commands.problem(&"larder_crate", extra) == "":
				return "larder_crate must refuse the extra arguments %s." % [extra]
		var reply: Variant = commands.execute(OTHER, &"larder_crate", [HOST])
		if reply == "" or farm.larder_state["crate"] != "none":
			return "A command with an extra argument must be refused and seal nothing."
		if commands.execute(OTHER, &"larder_crate", []) != "":
			return "Any player's plain command runs on the host."
		return ""
	)


func test_a_guest_gets_larder_state_through_farmsync() -> String:
	if FarmSync.SHOWN_BY.get(&"larder_changed", []) != ["larder_state"]:
		return "larder_state must be shown by FarmSync on larder_changed."
	return _with_farm(func(host: GameStateScript, commands: Node) -> String:
		_colony(host)
		if commands.execute(OTHER, &"larder_crate", []) != "":
			return "Setup: the crate must seal."
		var guest: GameStateScript = GameStateScript.new()
		guest.build_registry()
		var emitted: Array[bool] = [false]
		guest.larder_changed.connect(func() -> void: emitted[0] = true)
		var bytes: PackedByteArray = FarmSync.capture(host)
		FarmCommands.guest = true
		var problem: String = FarmSync.join(bytes, guest)
		if problem == "" and not emitted[0]:
			problem = "The guest must hear larder_changed on joining."
		if problem == "" and (guest.larder_state["crate"] != "sealed" or guest.larder_state["crate_count"] != 6):
			problem = "The guest must hold the host's crate: %s." % [guest.larder_state]
		if problem == "":
			host.larder_state["crate"] = "at_dock"
			host.larder_state["calibrated"] = ["gauge"]
			emitted[0] = false
			FarmCommands.guest = false
			var update: PackedByteArray = FarmSync.capture(host)
			FarmCommands.guest = true
			problem = FarmSync.update(update, guest)
			if problem == "" and (not emitted[0] or guest.larder_state["crate"] != "at_dock" or guest.larder_state["calibrated"] != ["gauge"]):
				problem = "A later change must reach the guest and raise larder_changed: %s." % [guest.larder_state]
		FarmCommands.guest = false
		guest.free()
		return problem
	)


func test_a_later_larder_change_is_shown_to_the_guest_and_an_unchanged_one_is_not() -> String:
	return _with_farm(func(host: GameStateScript, commands: Node) -> String:
		_colony(host)
		var guest: GameStateScript = GameStateScript.new()
		guest.build_registry()
		var heard: Array[int] = [0]
		guest.larder_changed.connect(func() -> void: heard[0] += 1)
		FarmCommands.guest = true
		var problem: String = FarmSync.join(FarmSync.capture(host), guest)
		heard[0] = 0
		FarmCommands.guest = false
		var same: PackedByteArray = FarmSync.capture(host)
		FarmCommands.guest = true
		if problem == "":
			problem = FarmSync.update(same, guest)
		if problem == "" and heard[0] != 0:
			problem = "An update with no larder change must not raise larder_changed."
		FarmCommands.guest = false
		if problem == "" and commands.execute(OTHER, &"larder_crate", []) != "":
			problem = "Setup: any player's command seals the crate on the host."
		var later: PackedByteArray = FarmSync.capture(host)
		FarmCommands.guest = true
		if problem == "":
			problem = FarmSync.update(later, guest)
		if problem == "" and (heard[0] != 1 or guest.larder_state["crate"] != "sealed" or guest.larder_state["crate_count"] != 6):
			problem = "The sealing must reach the guest as one larder_changed: %d, %s." % [heard[0], guest.larder_state]
		FarmCommands.guest = false
		guest.free()
		return problem
	)


func test_protocol_pin() -> String:
	return "" if CoopSession.PROTOCOL == ProtocolPin.EXPECTED else "PROTOCOL is %d, expected %d." % [CoopSession.PROTOCOL, ProtocolPin.EXPECTED]


# --- The quest ------------------------------------------------------------------

func test_the_quest_ships_with_its_rewards_and_a_lines() -> String:
	var quest: Dictionary = {}
	for row: Dictionary in QuestEngine.quests():
		if str(row["id"]) == QUEST_ID:
			quest = row
	if quest.is_empty():
		return "The larder quest must ship."
	if str(quest["scope"]) != "farm" or str(quest["giver"]) != "odalys":
		return "The larder quest is farm-scoped and Odalys's."
	if QuestEngine.data_problem(quest) != "":
		return "The larder quest has a data problem: %s." % QuestEngine.data_problem(quest)
	if int(quest["rewards"].get("lab_xp", 0)) != 13840 or int(quest["rewards"].get("credits", 0)) <= 0:
		return "The larder pays 13840 lab XP and some credits."
	for line: String in [str(quest["offer_line"]), str(quest["rewards"]["phone"])]:
		if QuestEngine.phone_line(line) == line:
			return "The phone line %s has no text." % line
	var row: Dictionary = DataManager.get_record(&"skills", &"larder", "lab_gates")
	if row.is_empty() or not bool(row.get("built", false)) or int(row.get("level", 0)) != 56:
		return "The larder gate row is built at level 56."
	return ""


func test_the_quest_steps_advance_with_the_colony_the_crate_and_the_trip() -> String:
	return _with_farm(func(farm: GameStateScript, commands: Node) -> String:
		var none: Array[String] = []
		farm.lab_xp = farm.xp_for_level(56)
		farm.update_quests()
		if not farm.quest_state.has(QUEST_ID):
			return "The larder must be offered at lab level 56."
		var done: Array = farm.quest_state[QUEST_ID]["steps_done"]
		if not done.is_empty():
			return "No step is done on offer: %s." % [done]
		# A dome in band with no colony (0 spools) is not a tolerance.
		_climate(farm, 0.0)
		farm.update_quests(none, false)
		if "tolerance" in farm.quest_state[QUEST_ID]["steps_done"]:
			return "No spools: tolerance must not complete."
		farm.update_quests(none, false)
		if "tolerance" in farm.quest_state[QUEST_ID]["steps_done"] or farm.larder_colony_in_tolerance():
			return "With 0 spools tolerance must not complete."
		for i: int in 5:
			farm._add_spool(SPECIES, false)
		_climate(farm, 5.0)
		farm.update_quests(none, false)
		if "colony" in farm.quest_state[QUEST_ID]["steps_done"]:
			return "Five spools are not a colony."
		farm._add_spool(SPECIES, false)
		farm.update_quests(none, false)
		var steps: Array = farm.quest_state[QUEST_ID]["steps_done"]
		if not "colony" in steps or "tolerance" in steps:
			return "Six spools done, tolerance not (the dome is off): %s." % [steps]
		_climate(farm, 0.0)
		farm.update_quests(none, false)
		steps = farm.quest_state[QUEST_ID]["steps_done"]
		if not "tolerance" in steps or "crate" in steps:
			return "In tolerance done, crate not yet: %s." % [steps]
		if commands.execute(HOST, &"larder_crate", []) != "":
			return "Setup: the crate must seal."
		farm.update_quests(none, false)
		steps = farm.quest_state[QUEST_ID]["steps_done"]
		if not "crate" in steps or "fly" in steps:
			return "Crate done, trip not yet: %s." % [steps]
		(farm.action_counts.get_or_add(HOST, {}) as Dictionary)["reached_phobos"] = { "count": 1, "xp": 0 }
		farm.update_quests(none, false)
		if "fly" in farm.quest_state[QUEST_ID]["steps_done"]:
			return "An old trip cannot take the sealed crate to Phobos."
		farm._set_place(OTHER, Shuttle.PHOBOS, 0)
		farm.update_quests([HOST, OTHER], false)
		steps = farm.quest_state[QUEST_ID]["steps_done"]
		if not "fly" in steps or "dock" in steps or QuestEngine.is_done(farm, QUEST_ID):
			return "The trip is done; the dock needs the wing (slice 63), so the quest stays open: %s." % [steps]
		var xp: int = farm.lab_xp
		var credits: int = farm.credits
		farm._set_place(HOST, Shuttle.PHOBOS, 0)
		if commands.execute(HOST, &"enter_phobos_deep", []) != "" or commands.execute(HOST, &"larder_dock", []) != "":
			return "The sealed crate must unload on the station deck."
		if not "dock" in farm.quest_state[QUEST_ID]["steps_done"] or QuestEngine.is_done(farm, QUEST_ID):
			return "Docking finishes the dock step only."
		if commands.execute(HOST, &"larder_wing_presence", [true]) != "":
			return "The player can enter the open wing."
		for instrument: String in GameState.LARDER_INSTRUMENTS:
			var reference: DriftingSensor = _larder_reference(farm, instrument)
			reference.last_cal_day = GameClock.get_day_index()
			reference.cal_due_day = GameClock.get_day_index()
			if commands.execute(HOST, &"larder_calibrate", [instrument]) != "":
				return "The reference should pass for %s." % instrument
		if not "calibrate" in farm.quest_state[QUEST_ID]["steps_done"] or QuestEngine.is_done(farm, QUEST_ID):
			return "The calibrations finish their step but leave release open."
		if farm.lab_xp != xp or farm.credits != credits:
			return "The quest must wait until release to pay."
		if commands.execute(HOST, &"larder_release", []) != "" or not QuestEngine.is_done(farm, QUEST_ID):
			return "Releasing the colony completes the quest."
		if farm.larder_state["crate"] != "consumed" or farm.larder_state["released_day"] != GameClock.get_day_index() \
				or farm.larder_state["stage"] != 5 or farm.larder_state["crate_count"] != 6:
			return "Release records the day, consumes the crate, and keeps its count."
		if farm.larder_dict_problem(farm.larder_state) != "":
			return "The released state must validate."
		if not LarderWing.bulkhead_open(farm.larder_crate_open(), str(farm.larder_state["crate"])) \
				or commands.execute(HOST, &"larder_wing_presence", [true]) != "":
			return "The bulkhead stays open and the wing enterable once the quest is done."
		if commands.execute(HOST, &"larder_release", []) == "" or commands.execute(HOST, &"larder_dock", []) == "" \
				or commands.execute(HOST, &"larder_calibrate", ["gauge"]) == "":
			return "Every repeat must refuse after release."
		if farm.lab_xp != xp + 13840 or farm.credits != credits + 1500:
			return "Release pays 13,840 lab XP and 1,500 credits exactly once."
		return ""
	)


func test_data_problem_refuses_bad_larder_steps() -> String:
	var base: Dictionary = {}
	for row: Dictionary in QuestEngine.quests():
		if str(row["id"]) == QUEST_ID:
			base = row
	for step_id: String in ["tolerance", "crate"]:
		var bads: Array = [{ "species": "no_such_spider" }, { "species": 3 }] if step_id == "tolerance" else [{ "is": [] }, { "is": "sealed" }, { "is": [3] }, { "is": ["lost"] }, { "is": null }]
		for bad: Dictionary in bads:
			var quest: Dictionary = base.duplicate(true)
			for step: Dictionary in quest["steps"]:
				if str(step["id"]) == step_id:
					step.merge(bad, true)
			if QuestEngine.data_problem(quest) == "":
				return "Step '%s' with %s must be a data problem." % [step_id, bad]
		var gone: Dictionary = base.duplicate(true)
		for step: Dictionary in gone["steps"]:
			if str(step["id"]) == step_id:
				step.erase("species" if step_id == "tolerance" else "is")
		if QuestEngine.data_problem(gone) == "":
			return "Step '%s' without its field must be a data problem." % step_id
	return ""


func test_the_checks_answer_on_a_synced_guest() -> String:
	return _with_farm(func(host: GameStateScript, commands: Node) -> String:
		_colony(host)
		var guest: GameStateScript = GameStateScript.new()
		guest.build_registry()
		FarmCommands.guest = true
		var problem: String = FarmSync.join(FarmSync.capture(host), guest)
		var present: Array[String] = [HOST]
		var tolerance: Dictionary = { "check": "colony_in_tolerance", "species": String(SPECIES) }
		var crated: Dictionary = { "check": "larder_crate", "is": ["sealed", "at_dock"] }
		if problem == "" and (QuestEngine.check_value(guest, tolerance, present) != 1 or QuestEngine.check_value(guest, crated, present) != 0):
			problem = "A synced guest sees the colony in tolerance and no crate yet."
		FarmCommands.guest = false
		if problem == "" and commands.execute(HOST, &"larder_crate", []) != "":
			problem = "Setup: the crate must seal."
		if problem == "":
			FarmCommands.guest = true
			problem = FarmSync.update(FarmSync.capture(host), guest)
			if problem == "" and QuestEngine.check_value(guest, crated, present) != 1:
				problem = "A synced guest sees the sealed crate."
		FarmCommands.guest = false
		guest.free()
		return problem
	)


func test_larder_crate_works_from_the_dome() -> String:
	return _with_farm(func(farm: GameStateScript, commands: Node) -> String:
		_colony(farm)
		farm._set_place(HOST, ZonePresence.DOME, 0)
		if commands.execute(HOST, &"larder_crate", []) != "":
			return "Lin seals the crate for a player in the dome."
		return ""
	)


func test_the_bench_button_follows_the_quest_and_the_crate() -> String:
	var held_state: Dictionary = GameState.larder_state.duplicate(true)
	var held_quests: Dictionary = GameState.quest_state.duplicate(true)
	GameState.larder_state = { "stage": 0, "crate": "none", "crate_count": 0, "calibrated": [], "released_day": -1, "harvests_taken": 0 }
	GameState.quest_state.erase(QUEST_ID)
	var bench: CalBenchUI = BENCH_SCENE.instantiate() as CalBenchUI
	(Engine.get_main_loop() as SceneTree).root.add_child(bench)
	bench.open(GameState.STEERING_ID)
	var problem: String = ""
	if bench._larder_crate_button.visible:
		problem = "No quest, no crate button."
	GameState.quest_state[QUEST_ID] = { "accepted": 0, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
	GameState.quests_changed.emit()
	if problem == "" and not bench._larder_crate_button.visible:
		problem = "With the quest on the books and no crate, the button shows."
	bench._larder_busy = true
	GameState.larder_changed.emit()
	if problem == "" and not bench._larder_crate_button.disabled:
		problem = "The button stays disabled while the request is in flight."
	bench._larder_busy = false
	GameState.larder_state["crate"] = "sealed"
	GameState.larder_state["crate_count"] = 6
	GameState.larder_changed.emit()
	if problem == "" and bench._larder_crate_button.visible:
		problem = "A crated colony hides the button."
	bench.get_parent().remove_child(bench)
	bench.free()
	GameState.larder_state = held_state
	GameState.quest_state = held_quests
	return problem


# --- The species ------------------------------------------------------------------

func test_the_silk_spinner_has_a_climate_band_and_nothing_pauses_on_unset_numbers() -> String:
	var rec: Dictionary = DataManager.get_record(GameState.SPECIES_TABLE, SPECIES)
	for field: String in ["ideal_temp_c", "temp_tolerance_c", "ideal_humidity_pct", "humidity_tolerance_pct"]:
		if not (rec.get(field) is int or rec.get(field) is float):
			return "The Silk-Spinner needs '%s' set." % field
	if float(rec["temp_tolerance_c"]) <= 0.0 or float(rec["humidity_tolerance_pct"]) <= 0.0:
		return "The tolerances are a band, above zero."
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		_colony(farm)
		if not farm.larder_colony_in_tolerance() or farm.enclosure_pause_reason(String(SPECIES)) != "":
			return "A dome at its set point is in tolerance: '%s'." % farm.enclosure_pause_reason(String(SPECIES))
		_climate(farm, float(rec["humidity_tolerance_pct"]) + 0.5)
		if farm.larder_colony_in_tolerance():
			return "A dome outside the band is not in tolerance."
		# The other species that still have no numbers keep their old reason.
		Unset.add()
		var held: String = farm.enclosure_pause_reason(Unset.ID)
		Unset.remove()
		return "" if held != "" else "Species with unset numbers still hold their molt."
	)


## Lin's lines in the phone log. Quest steps post their own lines on the same change, so the last line
## need not be Lin's.
func _lin_lines(farm: GameStateScript) -> int:
	var n: int = 0
	for line: Variant in farm.phone_log:
		if str(line).begins_with("LIN:"):
			n += 1
	return n


func _larder_reference(farm: GameStateScript, instrument: String) -> DriftingSensor:
	if instrument == "scale":
		# The scale enters service after the wildlife survey is offered and it is calibrated.
		farm.quest_state[GameState.WILDLIFE_SURVEY_QUEST] = {
			"accepted": GameClock.get_day_index(), "steps_done": [], "base": {},
			"shown": {}, "players": [], "done": -1,
		}
	var reference: DriftingSensor = farm.get_sensor(GameState.LARDER_REFERENCE_KINDS[instrument][0])
	farm.owned_standards.get_or_add(reference.calibrated_by, GameClock.get_day_index())
	if not farm.certificates.has(reference.calibrated_by):
		farm._issue_certificate(reference.calibrated_by, GameClock.get_day_index(), null, 0.0, false, "the maker", "MKR")
	return reference


func test_the_bulkhead_uses_the_quest_and_crate_and_warns_below_level_60() -> String:
	for crate: String in GameState.LARDER_CRATES:
		if LarderWing.bulkhead_open(false, crate):
			return "The bulkhead must stay sealed before Odalys's call with crate %s." % crate
		if LarderWing.bulkhead_open(true, crate) != (crate != "none"):
			return "Wrong bulkhead state for crate %s after the call." % crate
	if not LarderWing.bulkhead_text(true, 59, 60).contains("Warning") 			or LarderWing.bulkhead_text(true, 60, 60).contains("Warning"):
		return "The bulkhead must warn only below level 60."
	return ""


func test_the_wing_commands_use_the_callers_place_and_reject_wrong_states() -> String:
	return _with_farm(func(farm: GameStateScript, commands: Node) -> String:
		farm.lab_xp = farm.xp_for_level(40)
		farm._set_place(OTHER, Shuttle.PHOBOS, 0)
		if commands.execute(OTHER, &"enter_phobos_deep", []) != "":
			return "The guest must be able to visit deck 1 before Odalys calls."
		var before: Dictionary = farm.larder_state.duplicate(true)
		var phone_count: int = farm.phone_count
		if commands.execute(OTHER, &"larder_dock", []) != LarderWing.SEALED 				or commands.execute(OTHER, &"larder_wing_presence", [true]) != LarderWing.SEALED 				or farm.larder_state != before or farm.phone_count != phone_count:
			return "An early visit leaves the Larder and phone log untouched."
		_colony(farm)
		if commands.execute(HOST, &"larder_crate", []) != "" or farm.larder_dict_problem(farm.larder_state) != "":
			return "The sealed state must validate."
		if commands.execute(HOST, &"larder_dock", []) == "" 				or commands.execute(OTHER, &"larder_dock", [HOST]) == "" 				or commands.execute(OTHER, &"larder_calibrate", ["gauge", HOST]) == "" 				or commands.execute(OTHER, &"larder_release", [HOST]) == "":
			return "The host must refuse off-site work and extra arguments."
		farm.leave_phobos_deep(OTHER)
		if commands.execute(OTHER, &"larder_dock", []) == "":
			return "The Phobos surface cannot dock the crate."
		if commands.execute(OTHER, &"enter_phobos_deep", []) != "" 				or commands.execute(OTHER, &"larder_wing_presence", [true]) != "":
			return "The sealed crate opens the wing."
		if commands.execute(OTHER, &"larder_calibrate", ["gauge"]) != LarderWing.NEED_DOCK 				or commands.execute(OTHER, &"larder_release", []) != LarderWing.NEED_DOCK:
			return "The beds and console need the crate at the dock."
		FarmCommands.guest = true
		var refused: bool = farm.larder_dock(OTHER) != "" and farm.larder_calibrate("gauge", OTHER) != "" 			and farm.larder_release(OTHER) != "" and farm.larder_wing_presence(false, OTHER) != ""
		FarmCommands.guest = false
		if not refused or farm.larder_state["crate"] != "sealed":
			return "A guest copy must refuse direct commands."
		farm.lab_xp = 0
		if commands.execute(OTHER, &"larder_dock", []) != "" or commands.execute(OTHER, &"larder_dock", []) == "" 				or farm.larder_state["stage"] != 3 or farm.larder_state["crate_count"] != 6 				or farm.larder_dict_problem(farm.larder_state) != "":
			return "The host must dock once for the connected guest below the soft gate."
		if commands.execute(OTHER, &"larder_release", []) != LarderWing.NEED_CALIBRATION 				or commands.execute(OTHER, &"larder_calibrate", ["imaginary"]) != LarderWing.UNKNOWN_INSTRUMENT:
			return "The host must check the instrument and require all calibrations."
		if commands.execute(OTHER, &"larder_wing_presence", [false]) != "" 				or commands.execute(OTHER, &"larder_calibrate", ["gauge"]) != LarderWing.INSIDE 				or commands.execute(OTHER, &"larder_release", []) != LarderWing.INSIDE:
			return "Leaving the wing must clear the guest's presence."
		return ""
	)


func test_each_bed_requires_an_in_service_current_reference_and_records_once() -> String:
	return _with_farm(func(farm: GameStateScript, commands: Node) -> String:
		_colony(farm)
		if commands.execute(HOST, &"larder_crate", []) != "":
			return "Setup: seal the crate."
		farm._set_place(OTHER, Shuttle.PHOBOS, 0)
		if commands.execute(OTHER, &"enter_phobos_deep", []) != "" 				or commands.execute(OTHER, &"larder_dock", []) != "" 				or commands.execute(OTHER, &"larder_wing_presence", [true]) != "":
			return "Setup: dock the crate and enter the wing."
		var day: int = GameClock.get_day_index()
		for instrument: String in GameState.LARDER_INSTRUMENTS:
			var reference: DriftingSensor = _larder_reference(farm, instrument)
			var before: Dictionary = farm.larder_state.duplicate(true)
			reference.last_cal_day = -1
			reference.cal_due_day = day
			var missing: String = str(commands.execute(OTHER, &"larder_calibrate", [instrument]))
			if not missing.begins_with("ODALYS:") or not missing.contains(reference.short_name) 					or farm.phone_log.back() != missing or farm.larder_state != before:
				return "The uncalibrated %s must be named in an Odalys phone line with no loss." % instrument
			reference.last_cal_day = day - 2
			reference.cal_due_day = day - 1
			if commands.execute(OTHER, &"larder_calibrate", [instrument]) == "" or farm.larder_state != before:
				return "The overdue %s must refuse." % instrument
			reference.last_cal_day = day
			reference.cal_due_day = day
			var standard: Variant = farm.owned_standards[reference.calibrated_by]
			farm.owned_standards.erase(reference.calibrated_by)
			if commands.execute(OTHER, &"larder_calibrate", [instrument]) == "" or farm.larder_state != before:
				return "The out-of-service %s must refuse." % instrument
			farm.owned_standards[reference.calibrated_by] = standard
			reference.error = reference.mpe * 2.0
			if commands.execute(OTHER, &"larder_calibrate", [instrument]) != "" 					or not instrument in farm.larder_state["calibrated"] 					or commands.execute(OTHER, &"larder_calibrate", [instrument]) == "" 					or farm.larder_dict_problem(farm.larder_state) != "":
				return "A current %s must count once, irrespective of hidden error." % instrument
			if not farm.larder_all_calibrated() and (farm.larder_state["stage"] != 3 					or commands.execute(OTHER, &"larder_release", []) != LarderWing.NEED_CALIBRATION):
				return "Partial calibration cannot advance the stage or allow release."
		if farm.larder_state["stage"] != 4 or not farm.larder_all_calibrated():
			return "The third calibration must advance to stage 4."
		return ""
	)


func test_the_thermometer_needs_a_sound_calibration_and_standard() -> String:
	return _with_farm(func(farm: GameStateScript, commands: Node) -> String:
		var problem: String = _wing_setup(farm, commands)
		if problem != "":
			return problem
		var unit: DriftingSensor = _larder_reference(farm, "thermometer")
		var day: int = GameClock.get_day_index()
		unit.last_cal_day = day
		unit.cal_due_day = day
		var before: Dictionary = farm.larder_state.duplicate(true)
		farm.suspect_units[unit.instrument_id] = day
		if commands.execute(OTHER, &"larder_calibrate", ["thermometer"]) == "" or farm.larder_state != before:
			return "A recalled thermometer must not count."
		farm.suspect_units.erase(unit.instrument_id)
		var standard: DriftingSensor = farm.get_sensor(unit.calibrated_by)
		standard.cal_due_day = day - 1
		var refusal: String = str(commands.execute(OTHER, &"larder_calibrate", ["thermometer"]))
		if not refusal.contains(standard.display_name) or not refusal.contains("overdue") \
				or farm.phone_log.back() != refusal or farm.larder_state != before:
			return "Odalys should name the overdue standard and refuse the check: %s" % refusal
		if farm.calibrate(unit.instrument_id, HOST).get("traceable", true):
			return "The overdue standard should only allow an untraceable adjustment."
		standard.cal_due_day = day
		if commands.execute(OTHER, &"larder_calibrate", ["thermometer"]) == "" or farm.larder_state != before:
			return "The thermometer still needs a traceable calibration."
		farm.calibrate(unit.instrument_id, HOST)
		return str(commands.execute(OTHER, &"larder_calibrate", ["thermometer"]))
	)


func test_partial_wing_progress_survives_the_0200_shuttle_recall_and_save() -> String:
	return _with_farm(func(farm: GameStateScript, commands: Node) -> String:
		_colony(farm)
		if commands.execute(HOST, &"larder_crate", []) != "":
			return "Setup: seal the crate."
		farm._fly_party([HOST], Shuttle.PHOBOS, 7.0, false)
		var reference: DriftingSensor = _larder_reference(farm, "gauge")
		reference.last_cal_day = GameClock.get_day_index()
		reference.cal_due_day = GameClock.get_day_index()
		if commands.execute(HOST, &"enter_phobos_deep", []) != "" 				or commands.execute(HOST, &"larder_dock", []) != "" 				or commands.execute(HOST, &"larder_wing_presence", [true]) != "" 				or commands.execute(HOST, &"larder_calibrate", ["gauge"]) != "":
			return "Setup: dock the crate and calibrate only the gauge."
		var partial: Dictionary = farm.larder_state.duplicate(true)
		GameClock.elapsed_days = 6.0 + 20.0 / 24.0 + 0.00001
		farm._end_due_trips()
		if not farm.shuttle_trips.is_empty() or farm.place_of(HOST) != ZonePresence.FARM 				or farm.larder_state != partial or farm._on_phobos_deck.has(HOST):
			return "Recall must send the player home and keep the docked crate and gauge calibration."
		var loaded: GameStateScript = GameStateScript.new()
		loaded.build_registry()
		loaded.local_player_id = HOST
		var problem: String = loaded.farm_from_dict(farm.farm_to_dict())
		if problem == "" and loaded.larder_state != partial:
			problem = "The docked crate and partial calibration must round-trip."
		loaded.free()
		return problem
	)


func test_the_deck_scene_refreshes_the_bulkhead_crate_and_beds() -> String:
	var held_state: Dictionary = GameState.larder_state
	var held_quests: Dictionary = GameState.quest_state
	GameState.quest_state = {}
	GameState.larder_state = {
		"stage": 0, "crate": "none", "crate_count": 0, "calibrated": [],
		"released_day": -1, "harvests_taken": 0,
	}
	var scene: PhobosDeep = (load(PhobosDeep.SCENE_PATH) as PackedScene).instantiate() as PhobosDeep
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	var problem: String = ""
	if not scene._larder_door.visible or not scene._larder_door_click.enabled:
		problem = "An early visit must show an interactive sealed bulkhead."
	scene.walker.position = PhobosDepth.cell_to_world(LarderWing.BULKHEAD + Vector2i.RIGHT)
	scene._larder_door_click.clicked.emit()
	if problem == "" and not scene._hint.text.contains(LarderWing.SEALED):
		problem = "The sealed bulkhead must explain itself when used."
	GameState.quest_state[QUEST_ID] = {}
	GameState.larder_state["crate"] = "sealed"
	GameState.larder_changed.emit()
	if problem == "" and (scene._larder_door.visible or scene._larder_crate_prop.visible):
		problem = "A sealed crate opens the bulkhead before the dock crate appears."
	var old_remote: Callable = FarmCommands.remote
	var old_guest: bool = FarmCommands.guest
	var requests: Array = []
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> String:
		requests.append([action, args])
		return ""
	scene.walker.position = PhobosDepth.cell_to_world(LarderWing.BULKHEAD)
	(scene._larder_controls["dock"] as Clickable).clicked.emit()
	scene.walker.position = PhobosDepth.cell_to_world(LarderWing.BEDS["gauge"])
	(scene._larder_controls["gauge"] as Clickable).clicked.emit()
	scene.walker.position = PhobosDepth.cell_to_world(LarderWing.RELEASE)
	(scene._larder_controls["release"] as Clickable).clicked.emit()
	FarmCommands.remote = old_remote
	FarmCommands.guest = old_guest
	if problem == "" and requests != [
		[&"larder_dock", []], [&"larder_wing_presence", [true]],
		[&"larder_calibrate", ["gauge"]], [&"larder_release", []],
	]:
		problem = "Guest clicks must ask the host to dock, report wing presence, calibrate and release: %s." % [requests]
	GameState.larder_state["crate"] = "at_dock"
	GameState.larder_state["calibrated"] = ["gauge"]
	GameState.larder_changed.emit()
	var gauge: MeshInstance3D = scene._larder_bed_lights["gauge"]
	var scale: MeshInstance3D = scene._larder_bed_lights["scale"]
	if problem == "" and (not scene._larder_crate_prop.visible or not gauge.visible or scale.visible):
		problem = "A sync update must show the docked crate and only calibrated bed lights."
	GameState.larder_state["crate"] = "consumed"
	GameState.larder_changed.emit()
	if problem == "" and (scene._larder_crate_prop.visible or scene._larder_door.visible):
		problem = "Release removes the crate and leaves the passage open."
	scene.free()
	GameState.larder_state = held_state
	GameState.quest_state = held_quests
	return problem


## Seals, docks and enters the wing as OTHER on deck 1; returns "" or what failed.
func _wing_setup(farm: GameStateScript, commands: Node) -> String:
	farm.lab_xp = farm.xp_for_level(56)
	_colony(farm)
	farm._set_place(OTHER, Shuttle.PHOBOS, 0)
	if commands.execute(HOST, &"larder_crate", []) != "" or commands.execute(OTHER, &"enter_phobos_deep", []) != "":
		return "Setup: seal the crate and go down to the deck."
	if commands.execute(OTHER, &"larder_dock", []) != "" or commands.execute(OTHER, &"larder_wing_presence", [true]) != "":
		return "Setup: dock and enter the wing."
	if int(farm._on_phobos_deck.get(OTHER, 0)) != PhobosDepth.DEPTH + 1:
		return "Setup: wing presence is 2."
	return ""


func test_wing_presence_clears_on_walking_out_leaving_the_deck_and_disconnect() -> String:
	return _with_farm(func(farm: GameStateScript, commands: Node) -> String:
		var problem: String = _wing_setup(farm, commands)
		if problem != "":
			return problem
		if commands.execute(OTHER, &"larder_wing_presence", [false]) != "" \
				or int(farm._on_phobos_deck.get(OTHER, 0)) != PhobosDepth.DEPTH:
			return "Walking out of the wing sets presence back to the deck (1)."
		if commands.execute(OTHER, &"larder_wing_presence", [true]) != "":
			return "Re-entering the wing works."
		farm.leave_phobos_deep(OTHER)
		if farm._on_phobos_deck.has(OTHER):
			return "Leaving the deck from inside the wing clears presence."
		if commands.execute(OTHER, &"enter_phobos_deep", []) != "" \
				or commands.execute(OTHER, &"larder_wing_presence", [true]) != "":
			return "Back on the deck the wing can be re-entered."
		farm.forget_place(OTHER)
		if farm._on_phobos_deck.has(OTHER):
			return "A disconnect from inside the wing clears presence."
		return ""
	)


func test_larder_wing_presence_rejects_extra_arguments() -> String:
	return _with_farm(func(farm: GameStateScript, commands: Node) -> String:
		var problem: String = _wing_setup(farm, commands)
		if problem != "":
			return problem
		if commands.execute(OTHER, &"larder_wing_presence", [false, HOST]) == "" \
				or commands.execute(OTHER, &"larder_wing_presence", [true, HOST]) == "" \
				or commands.execute(OTHER, &"larder_wing_presence", []) == "":
			return "larder_wing_presence must reject extra or missing arguments."
		if int(farm._on_phobos_deck.get(OTHER, 0)) != PhobosDepth.DEPTH + 1:
			return "A rejected presence command must change nothing."
		return ""
	)


func test_the_scale_bed_accepts_the_inertial_balance_and_names_how_to_get_a_scale() -> String:
	return _with_farm(func(farm: GameStateScript, commands: Node) -> String:
		var problem: String = _wing_setup(farm, commands)
		if problem != "":
			return problem
		var missing: String = str(commands.execute(OTHER, &"larder_calibrate", ["scale"]))
		if not missing.contains(LarderWing.SCALE_HINT) or farm.phone_log.back() != missing:
			return "A missing scale reference must say how to put a scale into service."
		var day: int = GameClock.get_day_index()
		farm.quest_state[GameState.BELT_WEIGH_QUEST] = {
			"accepted": day, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1,
		}
		var balance: DriftingSensor = farm.get_sensor(GameState.INERTIAL_BALANCE_ID)
		balance.last_cal_day = day
		balance.cal_due_day = day
		farm.owned_standards.get_or_add(balance.calibrated_by, day)
		if commands.execute(OTHER, &"larder_calibrate", ["scale"]) != "" or not "scale" in farm.larder_state["calibrated"]:
			return "A calibrated in-service inertial balance counts as the scale reference."
		return ""
	)
