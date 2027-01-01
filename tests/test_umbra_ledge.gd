extends RefCounted

const LEDGE := UmbraLedge.ID
const WAY := UmbraLedge.DOOR


func _trip(start: float = 0.0) -> Dictionary:
	return {"moon": Shuttle.PHOBOS, "ends_at": Shuttle.trip_end(start)}


func test_one_rope() -> String:
	var area := WalkArea.get_area(LEDGE)
	var door := SideRooms.door(WAY)
	if area == null or area.problem() != "" or SideRooms.problem(door) != "":
		return "The shelf and both ends must register"
	if area.allows_pets() or area.needs_suit() or area.has_exit() or SideRooms.way_to_farm(LEDGE) != "":
		return "No pets, hazards or farm exit"
	if area.cell_to_world(area.spawn_cell) != UmbraLedge.START or SideRooms.doors_of(LEDGE).size() != 1:
		return "The moon landing and area disagree"
	for bad: Variant in [null, Vector3.INF, Vector3(35, 0, 0), Vector3(0, 2, 0)]:
		var broken := door.duplicate(true)
		broken.ends[0].spot = bad
		SideRooms.unregister(WAY)
		var why := SideRooms.problem(broken)
		SideRooms.register(door)
		if why == "":
			return "Bad deck position accepted"
	return ""


func test_clock() -> String:
	for start: float in [0.0, 5.7, 824.845]:
		var row := _trip(start)
		var begin: float = row.ends_at - 4.0 / 24.0
		var end: float = row.ends_at - 1.0 / 24.0
		if not is_equal_approx((end - begin) * GameClock.DEFAULT_SECONDS_PER_DAY, 90.0):
			return "The chord takes 90 seconds"
		for at: float in [begin - 1e-7, begin, begin + 1e-7, (begin + end) * 0.5, end - 1e-7, end, end + 1e-7]:
			var light := UmbraRing.sample(row, at)
			var dark: bool = at >= begin and at < end
			if not light.active or light.dark != dark or not is_equal_approx(light.lux, 3.0 if dark else 55000.0):
				return "Wrong boundary at %.10f" % at
			if not is_equal_approx(light.phase, clampf((at - begin) * 8.0, 0.0, 1.0)):
				return "Phase at %.10f" % at
			if light.minutes != floori(clampf((at - begin) * 384.0, 0.0, 48.0) + 1e-7):
				return "Counter at %.10f" % at
	for row: Variant in [null, {}, {"moon": "deimos", "ends_at": 0.25}, {"moon": "phobos", "ends_at": 0.25, "expedition": true},
			_trip(2.0), _trip(-1.0), _trip(NAN), _trip(INF), {"moon": "phobos", "ends_at": "0.25"}]:
		if UmbraRing.sample(row, 0.125).active:
			return "Invalid trip %s" % [row]
	return ""


const HOST := "player_1"
const GUEST := "player_2"
const PHOBOS := Shuttle.PHOBOS
const HOUR := 1.0 / 24.0
const WORLD := preload("res://tests/test_claim_world.gd")
var _swaps: Array[String] = []
var _made: Array[Node] = []


