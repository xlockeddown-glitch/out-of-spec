extends RefCounted
## Milestone 5: the robots' COLLECT SPOOL card.

const JobsTest: GDScript = preload("res://tests/test_robot_jobs.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const ROBOT: String = "TR-1"
const GRIP: String = "robot_grip_torque@TR-1"
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const SENTINEL: String = "cobalt_sentinel"
const KNEE: String = "terracotta_knee"


## The robot job fixture with an exact robot at Robotics 2.
func _run(body: Callable) -> String:
	return JobsTest.new()._run(func(gs: GameStateScript) -> String:
		for id: String in gs.robot_sensor_ids(ROBOT):
			gs.get_sensor(id).error = 0.0
		(gs.player_skill_xp.get_or_add("player_1", {}) as Dictionary)["robotics"] = gs.xp_for_level(2)
		return body.call(gs))


func _molt(gs: GameStateScript) -> void:
	gs.molt_progress = 1.0
	gs.molt_stage = gs.MoltStage.MOLTED


## What 06:00 does for the robots' silk: yesterday's line, and a new round.
func _new_round(gs: GameStateScript) -> void:
	gs._post_robot_silk()


func test_gates() -> String:
	return _run(_check_gates)


func _check_gates(gs: GameStateScript) -> String:
	(gs.player_skill_xp.get_or_add("player_1", {}) as Dictionary)["robotics"] = gs.xp_for_level(2) - 1
	if gs.add_robot_collect_card(ROBOT) != "COLLECT SPOOL cards need Robotics level 2.":
		return "It needs Robotics 2: %s" % gs.add_robot_collect_card(ROBOT)
	(gs.player_skill_xp.get_or_add("player_1", {}) as Dictionary)["robotics"] = gs.xp_for_level(2)
	var record: Dictionary = gs.last_cal_records[GRIP]
	gs.last_cal_records.erase(GRIP)
	if not gs.add_robot_collect_card(ROBOT).contains("Grip Torque Sensor: not calibrated"):
		return "It needs a calibrated grip: %s" % gs.add_robot_collect_card(ROBOT)
	gs.last_cal_records[GRIP] = record
	gs.set_rover_uplink("rover_1", false)
	if gs.add_robot_collect_card(ROBOT) == "":
		return "No line of sight, no card."
	gs.set_rover_uplink("rover_1", true)
	if gs.add_robot_collect_card("TR-9") == "" or gs.add_robot_card(ROBOT, "spool") == "":
		return "An unknown robot, or the wrong job, takes no spool card."
	if gs.add_robot_collect_card(ROBOT) != "":
		return "It must take the card."
	if gs.robot_card_text(gs.robot_cards(ROBOT)[0]) != "COLLECT SPOOL from each tank once a day, from 06:00":
		return "The card must say its job."
	if gs.add_robot_card(ROBOT, "clock") != "" or gs.add_robot_collect_card(ROBOT) == "":
		return "Two slots, two cards."
	var data: Dictionary = gs.farm_to_dict()
	if gs.farm_dict_problem(data) != "":
		return "The card must save: %s" % gs.farm_dict_problem(data)
	data["robots"][ROBOT]["cards"][0]["trigger"] = "clock"
	return "" if gs.farm_dict_problem(data) != "" else "A spool card has no other trigger."


func test_collects() -> String:
	return _run(_check_collects)


func _check_collects(gs: GameStateScript) -> String:
	gs.add_robot_collect_card(ROBOT)
	var spools: int = gs.optical_silk_spools
	gs._run_robot_cards()
	if gs.optical_silk_spools != spools or gs.get_sensor(GRIP).error != 0.0:
		return "With no spool ready it does nothing."
	var xp: Array = [gs.skill_xp("robotics"), gs.skill_xp("husbandry")]
	_molt(gs)
	gs._run_robot_cards()
	if gs.optical_silk_spools != spools + 1 or gs.is_spool_ready() or gs.molt_progress != 0.0:
		return "It must collect the spool and start the next molt."
	if gs.get_sensor(GRIP).error == 0.0 or gs.get_sensor("robot_joint_encoder@TR-1").error == 0.0 \
			or gs.get_sensor("robot_tank_pressure@TR-1").error != 0.0:
		return "Only the grip and the encoder wear."
	if gs.skill_xp("robotics") != xp[0] + int(DataManager.get_record(&"skills", "robot_job", "xp_sources")["xp"]) or gs.skill_xp("husbandry") != xp[1]:
		return "A robot's work earns Robotics XP only."
	# The next one waits for the next morning's round.
	_molt(gs)
	gs._run_robot_cards()
	if gs.optical_silk_spools != spools + 1 or not gs.is_spool_ready():
		return "One spool a day from a tank."
	_new_round(gs)
	gs._run_robot_cards()
	return "" if gs.optical_silk_spools == spools + 2 else "The next morning it collects again."


## Each of the spools an overridden robot with a bad grip collects may be damaged;
## a good grip, and a player, damage none.
func test_bad_grip_damages() -> String:
	return _run(_check_damage)


func _check_damage(gs: GameStateScript) -> String:
	gs.add_robot_collect_card(ROBOT)
	var state: int = gs.rng.state
	_molt(gs)
	gs._run_robot_cards()
	if gs.damaged_spools() != 0 or gs.rng.state != state:
		return "A good grip damages nothing, and draws no luck."
	var grip: DriftingSensor = gs.get_sensor(GRIP)
	grip.error = grip.mpe * 1.1
	gs.set_interlock_override(ROBOT, true)
	for i: int in gs.SILK_SHELF:
		_new_round(gs)
		_molt(gs)
		gs._run_robot_cards()
	var damaged: int = gs.damaged_spools()
	if damaged == 0 or damaged == gs.SILK_SHELF or not gs.spool_count_text().contains("(%d DAMAGED)" % damaged):
		return "Some of them must be damaged: %d, %s" % [damaged, gs.spool_count_text()]
	_molt(gs)
	gs.collect_spool()
	return "" if gs.damaged_spools() == damaged else "A player never damages one."


func test_damaged_spool_use() -> String:
	return _run(_check_use)


func _check_use(gs: GameStateScript) -> String:
	# Old saves have no list of damaged spools: all are whole.
	gs.optical_silk_spools = 3
	gs._spool_species.assign([&"curlyhair", &"a", &"b"])
	gs._spool_damaged.assign([true])
	var data: Dictionary = gs.farm_to_dict()
	data.erase("_spool_damaged")
	data.erase("slotted_spool_damaged")
	if gs.farm_dict_problem(data) != "":
		return "An old save must load: %s" % gs.farm_dict_problem(data)
	gs.slotted_spool_damaged = true
	gs.farm_from_dict(data)
	if gs.damaged_spools() != 0 or gs.slotted_spool_damaged or gs.spool_count_text() != "3":
		return "Every spool of an old save is whole."
	data["_spool_damaged"] = gs._spool_damaged.duplicate()
	for i: int in 4:
		data["_spool_damaged"].append(true)
	if gs.farm_dict_problem(data) == "":
		return "More damaged entries than spools must be refused."
	gs._spool_damaged.assign([true])
	# The relay takes the oldest whole one, a robot the oldest damaged one.
	if gs._take_spool(false) != [&"a", false] or gs._take_spool(true) != [&"curlyhair", true] \
			or gs.optical_silk_spools != 1 or gs.damaged_spools() != 0 or gs._spool_species != [&"b"]:
		return "Wrong spools taken: %s %s" % [gs._spool_species, gs._spool_damaged]
	gs._spool_species.assign([&"curlyhair"])
	gs._spool_damaged.assign([true])
	if not gs.slot_spool_into_relay() or not is_equal_approx(gs.get_relay_lag_multiplier(), 0.7 * 0.95):
		return "A damaged spool cuts half as much: %s" % gs.get_relay_lag_multiplier()
	if gs.can_slot_spool():
		return "No spool to replace it."
	_molt(gs)
	gs.collect_spool("", true, true)
	if gs.can_slot_spool():
		return "A damaged spool doesn't replace one."
	_molt(gs)
	gs.collect_spool()
	if not gs.slot_spool_into_relay() or gs.slotted_spool_damaged or gs.can_slot_spool():
		return "A whole spool replaces a damaged one, and stays."
	return ""


func test_holds() -> String:
	return _run(_check_holds)


func _check_holds(gs: GameStateScript) -> String:
	gs.add_robot_collect_card(ROBOT)
	var grip: DriftingSensor = gs.get_sensor(GRIP)
	grip.error = grip.mpe * 1.1
	var spools: int = gs.optical_silk_spools
	_molt(gs)
	gs._run_robot_cards()
	if gs.optical_silk_spools != spools or not gs.is_spool_ready():
		return "A robot with a bad grip holds."
	gs.set_interlock_override(ROBOT, true)
	gs._run_robot_cards()
	return "" if gs.optical_silk_spools == spools + 1 else "With the interlock overridden it collects."


# --- Every tank -----------------------------------------------------------------

## A caught tarantula with a spool ready in its tank.
func _ready_tank(gs: GameStateScript, species: String) -> void:
	if not gs.is_caught(species):
		gs.catch_species(species)
	gs.enclosures[species]["molt_progress"] = 1.0
	gs.enclosures[species]["molt_stage"] = int(gs.MoltStage.MOLTED)


func _robot_xp() -> int:
	return int(DataManager.get_record(&"skills", "robot_job", "xp_sources")["xp"])


func test_empties_every_tank_one_a_job() -> String:
	return _run(_check_every_tank)


func _check_every_tank(gs: GameStateScript) -> String:
	gs.add_robot_collect_card(ROBOT)
	var order: Array[StringName] = [gs.dome_species_id]
	for species: StringName in gs.CATCHABLE:
		if species in gs.NO_DOME_TANK:
			continue
		_ready_tank(gs, String(species))
		order.append(species)
	_molt(gs)
	var state: int = gs.rng.state
	for i: int in order.size():
		var spools: int = gs.optical_silk_spools
		var xp: Array = [gs.skill_xp("robotics"), gs.skill_xp("husbandry")]
		var lab: int = gs.action_count("lab_spool")
		var error: float = gs.get_sensor(GRIP).error
		gs._run_robot_cards()
		if gs.optical_silk_spools != spools + 1 or gs._spool_species[-1] != order[i]:
			return "Job %d must bring in one spool, of the %s: got %s" % [i + 1, order[i], gs._spool_species]
		if gs.skill_xp("robotics") != xp[0] + _robot_xp() or gs.skill_xp("husbandry") != xp[1]:
			return "The %s's spool must give Robotics XP only." % order[i]
		if gs.action_count("lab_spool") != lab + (1 if i == 0 else 0):
			return "The first tank's spool gives the lab XP and the others' none: %s." % order[i]
		if gs.get_sensor(GRIP).error == error:
			return "The grip must wear for the %s's spool." % order[i]
	if gs.is_spool_ready() or gs.enclosures.keys().any(gs.is_enclosure_spool_ready):
		return "Every tank must start its next molt."
	if gs.damaged_spools() != 0 or gs.rng.state != state:
		return "A good grip damages nothing, and draws no luck."
	var stock: int = gs.optical_silk_spools
	var worn: float = gs.get_sensor(GRIP).error
	gs._run_robot_cards()
	return "" if gs.optical_silk_spools == stock and gs.get_sensor(GRIP).error == worn else "With no spool ready it does nothing."


func test_only_a_caught_spider_with_a_ready_spool() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.add_robot_collect_card(ROBOT)
		var card: Dictionary = gs.robot_cards(ROBOT)[0]
		if gs._card_is_due(ROBOT, card):
			return "Nothing is caught and nothing is ready."
		gs.catch_species(SENTINEL)
		gs.enclosures[SENTINEL]["molt_progress"] = 0.9
		if gs._card_is_due(ROBOT, card):
			return "A tank that is still molting has no spool."
		_ready_tank(gs, SENTINEL)
		return "" if gs._card_is_due(ROBOT, card) else "A caught spider's spool makes the card due.")


