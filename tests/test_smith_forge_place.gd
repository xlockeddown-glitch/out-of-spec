extends "res://tests/smith_stand_rig.gd"


func test_the_cold_forge_and_the_working_stand() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var kept := [GameState.owned_standards.duplicate(), GameState.player_places.duplicate(true), RoverController.input_blocked]
	GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
	RoverController.input_blocked = false
	GameState.owned_standards.erase(Smithing.STANDARD_ID)
	for id: String in [Refractometer.GLASS_ID, CaratBalance.WEIGHTS_ID, GemCutting.BLOCK_ID]:
		GameState.owned_standards[id] = GameClock.get_day_index()
	var dome: Node = preload("res://scenes/dome_interior.tscn").instantiate()
	tree.root.add_child(dome)
	var stand: SmithForgeStand = dome.get_node("SmithForgeStand")
	var walk: DomeWalk = dome.get_node("DomeWalk")
	var problem := ""
	stand.click.clicked.emit()
	if not dome._toast_text.contains(Smithing.NOT_OWNED) or stand._coals.material_override != stand._cold or stand._cold.emission_enabled:
		problem = "The cold forge should tell the player what to buy."
	GameState.owned_standards[Smithing.STANDARD_ID] = GameClock.get_day_index()
	GameState.upgrades_changed.emit()
	for frame: int in 4:
		await tree.physics_frame
	await tree.process_frame
	var hit: BoxShape3D = stand.click.get_child(0).shape
	var body: MeshInstance3D = stand.find_child("body", true, false)
	var bounds := body.global_transform * body.get_aabb()
	if not Vector2(hit.size.x, hit.size.z).is_equal_approx(Vector2(1.593055, 0.933746)) or not bounds.size.is_equal_approx(hit.size):
		problem = "The model and its click box must fill the real footprint."
	if stand._coals.material_override != null or stand._title.text != "FORGE" or walk.station_name(stand.click) != "FORGE":
		problem = "The working forge needs its sign and hot coals."
	if problem == "":
		problem = _stand_problem(dome, stand, hit.size)
	stand.click.clicked.emit()
	var page := tree.get_first_node_in_group(SmithForgeUI.GROUP)
	if page == null:
		problem = "The working forge did not open."
	else:
		page.free()
	dome.free()
	Clickable.hovered = null
	GameState.owned_standards.assign(kept[0])
	GameState.player_places = kept[1]
	RoverController.input_blocked = kept[2]
	GameState.upgrades_changed.emit()
	return problem


func test_the_forge_covers_no_other_stand_label_or_tank() -> String:
	return await _sightlines("SmithForgeStand")
