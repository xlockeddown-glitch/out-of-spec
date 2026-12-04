extends "res://tests/coop_net.gd"
## Slice 62, Larder 1: the quest shell and the sync (docs/design/larder.md sections 3, 6, 7, 8 step 1).
## larder_state loads with defaults from an old save and is validated, the host-run larder_crate seals the
## colony only in tolerance and keeps its own count, guests get larder_state through FarmSync.SHOWN_BY,
## the `larder` quest's steps advance, and the Silk-Spinner has a climate band. Every node is freed.

const HOST: String = GameState.HOST_PLAYER_ID
const OTHER: String = "player_2"
const SPECIES: StringName = &"orbital_silk_spinner"
const QUEST_ID: String = "larder"
const BENCH_SCENE: PackedScene = preload("res://ui/cal_bench_ui.tscn")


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
	var result: String = body.call(farm, commands)
	CoopWalkers.out.clear()
	commands.free()
	farm.free()
	FarmCommands.guest = held_guest
	GameClock.elapsed_days = held
	return result


## Lab level 60: Odalys's quest is on the books.
func _open(farm: GameStateScript) -> void:
	farm.lab_xp = farm.xp_for_level(60)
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
		if farm.larder_state != { "stage": 0, "crate": "none", "crate_count": 0, "calibrated": [], "released_day": -1, "harvests_taken": 0 }:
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


func test_the_protocol_is_75() -> String:
	return "" if CoopSession.PROTOCOL == 75 else "PROTOCOL is %d, expected 75." % CoopSession.PROTOCOL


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
		return "The larder pays about one level at 60 (13840 lab XP) and some credits."
	for line: String in [str(quest["offer_line"]), str(quest["rewards"]["phone"])]:
		if QuestEngine.phone_line(line) == line:
			return "The phone line %s has no text." % line
	var row: Dictionary = DataManager.get_record(&"skills", &"larder", "lab_gates")
	if row.is_empty() or not bool(row.get("built", false)) or int(row.get("level", 0)) != 60:
		return "The larder gate row is built at level 60."
	return ""


func test_the_quest_steps_advance_with_the_colony_the_crate_and_the_trip() -> String:
	return _with_farm(func(farm: GameStateScript, commands: Node) -> String:
		var none: Array[String] = []
		farm.lab_xp = farm.xp_for_level(60)
		farm.update_quests()
		if not farm.quest_state.has(QUEST_ID):
			return "The larder must be offered at lab level 60."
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
		steps = farm.quest_state[QUEST_ID]["steps_done"]
		if not "fly" in steps or "dock" in steps or QuestEngine.is_done(farm, QUEST_ID):
			return "The trip is done; the dock needs the wing (slice 63), so the quest stays open: %s." % [steps]
		var xp: int = farm.lab_xp
		var credits: int = farm.credits
		farm.larder_state["crate"] = "at_dock"  # what slice 63's unload will do
		farm.update_quests(none, false)
		if not QuestEngine.is_done(farm, QUEST_ID):
			return "A crate at the dock completes the quest."
		if farm.lab_xp != xp + 13840 or farm.credits <= credits:
			return "Completion pays 13840 lab XP and credits: %d, %d." % [farm.lab_xp - xp, farm.credits - credits]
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
		if farm.enclosure_pause_reason("terracotta_knee") == "":
			return "Species with unset numbers still hold their molt."
		return ""
	)


## Lin's lines in the phone log. Quest steps post their own lines on the same change, so the last line
## need not be Lin's.
func _lin_lines(farm: GameStateScript) -> int:
	var n: int = 0
	for line: Variant in farm.phone_log:
		if str(line).begins_with("LIN:"):
			n += 1
	return n
