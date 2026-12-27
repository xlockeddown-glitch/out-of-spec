extends RefCounted
## Walk the scene's own stations, including each small item and hanging tank.
const State := preload("res://tests/test_planboard_kestrel_ui.gd")
const Dome := preload("res://scenes/dome_interior.tscn")
const Walk := preload("res://scripts/dome/dome_walk.gd")
## Viewport.NOTIFICATION_VP_MOUSE_ENTER, which scripts cannot name.
const NOTIFICATION_MOUSE_IN_PICTURE: int = 1010
const GRID: float = 0.1
const WIDTH: float = 1.1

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
	var start := Vector2(Walk.ARRIVAL.x, Walk.ARRIVAL.z)
	if not walk.position.is_equal_approx(Walk.ARRIVAL):
		return "The room had to move the arrival."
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
	if not _open_middle():
		return "No clear 3.5 m by 2.5 m in the middle."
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


func _stand(x: float, z: float, way: Vector2, take: bool = true) -> void:
	walk.position = Vector3(x, 0.0, z)
	if take:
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


func test_one_name_at_a_time_in_the_largest_lab() -> String:
	return await _in_dome(func() -> String:
		GameState.lab_size = GameState.lab_sizes().size() - 1
		GameState.lab_xp = GameState.xp_for_level(GameState.max_skill_level())
		GameState.lab_areas = {"electrical": 1, "pressure": 1, "temperature": 1, "humidity": 3, "soil moisture": 2, "angle": 3}
		GameState.lab_changed.emit()
		await _frames(6)
		await _tree().process_frame
		await _frames(6)
		var named: int = 0
		for at: Vector3 in [Vector3(0.0, 0.0, 1.0), Vector3(3.35, 0.0, 1.15), Vector3(-2.8, 0.0, 1.75), Vector3(0.0, 0.0, -2.75), Vector3(0.0, 0.0, 4.5)]:
			for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				_stand(at.x, at.z, way)
				await _frames()
				var wanted: int = 1 if walk.sign.visible else 0
				named += wanted
				if _labels() != wanted:
					return "%d names at %s facing %s, the sign says %s." % [_labels(), at, way, walk.sign.text if wanted == 1 else "nothing"]
		return "" if named >= 3 else "Only %d stops had a name." % named)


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
		_stand(5.45, -1.0, Vector2.RIGHT)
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
	for x: float in [-Walk.WALL_X, Walk.WALL_X]:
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


# --- One name, one action -----------------------------------------------------------------------

func _move_mouse(pixels: float) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = Vector2(pixels, 0.0)
	dome._input(event)


## Moves the mouse to a place in the picture and hovers whatever really stands there. Without a
## window the engine takes the hover away again in the same step, so this looks for itself.
func _mouse_on(pixels: float, at: Vector2) -> void:
	_move_mouse(pixels)
	var from: Vector3 = walk.camera.project_ray_origin(at)
	var ray := PhysicsRayQueryParameters3D.create(from, from + walk.camera.project_ray_normal(at) * walk.camera.far)
	ray.collide_with_areas = true
	var hit: Clickable = walk.camera.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") as Clickable
	if hit != null and hit != Clickable.hovered:
		if Clickable.hovered != null:
			Clickable.hovered._mouse_exit()
		hit._mouse_enter()


func test_the_key_uses_the_station_on_the_sign() -> String:
	return await _in_dome(func() -> String:
		var bench: Clickable = dome.get_node("%BenchClick")
		var airlock: Clickable = dome.get_node("%AirlockClick")
		var used: Array[String] = []
		for item: Clickable in [bench, airlock]:
			item.instead = func() -> void: used.append(walk.station_name(item))
		_stand(0.0, -2.75, Vector2.UP)
		# The mouse had the sign, and rests on the bench as we come in.
		walk.mouse = true
		GameState.farm_loaded.emit()
		await _frames()
		if walk.mouse:
			return "The mouse kept the sign over an arrival."
		_stand(0.0, -2.75, Vector2.UP, false)
		_mouse_on(1.0, walk.closeup.pointer.screen_point(bench))
		await _frames()
		if Clickable.hovered != bench:
			return "Test setup: the mouse is on %s." % Clickable.hovered
		_mouse_on(2.0, walk.closeup.pointer.screen_point(bench))
		await _frames()
		if walk.mouse or walk.sign.text != "AIRLOCK":
			return "A resting mouse took the sign: %s." % walk.sign.text
		_mouse_on(3.5, walk.closeup.pointer.screen_point(bench))
		await _frames()
		var prompt: VerbPrompt = dome._verb_prompt
		if walk.sign.text != "CALIBRATION BENCH" or not prompt.visible:
			return "6 px of mouse show %s, prompt %s." % [walk.sign.text, prompt.visible]
		await _press(0, bench)
		if used != ["CALIBRATION BENCH"]:
			return "The sign says the bench and the key used %s." % [used]
		# A step takes the sign back, and the key goes with it.
		_key(KEY_W, true)
		await _frames()
		_key(KEY_W, false)
		await _frames()
		if walk.mouse or walk.sign.text != "AIRLOCK" or not prompt.visible:
			return "After a step the sign says %s." % walk.sign.text
		await _press(0, airlock)
		return "" if used == ["CALIBRATION BENCH", "AIRLOCK"] else "Used %s." % [used])


