extends RefCounted
## Walk the scene's own stations, including each small item and hanging tank.
const State := preload("res://tests/test_planboard_kestrel_ui.gd")
const Dome := preload("res://scenes/dome_interior.tscn")
const Walk := preload("res://scripts/dome/dome_walk.gd")
const GRID: float = 0.1
const WIDTH: float = 0.9

var dome: Node
var walk: Walk


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(n: int = 3) -> void:
	for i: int in n:
		await _tree().physics_frame
	await _tree().process_frame


func _in_dome(check: Callable, full: bool = false, high: bool = false) -> String:
	return await State.new()._with_state(func() -> String:
		var config: String = GameSettings.path
		GameSettings.path = "user://dome_walk.cfg"
		var held: bool = RoverController.input_blocked
		RoverController.input_blocked = false
		GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
		if full:
			_stock(high)
		dome = Dome.instantiate()
		_tree().root.add_child(dome)
		walk = dome.get_node("DomeWalk")
		await _frames()
		await _tree().process_frame
		var problem: String = await check.call()
		dome.free()
		Clickable.hovered = null
		RoverController.input_blocked = held
		GameSettings.path = config
		GameSettings.reset()
		return problem)


func _stock(high: bool) -> void:
	GameClock.elapsed_days = GameState._flare_start(10) + 0.01
	GameState.lab_xp = GameState.xp_for_level(GameState.max_skill_level()) if high else 0
	GameState.lab_size = GameState.lab_sizes().size() - 1 if high else 0
	GameState.lab_areas = {"electrical": 1, "pressure": 1, "temperature": 1, "humidity": 3, "soil moisture": 2, "angle": 3}
	GameState.old_std_state.heard = true
	GameState.chet_state.lever = true
	GameState.hygro_state.opened = true
	GameState.credential_state = {"stage": FormC1.SPONSORED}
	GameState.transfer_state = {"stage": "resident"}
	GameState.odalys_mug_sent = true
	GameState.prestige_cell_owned = true
	for id: StringName in GameState.CATCHABLE:
		GameState.catch_species(String(id))
	for guest: Dictionary in GuestTanks.GUESTS:
		GameState.catch_species(guest.id)
	for id: String in ShowTanks.PLACES:
		GameState.show_tarantulas[id] = true
	for entry: Dictionary in GameState.enclosures.values():
		entry.molt_progress = 1.0
		entry.molt_stage = int(GameState.MoltStage.MOLTED)
	GameState.molt_progress = 1.0
	GameState.molt_stage = GameState.MoltStage.MOLTED
	for quest: Dictionary in QuestEngine.quests():
		if (quest.get("rewards", {}) as Dictionary).has(QuestEngine.KEEPSAKE):
			GameState.quest_state[quest["id"]] = {"done": 1}
	for i: int in CertificateWall.MAX_SHOWN:
		GameState.audit_log.append({"passed": true, "day": i})


## Flood only through gaps wide enough for a full aisle. Test eight directions
## available with keys, without assuming the nearest spot picks the right thing.
func _reach() -> String:
	var left: Array[Clickable] = []
	for node: Node in dome.find_children("*", "Clickable", true, false):
		var item := node as Clickable
		if item.enabled and item.is_visible_in_tree() and not item.is_in_group(NpcView.CLICK_GROUP):
			left.append(item)
	for line: Label3D in walk._cards:
		if line.layers != 0:
			return "Another name on a hanging tank: " + line.text
	var total: int = left.size()
	if not dome.get_node("%KestrelClick") in left:
		return "No crate on the flare night."
	var start := Vector2(walk.position.x, walk.position.z)
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	var seen: Dictionary[Vector2i, bool] = {}
	if not walk.clear_at(start, WIDTH / 2.0):
		return "Blocked arrival."
	for cell: Vector2i in queue:
		var here: Vector2 = start + Vector2(cell) * GRID
		for i: int in range(left.size() - 1, -1, -1):
			var item: Clickable = left[i]
			var at: Vector3 = walk.point(item)
			var to := Vector2(at.x, at.z) - here
			if to.length() > WalkArea.REACH_M:
				continue
			var way: Vector2 = Vector2.from_angle(snappedf(to.angle(), PI / 4.0))
			if walk.nearest(here, way) == item:
				print("Lab ", GameState.lab_level(), " ", dome.get_path_to(item), " ", item.hint, " at ", here, " facing ", way)
				left.remove_at(i)
		if left.is_empty():
			break
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			if not seen.has(next) and walk.clear_at(start + Vector2(next) * GRID, WIDTH / 2.0):
				queue.append(next)
			seen[next] = true
	if total < 55:
		return "Only %d stations in the full dome." % total
	var missing: Array[String] = []
	for item: Clickable in left:
		missing.append(str(dome.get_path_to(item)))
	return "" if left.is_empty() else "No aisle to %s after %d spots." % [missing, seen.size()]


