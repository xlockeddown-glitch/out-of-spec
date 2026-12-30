extends RefCounted
## Slice 328A workshop commands, crawlspace deposits and save compatibility.

const FarmScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const Miner: GDScript = preload("res://tests/helpers/miner.gd")
const ME: String = "player_1"
const WORKSHOP_FIELDS: Array[String] = ["parts", "tools", "gear_condition", "rover_condition", "rover_repairs", "rover_grades", "upgrades_done"]
## Slice 380: ME's own rover, whose condition these tests read (each rover has its own).
const HOST_ROVER: String = "rover_1"


func _farm() -> FarmScript:
	var farm: FarmScript = FarmScript.new()
	farm.build_registry()
	farm.set_world_seed(328)
	farm.local_player_id = ME
	return farm


func _level(farm: FarmScript, skill: String, level: int) -> void:
	farm.add_skill_xp(ME, skill, farm.xp_for_level(level) - farm.skill_xp(skill, ME))


func _xp(source_id: String) -> int:
	return int(DataManager.get_record(&"skills", source_id, "xp_sources").xp)


func test_crafting_checks_inputs_and_level_then_grants_the_recipe_output() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	if farm.fab_craft("service_bracket", ME) == "" or not farm.parts.is_empty():
		problems.append("A bracket was built without stone.")
	farm.stone = 5
	farm.crystal_ore = 1
	if farm.fab_craft("stone_pickaxe", ME) == "" or farm.stone != 5 or farm.crystal_ore != 1 or not farm.tools.is_empty():
		problems.append("A locked recipe changed stock.")
	if farm.fab_craft("service_bracket", ME) != "" or farm.stone != 3 or farm.parts.get("service_bracket") != 1:
		problems.append("A bracket should cost two stone and add one part.")
	if farm.skill_xp("fabrication", ME) != _xp("craft_service_bracket"):
		problems.append("Fabrication XP should be granted only for the successful craft.")
	_level(farm, "fabrication", 6)
	if farm.fab_craft("stone_pickaxe", ME) != "" or farm.stone != 0 or farm.crystal_ore != 0 or farm.tools.get("stone_pickaxe") != 1:
		problems.append("A stone pickaxe should consume its stone and ore and add one tool.")
	farm.free()
	return "\n".join(problems)


func test_mechanics_restores_condition_and_charges_for_each_service_once() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	farm.rover_condition[HOST_ROVER] = 65.0
	farm.credits = 100
	if farm.mech_repair("rover", "", ME) == "" or farm.credits != 100 or farm.rover_condition[HOST_ROVER] != 65.0:
		problems.append("Repair without parts changed the farm.")
	farm.parts["service_bracket"] = 3
	if farm.mech_repair("rover", "", ME) != "" or farm.credits != 92 or farm.parts["service_bracket"] != 2 or farm.rover_condition[HOST_ROVER] != 100.0:
		problems.append("Repair should restore the rover and charge one bracket and eight credits.")
	if farm.skill_xp("mechanics", ME) != _xp("repair_rover"):
		problems.append("The successful repair should grant its Mechanics XP.")
	if farm.mech_repair("rover", "", ME) == "" or farm.credits != 92 or farm.parts["service_bracket"] != 2:
		problems.append("Repairing equipment in full condition should leave resources alone.")
	if farm.mech_upgrade("rover", "rover_tires", ME) == "" or not farm.upgrades_done.is_empty():
		problems.append("The upgrade's level gate was ignored.")
	_level(farm, "mechanics", 16)
	var before_xp := farm.skill_xp("mechanics", ME)
	if farm.mech_upgrade("rover", "rover_tires", ME) != "" or not farm.upgrades_done.get("rover_tires", false):
		problems.append("The unlocked upgrade should be installed.")
	if farm.mech_upgrade("rover", "rover_tires", ME) == "" or farm.credits != 78 or farm.parts["service_bracket"] != 1:
		problems.append("The upgrade should charge one bracket and fourteen credits exactly once.")
	if farm.skill_xp("mechanics", ME) != before_xp + _xp("rover_tires"):
		problems.append("An upgrade awards XP once.")
	farm.free()
	return "\n".join(problems)


