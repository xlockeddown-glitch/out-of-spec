extends RefCounted
## Something Knocks Back (slice 420) on the real farm scene and in the room: the prompt, E,
## the panel, the walk down and out, and every station below.

const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const OPEN: Dictionary = { "step": 1, "boots": false, "met": false, "read": false, "said": "", "day": -1 }


func _on_the_farm(body: Callable, before: Callable = Callable()) -> String:
	var world: ClaimWorld = ClaimWorld.new()
	var saved: Dictionary = world._saved()
	var waits: bool = GameClock.morning_waits
	var held: Array = _held()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameClock.morning_waits = false
	GameState.sticks_state = {}
	GameState.quest_state.erase(SticksCase.QUEST)
	if before.is_valid():
		before.call()
	var farm: Node = await world._open_farm()
	var problem: String = await body.call(world, farm)
	for screen: Node in world._tree().get_nodes_in_group(SticksUI.GROUP):
		screen.free()
	GameState.sticks_state = {}
	world._end_farm(farm)
	world._put_back(saved)
	GameClock.morning_waits = waits
	_put_back(held)
	return problem


func _held() -> Array:
	return [WalkAreaScene.area_id, WalkAreaScene.arrive_cell, ZoneDepth.arrive_at, ZoneDepth.arrive_pending, ZoneDepth.arrive_from]


func _put_back(held: Array) -> void:
	WalkAreaScene.area_id = held[0]
	WalkAreaScene.arrive_cell = held[1]
	ZoneDepth.arrive_at = held[2]
	ZoneDepth.arrive_pending = held[3]
	ZoneDepth.arrive_from = held[4]


