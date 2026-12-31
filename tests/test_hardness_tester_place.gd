extends "res://tests/smith_stand_rig.gd"


func test_the_block_puts_the_tester_in_service() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var blocked := RoverController.input_blocked
	var problem: String = await State.new()._with_state(func() -> String:
		RoverController.input_blocked = false
		GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
		GameState.owned_standards.erase(Smithing.BLOCK_ID)
		for id: String in [Refractometer.GLASS_ID, CaratBalance.WEIGHTS_ID, GemCutting.BLOCK_ID]:
			GameState.owned_standards[id] = 1
		var dome: Node = preload("res://scenes/dome_interior.tscn").instantiate()
		tree.root.add_child(dome)
		var stand: HardnessTesterStand = dome.get_node("HardnessTesterStand")
		stand.click.clicked.emit()
		var found := ""
		if not dome._toast_text.contains(Smithing.TEST_NOT_OWNED) or HardnessTesterUI.open_for(dome):
			found = "The farm needs to buy the block first."
		GameState.owned_standards[Smithing.BLOCK_ID] = 1
		GameState.upgrades_changed.emit()
		await _wait(5)
		var hit: BoxShape3D = stand.click.get_child(0).shape
		var body: MeshInstance3D = stand.find_child("body", true, false)
		var bounds := body.global_transform * body.get_aabb()
		if not hit.size.is_equal_approx(Vector3(0.7, 1.25086, 0.45)) or not bounds.size.is_equal_approx(hit.size):
			found = "The tester and its click box must match the model at one tenth scale."
		if stand._title.text != "HARDNESS TESTER" or dome.walk.station_name(stand.click) != stand._title.text or stand.click.hint == Smithing.TEST_NOT_OWNED:
			found = "The name or the hint did not reach the walker."
		if found == "":
			found = _stand_problem(dome, stand, hit.size)
		stand.click.clicked.emit()
		var page := tree.get_first_node_in_group(HardnessTesterUI.GROUP)
		if page == null:
			found = "The working tester did not open."
		else:
			page.free()
		dome.free()
		Clickable.hovered = null
		return found)
	RoverController.input_blocked = blocked
	GameState.upgrades_changed.emit()
	return problem


func test_the_tester_leaves_the_door_labels_and_tanks_clear() -> String:
	return await _sightlines("HardnessTesterStand")