func test_deposits_deplete_respawn_and_gate_higher_tiers() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	var previous_day: float = GameClock.elapsed_days
	GameClock.elapsed_days = 12.0
	farm.stone = 0
	farm.crystal_ore = 0
	var area := WalkArea.get_area(MineCrawl.ID)
	var seam := area.node_in("stone_seam")
	if Miner.mine(farm, area.id, seam.id, ME) != "" or farm.stone != int(seam.count):
		problems.append("The starting seam should yield stone.")
	GameClock.elapsed_days += float(seam.respawn_days) - 0.1
	if Miner.mine(farm, area.id, seam.id, ME) == "" or farm.skill_xp("hand_mining", ME) != _xp(seam.source):
		problems.append("The seam should remain depleted until its respawn day.")
	GameClock.elapsed_days = 12.0 + float(seam.respawn_days)
	if Miner.mine(farm, area.id, seam.id, ME) != "" or farm.stone != 2 * int(seam.count):
		problems.append("The seam should yield again on its respawn day.")
	var quartz := area.node_in("quartz_seam")
	farm.tools["stone_pickaxe"] = 1
	if Miner.mine(farm, area.id, quartz.id, ME) == "" or farm.crystal_ore != 0:
		problems.append("A pickaxe alone should not bypass the mining level gate.")
	farm.tools.clear()
	_level(farm, "hand_mining", int(quartz.min_level))
	if Miner.mine(farm, area.id, quartz.id, ME) == "" or farm.crystal_ore != 0:
		problems.append("Meeting the mining level should not bypass the pickaxe requirement.")
	farm.tools["stone_pickaxe"] = 1
	if Miner.mine(farm, area.id, quartz.id, ME) != "" or farm.crystal_ore != int(quartz.count):
		problems.append("The quartz seam should yield ore with the required level and pickaxe.")
	GameClock.elapsed_days = previous_day
	farm.free()
	return "\n".join(problems)


func test_each_training_band_has_distinct_playable_sources() -> String:
	var problems: Array[String] = []
	var activities := {
		"fabrication": DataManager.get_records(&"fab_recipes", "recipes"),
		"mechanics": DataManager.get_records(&"upgrades", "repairs") + DataManager.get_records(&"upgrades", "upgrades"),
		"hand_mining": [],
	}
	# The first three still have to work from the start. The others reward opening the way.
	var routes: Dictionary = {
		MineCrawl.ID: {}, LavaCrawl.ID: {}, IceCrawl.ID: {}, OlympusCrawl.ID: {},
		VallesCrawl.ID: {"solved": ["winch", "ladder"]},
		AquiferCrawl.ID: {"levers": ["sluice_lever"], "solved": ["drain", "locker"]},
		SingingCave.ID: {}, LowerGallery.ID: {}, DeepLockers.ID: {},
		PolarCrawl.ID: {"solved": ["d_frost"], "breakers": ["generator"]},
	}
	for area_id: String in routes:
		var area: WalkArea = WalkArea.get_area(area_id)
		var reachable: Dictionary = WalkAreaState.new(area, routes[area_id]).reachable(area.spawn_cell)
		if area.nodes.is_empty():
			problems.append("%s needs a deposit." % area_id)
		for deposit: Dictionary in area.nodes:
			if not reachable.has(deposit.cell):
				problems.append("%s is unreachable in %s." % [deposit.id, area_id])
			activities.hand_mining.append(deposit)
	# Slice 930: drip marbles pay a little Hand Mining at any level.
	for rarity: String in ["common", "uncommon", "rare", "legendary"]:
		activities.hand_mining.append({"source": "marble_" + rarity, "min_level": 1})
	for skill: String in activities:
		var active_levels: Dictionary = {}
		for activity: Dictionary in activities[skill]:
			active_levels[activity.source] = int(activity.min_level)
		var rows: Array = DataManager.get_record(&"skills", skill, "skills").training
		var gaps := GameState.training_gaps(skill)
		if not gaps.is_empty():
			problems.append("%s has training gaps %s." % [skill, gaps])
		var used: Dictionary = {}
		var last: int = -4
		for row: Dictionary in rows:
			var level := int(row.min_level)
			if used.has(row.source) or active_levels.get(row.source) != level or int(row.xp) != _xp(row.source):
				problems.append("%s has a reused or mismatched training activity %s." % [skill, row.source])
			if level - last > 5:
				problems.append("%s goes more than five levels between activities at level %d." % [skill, level])
			used[row.source] = true
			last = level
		for first: int in range(1, 100, 10):
			var count: int = 0
			for row: Dictionary in rows:
				if int(row.min_level) >= first and int(row.min_level) < first + 10:
					count += 1
			if count < 2:
				problems.append("%s needs two new activities in the band starting at %d." % [skill, first])
	return "\n".join(problems)