func test_walk_to_every_station_first_lab() -> String:
	return await _in_dome(_reach, true)


func test_walk_to_every_station_last_lab() -> String:
	return await _in_dome(_reach, true, true)


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func test_walk_stops_at_the_wall_and_waits_for_release_after_a_screen() -> String:
	return await _in_dome(func() -> String:
		var start: Vector3 = walk.position
		_key(KEY_S, true)
		await _frames(5)
		var at: Vector3 = walk.position
		var bench: CalBenchUI = dome.get_node("%CalBenchUI")
		bench.open()
		await _frames(6)
		var stopped: bool = bench.visible and walk.position == at
		bench.close()
		await _frames(6)
		var stayed: bool = walk.position == at
		_key(KEY_S, false)
		await _frames()
		_key(KEY_W, true)
		await _frames(30)
		_key(KEY_W, false)
		await _frames()
		if at.z <= start.z:
			return "S did not walk."
		if not stopped or not stayed:
			return "A held key walked under the bench or after closing."
		if walk.position.z >= start.z or walk.position.z < -3.15:
			return "Did not stop against the airlock at %s." % walk.position
		return "")


func _stick(push: float) -> void:
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_LEFT_X
	motion.axis_value = push
	Input.parse_input_event(motion)


func test_stick_waits_for_center_after_a_screen() -> String:
	return await _in_dome(func() -> String:
		var here: Vector3 = walk.position
		var bench: CalBenchUI = dome.get_node("%CalBenchUI")
		bench.open()
		_stick(1.0)
		await _frames()
		bench.close()
		await _frames(5)
		var stayed: bool = walk.position == here
		_stick(0.0)
		await _frames()
		_stick(1.0)
		await _frames(5)
		_stick(0.0)
		await _frames()
		if not stayed:
			return "The stick walked as the bench closed."
		return "" if walk.position.x > here.x else "A fresh push did not walk.")


func _stand(x: float, z: float, way: Vector2) -> void:
	walk.position = Vector3(x, 0.0, z)
	walk.mouse = false
	walk.facing = way
	walk.follow(0.0)


func _labels() -> int:
	var count: int = 0
	for node: Node in _tree().get_nodes_in_group(ZoomLabel.GROUP):
		if dome.is_ancestor_of(node) and (node as Label3D).is_visible_in_tree():
			count += 1
	return count


func test_one_name_at_a_time_and_no_flicker() -> String:
	return await _in_dome(func() -> String:
		_stand(0.0, 1.0, Vector2.LEFT)
		await _frames()
		if _labels() != 0:
			return "Names in the middle: %d, %s." % [_labels(), walk.sign.text]
		_stand(3.35, 1.15, Vector2.UP)
		await _frames()
		if walk.target != dome.get_node("CalStation/HydroponicTrays") or _labels() != 1:
			return "Facing the trays: %d, %s." % [_labels(), walk.sign.text]
		# Far enough that both benches on this table sit inside the aim, at the same distance.
		_stand(2.8, 1.75, Vector2.UP)
		await _frames()
		var first: Clickable = walk.target
		for i: int in 60:
			await _tree().process_frame
			if first == null or walk.target != first or _labels() != 1:
				return "The pick changed on frame %d." % i
		return "")


func _press(device: int, item: Clickable) -> void:
	if device == 0:
		_key(KEY_E, true)
		_key(KEY_E, false)
	elif device == 1:
		for down: bool in [true, false]:
			var press := InputEventJoypadButton.new()
			press.button_index = JOY_BUTTON_A
			press.pressed = down
			Input.parse_input_event(press)
	else:
		var pixel: Vector2 = _tree().root.get_final_transform() * walk.closeup.pointer.screen_point(item)
		for down: bool in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = pixel
			click.global_position = pixel
			click.pressed = down
			_tree().root.push_input(click)
	await _frames(5)