func test_a_click_and_the_key_together_open_one_screen() -> String:
	return await _in_dome(func() -> String:
		var tank: Clickable = dome.get_node("%TerrariumClick")
		var clicks: Array[int] = [0]
		tank.clicked.connect(func() -> void: clicks[0] += 1)
		_stand(2.35, -1.4, Vector2.DOWN)
		await _frames()
		var pixel: Vector2 = _tree().root.get_final_transform() * walk.closeup.pointer.screen_point(tank)
		var both: Callable = func(key: bool) -> void:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = pixel
			click.global_position = pixel
			click.pressed = true
			_tree().root.push_input(click)
			_release(click)
			if key:
				var press := InputEventKey.new()
				press.physical_keycode = KEY_E
				press.keycode = KEY_E
				press.pressed = true
				_tree().root.push_input(press)
		both.call(true)
		await _frames(5)
		_key(KEY_E, false)
		var bench: CalBenchUI = dome.get_node("%CalBenchUI")
		if not bench.visible or clicks[0] != 0 or walk.closeup.is_away():
			return "Bench %s, tank clicks %d." % [bench.visible, clicks[0]]
		bench.close()
		await _frames(5)
		both.call(false)
		await _frames(5)
		return "" if clicks[0] == 1 else "Precondition: the same click alone reaches the tank, got %d." % clicks[0])


func _release(click: InputEventMouseButton) -> void:
	var up: InputEventMouseButton = click.duplicate()
	up.pressed = false
	_tree().root.push_input(up)


## A show tank has no panel, so its key brings the lens up at once and the close-up hears the click.
func test_a_click_with_the_key_leaves_a_show_tank_close() -> String:
	return await _in_dome(func() -> String:
		var tank: Clickable = null
		for item: Clickable in walk.stations:
			if item.get_parent().get_parent() is ShowTanks and item.is_visible_in_tree():
				tank = item
				break
		if tank == null:
			return "Test setup: no show tank."
		var uses: Array[int] = [0]
		tank.clicked.connect(func() -> void: uses[0] += 1)
		var other: Clickable = dome.get_node("%TerrariumClick")
		var others: Array[int] = [0]
		other.instead = func() -> void: others[0] += 1
		# Without a window the engine never says that the mouse is in the picture.
		_tree().root.notification(NOTIFICATION_MOUSE_IN_PICTURE)
		_stand(2.35, -1.4, Vector2.DOWN)
		for key_first: bool in [true, false]:
			uses[0] = 0
			walk.mouse = true
			Clickable.hovered = tank
			await _frames()
			walk.mouse = true
			Clickable.hovered = tank
			walk.pick()
			if walk.named != tank:
				return "Test setup: the key is for %s." % walk.named
			# On another tank. Heard by the close-up it goes there or steps back; from the room the
			# tank itself hears it.
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = _tree().root.get_final_transform() * walk.closeup.pointer.screen_point(other)
			click.global_position = click.position
			click.pressed = true
			var press := InputEventKey.new()
			press.physical_keycode = KEY_E
			press.keycode = KEY_E
			press.pressed = true
			for event: InputEvent in ([press, click] if key_first else [click, press]):
				_tree().root.push_input(event)
			_release(click)
			press.pressed = false
			_tree().root.push_input(press)
			var order: String = "key first" if key_first else "click first"
			if walk.closeup.tank_shown() != tank:
				return "%s: the click stepped back from the tank." % order
			await _frames(5)
			if walk.closeup.tank_shown() != tank or uses[0] != 1 or others[0] != 0:
				return "%s: used %d times, the other tank %d, close to %s." % [order, uses[0], others[0], walk.closeup.tank_shown()]
			# A later click is heard again. The corner is empty, so it steps back.
			click.position = Vector2(4.0, 4.0)
			click.global_position = click.position
			_tree().root.push_input(click)
			_release(click)
			if walk.closeup.tank_shown() != null:
				return "%s: a later click does not step back." % order
			for i: int in 600:
				if not walk.closeup.is_away():
					break
				await _tree().process_frame
			if walk.closeup.is_away():
				return "%s: the lens did not come home." % order
		# The first click of all, alone, does reach the other tank from here.
		var alone := InputEventMouseButton.new()
		alone.button_index = MOUSE_BUTTON_LEFT
		alone.position = _tree().root.get_final_transform() * walk.closeup.pointer.screen_point(other)
		alone.global_position = alone.position
		alone.pressed = true
		_tree().root.push_input(alone)
		_release(alone)
		await _frames(5)
		return "" if others[0] == 1 else "Test setup: the click alone reaches the other tank %d times." % others[0], true)


