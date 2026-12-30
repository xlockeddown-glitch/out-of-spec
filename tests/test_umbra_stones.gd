extends RefCounted
## Slice 565: the Umbra Society's three standing stones, the rover that drives there,
## the light, the Sun card, the meters, saves, 02:00, UmbraRideUI and triangle budgets.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const Meters: GDScript = preload("res://tests/test_umbra_meters.gd")
const Pages: GDScript = preload("res://tests/test_umbra_pages.gd")
const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const PadTest: GDScript = preload("res://tests/test_burrow_bed_ui.gd")

const DAY_S: float = GameClock.DEFAULT_SECONDS_PER_DAY
const NOON: float = Meters.NOON

var _meters: RefCounted = Meters.new()
var _pages: RefCounted = Pages.new()
var _world: RefCounted = ClaimWorld.new()


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _root() -> Window:
	return _tree().root


func _frames(count: int = 3) -> void:
	for i: int in count:
		await _tree().process_frame


func _visit(area_id: String) -> WalkAreaScene:
	WalkAreaScene.area_id = area_id
	WalkAreaScene.arrive_cell = Vector2i(-1, -1)
	var scene: WalkAreaScene = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	_root().add_child(scene)
	return scene


func test_areas_doors_reach_and_no_fighting_targets() -> String:
	for post: int in UmbraStone.ID:
		var area_id: String = UmbraStone.id_of(post)
		if UmbraStone.post_of(area_id) != post or UmbraStone.post_of("other") != -1:
			return "Bad id/post mapping for %d." % post
		var area: WalkArea = WalkArea.get_area(area_id)
		if area == null or not area.no_hatch or area.problem() != "":
			return "Bad area %s: %s." % [area_id, area.problem() if area != null else "null"]
		if not area.is_solid(UmbraStone.STONE):
			return "Stone cell must be solid in %s." % area_id
		for cell: Vector2i in [UmbraStone.SHELF, UmbraStone.CARD, UmbraStone.ROVER, UmbraStone.LAND]:
			if area.is_solid(cell):
				return "Spot %s is solid in %s." % [cell, area_id]
		var seen: Dictionary[Vector2i, bool] = { UmbraStone.LAND: true }
		var todo: Array[Vector2i] = [UmbraStone.LAND]
		while not todo.is_empty():
			var cur: Vector2i = todo.pop_front()
			for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var nxt: Vector2i = cur + step
				if not seen.has(nxt) and not area.is_solid(nxt):
					seen[nxt] = true
					todo.append(nxt)
		for cell: Vector2i in [UmbraStone.SHELF, UmbraStone.CARD, UmbraStone.ROVER]:
			if not seen.has(cell):
				return "Spot %s unreachable from landing in %s." % [cell, area_id]
		var spots: Array[Vector2i] = [UmbraStone.SHELF, UmbraStone.CARD, UmbraStone.ROVER]
		for i: int in spots.size():
			for j: int in range(i + 1, spots.size()):
				if area.cell_to_world(spots[i]).distance_to(area.cell_to_world(spots[j])) < WalkArea.REACH_M:
					return "Spots %s and %s fight for prompt in %s." % [spots[i], spots[j], area_id]
		var entry: Dictionary = SideRooms.door(UmbraStone.way(post))
		if entry.is_empty() or SideRooms.problem(entry) != "":
			return "Bad side door for %s: %s." % [area_id, SideRooms.problem(entry)]
		if not SideRooms.is_open_from(entry, area_id, GameState):
			return "Going back from %s must never ask open." % area_id
	return ""


## "" when the ride is refused with that very line and no way is opened.
func _refused(post: int, said: String, who: String = "") -> String:
	var ways: Dictionary = CoopWalkers._side_passes.duplicate(true)
	var answer: Dictionary = GameState.umbra_ride(post, who)
	if said == "" or answer.ok or answer.line != said or CoopWalkers._side_passes != ways:
		return " Ride %d wanted '%s', got %s." % [post, said, answer]
	return ""