func test_bad_grip_damages_in_a_caught_spiders_tank() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.add_robot_collect_card(ROBOT)
		var grip: DriftingSensor = gs.get_sensor(GRIP)
		grip.error = grip.mpe * 1.1
		_ready_tank(gs, SENTINEL)
		var spools: int = gs.optical_silk_spools
		gs._run_robot_cards()
		if gs.optical_silk_spools != spools or not gs.is_enclosure_spool_ready(SENTINEL):
			return "A robot with a bad grip holds."
		gs.set_interlock_override(ROBOT, true)
		for i: int in gs.SILK_SHELF:
			_new_round(gs)
			_ready_tank(gs, SENTINEL)
			gs._run_robot_cards()
		var damaged: int = gs.damaged_spools()
		if gs.optical_silk_spools != spools + gs.SILK_SHELF or damaged == 0 or damaged == gs.SILK_SHELF:
			return "Some of the %d must be damaged: %d" % [gs.SILK_SHELF, damaged]
		_ready_tank(gs, SENTINEL)
		gs.collect_enclosure_spool(SENTINEL)
		return "" if gs.damaged_spools() == damaged else "A player never damages one.")


func test_a_tagged_grip_stops_the_card() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.add_robot_collect_card(ROBOT)
		_ready_tank(gs, SENTINEL)
		gs.tagged_instruments.append(GRIP)
		if not gs.is_tagged(GRIP):
			return "The test must tag the grip."
		gs._run_robot_cards()
		if not gs.is_enclosure_spool_ready(SENTINEL):
			return "A tagged grip collects nothing."
		gs.tagged_instruments.erase(GRIP)
		gs._run_robot_cards()
		return "" if not gs.is_enclosure_spool_ready(SENTINEL) else "It goes on once the tag is off.")