func _xz(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func _small(pits: Array[Vector3]) -> Array[Vector3]:
	var look: Dictionary = MoonGround.LOOKS[MoonGround.PHOBOS]
	var rng := RandomNumberGenerator.new()
	rng.seed = look.salt * 7919 + hash(pits)
	var out: Array[Vector3] = []
	var reach: float = look.reach
	for i: int in look.small:
		out.append(Vector3(rng.randf_range(-reach, reach), rng.randf_range(-reach, reach), lerpf(1.1, 2.4, pow(rng.randf(), 2.0))))
	return out


func _gap(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


func test_fifty_decks_clear_the_whole_rope() -> String:
	var seen := {}
	var post := _xz(UmbraLedge.deck().spot)
	var land := _xz(UmbraLedge.deck().land)
	var runs: Array[Array] = [[post, post + Vector2.LEFT * 4, 0.34], [post, land, 0.52],
		[land, land + Vector2.DOWN * 2, 0.46], [post - Vector2.RIGHT, post + Vector2.RIGHT, 0.48]]
	for i: int in 9:
		runs.append([_xz(UmbraLedge.trail(i)), _xz(UmbraLedge.trail(i + 1)), 0.21])
	var stands: Array[Vector3] = PhobosHub.SPOTS.values()
	stands.append_array([PhobosHub.ARRIVE_AT, PhobosHub.SPOTS.Hatch + PhobosHub.HATCH_ARRIVE_OFFSET])
	var blocks: Array[Rect2] = [Rect2(-9, -17.5, 22, 7)]
	for box: Array in ShuttleModel.BOXES.values():
		var size := _xz(box[1])
		blocks.append(Rect2(Vector2(-14, 1) + _xz(box[0]) - size / 2, size))
	var errors := {}
	for seed_: int in range(1, 51):
		var plan := MoonPlans.variant(PHOBOS, seed_)
		seen[plan] = true
		var pits := MoonPlans.craters(PHOBOS, seed_)
		if pits.is_empty():
			return "No pits to check"
		var small := _small(pits)
		for run: Array in runs:
			var a: Vector2 = run[0]
			var b: Vector2 = run[1]
			var w: float = run[2]
			for pit: Vector3 in pits:
				if _gap(Vector2(pit.x, pit.y), a, b) <= pit.z + MoonPlans.RIM_REACH_M + w:
					errors["Pit on outline %d at %s" % [plan, pit]] = true
			for bowl: Vector3 in small:
				if _gap(Vector2(bowl.x, bowl.y), a, b) <= bowl.z + w:
					errors["Bowl %d %s near %s" % [plan, bowl, a]] = true
			if maxf(a.length(), b.length()) + w >= PhobosWalker.EDGE_M:
				errors["Outside the deck"] = true
			if _gap(Vector2(-14, 1), a, b) <= MoonLook.CUTE_PAD_RADIUS_M + w:
				errors["Pad at %s" % a] = true
			for at: Vector3 in stands:
				if _gap(_xz(at), a, b) <= 2.0 + w:
					errors["Standing spot %s" % at] = true
			for rect: Rect2 in blocks:
				for i: int in 101:
					if rect.grow(w + 0.04).has_point(a.lerp(b, i * 0.01)):
						errors["Building or shuttle %s" % rect] = true
	if seen.size() != 3:
		return "Missing an outline"
	return str(errors.keys()) if not errors.is_empty() else ""


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _visit(check: Callable) -> String:
	var world := WORLD.new()
	var held: Dictionary = world._saved()
	var before: Array = [WalkAreaScene.area_id, WalkAreaScene.arrive_cell, GameClock.paused, GameSettings.path,
		PhobosHub.arrive_at_hatch, PhobosWalker.tethered, _tree().root.physics_object_picking, FarmCommands.remote,
		CoopWalkers.on_moon.duplicate(true), CoopSession.players.duplicate(), SceneSwitcher._flight_inbound]
	GameClock.paused = true
	GameSettings.path = "user://test_umbra_ledge.cfg"
	GameSettings.reset()
	PhobosHub.arrive_at_hatch = false
	GameState.local_player_id = HOST
	GameState.umbra_state = UmbraCase.clean()
	FarmCommands.guest = false
	CoopSession.players.assign([HOST, GUEST])
	GameClock.elapsed_days = 3.5 * HOUR
	GameState.shuttle_trips = {HOST: _trip()}
	GameState.player_places[HOST] = [PHOBOS, 0]
	GameState.player_places[GUEST] = [PHOBOS, 0]
	_swaps.clear()
	var result: Variant = await check.call()
	for node: Node in _made:
		if is_instance_valid(node):
			node.free()
	_made.clear()
	UmbraLedge.clear_return()
	CoopWalkers.forget()
	world._put_back(held)
	WalkAreaScene.area_id = before[0]
	WalkAreaScene.arrive_cell = before[1]
	GameClock.paused = before[2]
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = before[3]
	GameSettings.reset()
	PhobosHub.arrive_at_hatch = before[4]
	PhobosWalker.tethered = before[5]
	_tree().root.physics_object_picking = before[6]
	FarmCommands.remote = before[7]
	CoopWalkers.on_moon = before[8]
	CoopSession.players.assign(before[9])
	SceneSwitcher._flight_inbound = before[10]
	return result if result is String else "Scene check stopped"


func _make(path: String) -> Node3D:
	var node := (load(path) as PackedScene).instantiate() as Node3D
	node.change_scene = func(to: String) -> void: _swaps.append(to)
	_made.append(node)
	_tree().root.add_child(node)
	return node


func _ledge() -> WalkAreaScene:
	WalkAreaScene.area_id = LEDGE
	WalkAreaScene.arrive_cell = UmbraLedge.LAND
	return _make(WalkAreaScene.SCENE_PATH) as WalkAreaScene


func _click(click: Clickable) -> void:
	var event := InputEventMouseButton.new()
	event.pressed = true
	event.button_index = MOUSE_BUTTON_LEFT
	click._input_event(_tree().root.get_camera_3d(), event, click.global_position, Vector3.UP, 0)


func _button(pad: bool) -> InputEvent:
	if pad:
		var a := InputEventJoypadButton.new()
		a.button_index = JOY_BUTTON_A
		a.pressed = true
		return a
	var e := InputEventKey.new()
	e.physical_keycode = KEY_E
	e.keycode = KEY_E
	e.pressed = true
	return e


func test_there_and_back_and_console() -> String:
	return await _visit(_route)


func _can_pick(camera: Camera3D, click: Clickable, point: Vector3) -> bool:
	var pixel := camera.unproject_position(point)
	if not camera.get_viewport().get_visible_rect().has_point(pixel):
		return false
	var origin := camera.project_ray_origin(pixel)
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + camera.project_ray_normal(pixel) * 100, 8)
	ray.collide_with_areas = true
	return camera.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") == click


func test_both_ropes_take_clicks_and_show_the_current_button() -> String:
	return await _visit(_prompts)


func _prompts() -> String:
	var hub := _make(SceneSwitcher.PHOBOS_SCENE) as PhobosHub
	hub.walker.position = UmbraLedge.deck().land
	hub.camera.follow_smoothing = 0
	hub.camera._process(0)
	await _tree().physics_frame
	await _tree().physics_frame
	var signs := {}
	for sign: ZoomLabel in hub.find_children("*", "ZoomLabel", true, false):
		signs[sign.text] = sign.box_on(hub.camera)
	var title := UmbraLedge.line("title")
	if not signs.has(title) or not signs.has(PhobosHub.SIGN_BOARD) or signs[title].intersects(signs[PhobosHub.SIGN_BOARD]):
		return "The start of the trail must have its own readable sign"
	for i: int in 5:
		if not _can_pick(hub.camera, hub.rope_click, UmbraLedge.POST + Vector3(-i, 1, 0)):
			return "Deck rope misses the mouse at %d" % i
	var keyed := "%s: press %s." % [UmbraLedge.line("there"), Controls.prompt(&"interact")]
	hub._toast_left = 0.0
	hub._process(0)
	if hub._hint.text != keyed:
		return "Beside the rope the bottom line must name the key, got %s" % hub._hint.text
	hub.board_click.set_hover(true)
	hub._process(0)
	if hub._hint.text != hub.board_click.hint:
		return "The board under the mouse keeps its own words"
	hub.board_click.set_hover(false)
	hub.walker.position += Vector3(6, 0, 6)
	hub._process(0)
	if hub._hint.text != PhobosWalker.hint_text():
		return "Away from the rope the walking keys come back"
	hub.walker.position = UmbraLedge.deck().land
	hub.rope_click.set_hover(true)
	hub._process(0)
	if not hub._verb_prompt.visible or hub._verb_prompt.text != VerbPrompt.text_for("Follow rope"):
		return "The rope must name the action it takes without a pad pick"
	hub.board_click.set_hover(true)
	hub._process(0)
	hub._unhandled_input(_button(false))
	if hub._verb_prompt.visible or not _swaps.is_empty():
		return "A different hover sent us down the rope"
	hub.board_click.set_hover(false)
	hub._unhandled_input(_button(false))
	if _swaps != [WalkAreaScene.SCENE_PATH]:
		return "No keyboard entry from beside the rope"
	hub.free()
	var room := _ledge()
	await _tree().physics_frame
	await _tree().physics_frame
	var rope: Clickable = room._side_door_clicks[WAY]
	for i: int in 3:
		if not _can_pick(room.camera, rope, rope.global_position + Vector3(1.26, 0, 0.22) * i):
			return "Return rope misses the mouse at %d" % i
	Controls.pad_present_override = true
	for device: Controls.Device in [Controls.Device.PAD, Controls.Device.KEY]:
		Controls.last_device = device
		room._process(0)
		if room._hint.text != "Back to Phobos hub: press %s." % Controls.prompt(&"interact"):
			return "Return hint kept the old button"
	GameState.phone_message.emit("A message")
	room._process(0.1)
	return "" if room._hint.text == "A message" else "The rope covered a phone message"


func _route() -> String:
	var wallet := GameState.credits
	var other := _make(SceneSwitcher.DEIMOS_SCENE) as PhobosHub
	if other.rope_click != null or other.find_child("GuideRope", true, false) != null:
		return "Rope on another moon"
	other.free()
	var hub := _make(SceneSwitcher.PHOBOS_SCENE) as PhobosHub
	var click := hub.rope_click
	var landing: Vector3 = UmbraLedge.deck().land
	if click == null or click.verb != "Follow rope" or click.hint != "Rope to Loveday's Ledge" or hub._can_prompt(click):
		return "The deck sign and distant prompt"
	_click(click)
	if hub._hint.text != Shuttle.text("hub_too_far") or not _swaps.is_empty():
		return "Too far from the rope"
	hub.walker.position = landing + Vector3.UP * 10
	GameState.shuttle_trips.clear()
	_click(click)
	if hub._hint.text != Shuttle.text("not_away_text") or hub._can_prompt(click):
		return "No trip"
	GameState.shuttle_trips[HOST] = _trip()
	for field: String in ["_busy", "_leaving", "_entering_deep"]:
		hub.set(field, true)
		_click(click)
		if hub._can_prompt(click) or not _swaps.is_empty():
			return "Blocked by " + field
		hub.set(field, false)
	if not hub._can_prompt(click):
		return "Flat reach"
	await _tree().physics_frame
	await _tree().physics_frame
	var head := click.global_position + Vector3.UP * 0.79
	var ray := PhysicsRayQueryParameters3D.create(head + hub.camera.basis.z * 20, head, 8)
	ray.collide_with_areas = true
	if hub.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") != click:
		return "The mouse cannot reach the top of the sign"
	var old := WalkAreaScene.area_id
	var cell := WalkAreaScene.arrive_cell
	for method: int in 3:
		if method == 0:
			_click(click)
		else:
			hub._pad_pointer.selected = click
			hub._unhandled_input(_button(method == 2))
		_click(click)
		if _swaps != [WalkAreaScene.SCENE_PATH] or WalkAreaScene.area_id != LEDGE or WalkAreaScene.arrive_cell != UmbraLedge.LAND:
			return "Deck method %d did not swap exactly once" % method
		if method < 2:
			UmbraLedge.cancel_entry(hub, old, cell)
			if not hub._can_prompt(click) or WalkAreaScene.area_id != old or WalkAreaScene.arrive_cell != cell:
				return "Failed entry"
			_swaps.clear()
	hub.free()
	_swaps.clear()
	var room := _make(WalkAreaScene.SCENE_PATH) as WalkAreaScene
	var rope: Clickable = room._side_door_clicks[WAY]
	room.walker.position = Vector3.ZERO
	_click(rope)
	if room._hint.text != "Too far." or not room.nearest_target().is_empty() or not _swaps.is_empty():
		return "Far shelf click"
	room.walker.position = UmbraLedge.START
	if room.nearest_target().is_empty():
		return "No return from landing"
	room._busy = true
	_click(rope)
	room._busy = false
	if not _swaps.is_empty():
		return "Busy return"
	room.walker.position = room.area.cell_to_world(UmbraLedge.ROPE) + UmbraLedge.SHELF_STEP * 2 + Vector3.RIGHT * 0.6
	room._toast_left = 0
	room._process(0)
	if room.nearest_target().is_empty() or room._hint.text != rope.hint:
		return "The return prompt disappears beside the last post"
	for method: int in 3:
		if method == 0:
			_click(rope)
		else:
			room._unhandled_input(_button(method == 2))
		room.leave()
		if _swaps != [SceneSwitcher.PHOBOS_SCENE] or not UmbraLedge.returning:
			return "Return method %d" % method
		if method < 2:
			room.ledge.cancel()
			if room._leaving or UmbraLedge.returning:
				return "Failed return"
			_swaps.clear()
	room.free()
	_swaps.clear()
	hub = _make(SceneSwitcher.PHOBOS_SCENE) as PhobosHub
	if hub.walker.position != landing or UmbraLedge.returning or PhobosHub.arrive_at_hatch or not UmbraRing.local().dark:
		return "Wrong return spot or lost sky"
	if not is_equal_approx((hub.get_node("Sun") as DirectionalLight3D).light_energy, 1.1):
		return "The shadow followed us"
	hub.walker.position = PhobosHub.SPOTS.Console
	_click(hub.console_click)
	if _swaps != [SceneSwitcher.FARM_SCENE] or GameState.credits != wallet or GameState.shuttle_trips.has(HOST):
		return "The same console brings us home free"
	return ""


func test_mid_dark_home() -> String:
	return await _visit(_home)


func _home() -> String:
	var wallet := GameState.credits
	for expiry: bool in [false, true]:
		GameClock.elapsed_days = 3.5 * HOUR
		GameState.shuttle_trips[HOST] = _trip()
		GameState.player_places[HOST] = [PHOBOS, 0]
		var room := _ledge()
		if not UmbraRing.local().dark or room.nearest_target().is_empty():
			return "Must start in totality at the rope"
		if expiry:
			GameClock.elapsed_days = 6.1 * HOUR
			GameState._end_due_trips()
		else:
			GameState.shuttle_home(HOST)
		GameState.shuttle_trips_changed.emit()
		room.use_nearest()
		room._process(5.0)
		if _swaps != [SceneSwitcher.FARM_SCENE] or GameState.credits != wallet or UmbraLedge.returning:
			return "Lost trip while dark must go home once, got %s" % [_swaps]
		var cam := room.camera
		var sound: Node = room.get_node("PlaceSounds")
		var beads: Node = room.ledge.get_node("Beads")
		room.free()
		if is_instance_valid(cam) or is_instance_valid(sound) or is_instance_valid(beads) or CoopWalkers.on_moon.has(HOST):
			return "Ledge leaked into the next trip"
		_swaps.clear()
	return ""


func test_grace_after_a_swap() -> String:
	return await _visit(_grace)


func test_recall_during_a_failed_return_and_a_new_booking() -> String:
	return await _visit(_interrupted)


func _interrupted() -> String:
	FarmCommands.guest = true
	GameState.local_player_id = GUEST
	GameState.shuttle_trips[GUEST] = _trip()
	var room := _ledge()
	room.use_nearest()
	GameState.shuttle_trips.erase(GUEST)
	GameState.shuttle_trips_changed.emit()
	room.ledge.cancel()
	GameState.shuttle_trips_changed.emit()
	if _swaps != [SceneSwitcher.PHOBOS_SCENE, SceneSwitcher.FARM_SCENE] or UmbraLedge.returning:
		return "A failed swap forgot the guest was recalled"
	room.free()
	_swaps.clear()
	GameState.shuttle_trips[GUEST] = _trip()
	room = _ledge()
	room.use_nearest()
	room.free()
	GameState.shuttle_trips[GUEST] = _trip(HOUR)
	var hub := _make(SceneSwitcher.PHOBOS_SCENE) as PhobosHub
	if hub.walker.position != PhobosHub.ARRIVE_AT or UmbraLedge.returning:
		return "The new booking inherited the old rope landing"
	return ""


func _grace() -> String:
	GameState.shuttle_trips.clear()
	var room := _ledge()
	room._process(PhobosHub.GRACE_S + 0.1)
	if _swaps != [SceneSwitcher.FARM_SCENE]:
		return "Missed end during entry"
	room.free()
	_swaps.clear()
	FarmCommands.guest = true
	GameState.local_player_id = GUEST
	var asks: Array[Array] = []
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		asks.append([action, args])
		return null if asks.size() == 1 else Shuttle.text("not_away_text")
	room = _ledge()
	room._process(2.9)
	if not asks.is_empty() or not _swaps.is_empty():
		return "No grace"
	room._process(0.2)
	if asks != [[&"report_place", [PHOBOS, 0]]] or not _swaps.is_empty():
		return "Silence is not a recall"
	room._process(3.1)
	if asks.size() != 2 or _swaps != [SceneSwitcher.FARM_SCENE]:
		return "Never got the row"
	room.free()
	_swaps.clear()
	room = _ledge()
	GameState.shuttle_trips[GUEST] = _trip()
	GameState.shuttle_trips_changed.emit()
	room._process(3.1)
	if not room.ledge.seen or not _swaps.is_empty():
		return "A late guest row"
	room.leave()
	GameState.shuttle_trips.clear()
	GameState.shuttle_trips_changed.emit()
	if UmbraLedge.returning:
		return "Home during return left a landing"
	room.free()
	_swaps.clear()
	var hub := _make(SceneSwitcher.PHOBOS_SCENE) as PhobosHub
	hub._process(3.1)
	return "" if _swaps == [SceneSwitcher.FARM_SCENE] else "Hub missed the end"


func _count(node: Node) -> int:
	var tris := 0
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null or part.get_viewport() != node.get_viewport() or node is WalkAreaScene and (node as WalkAreaScene).walker.is_ancestor_of(part):
			continue
		tris += part.mesh.get_faces().size() / 3
	for batch: MultiMeshInstance3D in node.find_children("*", "MultiMeshInstance3D", true, false):
		if batch.get_viewport() != node.get_viewport():
			continue
		tris += batch.multimesh.instance_count * batch.multimesh.mesh.get_faces().size() / 3
	return tris


func test_the_actual_shelf() -> String:
	return await _visit(_shelf)


func _shelf() -> String:
	var room := _ledge()
	var ledge := room.ledge
	var walker := room.walker
	walker.set_physics_process(false)
	await _tree().physics_frame
	await _tree().physics_frame
	if walker.moon != PHOBOS or walker.stamina != null or walker.has_node("Torch") or room.has_node("Floor"):
		return "Wrong walker or light"
	if room.find_children("*", "PlaceSounds", true, false).size() != 1 or PlaceSounds.air_of(room) != &"suit":
		return "One suit background"
	var sound := room.get_node("PlaceSounds") as PlaceSounds
	walker.velocity = Vector3.UP
	sound._process(0.5)
	walker.velocity = Vector3.ZERO
	if sound._in_air_s < 0.5 or not sound._table.has(&"land") or sound._table.has(&"step"):
		return "Listen for a moon landing instead of footsteps in midair"
	if room.find_children("*", "MeshInstance3D", true, false).is_empty() or room.find_children("CrawlGround*", "MeshInstance3D", true, false).size() != 1:
		return "One shelf"
	var total := _count(room)
	if total > 40000 or total < 9000:
		return "Ledge triangles %d" % total
	var floor_count := 0
	for key: String in ["CrawlGround", "BrokenRim", "Rail", "BenchWest", "BenchEast", "Staff", "Hoods", "Beads"]:
		var mesh := (ledge.get_node(key) as MeshInstance3D).mesh
		var count := mesh.get_faces().size() / 3
		if key in ["CrawlGround", "BrokenRim", "Rail"]:
			floor_count += count
		elif key.begins_with("Bench") or key == "Staff":
			if count > 3000:
				return "Over budget " + key
	if floor_count > 14000:
		return "Floor and rail %d" % floor_count
	var ground: Mesh = ledge.get_node("CrawlGround").mesh
	var arrays: Array = ground.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var deep := 0
	var slopes := 0
	var sample := 0
	var space := room.get_world_3d().direct_space_state
	for i: int in verts.size():
		var p := verts[i]
		if p.y < -2:
			deep += 1
		if normals[i].y < 0.93 and p.y > 0:
			slopes += 1
		if absf(p.x) > 6 or absf(p.z) > 5 or i % 3 or room.area.is_solid(room.area.world_to_cell(p)):
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.045, p - Vector3.UP * 0.045, 1))
		if hit.is_empty() or absf(hit.position.y - p.y) > 0.01:
			return "No collision on the drawn surface at %s" % p
		sample += 1
	if sample < 100 or deep < 50 or slopes < 12 or UmbraLedge.height(-4, -1) + 0.28 >= UmbraLedge.height(-2, -1):
		return "No scoops, normals or falling lip"
	var walls := {}
	for shape: CollisionShape3D in ledge.body.get_children():
		if shape.shape is BoxShape3D and (shape.shape as BoxShape3D).size.y > 1:
			walls[room.area.world_to_cell(shape.position)] = true
	for y: int in room.area.height():
		for x: int in room.area.width():
			var cell := Vector2i(x, y)
			for step: Vector2i in CrawlGround.AROUND:
				if room.area.is_solid(cell) and not room.area.is_solid(cell + step) and not walls.has(cell):
					return "Gap in rim %s" % cell
	var quadrants := {}
	for p: Vector3 in ledge.lamps:
		quadrants[_xz(p).sign()] = true
		if _xz(p).distance_to(Vector2(4, -4)) < 0.63 or (absf(p.x) < 5.36 and absf(p.z - 2.05) < 0.83):
			return "A hood overlaps a seat or the staff"
		for i: int in 12:
			var q := _xz(p) + Vector2.from_angle(i * TAU / 12) * 0.2
			if absf(UmbraLedge.height(q.x, q.y) - p.y) > 0.15:
				return "Floating lamp at %s" % p
	if ledge.lamps.size() < 14 or quadrants.size() < 4 or not ledge.get_node("Beads").material_override.emission_enabled:
		return "The viewing place needs a ring of hooded beads"
	var high: float = CoopWalkers.moon_rooms()[UmbraLedge.ROOM]["high"]
	var top := Vector3.ZERO
	for x: int in range(-100, 101):
		for z: int in range(-80, 81):
			var at := Vector3(x, 0, z) * 0.1
			if room.area.is_solid(room.area.world_to_cell(at)):
				continue
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 6, at, 1))
			if not hit.is_empty() and hit.position.y > top.y:
				top = hit.position
	if top.y < 2.0:
		return "The staff should be the highest thing to stand on, found %s" % top
	walker.set_tether(false)
	walker.position = top + Vector3.UP * 0.05
	walker.velocity = Vector3.ZERO
	for i: int in 30:
		walker.walk(Vector3.ZERO, 1.0 / 60)
	if walker.position.y < top.y - 0.1:
		return "Slid off the staff"
	var leap := 0.0
	for i: int in 240:
		walker.walk(Vector3.ZERO, 1.0 / 60, i == 0)
		leap = maxf(leap, walker.position.y)
	if leap < top.y + 1.0 or leap > high - 0.5:
		return "The host's height limit %.1f m must clear a jump to %.2f m" % [high, leap]
	walker.position = UmbraLedge.START
	walker.velocity = Vector3.ZERO
	walker.set_tether(true)
	for i: int in 220:
		walker.walk(Vector3.FORWARD, 1.0 / 60)
	if walker.position.z > -5.5 or walker.position.z < -6.55:
		return "The middle should be clear to the rail, stopped at %s" % walker.position
	for tether: bool in [false, true]:
		walker.set_tether(tether)
		walker.position = UmbraLedge.START
		walker.velocity = Vector3.ZERO
		var peak := 0.0
		for i: int in 200:
			walker.walk(Vector3.BACK, 1.0 / 60, i == 4)
			peak = maxf(peak, walker.position.y)
			if walker.position.z > 6.71 or walker.position.y < 0:
				return "Off the front"
		if (peak > 1.0) == tether or walker.position.z < 5.0 or room.nearest_target().is_empty():
			return "Walk or hop to rope %s %s" % [peak, walker.position]
	return ""