func test_the_pad_reads_a_over_a_station() -> String:
	var held: Array = [Controls.pad_present_override, Controls.last_device, Controls.settle_text]
	Controls.pad_present_override = true
	Controls.last_device = Controls.Device.PAD
	Controls.settle_text = false
	Controls.reset_shown()
	var problem: String = await _in_dome(func() -> String:
		_stand(0.0, -2.75, Vector2.UP)
		await _frames()
		var prompt: VerbPrompt = dome._verb_prompt
		var words: String = prompt.text if prompt.get(&"text") != null else ""
		for node: Node in prompt.find_children("*", "Label", true, false):
			words += (node as Label).text
		return "" if prompt.visible and words.contains("[A]") else "The pad's prompt says '%s'." % words)
	Controls.pad_present_override = held[0]
	Controls.last_device = held[1]
	Controls.settle_text = held[2]
	Controls.reset_shown()
	return problem


# --- Solid things and free floor ----------------------------------------------------------------

func _box(size: Vector3, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = at
	dome.get_node("LabFloor").add_child(node)
	return node


func test_walking_into_the_bench_stops_there() -> String:
	return await _in_dome(func() -> String:
		var art: GeometryInstance3D = dome.get_node("RightBenchModel/Art")
		var bench: AABB = art.global_transform * art.get_aabb()
		if bench.position.x > 2.35 or bench.end.x < 2.35:
			return "Test setup: the bench is not in the way."
		_stand(2.35, -2.3, Vector2.DOWN)
		await _frames()
		var from: Vector3 = walk.position
		_key(KEY_S, true)
		await _frames(90)
		var stopped: Vector3 = walk.position
		await _frames(20)
		var still: bool = walk.position.is_equal_approx(stopped)
		_key(KEY_S, false)
		await _frames()
		if stopped.z <= from.z + 0.3:
			return "Did not walk from %s." % from
		return "" if still and stopped.z < bench.position.z - 0.2 else "Walked to %s; the bench starts at z %.2f." % [stopped, bench.position.z])


func test_something_new_under_the_walker_moves_them_to_the_room() -> String:
	return await _in_dome(func() -> String:
		# A closed pen round the walker, with room to stand inside it: no way out.
		_stand(0.0, 1.0, Vector2.UP)
		await _frames()
		for side: float in [-1.0, 1.0]:
			_box(Vector3(0.2, 1.0, 2.6), Vector3(side * 1.2, 0.5, 1.0))
			_box(Vector3(2.6, 1.0, 0.2), Vector3(0.0, 0.5, 1.0 + side * 1.2))
		var crate: MeshInstance3D = _box(Vector3(0.3, 1.0, 0.3), Vector3(0.0, 0.5, 1.0))
		await _frames()
		if absf(walk.position.x) < 1.2 and absf(walk.position.z - 1.0) < 1.2:
			return "Still in the pen at %s." % walk.position
		if not walk.clear_at(Vector2(walk.position.x, walk.position.z)):
			return "Moved into something at %s." % walk.position
		# With the arrival spot covered as well, still a clear place on the open floor.
		crate.position = Vector3(0.0, 0.5, -2.75)
		walk._measure()
		var spot: Vector2 = walk._free_spot(Vector2(0.0, 1.0))
		return "" if walk.clear_at(spot) and not Rect2(-1.2, -0.2, 2.4, 2.4).has_point(spot) else "The fallback gave %s." % spot)


func test_a_walker_who_is_shut_in_gets_out() -> String:
	return await _in_dome(func() -> String:
		var spot := Vector2(0.0, 1.0)
		var was: Vector3
		_stand(spot.x, spot.y, Vector2.UP)
		await _frames()
		was = walk.position
		walk._measure()
		await _frames()
		if walk.position != was:
			return "Moved on open floor from %s to %s." % [was, walk.position]
		# Four walls, and nothing on the walker's own spot.
		var walls: Array[MeshInstance3D] = []
		for side: float in [-1.0, 1.0]:
			walls.append(_box(Vector3(0.2, 1.0, 2.6), Vector3(side * 1.2, 0.5, 1.0)))
			walls.append(_box(Vector3(2.6, 1.0, 0.2), Vector3(0.0, 0.5, 1.0 + side * 1.2)))
		var pen := Rect2(-1.2, -0.2, 2.4, 2.4)
		walk._measure()
		if walk.clear_at(Vector2(1.0, 1.0)) or not walk.clear_at(spot):
			return "Test setup: the pen has no walls, or its middle is not clear."
		await _frames()
		if pen.has_point(Vector2(walk.position.x, walk.position.z)):
			return "Shut in at %s." % walk.position
		# A wall that was away and comes back shuts the pen again.
		walls[0].hide()
		await _frames()
		_stand(spot.x, spot.y, Vector2.UP)
		await _frames()
		if walk.position != was:
			return "Moved out of an open pen to %s." % walk.position
		walls[0].show()
		await _frames()
		if pen.has_point(Vector2(walk.position.x, walk.position.z)):
			return "Shut in by the wall that came back, at %s." % walk.position
		# The same round the airlock, for one who comes in.
		for wall: MeshInstance3D in walls:
			wall.position.z += Walk.ARRIVAL.z - 1.0
		pen.position.y += Walk.ARRIVAL.z - 1.0
		walk._measure()
		await _frames()
		walk._arrive()
		await _frames()
		var now := Vector2(walk.position.x, walk.position.z)
		return "" if walk.clear_at(now) and not pen.has_point(now) else "Came in shut in at %s." % now)


## Checks the floor again and says where the walker ended up when that is another place.
func _moved_from(at: Vector2) -> String:
	_stand(at.x, at.y, Vector2.UP)
	var was: Vector3 = walk.position
	if not walk.clear_at(at):
		return "Test setup: %s is not clear." % at
	walk._floor_changed()
	await _frames()
	return "" if walk.position == was else "Moved from %s to %s." % [was, walk.position]


func test_a_free_walker_is_never_moved() -> String:
	return await _in_dome(func() -> String:
		# Flush against a flat face that lies just past a row of the grid, at a mid column and at the wall.
		walk._solids.clear()
		var face: Rect2 = Rect2(-6.0, -1.0, 12.0, 1.06)
		var slab: MeshInstance3D = _box(Vector3(1.0, 1.0, 1.0), Vector3(0.0, 0.5, -20.0))
		await _frames()
		walk._solids.clear()
		walk._solids[slab] = face
		for x: float in [0.125, 0.05, 5.5499, -5.5499]:
			var problem: String = await _moved_from(Vector2(x, 0.3601))
			if problem != "":
				return "Against a face. " + problem
		# Two halves of the room and one gap, everywhere on the grid. The walker is in the smaller half.
		var other: MeshInstance3D = _box(Vector3(1.0, 1.0, 1.0), Vector3(2.0, 0.5, -20.0))
		await _frames()
		for wide: float in [0.62, 0.7, 0.74, 0.5]:
			for shift: float in [0.0, 0.03, 0.06, 0.09, 0.12]:
				walk._solids.clear()
				walk._solids[slab] = Rect2(-7.0, 2.0, 7.0 + shift, 0.4)
				walk._solids[other] = Rect2(shift + wide, 2.0, 7.0, 0.4)
				var said: String = await _moved_from(Vector2(-3.0, 4.0))
				if wide > 0.6 and said != "":
					return "Beside a gap of %.2f m. %s" % [wide, said]
				if wide < 0.6 and (said == "" or walk.position.z > 2.0):
					return "Shut in behind a gap of %.2f m at %s." % [wide, walk.position]
		# Two crates corner to corner.
		for apart: float in [0.40, 0.44]:
			walk._solids.clear()
			walk._solids[slab] = Rect2(-7.0, 2.0, 7.0, 0.4)
			walk._solids[other] = Rect2(apart, 2.4 + apart, 7.0, 0.4)
			var corner: String = await _moved_from(Vector2(-3.0, 4.0))
			if (corner == "") != (apart * sqrt(2.0) > 0.6):
				return "Corners %.2f m apart: '%s'." % [apart * sqrt(2.0), corner]
		return "")


func test_a_larger_lab_is_measured_again() -> String:
	return await _in_dome(func() -> String:
		var before: Array = walk._solids.keys()
		GameState.lab_size = GameState.lab_sizes().size() - 1
		GameState.lab_xp = GameState.xp_for_level(GameState.max_skill_level())
		for id: String in ShowTanks.PLACES:
			GameState.show_tarantulas[id] = true
		GameState.lab_changed.emit()
		await _frames(6)
		await _tree().process_frame
		await _frames(6)
		var fresh: int = 0
		for part: Variant in walk._solids.keys():
			if part not in before:
				fresh += 1
		if fresh == 0:
			return "The larger lab brought nothing solid (%d)." % walk._solids.size()
		for part: Node3D in walk._solids:
			if part.is_visible_in_tree() and walk.clear_at(walk._solids[part].get_center()):
				return "%s can be walked through." % dome.get_path_to(part)
		# The things as they stand in the room, not as the walker has them.
		var seen: int = 0
		for node: Node in dome.get_node("LabFloor").find_children("*", "CSGBox3D", true, false):
			var part := node as CSGBox3D
			var box: AABB = part.global_transform * part.get_aabb()
			if not part.is_visible_in_tree() or box.position.y > 0.3 or box.size.y < 0.3 or box.size.x > 10.0:
				continue
			var middle := Vector2(box.get_center().x, box.get_center().z)
			if absf(middle.x) > Walk.WALL_X or not Walk.FLOOR.grow(-0.3).has_point(middle):
				continue
			seen += 1
			if walk.clear_at(middle):
				return "%s stands at %s and can be walked through." % [dome.get_path_to(part), middle]
		if seen < 5:
			return "Test setup: only %d things on the larger floor." % seen
		return "" if walk.clear_at(Vector2(walk.position.x, walk.position.z)) else "Stuck in new furniture.", true, true)


func test_what_hides_the_walker_fades_and_comes_back() -> String:
	return await _in_dome(func() -> String:
		_stand(0.0, -2.75, Vector2.UP)
		var screen: MeshInstance3D = _box(Vector3(1.5, 2.6, 0.1), Vector3(0.0, 1.3, -1.6))
		screen.transparency = 0.1
		await _frames()
		walk.follow(0.0)
		if screen.transparency < 0.5:
			return "Hidden behind a screen at %.2f." % screen.transparency
		_stand(4.5, 2.6, Vector2.UP)
		if not is_equal_approx(screen.transparency, 0.1):
			return "The screen stayed at %.2f." % screen.transparency
		return "")


## Every way round at the walls, no part of the suit is in the shell.
func test_the_suit_stays_clear_of_the_arch() -> String:
	return await _in_dome(func() -> String:
		var shell: Dictionary[int, float] = {}
		for node: Node in dome.get_node("Room").find_children("*", "MeshInstance3D", true, false):
			var part := node as MeshInstance3D
			if not part.is_visible_in_tree() or part.get_aabb().size.x * part.global_basis.x.length() < 10.0:
				continue
			for vertex: Vector3 in part.mesh.get_faces():
				var at: Vector3 = part.global_transform * vertex
				if absf(at.x) > 4.5 and at.y > 0.15 and at.y < 2.9 and at.z > -3.4:
					var band: int = floori(at.y / 0.25)
					shell[band] = minf(shell.get(band, INF), absf(at.x))
		if shell.size() < 5:
			return "Test setup: %d bands of the arch." % shell.size()
		walk.set_physics_process(false)
		for side: float in [-1.0, 1.0]:
			# As far as the walker is let, whatever the furniture.
			var x: float = 0.0
			walk._solids.clear()
			while walk.clear_at(Vector2(side * (x + 0.05), 2.0)):
				x += 0.05
			if x < 5.0:
				return "The walker is held at %.2f m." % x
			walk.position = Vector3(side * x, 0.0, 2.0)
			for turn: int in 8:
				walk.model.rotation.y = turn * PI / 4.0
				for node: Node in walk.model.find_children("*", "MeshInstance3D", true, false):
					var part := node as MeshInstance3D
					if not part.is_visible_in_tree():
						continue
					for vertex: Vector3 in part.mesh.get_faces():
						var at: Vector3 = part.global_transform * vertex
						var band: int = floori(at.y / 0.25)
						if at.y > 0.15 and absf(at.x) > shell.get(band, INF):
							return "Turned %d, %s is at %.2f m; the arch is at %.2f there." % [turn, part.name, absf(at.x), shell[band]]
		return "")


# --- The picture --------------------------------------------------------------------------------

const FEW: int = 24


## The share of the picture that shows neither the floor nor the arch's end wall.
func _outside(lens: Transform3D, fov: float, aspect: float) -> float:
	var half: float = tan(deg_to_rad(fov) / 2.0)
	var across: int = int(FEW * aspect)
	var out: int = 0
	for row: int in FEW:
		for column: int in across:
			var way: Vector3 = lens.basis * Vector3(((column + 0.5) / across * 2.0 - 1.0) * half * aspect, (1.0 - (row + 0.5) / FEW * 2.0) * half, -1.0)
			var from: Vector3 = lens.origin
			var on_floor: Vector3 = from - way * (from.y / way.y) if way.y < 0.0 else Vector3.INF
			var on_wall: Vector3 = from + way * ((-4.0 - from.z) / way.z) if way.z < 0.0 else Vector3.INF
			if absf(on_floor.x) <= 6.9 and on_floor.z >= -4.0 and on_floor.z <= 6.0:
				continue
			if on_wall.y >= 0.0 and Vector2(on_wall.x / 6.9, on_wall.y / 5.5).length() <= 1.0:
				continue
			out += 1
	return float(out) / (FEW * across)


## What of the walker is not in the picture: the head, or a boot as far out as a stride puts it.
func _cut_off() -> String:
	var picture: Rect2 = walk.get_viewport().get_visible_rect()
	for side: float in [-Walk.HALF_BODY_M, Walk.HALF_BODY_M]:
		for spot: Vector3 in [Vector3(side, 0.0, 0.6), Vector3(side, 0.0, 0.0), Vector3(side, 2.0, 0.0)]:
			var at: Vector2 = walk.camera.unproject_position(walk.position + spot)
			if walk.camera.is_position_behind(walk.position + spot) or not picture.has_point(at):
				return "The walker at %s has %s out of the picture at %s." % [walk.position, spot, at]
	return ""


## The fixed lens the dome had before one could walk.
func test_the_picture_shows_no_more_outside_than_the_fixed_lens() -> String:
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(2520, 1080)]:
		var problem: String = await preload("res://tests/test_wide_screens.gd").new()._shaped(size, func() -> String:
			return await _in_dome(func() -> String:
				walk.set_physics_process(false)
				var aspect: float = walk.get_viewport().get_visible_rect().size.aspect()
				var before: float = _outside(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-25.0)), Vector3(0.0, 4.2, 6.5)), walk.camera.fov, aspect)
				for x: float in [-Walk.WALL_X, -3.0, 0.0, 3.0, Walk.WALL_X]:
					for z: float in [-3.5, -1.0, 1.0, 3.0, 4.5, 5.6]:
						_stand(x, z, Vector2.UP)
						var now: float = _outside(walk.camera.global_transform, walk.camera.fov, aspect)
						if now > before + 0.03:
							return "At %s the picture is %.2f outside, before %.2f." % [walk.position, now, before]
						var gone: String = _cut_off()
						if gone != "":
							return gone
				return ""))
		if problem != "":
			return "%s: %s" % [size, problem]
	return ""