## A spool that was ready before the date is there to take, as for a player's click.
func test_a_spool_left_by_a_spider_on_a_date() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.add_robot_collect_card(ROBOT)
		_ready_tank(gs, SENTINEL)
		gs.pairing_state["stage"] = Pairing.COURTING
		gs.pairing_state["parents"] = [String(gs.dome_species_id), SENTINEL]
		var spools: int = gs.optical_silk_spools
		gs._run_robot_cards()
		if gs.optical_silk_spools != spools + 1:
			return "The spool in the empty tank can be taken."
		gs._tick_enclosures(gs.molt_days())
		_new_round(gs)
		gs._run_robot_cards()
		return "" if gs.optical_silk_spools == spools + 1 else "She spins nothing while she is away.")


func test_forgetting_the_programmer_keeps_the_farms_daily_round() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var who := "player_2"
		var here: Array[String] = [gs.HOST_PLAYER_ID]
		gs.guest_ids["old".sha256_text()] = who
		gs.next_player_number = 3
		if gs.add_robot_collect_card(ROBOT) != "":
			return "The robot needs a collect card."
		gs.robot_cards(ROBOT)[0].added_by = who
		_molt(gs)
		var before := gs.optical_silk_spools
		gs._run_robot_cards()
		if gs.optical_silk_spools != before + 1 or gs.skill_xp("robotics", who) == 0:
			return "One spool and the programmer's job XP must count."
		# A second tank collected before the farm kept the tally on the host.
		gs._count_quest_action(who, gs.ROBOT_SILK_COUNT + SENTINEL)
		gs._forget_a_guest(here)
		_molt(gs)
		gs._run_robot_cards()
		if gs.action_counts.has(who) or gs.optical_silk_spools != before + 1 or not gs.is_spool_ready():
			return "Forgetting the programmer let the robot collect again."
		if gs._robot_silk_today(SENTINEL) != 1:
			return "An older save's spool tally was lost."
		_new_round(gs)
		gs._run_robot_cards()
		return "" if gs.optical_silk_spools == before + 2 and gs._robot_silk_today(SENTINEL) == 0 else "Dawn must start a fresh round.")