func _use_three() -> String:
	var exits: Array[String] = []
	var old: Callable = SceneSwitcher.swap_hook
	SceneSwitcher.swap_hook = func(path: String) -> void: exits.append(path)
	var problem: String = ""
	for path: String in ["%BenchClick", "%TerrariumClick", "%AirlockClick"]:
		var item: Clickable = dome.get_node(path)
		var clicks: Array[int] = [0]
		item.clicked.connect(func() -> void: clicks[0] += 1)
		for device: int in 3:
			match path:
				"%BenchClick": _stand(2.35, -1.4, Vector2.DOWN)
				"%TerrariumClick": _stand(-3.0, -1.35, Vector2.DOWN)
				"%AirlockClick": _stand(0.0, -2.75, Vector2.UP)
			await _frames()
			var here: Vector3 = walk.position
			await _press(device, item)
			if clicks[0] != device + 1:
				problem += "%s device %d got %d clicks. " % [path, device, clicks[0]]
			if path == "%BenchClick":
				var bench: CalBenchUI = dome.get_node("%CalBenchUI")
				if not bench.visible:
					problem += "Bench closed. "
				bench.close()
			if path == "%TerrariumClick":
				if walk.closeup.tank_shown() != item:
					problem += "No close view. "
				if dome._substrates.visible:
					dome._substrates.close()
				walk.closeup.leave()
				walk.closeup.advance(1.0)
			await _frames()
			if walk.position != here:
				problem += "Moved from %s to %s. " % [here, walk.position]
	SceneSwitcher.swap_hook = old
	if exits.size() != 3:
		problem += "Airlock got %s." % [exits]
	return problem


func test_key_pad_and_mouse_use_the_same_stations() -> String:
	return await _in_dome(_use_three)


func test_house_returns_to_the_door() -> String:
	return await _in_dome(func() -> String:
		_stand(6.2, -1.2, Vector2.RIGHT)
		await _frames()
		var here: Vector3 = walk.position
		var door: Clickable = dome.get_node("HouseWing/HouseDoor").find_children("*", "Clickable", true, false)[0]
		await _press(1, door)
		var house: HouseUI = dome.get_node("UI/HouseUI")
		if not house.visible:
			return "The door did not open."
		house.hide()
		await _frames()
		return "" if walk.camera.current and walk.position == here and walk.target == door else "Lost the house door.")


func test_corners_and_big_text() -> String:
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(2520, 1080)]:
		var problem: String = await preload("res://tests/test_wide_screens.gd").new()._shaped(size, func() -> String:
			return await _in_dome(_corners, true, true))
		if problem != "":
			return problem
	return ""


func _corners() -> String:
	var scale: float = _tree().root.content_scale_factor
	GameSettings.set_text_size(1.25)
	var problem: String = ""
	for x: float in [-6.5, 6.5]:
		for z: float in [-3.5, 5.6]:
			_stand(x, z, Vector2.UP)
			var view: Rect2 = walk.get_viewport().get_visible_rect()
			for height: float in [0.0, 2.0]:
				var at: Vector2 = walk.camera.unproject_position(walk.position + Vector3.UP * height)
				if not view.has_point(at):
					problem = "%s outside %s at %s" % [at, view, walk.position]
	_stand(0.0, -2.75, Vector2.UP)
	await _frames()
	var prompt: VerbPrompt = dome._verb_prompt
	if not walk.sign.visible or not prompt.visible or prompt.get_global_rect().intersects(walk.sign.box_on(walk.camera)):
		problem += "The large name and prompt need separate room."
	_tree().root.content_scale_factor = scale
	return problem


func _drop_hint_file() -> void:
	var file: String = ProjectSettings.globalize_path("user://walk_first.cfg")
	if FileAccess.file_exists(file):
		DirAccess.remove_absolute(file)


func test_hint_survives_a_save_and_load() -> String:
	var path: String = GameSettings.path
	_drop_hint_file()
	GameSettings.path = "user://walk_first.cfg"
	GameSettings.reset()
	var problem: String = await State.new()._with_state(func() -> String:
		var room: Node = Dome.instantiate()
		_tree().root.add_child(room)
		await _frames()
		var first: String = room._plain_hint()
		room.free()
		if not first.contains(Controls.move_prompt()) or not first.contains(Controls.prompt(&"interact")):
			return "The first visit said %s." % first
		var saved: Dictionary = GameState.farm_to_dict()
		GameSettings.reset()
		var why: String = GameState.farm_from_dict(saved)
		if why != "":
			return why
		room = Dome.instantiate()
		_tree().root.add_child(room)
		await _frames()
		var again: String = room._plain_hint()
		room.free()
		return "" if first != again and GameSettings.first_dome_visit("player_2") else "The hint belongs to each player once.")
	GameSettings.path = path
	GameSettings.reset()
	_drop_hint_file()
	return problem