func test_staggered_local_skies() -> String:
	return await _visit(_staggered)


func _staggered() -> String:
	for order: Array in [[HOST, GUEST], [GUEST, HOST]]:
		GameState.shuttle_trips.clear()
		for id: String in order:
			GameState.shuttle_trips[id] = _trip(2.0 * HOUR if id == HOST else 0.0)
		for id: String in [HOST, GUEST]:
			GameState.local_player_id = id
			FarmCommands.guest = id == GUEST
			var room := _ledge()
			var sun := room.get_node_or_null("Sun") as DirectionalLight3D
			var rim := room.camera.get_node_or_null("Umbra/Annulus") as MeshInstance3D
			if sun == null or rim == null:
				return "Missing light or annulus"
			if rim.visible != (id == GUEST) or is_zero_approx(sun.light_energy) != (id == GUEST):
				return "Wrong local sky for %s with %s first" % [id, order[0]]
			GameState.shuttle_trips[id] = _trip()
			room._process(0)
			if not rim.visible or not room.get_node("UI/Eclipse").text.contains("darkness   24"):
				return "A party with the same end should see the same middle"
			GameState.shuttle_trips[id] = _trip(2.0 * HOUR if id == HOST else 0.0)
			room.free()
	return ""


func test_umbra_light_and_the_limb() -> String:
	return await _visit(_light)