func test_workshop_state_round_trips_and_old_saves_take_defaults() -> String:
	var farm := _farm()
	var loaded := _farm()
	var problems: Array[String] = []
	var previous_day: float = GameClock.elapsed_days
	GameClock.elapsed_days = 12.0
	farm.credits = 100
	farm.stone = 20
	farm.crystal_ore = 5
	_level(farm, "fabrication", 11)
	_level(farm, "mechanics", 16)
	for recipe: String in ["service_bracket", "service_bracket", "stone_pickaxe", "decor_basalt_bookend"]:
		var refusal := farm.fab_craft(recipe, ME)
		if refusal != "":
			problems.append("Round trip setup could not craft %s. %s" % [recipe, refusal])
	if farm.mech_upgrade("rover", "rover_tires", ME) != "" or Miner.mine(farm, MineCrawl.ID, "stone_seam", ME) != "":
		problems.append("Round trip setup could not install the upgrade or mine the seam.")
	farm.rover_condition[HOST_ROVER] = 64.5
	var old: Dictionary = farm.farm_to_dict()
	var bytes := SaveGame.to_bytes({"clock": {"elapsed_days": GameClock.elapsed_days}, "farm": old})
	var read := SaveGame.from_bytes(bytes, "workshop test")
	if read.has("problem"):
		problems.append(str(read.problem))
	else:
		var load_problem := loaded.farm_from_dict(read.data.farm)
		if load_problem != "":
			problems.append(load_problem)
		for field: String in WORKSHOP_FIELDS + ["decor_found"]:
			if farm.get(field) != loaded.get(field):
				problems.append("%s did not round trip." % field)
		if loaded.decor_found.get("decor_basalt_bookend") != 1:
			problems.append("The fabricated bookend should be in the saved decor store.")
		if loaded.walk_area_state(MineCrawl.ID).node_taken_days.get("stone_seam") != 12:
			problems.append("The mining depletion day did not round trip.")
	for field: String in WORKSHOP_FIELDS + ["decor_found"]:
		old.erase(field)
	(old.walk_areas.get(MineCrawl.ID, {}) as Dictionary).erase("node_taken_days")
	if loaded.farm_from_dict(old) != "":
		problems.append("An older save should load without workshop keys.")
	if not loaded.parts.is_empty() or not loaded.tools.is_empty() or not loaded.upgrades_done.is_empty() or not loaded.decor_found.is_empty():
		problems.append("An older save should get empty workshop stock, installed upgrades and decor.")
	if loaded.gear_condition != MechRules.DEFAULT_CONDITION or not loaded.walk_area_state(MineCrawl.ID).node_taken_days.is_empty():
		problems.append("An older save should get full condition and untouched mining seams.")
	GameClock.elapsed_days = previous_day
	loaded.free()
	farm.free()
	return "\n".join(problems)


func test_mining_farm_command_requires_the_player_to_be_in_the_area() -> String:
	var refusal: Variant = FarmCommands.execute("absent_workshop_test_player", &"walk_mine_node", [MineCrawl.ID, "stone_seam"])
	return "" if refusal == "You are outside that area." else "Host accepted mining outside the area: %s" % str(refusal)


func test_dome_bench_opens_and_craft_command_requires_the_dome() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var stage := Node3D.new()
	var ui_layer := CanvasLayer.new()
	tree.root.add_child(stage)
	stage.add_child(ui_layer)
	FabBenchUI.place_bench(stage, ui_layer)
	var click := stage.get_node("FabricationBench") as Clickable
	var ui := ui_layer.get_child(0) as FabBenchUI
	click.clicked.emit()
	var problem: String = "" if ui.visible else "The fabrication bench click should open its modal."
	stage.free()

	var farm := _farm()
	farm.local_player_id = "workshop_bench_test"
	farm.stone = 2
	var previous_state: Node = FarmCommands.state
	FarmCommands.state = farm
	var refused: Variant = FarmCommands.execute(farm.local_player_id, &"fab_craft", ["service_bracket"])
	farm.player_places[farm.local_player_id] = [ZonePresence.DOME, 0]
	var crafted: Variant = FarmCommands.execute(farm.local_player_id, &"fab_craft", ["service_bracket"])
	FarmCommands.state = previous_state
	if refused != "Use the fabrication bench in the dome." or crafted != "" or farm.parts.get("service_bracket") != 1:
		problem += " The host should allow crafting only after entering the dome."
	farm.free()
	return problem.strip_edges()


func test_driving_wear_adds_up_between_workshop_updates() -> String:
	var farm := _farm()
	var signals: Array[int] = [0]
	farm.workshop_changed.connect(func() -> void: signals[0] += 1)
	for step: int in 8000:
		MechRules.wear(farm, "rover", 0.125 * MechRules.ROVER_WEAR_PER_M, HOST_ROVER)
	var left: float = MechRules.condition(farm, "rover", HOST_ROVER)
	farm.free()
	return "" if is_equal_approx(left, 99.0) and signals[0] in [1, 2] else "A kilometer left %s with %d updates." % [left, signals[0]]


