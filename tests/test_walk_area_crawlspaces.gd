extends RefCounted

const Farm = preload("res://scripts/autoload/GameState.gd")


func test_hatches_hazards_and_exits() -> String:
	var previous := WalkAreaScene.area_id
	var result := ""
	for factory in [LavaCrawl, AquiferCrawl]:
		var area: WalkArea = factory.build()
		if area.problem() != "" or not area.allows_pets() or area.id not in WalkArea.ids():
			return "Invalid crawlspace " + area.id
		if not factory.near_hub_hatch(factory.hub_position()) or factory.near_hub_hatch(Vector3(500, 0, 500)):
			return "Invalid hub hatch reach."
		WalkAreaScene.area_id = area.id
		var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
		(Engine.get_main_loop() as SceneTree).root.add_child(scene)
		var exits: Array = []
		scene.change_scene = func(path: String) -> void: exits.append(path)
		if area.id == AquiferCrawl.ID:
			scene.walker.position = area.cell_to_world(Vector2i(6, 2))
			scene.tick_hazards(0)
			if scene.walker.position != area.cell_to_world(area.spawn_cell):
				result = "The falls must return the walker to the landing."
		scene.walker.position = area.cell_to_world(area.hatch_cell)
		scene.use_nearest()
		var expected := SceneSwitcher.TUNNELS_SCENE if area.id == LavaCrawl.ID else SceneSwitcher.AQUIFER_SCENE
		if exits != [expected]:
			result = "Wrong exit for " + area.id
		scene.free()
	WalkAreaScene.area_id = previous
	return result


func _connected(state: WalkAreaState) -> bool:
	var reach := state.reachable(state.area.spawn_cell)
	for row: Dictionary in state.area.caches + state.area.levers + state.area.pieces:
		if not reach.has(row.cell):
			return false
	return reach.has(state.area.hatch_cell)


func test_lava_track_and_breaker() -> String:
	var area := LavaCrawl.build()
	var old := { "levers": [], "looted": [] }
	var state := WalkAreaState.new(area, old)
	if WalkAreaState.saved_problem({ area.id: old }) != "" or not state.solved.is_empty():
		return "Legacy save failed."
	if state.use_piece("socket") == "" or state.door_open("power") or state.use_piece("sled") == "":
		return "The powered gate must protect the track."
	if state.loot("breaker").is_empty() or not state.loot("breaker").is_empty() or state.use_piece("socket") != "":
		return "The spare breaker should power the box once."
	if state.use_piece("sled") != "" or state.door_open("track"):
		return "First push must leave the gate closed."
	state = WalkAreaState.new(area, state.to_dict())
	if state.use_piece("sled") != "" or not state.door_open("track"):
		return "Second push must reach the pad after reloading."
	if state.reachable(area.spawn_cell).has(area.cache_in("stores").cell):
		return "The grate must protect the stores."
	state.pull_lever("release")
	return "" if _connected(state) else "Unreachable basalt prop."


func test_aquifer_pressure_and_lock() -> String:
	var area := AquiferCrawl.build()
	var state := WalkAreaState.new(area)
	var flood := Vector2i(15, 3)
	if state.use_piece("outlet") == "" or state.reachable(area.spawn_cell).has(Vector2i(12, 1)):
		return "The sluice door must gate the east ledge walk."
	if state.pull_lever("sluice_lever") != "":
		return "The sluice lever must be reachable from the landing."
	if state.passable(flood) or state.use_piece("panel", "417") == "":
		return "The flooded hall must block the keypad."
	state.use_piece("inlet")
	if state.use_piece("inlet") == "" or state.use_piece("outlet") == "" or state.passable(flood):
		return "Out-of-order valves must reset pressure."
	state.use_piece("inlet")
	state = WalkAreaState.new(area, state.to_dict())
	state.use_piece("outlet")
	if not state.passable(flood) or state.use_piece("panel", "418") == "" or state.door_open("locker"):
		return "The valves drain the hall. The keypad requires the log code."
	if state.reachable(area.spawn_cell).has(area.cache_in("stores").cell):
		return "The locker must protect the stores."
	if state.use_piece("panel", "417") != "" or not _connected(state):
		return "The log code must unlock the final chamber."
	return ""


func test_area_problem_rejects_bad_definitions() -> String:
	var area := AquiferCrawl.build()
	area.pieces[0]["cell"] = Vector2i(0, 0)  # a wall
	if area.problem() == "":
		return "A piece in a wall must be refused."
	area = AquiferCrawl.build()
	area.pieces[3]["door"] = "nowhere"
	if area.problem() == "":
		return "A piece opening a missing door must be refused."
	area = AquiferCrawl.build()
	area.pieces[1]["order"] = 3
	if area.problem() == "":
		return "Valves out of order must be refused."
	area = LavaCrawl.build()
	area.pieces[0]["requires"] = "no_such_cache"
	if area.problem() == "":
		return "A socket needing a missing cache must be refused."
	return ""


