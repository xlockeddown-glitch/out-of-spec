extends RefCounted

const Farm := preload("res://scripts/autoload/GameState.gd")
const Rooms := preload("res://tests/test_cupboard_lockers_look.gd")
const Claim := preload("res://tests/test_claim_case.gd")
const UPPER: String = ColonyRuin.UPPER_ID
const HOST: String = GameState.HOST_PLAYER_ID


func test_dark_planters_and_the_old_pickaxe_rule() -> String:
	return Claim.new()._with_farm(func(farm: Farm, _walkers: Node) -> String:
		var state := farm.walk_area_state(UPPER)
		var before := farm.farm_to_dict()
		for row: Dictionary in state.area.nodes:
			if HandMining.available(state, row, 100) or farm.walk_mine_node(UPPER, row.id) == "":
				return "Growing without power."
		if farm.farm_to_dict() != before:
			return "Picking in the dark changed the farm."
		farm.add_skill_xp(HOST, "hand_mining", farm.xp_for_level(99))
		return "" if farm.walk_mine_node("mine_crawl", "quartz_seam").contains("pickaxe") else "Free quartz.")


func test_four_first_picks_and_return_days() -> String:
	return Claim.new()._with_farm(_greens)


func _greens(farm: Farm, _walkers: Node) -> String:
	GameClock.elapsed_days = 0
	if preload("res://tests/test_colony_ruin.gd").new()._solve(farm) != "":
		return "No power."
	var area := WalkArea.get_area(UPPER)
	if area.nodes.size() != 4 or not farm.tools.is_empty():
		return "Expected four plants and empty hands."
	for i: int in 4:
		var row: Dictionary = area.nodes[i]
		var item: String = "hydro_greens" if i % 2 == 0 else "hydro_herb"
		var xp := farm.skill_xp("scavenging", HOST)
		var stock := farm.colony_item_count(item)
		if farm.walk_mine_node(UPPER, row.id, HOST) != "" or farm.walk_mine_node(UPPER, row.id, HOST) != Shuttle.text("moon_find_taken"):
			return "Expected one pick of " + row.id
		if farm.colony_item_count(item) != stock + 1 or farm.skill_xp("scavenging", HOST) != xp + 8 + i or farm.skill_xp("hand_mining", HOST) != 0:
			return "Wrong payment for " + row.id
	var saved := farm.farm_to_dict()
	if farm.farm_from_dict(saved) != "":
		return "Day zero would not load."
	for i: int in 4:
		var id: String = area.nodes[i].id
		GameClock.elapsed_days = 1 if i < 2 else 2
		if farm.walk_mine_node(UPPER, id) == "":
			return "Early " + id
		GameClock.elapsed_days += 1
		if farm.walk_mine_node(UPPER, id) != "":
			return "Late " + id
	saved.walk_areas[UPPER].erase("node_taken_days")
	if farm.farm_from_dict(saved) != "" or not farm.walk_area_state(UPPER).node_taken_days.is_empty():
		return "New growth missing from an old book."
	return ""


func test_sprouts_follow_the_clock() -> String:
	var held := SaveGame.snapshot()
	var why: String = await Rooms.new()._check(UPPER, _sprouts)
	SaveGame.restore(held)
	return why


func _sprouts(scene: WalkAreaScene) -> String:
	for click: Clickable in scene.deposit_clicks.values():
		if click.enabled or click.visible:
			return "Lit planter in a dark room."
	scene.state.breakers.append("greenhouse")
	GameState.save_walk_area(UPPER, scene.state)
	for row: Dictionary in scene.area.nodes:
		var click: Clickable = scene.deposit_clicks[row.id]
		scene.walker.position = scene.area.cell_to_world(row.cell)
		if not click.get_node("Plant").is_visible_in_tree() or scene.nearest_target().get("hint") != "Pick " + row.display_name.to_lower():
			return "Missing " + row.id
		scene.state.node_taken_days[row.id] = floori(GameClock.elapsed_days)
	GameState.save_walk_area(UPPER, scene.state)
	for day: int in 4:
		if day > 0:
			GameClock.elapsed_days += 1
			GameClock.guest_time_shown.emit()
		for row: Dictionary in scene.area.nodes:
			var click: Clickable = scene.deposit_clicks[row.id]
			if click.enabled != (day >= row.respawn_days) or click.get_node("Plant").visible != click.enabled or click.get_node("Sprout").is_visible_in_tree() == click.enabled:
				return "Wrong growth on day %d for %s." % [day, row.id]
	return ""