func test_wear_lowers_condition_until_zero_and_a_guest_is_spared() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	var signals: Array[int] = [0]
	farm.workshop_changed.connect(func() -> void: signals[0] += 1)
	var dug := farm.dig(Vector3i(20, 0, 20))
	if dug != "" or not is_equal_approx(float(farm.rover_condition[HOST_ROVER]), MechRules.FULL - MechRules.DIG_WEAR):
		problems.append("Digging should wear the rover by %s, got %s (%s)." % [MechRules.DIG_WEAR, farm.rover_condition[HOST_ROVER], dug])
	elif signals[0] != 1:
		problems.append("A whole percent of dig wear should emit workshop_changed once, got %d." % signals[0])
	farm.rover_condition[HOST_ROVER] = 50.4
	var before_signal := signals[0]
	farm.add_rover_usage(100.0)
	if not is_equal_approx(float(farm.rover_condition[HOST_ROVER]), 50.3) or signals[0] != before_signal:
		problems.append("A tenth of a percent of driving should wear without a new signal: %s signals %d." % [farm.rover_condition[HOST_ROVER], signals[0] - before_signal])
	farm.rover_condition[HOST_ROVER] = 50.4
	before_signal = signals[0]
	farm.add_rover_usage(1000.0)
	if not is_equal_approx(float(farm.rover_condition[HOST_ROVER]), 49.4) or signals[0] != before_signal + 1:
		problems.append("A percent of driving should wear and emit: %s signals %d." % [farm.rover_condition[HOST_ROVER], signals[0] - before_signal])
	farm.rover_condition[HOST_ROVER] = 30.4
	before_signal = signals[0]
	MechRules.wear(farm, "rover", 0.8, HOST_ROVER)
	if not is_equal_approx(float(farm.rover_condition[HOST_ROVER]), 29.6) or signals[0] != before_signal + 1:
		problems.append("Wear from 30.4 to 29.6 should emit workshop_changed: %s signals %d." % [farm.rover_condition[HOST_ROVER], signals[0] - before_signal])
	farm.gear_condition["robot"] = MechRules.FULL
	before_signal = signals[0]
	farm._wear_robot("no-robot", "calibrate")
	if not is_equal_approx(float(farm.gear_condition["robot"]), MechRules.FULL - MechRules.ROBOT_WEAR_PER_JOB) or signals[0] != before_signal + 1:
		problems.append("A robot job should wear the robot: %s." % farm.gear_condition["robot"])
	var previous_day: float = GameClock.elapsed_days
	GameClock.elapsed_days = 4.0
	farm.gear_condition["suit"] = MechRules.FULL
	before_signal = signals[0]
	if Miner.mine(farm, MineCrawl.ID, "stone_seam", ME) != "" or not is_equal_approx(float(farm.gear_condition["suit"]), MechRules.FULL - MechRules.SUIT_WEAR_PER_NODE):
		problems.append("Mining should wear the suit: %s." % farm.gear_condition["suit"])
	elif signals[0] < before_signal + 1:
		problems.append("Mining wear should emit workshop_changed.")
	farm.upgrades_done["rover_tires"] = true
	farm.rover_condition[HOST_ROVER] = 80.0
	dug = farm.dig(Vector3i(21, 0, 20))
	if dug != "" or not is_equal_approx(float(farm.rover_condition[HOST_ROVER]), 80.0 - MechRules.DIG_WEAR * 0.9):
		problems.append("Reinforced tires should wear at 0.9: %s (%s)." % [farm.rover_condition[HOST_ROVER], dug])
	farm.upgrades_done.clear()
	farm.rover_condition[HOST_ROVER] = 0.1
	farm.dig(Vector3i(22, 0, 20))
	if float(farm.rover_condition[HOST_ROVER]) != 0.0:
		problems.append("Wear should clamp at 0, got %s." % farm.rover_condition[HOST_ROVER])
	farm.dig(Vector3i(23, 0, 20))
	if float(farm.rover_condition[HOST_ROVER]) != 0.0:
		problems.append("A rover already at 0 should stay there.")
	var was_guest: bool = FarmCommands.guest
	FarmCommands.guest = true
	var held_rover: float = float(farm.rover_condition[HOST_ROVER])
	var held_suit: float = float(farm.gear_condition["suit"])
	var held_robot: float = float(farm.gear_condition["robot"])
	before_signal = signals[0]
	farm.dig(Vector3i(24, 0, 20))
	farm.add_rover_usage(5000.0)
	farm._wear_robot("no-robot", "calibrate")
	Miner.mine(farm, MineCrawl.ID, "ironstone_vein", ME)
	MechRules.wear(farm, "rover", 10.0, HOST_ROVER)
	FarmCommands.guest = was_guest
	GameClock.elapsed_days = previous_day
	if not is_equal_approx(float(farm.rover_condition[HOST_ROVER]), held_rover) or not is_equal_approx(float(farm.gear_condition["suit"]), held_suit) or not is_equal_approx(float(farm.gear_condition["robot"]), held_robot) or signals[0] != before_signal:
		problems.append("A guest must not wear equipment or emit workshop_changed.")
	farm.free()
	return "\n".join(problems)


