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
	if copy.farm_from_dict(farm.farm_to_dict()) != "" or copy.walk_collectibles != { "old_standard": 1, "decor_old_plaque": 1, "decor_silk_throw": 1 }:
		problem = "Recovered standard and decor must survive a save."
	copy.free()
	farm.free()
	return problem