func test_ride_refusals_and_running_farm_camp() -> String:
	var saved: Dictionary = _world._saved()
	var farm: Node = await _world._open_farm()
	var why: String = ""
	var state: Dictionary = UmbraCase.clean()
	state["stage"] = "viewed"
	GameState.umbra_state = state
	GameState.umbra_changed.emit()
	await _frames(6)
	var spot: Vector2 = UmbraStone.stand_spot()
	var ask := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.6
	ask.shape = cap
	ask.transform.origin = ClaimPatch.ground(spot) + Vector3.UP * 0.9
	if not farm._rover.get_world_3d().direct_space_state.intersect_shape(ask).is_empty():
		why = "Rover stand spot is not free for the player's capsule."
	await _world._stand(spot)
	var before_rover: Variant = farm._rover.global_transform
	if _refused(UmbraSky.EAST, UmbraStone.line("shut")) != "":
		why += " Ride should be shut before 'blinked'."
	state["stage"] = "blinked"
	GameState.umbra_state = state
	GameState.umbra_changed.emit()
	if not UmbraStone.is_open(GameState) or farm._umbra_target().get("umbra", "") != "rover":
		why += " Rover should take prompt when open at stand spot."
	await _world._stand(UmbraMeters.rack_at())
	if farm._umbra_target().get("umbra", "") != "rack":
		why += " Rover must not steal prompt from rack."
	# Nor from the Sun card, the board, or anybody who stands in the camp.
	for i: int in 30:
		await _tree().physics_frame  # The camp's people come in once their ground is clear.
	await _frames(2)
	var others: Array = [["card", UmbraMeters.card_at()], [UmbraQuests.BOARD, UmbraQuests.spot(UmbraQuests.BOARD)]]
	for i: int in farm._society.people.size():
		if farm._society.people[i].visible:
			others.append([i, UmbraQuests.spot(i)])
	if others.size() < 3:
		why += " Nobody is in the camp to test (%d)." % farm._society.people.size()
	for other: Array in others:
		await _world._stand(other[1])
		if str(farm._umbra_target().get("umbra", "")) == "rover":
			why += " Rover steals the prompt from %s." % other[0]
	await _world._stand(spot)
	var who: String = GameState.local_player_id
	GameState.robots["test_bot"] = {}
	for bad_who: String in [GameState.MANAGER_ID, "absent", "test_bot"]:
		why += _refused(UmbraSky.EAST, UmbraMeters.line("players_only"), bad_who)
	GameState.robots.erase("test_bot")
	for bad_post: int in [-1, UmbraSky.CAMP, UmbraSky.FLAG + 1]:
		why += _refused(bad_post, UmbraStone.line("bad_stone"))
	why += _refused(UmbraSky.FLAG, UmbraStone.line("shut"))
	await _world._stand(spot + Vector2(3.5, 0.0))
	why += _refused(UmbraSky.EAST, UmbraMeters.line("too_far"))
	CoopWalkers.out.erase(who)
	why += _refused(UmbraSky.EAST, UmbraMeters.line("on_foot"))
	await _world._stand(spot)
	CoopWalkers.enter_area(who, AiringCupboard.ID)
	why += _refused(UmbraSky.EAST, UmbraMeters.line("on_foot"))
	CoopWalkers.leave_area(who)
	await _world._stand(spot)
	FarmCommands.guest = true
	why += _refused(UmbraSky.EAST, UmbraMeters.line("not_host"))
	FarmCommands.guest = false
	GameState.umbra_state.merge({"flag": 0.5, "flag_pass": 3}, true)
	for post: int in UmbraStone.ID:
		var answer: Dictionary = GameState.umbra_ride(post)
		if not answer.ok:
			why += " Refused valid ride to %d: %s" % [post, answer]
		CoopWalkers.enter_area(who, UmbraStone.id_of(post))
		CoopWalkers.leave_area(who)
		await _world._stand(spot)
	if farm._rover.global_transform != before_rover:
		why += " Farm rover moved."
	_world._end_farm(farm)
	_world._put_back(saved)
	CoopWalkers.forget()
	return why