func test_repair_refuses_equipment_already_in_good_shape() -> String:
	var farm := _farm()
	farm.parts["service_bracket"] = 3
	farm.credits = 100
	farm.rover_condition[HOST_ROVER] = MechRules.GOOD_AT
	var refusal := farm.mech_repair("rover", "", ME)
	var problems: Array[String] = []
	if refusal != "Already in good shape." or farm.credits != 100 or float(farm.rover_condition[HOST_ROVER]) != MechRules.GOOD_AT:
		problems.append("Condition 95 should be refused, got '%s'." % refusal)
	farm.rover_condition[HOST_ROVER] = MechRules.GOOD_AT - 0.1
	if farm.mech_repair("rover", "", ME) != "" or float(farm.rover_condition[HOST_ROVER]) != MechRules.FULL:
		problems.append("Condition just under 95 should still be repaired.")
	farm.free()
	return "\n".join(problems)


func test_robot_repair_is_refused_below_mechanics_11() -> String:
	var farm := _farm()
	_level(farm, "mechanics", 10)
	farm.parts["service_bracket"] = 3
	farm.credits = 100
	farm.gear_condition["robot"] = 40.0
	var refusal := farm.mech_repair("robot", "", ME)
	var problem := ""
	if refusal == "" or float(farm.gear_condition["robot"]) != 40.0 or farm.credits != 100:
		problem = "Mechanics 10 repaired the robot ('%s')." % refusal
	elif refusal != "No service available at your Mechanics level.":
		problem = "Unexpected robot refusal '%s'." % refusal
	farm.free()
	return problem


func test_mech_upgrade_refuses_a_target_mismatch() -> String:
	var farm := _farm()
	_level(farm, "mechanics", 16)
	farm.parts["service_bracket"] = 3
	farm.credits = 100
	var refusal := farm.mech_upgrade("suit", "rover_tires", ME)
	var problem := ""
	if refusal != "Unknown upgrade for this equipment." or not farm.upgrades_done.is_empty() or farm.credits != 100:
		problem = "A rover upgrade was accepted for the suit: '%s'." % refusal
	farm.free()
	return problem


func test_a_guest_cannot_craft_repair_or_upgrade() -> String:
	var farm := _farm()
	farm.stone = 5
	farm.parts["service_bracket"] = 3
	farm.credits = 100
	farm.rover_condition[HOST_ROVER] = 40.0
	var was_guest: bool = FarmCommands.guest
	FarmCommands.guest = true
	var problems: Array[String] = []
	if farm.fab_craft("service_bracket", ME) != "Only the host can fabricate." or farm.stone != 5:
		problems.append("A guest fabricated.")
	if farm.mech_repair("rover", "", ME) != "Only the host can repair equipment." or float(farm.rover_condition[HOST_ROVER]) != 40.0:
		problems.append("A guest repaired.")
	if farm.mech_upgrade("rover", "rover_tires", ME) != "Only the host can upgrade equipment." or not farm.upgrades_done.is_empty():
		problems.append("A guest upgraded.")
	FarmCommands.guest = was_guest
	farm.free()
	return "\n".join(problems)


func test_mining_command_checks_area_and_reach() -> String:
	var farm := _farm()
	var area := WalkArea.get_area(MineCrawl.ID)
	var seam := area.node_in("stone_seam")
	var previous_state: Node = FarmCommands.state
	var had: bool = CoopWalkers.in_area.has(ME)
	var old_pose: Variant = CoopWalkers.in_area.get(ME)
	var was_out: bool = CoopWalkers.is_out(ME)
	var old_out: Variant = CoopWalkers.out.get(ME)
	if was_out:
		CoopWalkers.out.erase(ME)
	FarmCommands.state = farm
	var absent: Variant = FarmCommands.execute(ME, &"walk_mine_node", [area.id, seam.id])
	var hatch := area.cell_to_world(area.hatch_cell)
	CoopWalkers.in_area[ME] = {"area": area.id, "pose": [hatch.x, hatch.y, hatch.z, 0.0, 0.0]}
	var far: Variant = FarmCommands.execute(ME, &"walk_mine_node", [area.id, seam.id])
	var at := area.cell_to_world(seam.cell)
	CoopWalkers.in_area[ME] = {"area": area.id, "pose": [at.x, at.y, at.z, 0.0, 0.0]}
	var plain: Variant = FarmCommands.execute(ME, &"walk_mine_node", [area.id, seam.id])
	var mined: String = Miner.mine(farm, area.id, seam.id, ME)
	if had:
		CoopWalkers.in_area[ME] = old_pose
	else:
		CoopWalkers.in_area.erase(ME)
	if was_out:
		CoopWalkers.out[ME] = old_out
	FarmCommands.state = previous_state
	var problem := ""
	if absent != "You are outside that area.":
		problem = "Absent mining returned '%s'." % str(absent)
	elif far != "Too far.":
		problem = "Far mining returned '%s'." % str(far)
	elif plain != "Start a swing to mine this deposit." or mined != "" or farm.stone != int(seam.count):
		problem = "Mining in reach returned '%s' with stone %s." % [str(mined), farm.stone]
	farm.free()
	return problem