func _light() -> String:
	var room := _ledge()
	var sun := room.get_node_or_null("Sun") as DirectionalLight3D
	if sun == null:
		return "No sunlight"
	var env: Environment = room.get_node("Sky").environment
	if not env.adjustment_enabled or not is_equal_approx(sun.shadow_blur, CuteLook.SHADOW_BLUR):
		return "The ledge needs its own camera lighting"
	var preview := room.find_child("StudioEnv", true, false) as WorldEnvironment
	if preview == null or preview.environment == env or preview.environment.adjustment_enabled:
		return "The walking camera changed the suit preview"
	var sky: Node3D = room.camera.get_node("Umbra")
	var disk: MeshInstance3D = sky.get_node("Mars")
	var stars: MeshInstance3D = sky.get_node("Stars")
	var rim: MeshInstance3D = sky.get_node("Annulus")
	var counter: Label = room.get_node("UI/Eclipse")
	var mat := rim.material_override as ShaderMaterial
	var across := (rim.transform * rim.get_aabb()).size.x
	if not is_equal_approx((across - disk.scale.x * 2.0) * 2.5, 0.78):
		return "The drawn atmosphere is three times its angular thickness"
	if rim.mesh.get_faces().size() / 3 > 2000 or stars.mesh.get_faces().size() < 90:
		return "Sky budget or empty stars"
	var box := disk.transform * disk.get_aabb()
	for aspect: float in [16.0 / 9, 21.0 / 9]:
		var half := Vector2(aspect, 1) * room.camera.size * 0.5
		if not is_equal_approx(box.size.x, box.size.y) or box.end.y > half.y or box.position.y < 0 or box.end.x > half.x:
			return "Mars out of frame %s" % box
		for p: Vector3 in [Vector3(0, 0, 7), Vector3(4, 3.6, -4), Vector3(-8, 3.2, -4)]:
			var view := room.camera.to_local(p)
			if absf(view.y) >= half.y or absf(view.x) >= half.x or view.y >= box.position.y:
				return "Exit or staff out of frame %s" % view
	var fixed := disk.global_transform
	var last_energy := 0.0
	for reduced: bool in [false, true]:
		GameSettings.set_reduced_effects(reduced)
		GameClock.elapsed_days = 2.0 * HOUR - 0.5 / GameClock.DEFAULT_SECONDS_PER_DAY
		room._process(0.1)
		if sun.light_energy <= 0 or sun.light_energy >= 1.1 or (reduced and sun.light_energy >= last_energy):
			return "Final second does not ease out"
		last_energy = sun.light_energy
		var previous := Vector2.ZERO
		for phase: float in [0.0, 0.03, 0.5, 0.99, 1.0, 1.1]:
			GameClock.elapsed_days = (2.0 + 3.0 * phase) * HOUR
			room._process(0.01)
			var dark := phase < 1
			var visible := dark and phase > 0
			if rim.visible != visible or stars.visible != visible or is_zero_approx(sun.light_energy) != dark:
				return "Sky output at phase %s" % phase
			if dark and (env.ambient_light_energy < 0.12 or env.ambient_light_energy > 0.25 or env.ambient_light_color.r <= env.ambient_light_color.b):
				return "Faces lost their rust light"
			if visible:
				var blue: Vector2 = mat.get_shader_parameter(&"blue")
				if not is_equal_approx(blue.length(), 1) or blue.distance_to(previous) < 0.7:
					return "Blue stayed still"
				previous = blue
				room._process(100)
				if mat.get_shader_parameter(&"blue") != blue or not is_zero_approx(sun.light_energy):
					return "Paused clock drift"
			if not dark and (sun.light_energy < 1.0 or env.ambient_light_energy < 0.5 or not counter.text.contains("darkness   48")):
				return "Day did not return"
		var previous_sun := 0.0
		var previous_rim := 1.0
		for frame: int in range(1, 61):
			GameClock.elapsed_days = 5.0 * HOUR - (1.0 - frame / 60.0) / GameClock.DEFAULT_SECONDS_PER_DAY
			room._process(0)
			var power: float = mat.get_shader_parameter(&"power")
			if sun.light_energy < previous_sun or power > previous_rim or sun.light_energy - previous_sun > 0.05 or previous_rim - power > 0.05:
				return "A flash at the end of the eclipse"
			previous_sun = sun.light_energy
			previous_rim = power
		room.walker.position = Vector3(-5, 1, -2)
		room.camera._process(2.0)
		if not disk.global_transform.is_equal_approx(fixed):
			return "Mars moved"
	GameClock.elapsed_days = 3.5 * HOUR
	for row: Dictionary in [{"moon": Shuttle.DEIMOS, "ends_at": 0.25}, {"moon": PHOBOS, "ends_at": 0.25, "expedition": true}, {}]:
		GameState.shuttle_trips[HOST] = row
		room._process(0.0)
		if counter.visible or rim.visible or stars.visible or sun.light_energy < 1.0:
			return "Stale totality"
	return ""