func test_at_card_and_light_continuity() -> String:
	var k: int = 31
	var mid: float = UmbraSky.middle_h(k) / GameClock.HOURS_PER_DAY
	for sec_i: int in range(-40, 41):
		var days: float = mid + float(sec_i) * 0.5 / DAY_S
		for post: int in UmbraSky.POSTS:
			var s: float = UmbraPass.share(days, post)
			var card: Dictionary = UmbraPass.at_card(days, post)
			if s >= 1.0:
				if not card.is_empty():
					return "Card not empty outside pass for post %d." % post
			else:
				if card.is_empty():
					return "Card empty during pass for post %d." % post
				var lost: float = UmbraSky.loss((card["at"] as Vector2).length())
				if absf(lost - (1.0 - s)) > 1e-6:
					return "Loss mismatch at post %d: %.6f vs %.6f." % [post, lost, 1.0 - s]
		# The camp's card by slice 562's own sum.
		var window: int = UmbraPass._window(days)
		var before := Vector2(-UmbraSky.num("sky/speed_km_s") * UmbraPass._seconds_from(window, days), UmbraSky.middle_km(UmbraSky.pass_of(window)))
		if UmbraPass.share(days) < 1.0 and UmbraPass.at_card(days)["at"] != before:
			return "The camp's card moved: %s, not %s." % [UmbraPass.at_card(days)["at"], before]
	# At the camp's middle of pass 1 (8.5 km south) Phobos is still coming in from the right at the East
	# Stone, 24 km on; north is down on the card, so from the North Stone it stands high, from the South low.
	for row: Array in [[UmbraSky.CAMP, Vector2(0, -8.5)], [UmbraSky.EAST, Vector2(24, -8.5)], [UmbraSky.NORTH, Vector2(0, -18.5)], [UmbraSky.SOUTH, Vector2(0, 1.5)]]:
		var at: Vector2 = UmbraPass.at_card(mid, row[0])["at"]
		if at.distance_to(row[1]) > 0.01:
			return "Post %d's card has Phobos at %s, not %s." % [row[0], at, row[1]]
	# Ground and ridge light continuity at 60 fps during a pass.
	var held_days: float = GameClock.elapsed_days
	var dt: float = 1.0 / 60.0
	for post: int in UmbraStone.ID:
		var prev_g: float = UmbraPass.share(mid - 30.0 / DAY_S, post)
		var prev_r: float = UmbraStonePlace.ridge_ratio(mid - 30.0 / DAY_S, post) * prev_g
		for step: int in 3600:
			var d: float = mid + (-30.0 + float(step) * dt) / DAY_S
			var g: float = UmbraPass.share(d, post)
			var r: float = UmbraStonePlace.ridge_ratio(d, post) * g
			if absf(g - prev_g) > 0.05 or absf(r - prev_r) > 0.05:
				GameClock.elapsed_days = held_days
				return "Light jump > 0.05 at post %d." % post
			prev_g = g
			prev_r = r
	GameClock.elapsed_days = held_days
	return ""