func test_the_hint_stands_on_glass() -> String:
	return await _in_dome(func() -> String:
		await _frames()
		var hint: Label = dome._hint_label
		var plate: Panel = hint.get_node("HintPlate")
		if hint.text == "" or not plate.is_visible_in_tree() or plate.size.x < 100.0 or plate.size.y < hint.get_line_height():
			return "'%s' has a plate of %s." % [hint.text, plate.size]
		if (plate.get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color.a < 0.7:
			return "The plate is too thin to read on."
		if absf(plate.get_global_rect().get_center().x - hint.get_global_rect().get_center().x) > 2.0:
			return "The plate is beside the words."
		return "")


# --- People, a new morning and a rescue ---------------------------------------------------------

## Where on the open floor someone can be picked, or INF.
func _spot_for(item: Clickable) -> Vector2:
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	var seen: Dictionary[Vector2i, bool] = {Vector2i.ZERO: true}
	var start := Vector2(Walk.ARRIVAL.x, Walk.ARRIVAL.z)
	for cell: Vector2i in queue:
		var here: Vector2 = start + Vector2(cell) * GRID
		var at: Vector3 = walk.point(item)
		var way: Vector2 = Vector2.from_angle(snappedf((Vector2(at.x, at.z) - here).angle(), PI / 4.0))
		if walk.nearest(here, way) == item:
			_stand(here.x, here.y, way)
			return here
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			if not seen.has(next) and walk.clear_at(start + Vector2(next) * GRID, WIDTH / 2.0):
				seen[next] = true
				queue.append(next)
	return Vector2.INF


func test_dr_lin_and_kestrel_can_be_reached_on_foot() -> String:
	for who: Array in [["lin", 1, 7.0], ["kestrel", 0, 21.0]]:
		var problem: String = await _in_dome(func() -> String:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(int(DataManager.get_number(&"sensor_drift_config", "flares/first_day", 0.0)) + who[1], who[2])
			GameState.npc_rounds.clear()
			GameState._talked_on.clear()
			var view: NpcView = dome._npc_view
			await _frames(4)
			view.refresh_clicks()
			var person: Clickable = view.click_of(who[0])
			if person == null:
				return "Test setup: %s is not here, %s." % [who[0], view.shown_ids()]
			var spot: Vector2 = _spot_for(person)
			if spot == Vector2.INF:
				return "No way to %s." % who[0]
			await _frames()
			view.refresh_clicks()
			await _frames()
			if walk.named != person:
				return "Beside %s the sign says %s." % [who[0], walk.sign.text]
			await _press(0, person)
			return "" if GameState.talked_today(who[0], GameState.local_player_id) else "The key did not talk to %s." % who[0])
		if problem != "":
			return problem
	return ""


func _step_works() -> bool:
	var from: float = walk.position.z
	_key(KEY_S, true)
	await _frames(8)
	_key(KEY_S, false)
	await _frames()
	return walk.position.z > from + 0.1


## Nobody faints in the dome. The nearest thing is the rescue from below, which can end a day
## for a player whose own dome is open.
func test_a_new_day_and_a_rescue_leave_the_walker_be() -> String:
	return await _in_dome(func() -> String:
		_stand(0.0, -2.75, Vector2.UP)
		await _frames()
		var here: Vector3 = walk.position
		var day: int = GameClock.get_day_index()
		GameClock.skip_to_next_morning()
		await _frames(5)
		if GameClock.get_day_index() == day:
			return "Test setup: no new day."
		if VerbPrompt.screen_held(_tree()):
			return "Test setup: a morning screen is open."
		if walk.position != here or walk.named != dome.get_node("%AirlockClick"):
			return "After the night at %s, naming %s." % [walk.position, walk.named]
		if not await _step_works():
			return "No walking after the night."
		here = walk.position
		GameState.rescue_from_tunnels(GameState.local_player_id)
		await _frames(5)
		if walk.position != here:
			return "The rescue moved the walker to %s." % walk.position
		return "" if await _step_works() else "No walking after the rescue.")


## The lens lags behind on purpose. The walker is whole in the picture on every frame all the same.
func test_the_walker_stays_in_the_picture_on_the_way() -> String:
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(2520, 1080)]:
		for run: bool in [false, true]:
			var problem: String = await preload("res://tests/test_wide_screens.gd").new()._shaped(size, func() -> String:
				return await _in_dome(_on_the_way.bind(run)))
			if problem != "":
				return "%s %s: %s" % [size, "running" if run else "walking", problem]
	return ""