func test_two_robots_take_one_each() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.add_robot_collect_card(ROBOT)
		(gs.player_skill_xp["player_1"] as Dictionary)["robotics"] = gs.xp_for_level(10)
		gs.optical_silk_spools += 5
		var problem: String = gs.build_robot("trellis")
		gs._finish_robot_builds(GameClock.get_day_index() + 1)
		for id: String in gs.robot_sensor_ids("TR-2"):
			gs.calibrate(id)
			gs.get_sensor(id).error = 0.0
		if problem == "":
			problem = gs.release_robot("TR-2")
		if problem == "":
			problem = gs.add_robot_collect_card("TR-2")
		if problem != "":
			return "The second robot must be at work: %s" % problem
		_molt(gs)
		_ready_tank(gs, SENTINEL)
		var spools: int = gs.optical_silk_spools
		gs._run_robot_cards()
		if gs.optical_silk_spools != spools + 2 or gs.is_spool_ready() or gs.is_enclosure_spool_ready(SENTINEL):
			return "Two robots must take a spool each."
		_molt(gs)
		_ready_tank(gs, SENTINEL)
		gs._run_robot_cards()
		if gs.optical_silk_spools != spools + 2:
			return "They share one round a day: the second robot must not start another."
		_new_round(gs)
		gs._run_robot_cards()
		return "" if gs.optical_silk_spools == spools + 4 else "The next morning they take one each again.")


