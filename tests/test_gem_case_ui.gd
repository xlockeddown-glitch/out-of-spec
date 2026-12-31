extends "res://tests/gem_screen_rig.gd"

const DOME := preload("res://scenes/dome_interior.tscn")


func _cut(id: String, weight: int = 18) -> Dictionary:
	return {"gem": id, "carat_tenths": weight + 10, "clarity": 820, "day": 3, "place": "mine_crawl",
		"named": id, "clean": true, "cut_tenths": weight, "cut_grade": 92}


func test_the_cabinet_fits_and_changes_with_the_farm() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var kept := [GameState.gem_state, GameState.player_places.duplicate(true), RoverController.input_blocked,
		GameState.owned_standards.duplicate(), GameState._gem_seen]
	GameState.gem_state = {}
	GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
	GameState.owned_standards[Refractometer.GLASS_ID] = GameClock.get_day_index()
	RoverController.input_blocked = false
	var dome := DOME.instantiate()
	tree.root.add_child(dome)
	await tree.physics_frame
	await tree.physics_frame
	await _wait()
	var problem := _cabinet(dome)
	var stand: GemCaseStand = dome.get_node("GemCaseStand")
	stand.click.clicked.emit()
	var page := tree.get_first_node_in_group(GemCaseUI.GROUP)
	if page == null:
		problem = "The case did not open."
	else:
		page.free()
	dome.free()
	Clickable.hovered = null
	GameState.gem_state = kept[0]
	GameState.player_places = kept[1]
	RoverController.input_blocked = kept[2]
	GameState.owned_standards.assign(kept[3])
	GameState._gem_seen = kept[4]
	return problem


func _cabinet(dome: Node) -> String:
	var stand: GemCaseStand = dome.get_node("GemCaseStand")
	if not stand._stones.is_empty() or dome.get_node("DomeWalk").station_name(stand.click) != "GEM CASE":
		return "The empty case or its sign is wrong."
	var problem := _stand_problem(dome, stand, GemCaseStand.TABLE_SIZE)
	if problem != "":
		return problem
	var camera: Camera3D = dome.get_node("Camera3D")
	var target := camera.unproject_position(stand.global_position + Vector3.UP * 1.15)
	var start := camera.project_ray_origin(target)
	var ray := PhysicsRayQueryParameters3D.create(start, start + camera.project_ray_normal(target) * 50.0, 8)
	ray.collide_with_areas = true
	ray.collide_with_bodies = false
	if stand.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") != stand.click:
		return "A click on the stones missed the case."
	var ids: Array = Gems.data().gems.keys()
	var displayed := {}
	GameState.gem_state[GemCase.KEY] = displayed
	for i: int in ids.size():
		var id: String = ids[i]
		displayed[id] = _cut(id).merged({"by": "player_2"})
		GameState.gem_pouch_changed.emit()
		var slot: Array = GemCase.data.slots[i]
		var gem: Node3D = stand._stones.get(id)
		if gem == null or gem.scene_file_path != GemCase.MODEL % id or gem.position != Vector3(slot[0], slot[1], slot[2]):
			return "Check the model and cushion for %s." % id
		var mesh := gem.find_child("body", true, false) as MeshInstance3D
		if mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			return "The stone casts a shadow."
	if not stand.find_children("*", "Light3D", true, false).is_empty():
		return "The cabinet has live lights."
	displayed["opal"] = {}
	GameState.gem_pouch_changed.emit()
	return "" if stand._stones.size() == 13 and not stand._stones.has("opal") else "The wrong model left."


func test_the_collection_and_turning_at_both_sizes_with_each_device() -> String:
	var reduced := GameSettings.reduced_effects()
	var xp := GameState.player_skill_xp.duplicate(true)
	var beds: Array[String] = CoopBeds.in_bed.duplicate()
	var problem := await _screens(GemCutting.ID, GemCutting.BLOCK_ID, func(root: Window, who: String, device: String) -> String:
		GameSettings.set_reduced_effects(false)
		GameState.gem_state = {who: {"stones": [_cut("ruby"), _cut("ruby", 23)]},
			GemCase.KEY: {"ruby": _cut("ruby", 12).merged({"by": who})}}
		RoverController.input_blocked = false
		if not GemCaseUI.open_for(root.get_child(0)):
			return "The page did not open."
		var page := root.get_tree().get_first_node_in_group(GemCaseUI.GROUP) as GemCaseUI
		await _wait()
		var view := page._view.viewport
		var result := await _try_page(root, page, device)
		_send(root, KEY_ESCAPE, JOY_BUTTON_B, device)
		await _wait()
		if is_instance_valid(page):
			page.free()
			return "The page did not close."
		if is_instance_valid(view) or RoverController.input_blocked:
			return "The viewport or the input block stayed."
		return result)
	GameState.player_skill_xp = xp
	CoopBeds.in_bed.assign(beds)
	GameSettings.set_reduced_effects(reduced)
	return problem


func test_a_drag_up_or_down_tilts_about_the_screen() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var view := GemCaseView.new()
	tree.root.add_child(view)
	view.set_process(false)
	view.display("ruby", true)
	var problem := ""
	for yaw: float in [0.0, PI / 2, PI]:
		view.pivot.rotation = Vector3(0, yaw, 0)
		var before := view.pivot.basis
		view.turn(Vector2(0, 0.3))
		if not view.pivot.basis.is_equal_approx(Basis(Vector3.RIGHT, 0.3) * before):
			problem = "A tilt rolled the stone after a turn of %.2f." % yaw
	view.display("ruby", false)
	if view.focus_mode != Control.FOCUS_NONE:
		problem = "An empty cushion can take the focus."
	view.free()
	return problem


