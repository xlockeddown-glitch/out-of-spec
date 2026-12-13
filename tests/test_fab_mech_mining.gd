extends RefCounted
## Slice 328A workshop commands, crawlspace deposits and save compatibility.

const FarmScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const ME: String = "player_1"
const WORKSHOP_FIELDS: Array[String] = ["parts", "tools", "gear_condition", "upgrades_done"]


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
	farm.gear_condition["rover"] = 65.0
	farm.credits = 100
	if farm.mech_repair("rover", ME) == "" or farm.credits != 100 or farm.gear_condition["rover"] != 65.0:
		problems.append("Repair without parts changed the farm.")
	farm.parts["service_bracket"] = 3
	if farm.mech_repair("rover", ME) != "" or farm.credits != 92 or farm.parts["service_bracket"] != 2 or farm.gear_condition["rover"] != 100.0:
		problems.append("Repair should restore the rover and charge one bracket and eight credits.")
	if farm.skill_xp("mechanics", ME) != _xp("repair_rover"):
		problems.append("The successful repair should grant its Mechanics XP.")
	if farm.mech_repair("rover", ME) == "" or farm.credits != 92 or farm.parts["service_bracket"] != 2:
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
	if farm.walk_mine_node(area.id, seam.id, ME) != "" or farm.stone != int(seam.count):
		problems.append("The starting seam should yield stone.")
	GameClock.elapsed_days += float(seam.respawn_days) - 0.1
	if farm.walk_mine_node(area.id, seam.id, ME) == "" or farm.skill_xp("hand_mining", ME) != _xp(seam.source):
		problems.append("The seam should remain depleted until its respawn day.")
	GameClock.elapsed_days = 12.0 + float(seam.respawn_days)
	if farm.walk_mine_node(area.id, seam.id, ME) != "" or farm.stone != 2 * int(seam.count):
		problems.append("The seam should yield again on its respawn day.")
	var quartz := area.node_in("quartz_seam")
	farm.tools["stone_pickaxe"] = 1
	if farm.walk_mine_node(area.id, quartz.id, ME) == "" or farm.crystal_ore != 0:
		problems.append("A pickaxe alone should not bypass the mining level gate.")
	farm.tools.clear()
	_level(farm, "hand_mining", int(quartz.min_level))
	if farm.walk_mine_node(area.id, quartz.id, ME) == "" or farm.crystal_ore != 0:
		problems.append("Meeting the mining level should not bypass the pickaxe requirement.")
	farm.tools["stone_pickaxe"] = 1
	if farm.walk_mine_node(area.id, quartz.id, ME) != "" or farm.crystal_ore != int(quartz.count):
		problems.append("The quartz seam should yield ore with the required level and pickaxe.")
	GameClock.elapsed_days = previous_day
	farm.free()
	return "\n".join(problems)


func test_each_training_band_has_distinct_playable_sources() -> String:
	var problems: Array[String] = []
	var activities := {
		"fabrication": DataManager.get_records(&"recipes", "recipes"),
		"mechanics": DataManager.get_records(&"upgrades", "repairs") + DataManager.get_records(&"upgrades", "upgrades"),
		"hand_mining": [],
	}
	for area_id: String in [MineCrawl.ID, LavaCrawl.ID, IceCrawl.ID]:
		var area := WalkArea.get_area(area_id)
		var reachable: Dictionary = WalkAreaState.new(area).reachable(area.spawn_cell)
		if area.nodes.is_empty():
			problems.append("%s needs a deposit." % area_id)
		for deposit: Dictionary in area.nodes:
			if not reachable.has(deposit.cell):
				problems.append("%s is unreachable in %s." % [deposit.id, area_id])
			activities.hand_mining.append(deposit)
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
	if farm.mech_upgrade("rover", "rover_tires", ME) != "" or farm.walk_mine_node(MineCrawl.ID, "stone_seam", ME) != "":
		problems.append("Round trip setup could not install the upgrade or mine the seam.")
	farm.gear_condition["rover"] = 64.5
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