## Orin's quest wants a spool the player takes from her, so robots leave the first to them.
func test_the_knees_quest_stays_the_players() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.add_robot_collect_card(ROBOT)
		_ready_tank(gs, KNEE)
		gs._run_robot_cards()
		if gs.is_enclosure_spool_ready(KNEE) or gs.action_count(gs.TERRACOTTA_COLLECT_COUNT) != 0:
			return "Before the quest a robot may empty her tank, and it counts for nothing."
		_new_round(gs)
		gs.quest_state[KNEE] = { "steps_done": ["take"], "done": -1 }
		_ready_tank(gs, KNEE)
		_ready_tank(gs, SENTINEL)
		gs._run_robot_cards()
		gs._run_robot_cards()
		if not gs.is_enclosure_spool_ready(KNEE) or gs.is_enclosure_spool_ready(SENTINEL):
			return "While the quest asks for her spool, robots take the others and leave hers."
		if not gs.collect_enclosure_spool(KNEE) or gs.action_count(gs.TERRACOTTA_COLLECT_COUNT) != 1:
			return "The player's own pickup must count."
		gs.quest_state[KNEE]["steps_done"].append("collect")
		_new_round(gs)
		_ready_tank(gs, KNEE)
		gs._run_robot_cards()
		return "" if not gs.is_enclosure_spool_ready(KNEE) and gs.action_count(gs.TERRACOTTA_COLLECT_COUNT) == 1 \
				else "After that step robots empty her tank too, uncounted.")


func test_one_line_each_morning() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.add_robot_collect_card(ROBOT)
		var lines: int = gs.phone_log.size()
		var robots_say: Callable = func(line: String) -> bool: return line.begins_with("ROBOT")
		_molt(gs)
		gs._run_robot_cards()
		_ready_tank(gs, SENTINEL)
		gs._run_robot_cards()
		if gs.phone_log.slice(lines).any(robots_say):
			return "No line for each spool: %s" % [gs.phone_log.slice(lines)]
		# The day's count is saved, so closing the game before the morning loses nothing.
		var data: Dictionary = gs.farm_to_dict()
		if gs.farm_dict_problem(data) != "":
			return "The farm must save: %s" % gs.farm_dict_problem(data)
		var loaded: GameStateScript = GameStateScript.new()
		loaded.build_registry()
		loaded.farm_from_dict(data)
		_ready_tank(loaded, SENTINEL)
		loaded._run_robot_cards()
		var waited: bool = loaded.is_enclosure_spool_ready(SENTINEL)
		loaded._post_robot_silk()
		var said: String = loaded.phone_log[-1]
		var count: int = loaded.phone_log.size()
		loaded._post_robot_silk()
		var again: bool = loaded.phone_log.size() != count
		_ready_tank(loaded, SENTINEL)
		var card_kept: bool = loaded.robot_cards(ROBOT) == gs.robot_cards(ROBOT)
		loaded._run_robot_cards()
		var works: bool = not loaded.is_enclosure_spool_ready(SENTINEL)
		loaded.free()
		if said != "ROBOT: 2 silk spools brought in yesterday: Curlyhair 1, Cobalt Sentinel 1.":
			return "The morning line: %s" % said
		if not waited:
			return "Loading the farm must not start a second round the same day."
		if again:
			return "The line is said once, and the next day starts from nothing."
		return "" if card_kept and works else "The card must load as it was, and work.")