func test_same_scatter_off_the_rope() -> String:
	return await _visit(_scatter)


func _scatter() -> String:
	var hub := _make(SceneSwitcher.PHOBOS_SCENE) as PhobosHub
	var clear: Array[Vector3] = [PhobosHub.ARRIVE_AT, PhobosHub.SPOTS.Hatch + PhobosHub.HATCH_ARRIVE_OFFSET]
	clear.append_array(PhobosHub.SPOTS.values())
	var before := Node3D.new()
	_made.append(before)
	# Stones sit on the ground's own slopes, so the other scatter gets the same ground.
	var ground := MeshInstance3D.new()
	ground.name = "Relief"
	ground.mesh = (hub.get_node("Relief") as MeshInstance3D).mesh
	before.add_child(ground)
	var old := MoonLook.add_regolith_scatter(before, MoonLook.SCATTER_SEED_PHOBOS, MoonLook.SCATTER_DRIFTS_PHOBOS,
		MoonLook.SCATTER_ROCKS_PHOBOS, MoonLook.DRIFT_PHOBOS, MoonLook.DRIFT_PHOBOS_LIGHT, MoonLook.PHOBOS_BOULDER,
		MoonLook.PHOBOS_RIM, clear, false)
	var fixed: Array[Transform3D] = []
	for rock: MeshInstance3D in old.find_children("*", "MeshInstance3D", true, false):
		fixed.append(rock.transform)
	var same := 0
	var slab := Transform3D(SlabProp.TURN, SlabProp.SITE).inverse()
	for rock: MeshInstance3D in hub.get_node("RegolithScatter").find_children("*", "MeshInstance3D", true, false):
		var box := rock.transform * rock.get_aabb()
		var under_slab := SlabProp.FOOT.intersects(slab * rock.transform * rock.get_aabb())
		if rock.visible == (UmbraLedge._overlaps(box) or under_slab) or not fixed.any(func(t: Transform3D) -> bool: return t.is_equal_approx(rock.transform)):
			return "Scatter moved or blocked the rope"
		same += 1
	if same == 0:
		return "Empty scatter"
	var trail: Array = hub.get_node("ZoneTrail").get_meta(ZoneTrail.PLACED_META)
	if trail.is_empty():
		return "No approach to the other sites"
	for dash: Transform3D in trail:
		if _gap(_xz(dash.origin), _xz(UmbraLedge.POST), _xz(UmbraLedge.POST) + Vector2.LEFT * 4) < 1.0:
			return "The old trail crosses the rope"
	var expected := {}
	var kept := {}
	for seed_: int in range(1, 51):
		var list := ZoneScatter.zone_props(PHOBOS, 0, seed_, 0)
		for prop: Dictionary in list:
			var pos := _xz(ZoneScatter.world_position(prop, ZoneScatter.MOON_GRID_SIZE))
			if UmbraLedge.clear_of_rope(prop):
				kept[pos] = true
				if _gap(pos, _xz(UmbraLedge.POST), _xz(UmbraLedge.POST) + Vector2.LEFT * 4) <= 0.3:
					return "A stone under a post"
			if pos.distance_to(_xz(UmbraLedge.POST)) > 20:
				expected[pos] = true
	if expected.is_empty() or not kept.has_all(expected.keys()):
		return "The rest of the deck changed"
	# None of the moon's own stones reaches the rope today, so put one there and one well away.
	var stones: Array[MeshInstance3D] = []
	for at: Vector3 in [UmbraLedge.deck().spot, UmbraLedge.deck().spot + Vector3.RIGHT * 30]:
		var stone := MeshInstance3D.new()
		stone.mesh = BoxMesh.new()
		stone.position = at
		hub.get_node("RegolithScatter").add_child(stone)
		stones.append(stone)
	UmbraLedge.mount(hub)
	if stones[0].visible or not stones[1].visible:
		return "A stone in the rope's way must go, and only that one"
	return ""


