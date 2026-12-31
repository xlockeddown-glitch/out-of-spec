extends "res://tests/gem_screen_rig.gd"

const State := preload("res://tests/test_planboard_kestrel_ui.gd")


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
	var tree := Engine.get_main_loop() as SceneTree
	var kept := [tree.root.size, tree.root.content_scale_size, RoverController.input_blocked]
	var problem: String = await State.new()._with_state(func() -> String:
		GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
		RoverController.input_blocked = false
		for id: String in [Smithing.STANDARD_ID, Refractometer.GLASS_ID, CaratBalance.WEIGHTS_ID, GemCutting.BLOCK_ID]:
			GameState.owned_standards[id] = GameClock.get_day_index()
		for id: StringName in GameState.CATCHABLE:
			GameState.catch_species(String(id))
		var dome: Node = preload("res://scenes/dome_interior.tscn").instantiate()
		tree.root.add_child(dome)
		for part: String in ["OldStandardsStand", "ChetRadio"]:
			dome.get_node(part).show()
			dome.get_node(part).click.enabled = true
		await _wait(4)
		var found := ""
		for dim: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
			tree.root.size = dim
			tree.root.content_scale_size = GameSettings.units_for(dim)
			if found == "":
				found = await _covered(dome)
		dome.free()
		Clickable.hovered = null
		return found)
	tree.root.size = kept[0]
	tree.root.content_scale_size = kept[1]
	RoverController.input_blocked = kept[2]
	GameState.upgrades_changed.emit()
	return problem


## The walker goes to every station in turn. What the forge covers from there, or "".
func _covered(dome: Node) -> String:
	var walk: DomeWalk = dome.walk
	var forge: SmithForgeStand = dome.get_node("SmithForgeStand")
	var tank: Node3D = dome.find_child("FishTank", true, false)
	var seen: Array[String] = []
	var pointed := 0
	for item: Clickable in dome.find_children("*", "Clickable", true, false):
		if item == forge.click or not walk._usable(item):
			continue
		var at: Vector3 = walk.point(item)
		var spot := Vector2.INF
		for i: int in 16:
			var near := Vector2(at.x, at.z) + Vector2.DOWN.rotated((i / 2 if i % 2 == 0 else -(i + 1) / 2) * PI / 8.0) * 1.1
			if walk.clear_at(near) and walk.nearest(near, near.direction_to(Vector2(at.x, at.z))) == item:
				spot = near
				break
		if spot == Vector2.INF:
			continue
		walk.position = Vector3(spot.x, 0.0, spot.y)
		walk.facing = spot.direction_to(Vector2(at.x, at.z))
		walk._rest = false
		walk.target = item
		walk.follow(0.0)
		await _wait(3)
		if not walk.sign.visible or walk.named != item:
			continue
		var words: String = walk.station_name(item)
		seen.append(words)
		var box := _picture(walk.camera, forge)
		if box.intersects(walk.sign.box_on(walk.camera)):
			return "The forge covers the sign of %s." % words
		if box.intersects(_picture(walk.camera, tank)):
			return "The forge covers the fish tank from %s." % words
		if box.intersects(_picture(walk.camera, dome.get_node("OldStandardsStand"))):
			return "The forge covers the old standards from %s." % words
	# From across the room, with the mouse on a stand, its sign hangs over the stand itself.
	for spot: Vector2 in [Vector2(0.0, 1.0), Vector2(0.0, 3.0)]:
		walk.position = Vector3(spot.x, 0.0, spot.y)
		walk.follow(0.0)
		for item: Clickable in walk.stations:
			var at: Vector3 = dome.closeup.pointer.pick_point(item) if is_instance_valid(item) else Vector3.INF
			if at == Vector3.INF or item == forge.click or not walk._usable(item) or not walk.camera.is_position_in_frustum(at):
				continue
			walk.mouse_moved(1000.0)
			Clickable.hovered = item
			await _wait(2)
			if walk.named != item:
				continue
			pointed += 1
			if _picture(walk.camera, forge).intersects(walk.sign.box_on(walk.camera)):
				return "The forge covers the sign of %s from across the room." % walk.station_name(item)
	Clickable.hovered = null
	if pointed < 10:
		return "Only %d stands could be pointed at." % pointed
	for needed: String in ["OLD STANDARDS", "FISH TANK", "REFRACTOMETER", "ORBITAL SILK-SPINNER"]:
		if not seen.has(needed):
			return "Nobody looked at %s. Seen: %s" % [needed, seen]
	return ""


## Where the drawn parts of a stand are on the camera's picture.
func _picture(camera: Camera3D, stand: Node3D) -> Rect2:
	var out := Rect2()
	for part: MeshInstance3D in stand.find_children("*", "MeshInstance3D", true, false):
		if not part.is_visible_in_tree():
			continue
		for corner: Vector3 in part.mesh.get_faces():
			var at: Vector3 = part.global_transform * corner
			if not camera.is_position_behind(at):
				var dot := Rect2(camera.unproject_position(at), Vector2.ZERO)
				out = dot if out == Rect2() else out.merge(dot)
	return out