func test_the_line_names_a_few_tanks() -> String:
	var one: Dictionary[String, int] = { SENTINEL: 1 }
	if GameStateScript.robot_silk_text(one) != "ROBOT: 1 silk spool brought in yesterday: Cobalt Sentinel 1.":
		return GameStateScript.robot_silk_text(one)
	var all: Dictionary[String, int] = {}
	for species: StringName in GameStateScript.CATCHABLE:
		all[String(species)] = 2
	var text: String = GameStateScript.robot_silk_text(all)
	var rest: int = (all.size() - GameStateScript.ROBOT_SILK_NAMES) * 2
	return "" if text.contains(", other tanks %d." % rest) and text.contains("%d silk spools" % (all.size() * 2)) else text


## The new morning and the sitter: the robots' line comes at dawn, for the day before, and
## a tank emptied by one is not emptied again by the other.
func test_the_sitter_and_the_robot_on_one_day() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.add_robot_collect_card(ROBOT)
		_ready_tank(gs, SENTINEL)
		gs._run_robot_cards()
		_molt(gs)
		_ready_tank(gs, SENTINEL)
		var day: int = GameClock.get_day_index() + 1
		gs.lab_sitter = LabSitter.new_booking(day, 1)
		var spools: int = gs.optical_silk_spools
		GameClock.elapsed_days += 1.0
		gs._on_day_started(day)
		var said: Array = gs.phone_log.filter(func(line: String) -> bool: return line.contains("brought in yesterday"))
		if said != ["ROBOT: 1 silk spool brought in yesterday: Cobalt Sentinel 1."]:
			return "One line at dawn, for yesterday alone: %s" % [said]
		_molt(gs)
		gs._run_robot_cards()
		if gs.optical_silk_spools != spools + 2 or int(gs.lab_sitter["spools"]) != 1:
			return "At dawn the robot takes one and the sitter the other: %d, %s" % [gs.optical_silk_spools - spools, gs.lab_sitter]
		return "" if gs.action_count(gs.ROBOT_SILK_COUNT + "curlyhair") == 1 else "The dawn's spool is the new day's.")


## One spider's shelf at `count` whole spools and `bad` damaged ones.
func _stock(gs: GameStateScript, species: String, count: int, bad: int = 0) -> void:
	gs._spool_species.clear()
	gs._spool_damaged.clear()
	gs.optical_silk_spools = 0
	for i: int in count + bad:
		gs._add_spool(StringName(species), i >= count)


## Robots stop at a full shelf, one spider at a time: the spool waits in its tank, unspoiled, for a
## player's own hands or until one is used.
func test_robots_stop_at_a_full_shelf() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.add_robot_collect_card(ROBOT)
		_stock(gs, SENTINEL, gs.SILK_SHELF - 1, 5)
		_ready_tank(gs, SENTINEL)
		gs._run_robot_cards()
		if gs.whole_spools_of(SENTINEL) != gs.SILK_SHELF:
			return "Damaged spools don't fill the shelf, so the robot brings the last one in."
		_new_round(gs)
		_ready_tank(gs, SENTINEL)
		_molt(gs)
		var xp: int = gs.skill_xp("robotics")
		var error: float = gs.get_sensor(GRIP).error
		gs._run_robot_cards()
		if gs.is_spool_ready() or gs.whole_spools_of("curlyhair") != 1:
			return "The other spiders' tanks go on as before."
		xp = gs.skill_xp("robotics")
		error = gs.get_sensor(GRIP).error
		for day: int in 3:
			_new_round(gs)
			gs._run_robot_cards()
		if not gs.is_enclosure_spool_ready(SENTINEL) or gs.whole_spools_of(SENTINEL) != gs.SILK_SHELF:
			return "At a full shelf the spool must wait in the tank."
		if gs.skill_xp("robotics") != xp or gs.get_sensor(GRIP).error != error:
			return "A spool left alone is no job: no XP, no wear."
		if not gs.collect_enclosure_spool(SENTINEL) or gs.whole_spools_of(SENTINEL) != gs.SILK_SHELF + 1:
			return "A player can always collect it."
		_stock(gs, SENTINEL, gs.SILK_SHELF - 1)
		_ready_tank(gs, SENTINEL)
		gs._run_robot_cards()
		return "" if not gs.is_enclosure_spool_ready(SENTINEL) else "Once one is used the robot collects again.")