func test_reload_skip_and_suppress() -> String:
	return await _visit(_reload)


func _reload() -> String:
	GameState.umbra_state.stage = "centered"
	var room := _ledge()
	var first := room.ledge.ring
	if not first.ring.visible or not is_equal_approx(first.light.phase, 0.5):
		return "The story cannot switch off a day trip"
	room.free()
	GameState.umbra_state.stage = "sided"
	room = _ledge()
	var sky := room.ledge.ring
	if is_instance_valid(first) or not sky.ring.visible or not is_equal_approx(sky.light.phase, 0.5):
		return "Re-entry should seek immediately"
	sky.suppressed = true
	room._process(0)
	if sky.counter.visible or sky.ring.visible or sky.sun.light_energy < 1:
		return "The later visit needs an explicit override"
	sky.suppressed = false
	GameClock.elapsed_days = 0
	room._process(0)
	var color := sky.sun.light_color
	var energy := sky.sky.environment.ambient_light_energy
	GameClock.elapsed_days = 5.25 * HOUR
	room._process(0)
	if sky.ring.visible or not sky.sun.light_color.is_equal_approx(color) or not is_equal_approx(sky.sky.environment.ambient_light_energy, energy):
		return "A jump past it should be day"
	GameClock.elapsed_days = 3.5 * HOUR
	room._process(0)
	if sky.sun.light_color.is_equal_approx(color) or not sky.ring.visible:
		return "A jump into darkness"
	room.leave()
	GameState.farm_loaded.emit()
	if UmbraLedge.returning:
		return "A load kept the return landing"
	return ""