func test_meters_at_stones_and_strips_for_all_posts() -> String:
	return _meters._alone(func(farm: GameStateScript, walkers: Node, _heard: Array[int]) -> String:
		var who: String = farm.local_player_id
		var state: Dictionary = UmbraCase.clean()
		state["stage"] = "viewed"
		farm.umbra_state = state
		_meters._stand(walkers, who, UmbraMeters.rack_at())
		if not UmbraMeters.place_of(farm.umbra_state, UmbraSky.EAST).is_finite() or not farm.umbra_set(UmbraSky.EAST, true).ok:
			return "B should be at rack before 'blinked'."
		farm.umbra_set(UmbraSky.EAST, false)
		state = farm.umbra_state.duplicate(true)
		state["stage"] = "blinked"
		farm.umbra_state = state
		if UmbraMeters.place_of(farm.umbra_state, UmbraSky.EAST).is_finite() or farm.umbra_set(UmbraSky.EAST, true).ok:
			return "B must not be at rack from 'blinked' on."
		# Put out at the rack before the change (or in an older save): it is on the stone's shelf now.
		farm.umbra_state["out"] = 1 << UmbraSky.EAST
		farm.umbra_state["since"] = GameClock.elapsed_days - 0.01
		var east: String = UmbraStone.id_of(UmbraSky.EAST)
		var at_shelf: Vector3 = WalkArea.get_area(east).cell_to_world(UmbraStone.SHELF)
		walkers.enter_area(who, east, [at_shelf.x + 3.5, 0.0, at_shelf.z, 0.0, 0.0])
		if farm.umbra_set(UmbraSky.EAST, false).line != UmbraMeters.line("too_far"):
			return "The shelf is out of reach from 3.5 m."
		walkers.leave_area(who)
		walkers.enter_area(who, east, [at_shelf.x, 0.0, at_shelf.z, 0.0, 0.0])
		if not farm.umbra_set(UmbraSky.EAST, false).ok or farm.umbra_state["out"] != 0:
			return "Meter B, put out before the change, is lost."
		walkers.leave_area(who)
		_meters._stand(walkers, who, UmbraMeters.rack_at())
		for post: int in UmbraStone.ID:
			if post == UmbraSky.FLAG:
				continue  # No meter goes there.
			if farm.umbra_set(post, true).ok:
				return "Post %d must be refused on farm." % post
			var area_id: String = UmbraStone.id_of(post)
			var shelf: Vector3 = WalkArea.get_area(area_id).cell_to_world(UmbraStone.SHELF)
			walkers.enter_area(who, area_id, [shelf.x, 0.0, shelf.z, 0.0, 0.0])
			var other: int = UmbraSky.NORTH if post == UmbraSky.EAST else UmbraSky.EAST
			if farm.umbra_set(other, true).ok:
				return "Post %d accepted at stone %d." % [other, post]
			if not farm.umbra_set(post, true).ok or not farm.umbra_set(post, false).ok:
				return "Put/fetch failed at stone %d." % post
			if not farm.umbra_set(post, true).ok:
				return "Could not leave meter %d out." % post
			walkers.leave_area(who)
		_meters._stand(walkers, who, UmbraMeters.rack_at())
		if not farm.umbra_set(UmbraSky.CAMP, true).ok:
			return "Could not leave camp meter out."
		GameClock.elapsed_days = _meters._middle(31) + 0.1
		var kept: Dictionary = UmbraMeters.kept(farm.umbra_state, GameClock.elapsed_days)
		if kept["strips"] != [31] or kept["strip_posts"] != [15]:
			return "All four posts should write strip 31: %s." % kept
		return "")


func test_save_load_sleep_and_triangles() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var opened: String = SaveGame.open_scene
	var previous: Node = _tree().current_scene
	var old_id: String = WalkAreaScene.area_id
	var scene: WalkAreaScene = _visit(UmbraStone.id_of(UmbraSky.EAST))
	_tree().current_scene = scene
	await _frames(2)
	var place: UmbraStonePlace = scene.find_child("UmbraStonePlace", true, false) as UmbraStonePlace
	if place == null or place.find_children("*", "Light3D", true, false).size() != 1:
		_tree().current_scene = previous
		scene.free()
		WalkAreaScene.area_id = old_id
		SaveGame.open_scene = opened
		return "Expected one Sun Light3D at stone."
	var stone_tris: int = 0
	var total_tris: int = 0
	for mesh_inst: MeshInstance3D in place.find_children("*", "MeshInstance3D", true, false):
		var t: int = mesh_inst.mesh.get_faces().size() / 3
		total_tris += t
		if mesh_inst.name == &"Stone":
			stone_tris = t
	if stone_tris > 6000 or total_tris > 40000:
		_tree().current_scene = previous
		scene.free()
		WalkAreaScene.area_id = old_id
		SaveGame.open_scene = opened
		return "Over triangle budget: stone=%d total=%d." % [stone_tris, total_tris]
	if CoopBeds.scene_refusal(WalkAreaScene.SCENE_PATH, false) == "":
		_tree().current_scene = previous
		scene.free()
		WalkAreaScene.area_id = old_id
		SaveGame.open_scene = opened
		return "Sleep must be refused at a stone."
	var saved: PackedByteArray = var_to_bytes(SaveGame.snapshot())
	_tree().current_scene = previous
	scene.free()
	var why: String = SaveGame.restore(bytes_to_var(saved))
	if SaveGame.open_scene != SceneSwitcher.FARM_SCENE or CoopWalkers.is_in_area(GameState.local_player_id):
		why += " Save at stone must reopen on farm."
	WalkAreaScene.area_id = old_id
	SaveGame.open_scene = opened
	return why + SaveGame.restore(held)