func _call() -> void:
	GameState.quest_state[SticksCase.QUEST] = { "accepted": GameClock.get_day_index(), "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
	GameState.quests_changed.emit()


func _screen(world: ClaimWorld) -> SticksUI:
	return world._tree().get_first_node_in_group(SticksUI.GROUP) as SticksUI


func _live(screen: SticksUI) -> Array:
	return screen._buttons.keys().filter(func(key: String) -> bool: return screen.button_for(key) != null)


## Presses `key`: "" when the screen then offers `live`, keeps the focus and fits the window.
func _press(world: ClaimWorld, screen: SticksUI, key: String, live: Array) -> String:
	var button: Button = screen.button_for(key)
	if button == null:
		return "'%s' can't be pressed; live: %s" % [key, _live(screen)]
	button.grab_focus()
	button.pressed.emit()
	await world._frames(3)
	return _fits(screen, key, live)


func _fits(screen: SticksUI, key: String, live: Array) -> String:
	if _live(screen) != live:
		return "After %s these are live: %s, not %s. (%s)" % [key, _live(screen), live, screen._message.text]
	if screen.get_viewport().gui_get_focus_owner() not in screen._stops:
		return "After %s the focus is lost." % key
	var extent: Vector2 = screen.get_viewport().get_visible_rect().size
	if screen._panel.size.x > extent.x or screen._panel.size.y > extent.y:
		return "After %s the screen is larger than the window: %s in %s" % [key, screen._panel.size, extent]
	return ""


# --- On the farm --------------------------------------------------------------

func test_e_at_the_pipe_knocks_and_then_climbs() -> String:
	return await _on_the_farm(func(world: ClaimWorld, farm: Node) -> String:
		var site: BShiftHatch = farm._b_shift_hatch
		await world._stand(SticksCase.HATCH_AT)
		if farm.verb_target().has("b_shift") or SticksUI.open_for(farm) or site._called.visible:
			return "Nothing stands there before Odalys calls."
		_call()
		await world._frames(3)
		if not site._called.visible or site._open.visible or farm.verb_target().get("verb", "") != SticksCase.line("verb_called"):
			return "After the call there is a pipe to listen to: %s" % farm.verb_target()
		world._tree().root.push_input(world._press(KEY_E))
		await world._frames(3)
		var screen: SticksUI = _screen(world)
		if screen == null or not RoverController.input_blocked:
			return "E should open the panel and hold the controls."
		var went: Array = []
		screen.on_enter = func() -> void: went.append(true)
		var why: String = _fits(screen, "opening", ["knock"])
		if why == "":
			why = await _press(world, screen, "knock", ["enter"])
		if why == "" and (not site._open.visible or not is_equal_approx(site._lid.rotation_degrees.x, BShiftHatch.LID_OPEN_DEG) or site._label.text != SticksCase.line("map_label_open")):
			why = "The hatch should stand open: %s %s %s" % [site._open.visible, site._lid.rotation_degrees.x, site._label.text]
		if why != "":
			return why
		screen.button_for("enter").pressed.emit()
		await world._frames(3)
		if went.size() != 1 or is_instance_valid(screen) or RoverController.input_blocked:
			return "The ladder should close the panel and go down once."
		if farm.verb_target().get("verb", "") != SticksCase.line("verb_open"):
			return "From now on E climbs straight down: %s" % farm.verb_target()
		await world._stand(SticksCase.HATCH_AT + Vector2(0, 12))
		return "" if not farm.verb_target().has("b_shift") else "The hatch is out of reach."
	)


func test_a_player_who_climbs_out_stands_by_the_hatch_and_the_rover_stays() -> String:
	var parked := Transform3D(Basis(Vector3.UP, 0.4), Vector3(70, 1.0, -20))
	return await _on_the_farm(func(_world: ClaimWorld, farm: Node) -> String:
		var foot: Vector2 = ClaimCase.foot_of(GameState, "player_1")
		if not foot.is_finite() or foot.distance_to(SticksCase.DOOR_AT) > 0.6:
			return "The player should stand by the hatch, not at %s." % foot
		var at: Vector3 = (farm.get(&"_rover") as Node3D).global_position
		if Vector2(at.x - parked.origin.x, at.z - parked.origin.z).length() > 0.6:
			return "The rover should be where it was parked, not at %s." % at
		return "" if not ZoneDepth.arrive_pending and farm.verb_target().has("b_shift") else "They should be able to climb down again."
	, func() -> void:
		_call()
		GameState.sticks_state = OPEN.duplicate()
		ZoneDepth.arrive_at = parked
		ZoneDepth.arrive_pending = true
		ZoneDepth.arrive_from = BShift.ID
	)


func test_a_rover_parked_on_the_rock_is_not_trapped() -> String:
	return await _on_the_farm(func(world: ClaimWorld, farm: Node) -> String:
		var tree: SceneTree = world._tree()
		var rock: StaticBody3D = farm._b_shift_hatch._called.get_node("Outcrop/Solid")
		var pipe: StaticBody3D = farm._b_shift_hatch._called.get_node("KnockingPipe/Solid")
		if rock.collision_layer != 0 or pipe.collision_layer != 0:
			return "Nothing is solid before the call."
		await world._park(farm, BShiftHatch.ROCK_AT)
		await tree.physics_frame
		await tree.physics_frame
		_call()
		for i: int in 8:
			await tree.physics_frame
		if rock.collision_layer != 0:
			return "The rock should wait for the rover on its spot: %s %s" % [(farm.get(&"_rover") as Node3D).global_position, farm._b_shift_hatch._waiting]
		await world._park(farm, BShiftHatch.ROCK_AT + Vector2(-30, 20))
		for i: int in 8:
			await tree.physics_frame
		return "" if rock.collision_layer == BigScatter.WORLD_LAYER and pipe.collision_layer == BigScatter.WORLD_LAYER else "Both should be solid now."
	)


# --- In the room --------------------------------------------------------------

func _in_the_room(body: Callable) -> String:
	var world: ClaimWorld = ClaimWorld.new()
	var saved: Dictionary = world._saved()
	var held: Array = _held()
	GameState.local_player_id = "player_1"
	FarmCommands.guest = false
	_call()
	GameState.sticks_state = OPEN.duplicate()
	WalkAreaScene.begin(BShift.ID, Transform3D(Basis.IDENTITY, Vector3(70, 0, -20)))
	var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	world._tree().root.add_child(scene)
	await world._frames(3)
	var problem: String = await body.call(world, scene)
	for screen: Node in world._tree().get_nodes_in_group(SticksUI.GROUP):
		screen.free()
	scene.free()
	GameState.sticks_state = {}
	world._put_back(saved)
	_put_back(held)
	return problem


func test_the_room_is_safe_and_every_station_can_be_reached() -> String:
	return await _in_the_room(func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		var area: WalkArea = scene.area
		if area.id != BShift.ID or area.problem() != "" or not area.allows_pets() or area.needs_suit() or scene._torch.visible or scene.readout_text() != "":
			return "The tunnel is lit and has no hazards: %s" % area.problem()
		if not CoopWalkers.is_in_area("player_1", BShift.ID) or CoopWalkers.is_out("player_1"):
			return "The player should be below, not on the farm."
		scene.tick_hazards(WalkAreaState.AIR_LIMIT_S + 1.0)
		if scene.state.air_used_s != 0.0:
			return "Standing here should cost no suit air."
		# From every spot you can get to, you can get back to the ladder.
		var seen: Dictionary = scene.state.reachable(area.spawn_cell)
		for cell: Vector2i in seen:
			if not scene.state.reachable(cell).has(area.hatch_cell):
				return "No way back to the ladder from %s." % cell
		if scene.find_child("BShiftRoom", true, false) == null:
			return "The room has nothing in it."
		for station: String in BShift.CELLS:
			var cell: Vector2i = BShift.CELLS[station]
			if not seen.has(cell):
				return "Can't walk to %s." % station
			scene.walker.position = area.cell_to_world(cell)
			scene.use_nearest()
			await world._frames(2)
			var screen: SticksUI = _screen(world)
			if screen == null or screen.station != station:
				return "E at %s opened %s." % [station, "nothing" if screen == null else screen.station]
			screen.close()
			await world._frames(2)
		var exits: Array = []
		scene.change_scene = func(path: String) -> void: exits.append(path)
		scene.walker.position = area.cell_to_world(area.hatch_cell)
		scene.use_nearest()
		await world._frames(2)
		return "" if exits == [SceneSwitcher.FARM_SCENE] and ZoneDepth.arrive_from == BShift.ID else "The ladder should lead to the farm: %s" % [exits]
	)


func test_the_whole_visit_can_be_played_with_the_keys() -> String:
	return await _in_the_room(func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		var why: String = ""
		var screen: SticksUI = await _open(world, scene, "mat")
		if screen != null:
			why = await _press(world, screen, "wipe", [])
		screen = await _open(world, scene, "aggie")
		if why == "":
			why = await _press(world, screen, "meet", [])
		screen = await _open(world, scene, "book")
		var last: int = SticksCase.log_pages().size() - 1
		for page: int in range(1, last + 1):
			if why == "":
				why = await _press(world, screen, "next", ["prev", "next"] if page < last else ["prev"])
			if why == "" and screen._said.text != PlayerText.glue(SticksCase.log_text(page)):
				why = "Page %d shows %s." % [page, screen._said.text]
		if why == "" and not GameState.sticks_state.read:
			why = "The last page should count as read."
		if why == "":
			why = await _press(world, screen, "prev", ["prev", "next"])
		var says: Array = ["say_who", "say_long", "say_lunch"]
		for greeting: String in SticksCase.GREETINGS:
			if why != "":
				return why
			GameState.sticks_state = { "step": 4, "boots": true, "met": true, "read": true, "said": "", "day": -1 }
			GameState.sticks_changed.emit()
			screen = await _open(world, scene, "wendell")
			why = _fits(screen, "opening", says)
			if why == "":
				why = await _press(world, screen, "say_" + greeting, [])
			if why == "" and screen._said.text != PlayerText.glue(SticksCase.lines("scene/" + greeting)):
				why = "'%s' should play its scene." % greeting
			var room := scene.find_child("BShiftRoom", true, false) as BShiftRoom
			if why == "" and room._lunch.visible != (greeting == "lunch"):
				why = "Lunch is on the table only when you brought it."
		if why != "":
			return why
		# Escape closes, and arrows walk the focus round without losing it.
		screen = await _open(world, scene, "book")
		for key: Key in [KEY_DOWN, KEY_DOWN, KEY_UP, KEY_RIGHT, KEY_TAB]:
			world._tree().root.push_input(world._press(key))
			await world._frames(1)
			if screen.get_viewport().gui_get_focus_owner() not in screen._stops:
				return "The focus went astray."
		world._tree().root.push_input(world._press(KEY_ESCAPE))
		await world._frames(3)
		return "" if not is_instance_valid(screen) and not RoverController.input_blocked else "Escape should close the panel."
	)


func _open(world: ClaimWorld, scene: WalkAreaScene, station: String) -> SticksUI:
	for old: Node in world._tree().get_nodes_in_group(SticksUI.GROUP):
		old.free()
	SticksUI.open_for(scene, station)
	await world._frames(3)
	return _screen(world)