func test_the_music_hears_the_dark_on_the_ledge() -> String:
	return await _visit(_quiet)


func _quiet() -> String:
	var room := _ledge()
	var was: Node = _tree().current_scene
	var volume: float = GameSettings.music_volume()
	GameSettings.set_music_volume(0.5)
	var world_seed: int = GameState.world_seed
	while StormLook.storm_today():  # a storm on the farm quiets the music by itself
		GameState.world_seed += 1
	_tree().current_scene = room
	QuietMusic.reset()
	QuietMusic.set_process(false)
	QuietMusic.stream = load(QuietMusic._file("moon"))
	QuietMusic.left = 100.0
	QuietMusic._track = "moon"
	QuietMusic.play()
	var problem := ""
	for row: Array in [[3.5, 0.0], [5.1, 1.0], [3.5, 0.0]]:
		GameClock.elapsed_days = row[0] * HOUR
		room._process(0.01)
		QuietMusic._process(1.0)
		if problem == "" and (not QuietMusic.playing or QuietMusic._share != row[1]):
			problem = "At hour %s the music is at %s." % [row[0], QuietMusic._share]
	room.free()  # left in the dark
	QuietMusic._process(1.0)
	if problem == "" and QuietMusic._share != 1.0:
		problem = "The dark outlived the ledge."
	QuietMusic.reset()
	QuietMusic.set_process(true)
	GameState.world_seed = world_seed
	GameSettings.set_music_volume(volume)
	_tree().current_scene = was
	return problem