func _on_the_way(run: bool) -> String:
	if GameSettings.reduced_effects():
		return "Test setup: the lens does not lag."
	walk.set_physics_process(false)
	walk.set_process(false)
	# Open floor, so that every way is walked to its end.
	walk._solids.clear()
	var problem: String = ""
	if run:
		Input.action_press(&"walk_run")
	for way: Array in [[KEY_S, Vector2(0.0, -2.0)], [KEY_W, Vector2(0.0, 5.6)], [KEY_D, Vector2(-5.0, 4.5)], [KEY_A, Vector2(5.0, 5.6)], [KEY_S, Vector2(5.4, 0.0)]]:
		_stand(way[1].x, way[1].y, Vector2.UP)
		walk._check_floor = false
		walk._rest = false
		_key(way[0], true)
		await _tree().process_frame
		var from: Vector3 = walk.position
		var lag: float = 0.0
		for i: int in 200:
			walk._physics_process(1.0 / 60.0)
			walk.follow(1.0 / 60.0)
			var lens: Transform3D = walk.camera.transform
			if problem == "":
				problem = _cut_off()
			walk.follow(0.0)
			lag = maxf(lag, walk.camera.position.distance_to(lens.origin))
			walk.camera.transform = lens
		_key(way[0], false)
		await _tree().process_frame
		if problem == "" and (walk.position.distance_to(from) < 4.0 or lag < 0.05):
			problem = "Test setup: went %.2f m, the lens lagged %.3f m." % [walk.position.distance_to(from), lag]
		if problem != "":
			break
	Input.action_release(&"walk_run")
	return problem