func test_silk_and_ice_are_recipe_inputs_and_unknown_ids_are_refused() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	var listed: int = (DataManager.get_raw(&"fab_recipes")["recipes"] as Array).size()
	if DataManager.get_records(&"fab_recipes", "recipes").size() != listed:
		problems.append("A recipe was dropped while loading.")
	for recipe: Dictionary in DataManager.get_records(&"fab_recipes", "recipes"):
		for id: String in recipe.inputs:
			if not FabRules.input_ok(id):
				problems.append("%s has an input the loader should have refused: %s." % [recipe.id, id])
	if FabRules.stock(farm, "sand") != 0 or FabRules.stock(farm, "walk_collectibles/") != 0 or farm.walk_collectibles.has(""):
		problems.append("An unknown material must not read as stock or create an empty collectible.")
	if FabRules.problem(farm, {"min_level": 1, "inputs": {"sand": 1}}, ME) != "Unknown material.":
		problems.append("craft should refuse an unknown input.")
	if FabRules.problem(farm, {"min_level": 1, "inputs": {"walk_collectibles/": 1}}, ME) != "Unknown material.":
		problems.append("An empty collectible id must be refused.")
	if FabRules.problem(farm, {"min_level": 1, "inputs": {"walk_collectibles/ice_shard": 1}}, ME).begins_with("Unknown"):
		problems.append("Ice shards should be a known recipe input.")
	if FabRules.problem(farm, {"min_level": 1, "inputs": {"optical_silk_spools": 1}}, ME).begins_with("Unknown"):
		problems.append("Silk spools should be a known recipe input.")
	_level(farm, "fabrication", 41)
	farm.stone = 5
	farm.optical_silk_spools = 1
	if farm.fab_craft("decor_silk_wall_hanging", ME) != "" or farm.optical_silk_spools != 0 or farm.stone != 3 or farm.decor_found.get("decor_silk_wall_hanging") != 1:
		problems.append("The silk hanging should spend one spool and two stone.")
	farm.crystal_ore = 4
	farm.walk_collectibles["ice_shard"] = 2
	if farm.fab_craft("ice_pickaxe", ME) != "" or farm.tools.get("ice_pickaxe") != 1 or farm.crystal_ore != 0 or int(farm.walk_collectibles.get("ice_shard", -1)) != 0:
		problems.append("The ice pickaxe should spend ore and ice shards.")
	if farm.walk_collectibles.has(""):
		problems.append("Crafting wrote an empty collectible id.")
	farm.free()
	return "\n".join(problems)


func test_mined_ice_round_trips_through_both_collectible_checks() -> String:
	var farm := _farm()
	var loaded := _farm()
	var problems: Array[String] = []
	var previous_day: float = GameClock.elapsed_days
	GameClock.elapsed_days = 6.0
	_level(farm, "hand_mining", 26)
	farm.tools["stone_pickaxe"] = 1
	var node := WalkArea.get_area(IceCrawl.ID).node_in("frost_crust")
	if Miner.mine(farm, IceCrawl.ID, "frost_crust", ME) != "" or int(farm.walk_collectibles.get("ice_shard", 0)) != int(node.count):
		problems.append("Frost crust should add ice shards to walk_collectibles.")
	var saved := farm.farm_to_dict()
	if WalkAreaState.items_problem(saved["walk_collectibles"]) != "":
		problems.append(WalkAreaState.items_problem(saved["walk_collectibles"]))
	var refused := farm.farm_dict_problem(saved)
	if refused != "":
		problems.append(refused if refused != "Invalid walk collectible." else "The farm rejected a mined ice shard.")
	var bytes := SaveGame.to_bytes({"clock": {"elapsed_days": GameClock.elapsed_days}, "farm": saved})
	var read := SaveGame.from_bytes(bytes, "ice shard test")
	if read.has("problem"):
		problems.append(str(read.problem))
	else:
		var load_problem := loaded.farm_from_dict(read.data.farm)
		if load_problem != "" or int(loaded.walk_collectibles.get("ice_shard", 0)) != int(node.count):
			problems.append("Ice shards did not survive save and load: %s." % load_problem)
		if int(loaded.walk_area_state(IceCrawl.ID).node_taken_days.get("frost_crust", -1)) != 6:
			problems.append("The frost crust's depletion day did not round trip.")
	GameClock.elapsed_days = previous_day
	loaded.free()
	farm.free()
	return "\n".join(problems)