func test_the_first_tank_has_a_shelf_too() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.add_robot_collect_card(ROBOT)
		_stock(gs, "curlyhair", gs.SILK_SHELF)
		_molt(gs)
		gs._run_robot_cards()
		if not gs.is_spool_ready():
			return "The first tank's spool must wait at a full shelf."
		if not gs.collect_spool() or gs.whole_spools_of("curlyhair") != gs.SILK_SHELF + 1:
			return "A player can always collect it."
		_stock(gs, "curlyhair", gs.SILK_SHELF - 1)
		_molt(gs)
		gs._run_robot_cards()
		return "" if not gs.is_spool_ready() else "Below the shelf the robot collects.")


## The tank says why the spool is still there, and only where a robot would have fetched it.
func test_the_tank_says_the_shelf_is_full() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var full: String = "The silk shelf is full, so robots leave this spool"
		_stock(gs, SENTINEL, gs.SILK_SHELF)
		_ready_tank(gs, SENTINEL)
		if gs.enclosure_text(SENTINEL).contains(full):
			return "With no COLLECT card nothing is said."
		gs.add_robot_collect_card(ROBOT)
		if not gs.enclosure_text(SENTINEL).contains(full):
			return "The tank must say why: %s" % gs.enclosure_text(SENTINEL)
		_molt(gs)
		if gs.silk_shelf_line("main") != "":
			return "The first tank's shelf is not full."
		_stock(gs, "curlyhair", gs.SILK_SHELF)
		if gs.silk_shelf_line("main") != "\n" + full or gs.enclosure_text(SENTINEL).contains(full):
			return "Each spider has her own shelf."
		gs.collect_spool()
		return "" if gs.silk_shelf_line("main") == "" else "With no spool ready nothing is said.")


## The phone says it in the morning's own line, the day the shelf fills, and not again.
func test_the_morning_line_says_a_shelf_filled() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.add_robot_collect_card(ROBOT)
		_stock(gs, SENTINEL, gs.SILK_SHELF - 1)
		_ready_tank(gs, SENTINEL)
		gs._run_robot_cards()
		_new_round(gs)
		if gs.phone_log[-1] != "ROBOT: 1 silk spool brought in yesterday: Cobalt Sentinel 1. The silk shelf is full: Cobalt Sentinel.":
			return "The morning line: %s" % gs.phone_log[-1]
		var lines: int = gs.phone_log.size()
		for day: int in 3:
			_ready_tank(gs, SENTINEL)
			gs._run_robot_cards()
			_new_round(gs)
		if gs.phone_log.size() != lines:
			return "It is said once: %s" % [gs.phone_log.slice(lines)]
		var many: Array[String] = []
		many.assign(gs.CATCHABLE.map(func(id: StringName) -> String: return String(id)))
		var text: String = GameStateScript.silk_full_text(many)
		return "" if text.ends_with(", %d more." % (many.size() - gs.ROBOT_SILK_NAMES)) else text)


## The shelf holds more than anything on the farm asks for at once.
func test_the_shelf_is_above_every_need() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var crafts: int = 0
		for recipe: Dictionary in DataManager.get_records(&"fab_recipes", "recipes"):
			crafts += int(recipe["inputs"].get("optical_silk_spools", 0))
		return "" if crafts > 0 and gs.SILK_SHELF > crafts and gs.SILK_SHELF > gs.LARDER_COLONY_SIZE \
				else "The shelf is %d; all crafts take %d." % [gs.SILK_SHELF, crafts])


## A friend's request can't say that a robot collected, or that the spool is damaged.
func test_a_guest_cannot_pass_for_a_robot() -> String:
	var commands: Node = CommandsScript.new()
	commands.state = GameStateScript.new()
	commands.state.build_registry()
	var plain: String = commands.problem(&"collect_enclosure_spool", [SENTINEL])
	var posing: String = commands.problem(&"collect_enclosure_spool", [SENTINEL, "player_2", true, true])
	commands.state.free()
	commands.free()
	return "" if plain == "" and posing != "" else "Got '%s' and '%s'" % [plain, posing]