## Look between the benches and the front of the room, across the center line.
## The whole rectangle must have room to turn, including at its four corners.
func _open_middle() -> bool:
	var size := Vector2(3.5, 2.5)
	for x: int in range(-50, -19):
		for z: int in range(0, 26):
			var patch := Rect2(Vector2(x, z) * GRID * 0.5, size)
			if _open_patch(patch):
				print("Lab ", GameState.lab_level(), " open ", patch)
				return true
	return false


func _open_patch(patch: Rect2) -> bool:
	for part: Node3D in walk._solids:
		if not part.is_visible_in_tree():
			continue
		var box: Rect2 = walk._solids[part]
		var gap: Vector2 = patch.position.max(box.position) - patch.end.min(box.end)
		if gap.max(Vector2.ZERO).length() < Walker.RADIUS_M:
			return false
	return true


## Pieces in an old book are addressed from the house origin, even on the
## first square by the hatch. Check the whole piece in room coordinates.
func test_old_decor_keeps_its_floor_and_has_room_after_growth() -> String:
	return await _in_dome(func() -> String:
		GameState.decor_found = {"decor_shop_chair": 1}
		var why: String = GameState.place_decor("decor_shop_chair", Vector3i.ZERO, 0, GameState.local_player_id)
		if why != "":
			return why
		var pieces: Node3D = dome.get_node("HouseWing/Pieces")
		var chair: Node3D = pieces.get_node("Piece_decor_shop_chair")
		var old: Transform3D = chair.global_transform
		if not old.origin.is_equal_approx(Vector3(7.95, 0.0, -1.85)):
			return "The first square moved to %s." % old.origin
		var book: Dictionary = GameState.farm_to_dict()
		why = GameState.farm_from_dict(book)
		if why != "":
			return why
		_stock(true)
		GameState.lab_changed.emit()
		await _frames(6)
		chair = pieces.get_node("Piece_decor_shop_chair")
		if not old.is_equal_approx(chair.global_transform):
			return "The chair moved during the load."
		var box: AABB = pieces.global_transform * (chair.get_meta(&"box") as AABB)
		var foot := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
		for part: Node3D in walk._solids:
			if part.is_visible_in_tree() and walk._solids[part].intersects(foot):
				return "The old chair is inside %s." % dome.get_path_to(part)
		return "")