func test_saved_workshop_rejects_bad_numbers_and_ids() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	if MechRules.saved_problem({"gear_condition": "nope"}) == "":
		problems.append("A non-dictionary gear_condition was accepted.")
	if MechRules.saved_problem({"upgrades_done": 3}) == "":
		problems.append("A non-dictionary upgrades_done was accepted.")
	if FabRules.saved_problem({"parts": "nope"}) == "":
		problems.append("A non-dictionary parts store was accepted.")
	if WalkAreaState.saved_problem({MineCrawl.ID: {"node_taken_days": "nope"}}) == "":
		problems.append("A non-dictionary node_taken_days was accepted.")
	var good := farm.farm_to_dict()
	good["gear_condition"] = {"rover": 64.5, "suit": 100, "robot": 0}
	if farm.farm_dict_problem(good) != "" or MechRules.saved_problem(good) != "":
		problems.append("A fractional condition inside 0 to 100 should load.")
	var cases: Array[Dictionary] = [
		{"gear_condition": {"rover": -1}},
		{"gear_condition": {"rover": 100.5}},
		{"gear_condition": {"rover": true}},
		{"gear_condition": {"wagon": 10}},
		{"upgrades_done": {"not_an_upgrade": true}},
		{"parts": {"service_bracket": -1}},
		{"parts": {"service_bracket": 1.5}},
		{"parts": {"service_bracket": true}},
		{"tools": {"stone_pickaxe": false}},
		{"walk_areas": {MineCrawl.ID: {"node_taken_days": {"stone_seam": -1}}}},
		{"walk_areas": {MineCrawl.ID: {"node_taken_days": {"stone_seam": 1.5}}}},
		{"walk_areas": {MineCrawl.ID: {"node_taken_days": {"stone_seam": true}}}},
		{"walk_areas": {MineCrawl.ID: {"node_taken_days": {"stone_seam": false}}}},
	]
	for bad: Dictionary in cases:
		var data := farm.farm_to_dict()
		for key: String in bad:
			data[key] = bad[key]
		if farm.farm_dict_problem(data) == "":
			problems.append("Accepted bad workshop save %s." % bad)
	var whole := farm.farm_to_dict()
	whole["parts"] = {"service_bracket": 2.0, "not_a_part": 1}
	whole["tools"] = {"retired_pick": 2.0}
	whole["walk_areas"] = {MineCrawl.ID: {"node_taken_days": {"stone_seam": 12.0, "no_such_node": 1}}}
	if farm.farm_dict_problem(whole) != "":
		problems.append("A whole JSON count and a retired part or deposit id should load: %s" % farm.farm_dict_problem(whole))
	if farm.farm_from_dict(whole) != "" or int(farm.parts.get("not_a_part", 0)) != 1:
		problems.append("A retired part id should load with its count.")
	if int(farm.walk_area_state(MineCrawl.ID).node_taken_days.get("no_such_node", -1)) != -1:
		problems.append("An unknown deposit id should be ignored on load.")
	if int(farm.walk_area_state(MineCrawl.ID).node_taken_days.get("stone_seam", -1)) != 12:
		problems.append("A known deposit day should still load beside an unknown id.")
	farm.free()
	return "\n".join(problems)


func test_workshop_changed_delivers_the_bench_while_node_days_ride_the_farm_blob() -> String:
	var host := _farm()
	var guest := _farm()
	guest.local_player_id = "guest_workshop"
	var was_guest: bool = FarmCommands.guest
	var elapsed: float = GameClock.elapsed_days
	var open: bool = SaveGame.farm_open
	var joined: PackedByteArray = FarmSync.capture(host)
	FarmCommands.guest = true
	var problem := FarmSync.join(joined, guest)
	FarmCommands.guest = false
	host.parts["service_bracket"] = 4
	host.tools["stone_pickaxe"] = 1
	host.gear_condition["rover"] = 44.0
	host.upgrades_done["rover_tires"] = true
	var mined := host.walk_area_state(MineCrawl.ID)
	mined.node_taken_days["stone_seam"] = 9
	host.walk_areas[MineCrawl.ID] = mined.to_dict()
	var signals: Array[int] = [0]
	guest.workshop_changed.connect(func() -> void: signals[0] += 1)
	FarmCommands.guest = true
	problem += FarmSync.update(FarmSync.capture(host), guest)
	FarmCommands.guest = was_guest
	GameClock.elapsed_days = elapsed
	SaveGame.farm_open = open
	if problem == "":
		if int(guest.parts.get("service_bracket", 0)) != 4:
			problem = "Guest parts are %s." % guest.parts
		elif int(guest.tools.get("stone_pickaxe", 0)) != 1:
			problem = "Guest tools are %s." % guest.tools
		elif not is_equal_approx(float(guest.gear_condition.get("rover", -1)), 44.0):
			problem = "Guest condition is %s." % guest.gear_condition
		elif not bool(guest.upgrades_done.get("rover_tires", false)):
			problem = "Guest upgrades are %s." % guest.upgrades_done
		elif int(guest.walk_area_state(MineCrawl.ID).node_taken_days.get("stone_seam", -1)) != 9:
			problem = "Guest node days are %s." % guest.walk_area_state(MineCrawl.ID).node_taken_days
		elif signals[0] != 1:
			problem = "workshop_changed fired %d times." % signals[0]
	host.free()
	guest.free()
	return problem