func test_every_empty_cushion_says_where_to_look() -> String:
	for id: String in Gems.data().gems:
		if str(Gems.data().gems[id].get("home", GemCaseUI.SEARCH.get(id, ""))) == "":
			return "No directions for %s." % id
	return ""


func _try_page(root: Window, page: GemCaseUI, device: String) -> String:
	if page._stones.size() != 14 or page._grid.columns != 7 or not "1 of 14" in _words(page) or not "820" in _words(page):
		return "The collection or clarity is missing."
	var layout := _layout_problem(root, page)
	if layout != "":
		return layout
	for key: Button in page._stones + [page._next, page._previous, page._put, page._take, page._close]:
		if minf(key.size.x, key.size.y) < GemScreen.KEY_H:
			return "Small target: %s" % key.get_meta(&"station_key")
	var kept := GameState.gem_state
	var long := _cut("watermelon_tourmaline")
	GameState.gem_state = {GameState.local_player_id: {"stones": [long, _cut(long.gem, 23)]},
		GemCase.KEY: {long.gem: _cut(long.gem, 12).merged({"by": GameState.local_player_id})}}
	page._pick(page._ids.find(long.gem))
	await _wait()
	layout = _layout_problem(root, page)
	GameState.gem_state = kept
	page._pick(0)
	await _wait()
	if layout != "":
		return "With two tourmalines: " + layout
	var view := page._view
	view.set_process(false)
	var angle := view.pivot.rotation
	view._process(0.25)
	if view.pivot.rotation == angle:
		return "The stone did not turn by itself."
	GameSettings.set_reduced_effects(true)
	angle = view.pivot.rotation
	view._process(0.25)
	if view.pivot.rotation != angle:
		return "The stone moved with reduced effects."
	if not await _press(root, page._stones[0], device):
		return "Could not select the ruby."
	if device == "keyboard":
		_send(root, KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT, device)
	else:
		var stick := InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_RIGHT_X
		for value: float in [0.85, 0.0]:
			stick.axis_value = value
			root.push_input(stick)
			view._process(0.2)
	if view.pivot.rotation == angle:
		return "Could not turn the ruby."
	angle = view.pivot.rotation
	_drag_gem(root, view, device == "controller")
	if view.pivot.rotation == angle:
		return "The drag did not turn the stone."
	GameSettings.set_reduced_effects(false)
	angle = view.pivot.rotation
	view._process(0.25)
	if view.pivot.rotation != angle:
		return "The stone started again after a drag."
	_send(root, KEY_ENTER, JOY_BUTTON_A, device)
	if not await _press(root, page._next, device) or not "2.3 carats" in page._choice.text or not str(Gems.price(_cut("ruby", 23))) in page._choice.text:
		return "Could not choose the second stone by its weight and price."
	if not await _press(root, page._put, device) or GameState.gem_case.ruby.cut_tenths != 23:
		return "The swap did not show the chosen stone."
	if not await _press(root, page._take, device) or not GameState.gem_case.ruby.is_empty() or not page._take.disabled:
		return "Could not take the new stone back."
	if not await _press(root, page._put, device) or GameState.gem_case.ruby.is_empty():
		return "Could not put the stone on an empty cushion."
	if not await _press(root, page._stones[9], device) or not Gems.data().gems.frostlight.home in _words(page):
		return "No directions were shown for the empty cushion."
	if not page._put.disabled or not page._take.disabled or not "empty" in _words(page):
		return "An empty cushion and empty pouch need an explanation."
	var other := _cut("frostlight").merged({"by": "player_2"})
	GameState.gem_case["frostlight"] = other
	GameState.gem_pouch_changed.emit()
	await _wait()
	if page._take.disabled or not "PLAYER 2" in _words(page) or view.pivot.get_child_count() != 1:
		return "The host missed a guest's new stone."
	var here := GameState.local_player_id
	GameState.local_player_id = "player_3"
	GameState.player_places["player_3"] = [ZonePresence.DOME, 0]
	GameState.gem_pouch_changed.emit()
	await _wait()
	var blocked := page._take.disabled and page._put.disabled and "belongs to PLAYER 2" in _words(page)
	layout = _layout_problem(root, page)
	GameState.local_player_id = here
	if not blocked:
		return "A visitor could move another player's stone."
	return layout


func _drag_gem(root: Window, view: Control, touch: bool) -> void:
	var center := view.get_global_rect().get_center()
	var movement := Vector2(65, 25)
	for down: bool in [true, false]:
		var press: InputEvent = InputEventScreenTouch.new() if touch else InputEventMouseButton.new()
		if not touch:
			press.button_index = MOUSE_BUTTON_LEFT
		press.position = center if down else center + movement
		press.pressed = down
		root.push_input(press, true)
		if down:
			var motion: InputEvent = InputEventScreenDrag.new() if touch else InputEventMouseMotion.new()
			motion.position = center + movement
			motion.relative = movement
			root.push_input(motion, true)