func test_cabinets_clear_the_airlock_and_the_pairing_stand() -> String:
	return await _in_dome(func() -> String:
		var lab: Node = dome.get_node("LabFloor")
		var count: int = 0
		for part: Node3D in walk._solids:
			if not lab.is_ancestor_of(part):
				continue
			count += 1
			var box: Rect2 = walk._solids[part]
			if not Walk.FLOOR.encloses(box):
				return "A cabinet is outside the room at %s." % box
			for other: Node3D in walk._solids:
				if other != part and other.is_visible_in_tree() and box.intersects(walk._solids[other]):
					return "A cabinet overlaps %s." % dome.get_path_to(other)
		return "" if count == GameState.lab_spaces() else "Only %d cabinets." % count, true, true)


## Whoever comes in faces the room, so a key meant for the first step must not use anything.
func _arrives_free() -> String:
	if not walk.position.is_equal_approx(Walk.ARRIVAL) or walk.facing != Vector2.DOWN:
		return "Not at the door but at %s." % walk.position
	if walk.target != null or walk.named != null or walk.sign.visible or walk.use_named() != null:
		return "On arrival the walk names %s." % (walk.station_name(walk.target) if walk.target != null else walk.sign.text)
	var here := Vector2(walk.position.x, walk.position.z)
	for turn: float in [-0.02, 0.02]:  # a hair to either side, so nothing sits on the edge
		var near: Clickable = walk.nearest(here, walk.facing.rotated(turn))
		if near != null:
			return "%s is just beside the first look." % walk.station_name(near)
	var tap: Clickable = (dome.find_child("SpiderTapClick", true, false) as Clickable)
	if not tap in walk.stations:
		return "No tap in the room."
	var foot: Rect2
	var solids: Array[Rect2] = []
	for part: Node3D in walk._solids:
		if not part.is_visible_in_tree():
			continue
		if tap.get_parent().is_ancestor_of(part):
			foot = walk._solids[part]
		else:
			solids.append(walk._solids[part])
	if not foot.has_area():
		return "The tap has no base."
	for box: Rect2 in solids:
		if box.intersects(foot):
			return "The tap at %s stands in %s." % [foot, box]
	return ""


func test_nothing_is_named_on_arrival_first_day() -> String:
	return await _in_dome(_arrives_free)


func test_nothing_is_named_on_arrival_first_lab() -> String:
	return await _in_dome(_arrives_free, true)


func test_nothing_is_named_on_arrival_last_lab() -> String:
	return await _in_dome(_arrives_free, true, true)