func test_a_host_craft_or_mine_emits_workshop_changed() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	var signals: Array[int] = [0]
	farm.workshop_changed.connect(func() -> void: signals[0] += 1)
	farm.stone = 2
	var before := signals[0]
	if farm.fab_craft("service_bracket", ME) != "" or signals[0] != before + 1:
		problems.append("A host craft should emit workshop_changed once, got %d." % (signals[0] - before))
	var previous_day: float = GameClock.elapsed_days
	GameClock.elapsed_days = 3.0
	before = signals[0]
	if Miner.mine(farm, MineCrawl.ID, "stone_seam", ME) != "" or signals[0] <= before:
		problems.append("A host mining action should emit workshop_changed, got %d." % (signals[0] - before))
	GameClock.elapsed_days = previous_day
	farm.free()
	return "\n".join(problems)


func test_loader_skips_a_recipe_with_a_bad_input_quantity_or_store() -> String:
	var required: Array = ["display_name", "inputs", "output_store", "output_id", "count", "min_level", "source"]
	var good := {
		"id": "fixture_good",
		"display_name": "Fixture",
		"inputs": {"stone": 2.0},
		"output_store": "parts",
		"output_id": "fixture_good",
		"count": 1.0,
		"min_level": 1,
		"source": "craft_service_bracket",
	}
	var bad_input := good.duplicate(true)
	bad_input["id"] = "fixture_bad_input"
	bad_input["inputs"] = {"sand": 1}
	var bad_shape := good.duplicate(true)
	bad_shape["id"] = "fixture_bad_shape"
	bad_shape["inputs"] = ["stone"]
	var bad_qty := good.duplicate(true)
	bad_qty["id"] = "fixture_bad_qty"
	bad_qty["inputs"] = {"stone": -1}
	var bad_store := good.duplicate(true)
	bad_store["id"] = "fixture_bad_store"
	bad_store["output_store"] = "credits"
	var bad_count := good.duplicate(true)
	bad_count["id"] = "fixture_bad_count"
	bad_count["count"] = -2
	var index: Dictionary = DataManager._index_records("fab_recipes/recipes", [good, bad_input, bad_shape, bad_qty, bad_store, bad_count], required)
	var problems: Array[String] = []
	if not index.has(StringName("fixture_good")):
		problems.append("A recipe with whole JSON quantities should load.")
	for id: String in ["fixture_bad_input", "fixture_bad_shape", "fixture_bad_qty", "fixture_bad_store", "fixture_bad_count"]:
		if index.has(StringName(id)):
			problems.append("%s should be skipped." % id)
	return "\n".join(problems)


func test_open_bench_can_craft_as_soon_as_stone_returns() -> String:
	var saved := GameState.stone
	GameState.stone = 0
	var ui := FabBenchUI.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ui)
	ui.open()
	var short: bool = ui.visible and ui._recipes.get_selected_metadata().id == "service_bracket" and ui._craft.disabled
	GameState.stone = 2
	GameState.stone_changed.emit()
	var held := ui._details.get_child(-1) as Label
	var ready := not ui._craft.disabled and ui._craft_why.text == "" and held.text == "2"
	ui.close()
	ui.free()
	GameState.stone = saved
	GameState.stone_changed.emit()
	return "" if short and ready else "Returning two stone should enable Craft at the open bench."


func test_bench_shows_a_condition_delivered_by_workshop_changed() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var stage := Node3D.new()
	var ui_layer := CanvasLayer.new()
	tree.root.add_child(stage)
	stage.add_child(ui_layer)
	var saved: Dictionary = GameState.gear_condition.duplicate(true)
	# Slice 380: the first row is the player's own rover. With no entry of its own it shows
	# the shared value, as an old save does.
	var saved_rovers: Dictionary = GameState.rover_condition.duplicate(true)
	GameState.rover_condition = {}
	FabBenchUI.place_bench(stage, ui_layer)
	var ui := ui_layer.get_child(0) as FabBenchUI
	(stage.get_node("FabricationBench") as Clickable).clicked.emit()
	ui._select_equipment()
	GameState.gear_condition["rover"] = 12.5
	GameState.workshop_changed.emit()
	var text := ui._condition.text
	GameState.gear_condition = saved
	GameState.rover_condition = saved_rovers
	GameState.workshop_changed.emit()
	stage.free()
	return "" if "12.5" in text else "The bench did not show the synced condition: '%s'." % text