func test_saved_counts_are_checked_and_whole_floats_load() -> String:
	var farm := Farm.new()
	farm.build_registry()
	var base: Dictionary = farm.farm_to_dict()
	var problem := ""
	for bad: Variant in [{ "x": -1 }, { "x": 1.5 }, { "x": "1" }, { 3: 1 }]:
		var data: Dictionary = base.duplicate(true)
		data["walk_collectibles"] = bad
		if farm.farm_dict_problem(data) == "":
			problem = "Bad walk_collectibles %s accepted." % [bad]
	var not_dict: Dictionary = base.duplicate(true)
	not_dict["walk_collectibles"] = [1]
	if farm.farm_dict_problem(not_dict) == "":
		problem = "A non-dictionary walk_collectibles was accepted."
	for bad: Variant in [{ "a": -1 }, { "a": 0.5 }, { "a": "x" }]:
		var data: Dictionary = base.duplicate(true)
		data["walk_areas"] = { "aquifer_crawl": { "progress": bad } }
		if farm.farm_dict_problem(data) == "":
			problem = "Bad progress %s accepted." % [bad]
	var legacy: Dictionary = base.duplicate(true)
	legacy.erase("walk_collectibles")
	if farm.farm_dict_problem(legacy) != "" or farm.farm_from_dict(legacy) != "" or not farm.walk_collectibles.is_empty():
		problem = "A save without walk_collectibles must load empty."
	var floats: Dictionary = base.duplicate(true)
	floats["walk_collectibles"] = { "old_standard": 2.0 }
	floats["walk_areas"] = { "aquifer_crawl": { "progress": { "drain": 1.0 } } }
	if farm.farm_dict_problem(floats) != "" or farm.farm_from_dict(floats) != "" or farm.walk_collectibles.get("old_standard") != 2:
		problem = "Whole-number floats must load as counts."
	farm.free()
	return problem


func test_visits_count_once_and_a_second_loot_pays_nothing() -> String:
	var farm := Farm.new()
	farm.build_registry()
	var area := AquiferCrawl.build()
	farm.visit_walk_area(area.id, "player_2")
	farm.visit_walk_area(area.id, "player_2")
	if (farm.walk_areas[area.id]["visitors"] as Array).size() != 1:
		farm.free()
		return "A repeat visit must not be counted twice."
	var state := WalkAreaState.new(area)
	state.pull_lever("sluice_lever")
	state.use_piece("inlet")
	state.use_piece("outlet")
	state.use_piece("panel", "417")
	farm.walk_areas[area.id] = state.to_dict()
	var problem := ""
	if farm.loot_walk_cache(area.id, "stores") != "":
		problem = "The first loot must work."
	var credits := farm.credits
	var spools := farm.optical_silk_spools
	var blocks := farm.found_blocks.size()
	if farm.loot_walk_cache(area.id, "stores") == "" or farm.credits != credits or farm.optical_silk_spools != spools \
			or farm.found_blocks.size() != blocks or farm.walk_collectibles.get("old_standard") != 1:
		problem = "A second loot must pay nothing, and old_standard must be 1."
	farm.free()
	return problem


func test_cache_inventory_round_trip() -> String:
	var farm := Farm.new()
	farm.build_registry()
	var area := AquiferCrawl.build()
	var state := WalkAreaState.new(area)
	state.pull_lever("sluice_lever")
	state.use_piece("inlet")
	state.use_piece("outlet")
	state.use_piece("panel", "417")
	farm.walk_areas[area.id] = state.to_dict()
	var before := farm.optical_silk_spools
	var blocks := farm.found_blocks.size()
	var problem := farm.loot_walk_cache(area.id, "stores")
	if farm.loot_walk_cache(area.id, "stores") == "" or farm.optical_silk_spools != before + 1 or farm.found_blocks.size() != blocks + 1:
		problem = "Cache must award exactly one spool and one gauge block."
	var copy := Farm.new()
	copy.build_registry()
	if copy.farm_from_dict(farm.farm_to_dict()) != "" \
			or copy.walk_collectibles != { "old_standard": 1, "aquifer_moss": 1, "pond_cress": 4, "aqua_greens": 4 } \
			or copy.decor_found != { "decor_old_plaque": 1, "decor_silk_throw": 1 }:
		problem = "Recovered standard and decor must survive a save."
	copy.free()
	farm.free()
	return problem