func test_ride_ui_input_and_quick_second_press() -> String:
	var saved: Dictionary = _world._saved()
	GameState.local_player_id = "player_1"
	FarmCommands.guest = false
	var state: Dictionary = UmbraCase.clean()
	state["stage"] = "blinked"
	state["out"] = 1 << UmbraSky.EAST
	GameState.umbra_state = state
	await _world._stand(UmbraStone.stand_spot())
	for how: String in ["key", "pad", "mouse"]:
		var chosen: Array[int] = []
		if not UmbraRideUI.open_for(_root(), func(post: int) -> void: chosen.append(post)):
			_world._put_back(saved)
			return "Failed to open UmbraRideUI for %s." % how
		await _frames(3)
		var page: UmbraRideUI = _tree().get_first_node_in_group(UmbraPage.GROUP) as UmbraRideUI
		if page == null or not page._buttons["close"].has_focus():
			_world._put_back(saved)
			return "First focus must be Close for %s." % how
		if not UmbraStone.word(UmbraSky.EAST, "meter") in page._outs[UmbraSky.EAST].text:
			_world._put_back(saved)
			return "Out label missing for East Stone."
		var btn: Button = page._buttons["stone_%d" % UmbraSky.EAST]
		btn.grab_focus()
		OS.delay_msec(ElevatorMissingUI.HOLD_MS + 20)
		var spot: Vector2 = btn.get_global_rect().get_center()
		_pages._press(how, spot)
		_pages._press(how, spot)
		await _frames(2)
		if chosen != [UmbraSky.EAST]:
			_world._put_back(saved)
			return "Quick double %s triggered %s." % [how, chosen]
		OS.delay_msec(ElevatorMissingUI.HOLD_MS + 20)
		await _frames(3)
		if _tree().get_first_node_in_group(UmbraPage.GROUP) != null:
			_world._put_back(saved)
			return "UmbraRideUI did not free after hold for %s." % how
	# Walking away closes the page.
	UmbraRideUI.open_for(_root(), func(_post: int) -> void: pass)
	await _frames(3)
	await _world._stand(UmbraStone.stand_spot() + Vector2(10.0, 0.0))
	await _frames(3)
	var still_open: bool = _tree().get_first_node_in_group(UmbraPage.GROUP) != null
	for node: Node in _tree().get_nodes_in_group(UmbraPage.GROUP):
		node.free()
	_world._put_back(saved)
	return "Walking away must close UmbraRideUI." if still_open else ""


## One push of a stick is one step, though the stick reports it in four.
func test_one_push_is_one_step() -> String:
	var saved: Dictionary = _world._saved()
	GameState.local_player_id = "player_1"
	FarmCommands.guest = false
	var state: Dictionary = UmbraCase.clean()
	state["stage"] = "blinked"
	GameState.umbra_state = state
	await _world._stand(UmbraStone.stand_spot())
	var why: String = "" if UmbraRideUI.open_for(_root(), func(_post: int) -> void: pass) else "The page did not open."
	await _frames(3)
	var page := _tree().get_first_node_in_group(UmbraPage.GROUP) as UmbraRideUI
	for want: String in ["stone_%d" % UmbraSky.SOUTH, "stone_%d" % UmbraSky.NORTH, "stone_%d" % UmbraSky.EAST]:
		for value: float in [-0.4, -0.7, -0.9, -1.0, 0.0]:
			var stick := InputEventJoypadMotion.new()
			stick.axis = JOY_AXIS_LEFT_Y
			stick.axis_value = value
			_root().push_input(stick)
		if why == "" and _root().gui_get_focus_owner() != page._buttons[want]:
			why = "One push up should reach %s, not %s." % [want, _root().gui_get_focus_owner()]
	for node: Node in _tree().get_nodes_in_group(UmbraPage.GROUP):
		node.free()
	_world._put_back(saved)
	return why
