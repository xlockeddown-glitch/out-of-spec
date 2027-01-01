extends "res://tests/coop_net.gd"
## Slice 324: the collapsed colony habitat. Two floors joined by stairs, breakers in order,
## a keypad whose code is in the logs, a jammed bulkhead, logs and caches once each, the save,
## and the co-op entry rule. Every node made is freed.

const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const PeerSession = preload("res://tests/test_coop_any_peer.gd").FakeSession
const GUEST_ID: String = "player_2"
const LOWER: String = ColonyRuin.ID
const UPPER: String = ColonyRuin.UPPER_ID

var _made: Array[Node] = []
var _scenes: Array[Node] = []


func _new_session() -> Node:
	return PeerSession.new()


func _farm() -> Node:
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	return farm


## Runs `body(farm)` as the host on a fresh farm; frees it and puts the guest flag back.
func _as_host(body: Callable) -> String:
	var farm: Node = _farm()
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var problem: String = body.call(farm)
	FarmCommands.guest = held_guest
	farm.free()
	return problem


## The save with the ruin's keys through JSON, as on disk (numbers come back as floats).
func _json_save(farm: Node) -> Dictionary:
	var saved: Dictionary = farm.farm_to_dict()
	for key: String in ["walk_areas", "walk_collectibles"]:
		if saved.has(key):
			saved[key] = JSON.parse_string(JSON.stringify(saved[key]))
	return saved


## Every puzzle on both floors, in order. "" or the first refusal.
func _solve(farm: Node) -> String:
	for step: Array in [[LOWER, "hab"], [LOWER, "lab"], [UPPER, "greenhouse"], [UPPER, "command"]]:
		var problem: String = farm.throw_walk_breaker(step[0], step[1])
		if problem != "":
			return "breaker %s: %s" % [step[1], problem]
	var keypad: String = farm.enter_walk_keypad(UPPER, "kp_command", ColonyRuin.KEYPAD_CODE)
	if keypad != "":
		return "keypad: " + keypad
	for press: int in ColonyRuin.BULKHEAD_PRESSES:
		var heave: String = farm.pry_walk_bulkhead(LOWER, "bh_store")
		if heave != "":
			return "bulkhead: " + heave
	return ""


func test_both_floors_are_registered_and_sound() -> String:
	for id: String in ColonyRuin.area_ids():
		var area: WalkArea = WalkArea.get_area(id)
		if area == null or not WalkArea.ids().has(id):
			return "%s must be registered." % id
		if area.problem() != "":
			return "%s is bad: %s" % [id, area.problem()]
		if not area.pets_allowed:
			return "Pets are allowed in the ruin (%s)." % id
	var lower: WalkArea = WalkArea.get_area(LOWER)
	var upper: WalkArea = WalkArea.get_area(UPPER)
	if not lower.has_hazard("dark") or upper.has_hazard("dark"):
		return "The lower floor is dark; the upper is lit."
	if not lower.has_exit() or upper.has_exit():
		return "Only the lower floor has the airlock out; the upper has only its stairs."
	if lower.rooms.size() < 4 or upper.rooms.size() < 4:
		return "Each floor has its rooms."
	var ids: Array[String] = []
	for area: WalkArea in [lower, upper]:
		for room: Dictionary in area.rooms:
			ids.append(str(room["id"]))
	for needed: String in ["hab", "lab", "greenhouse", "command"]:
		if not ids.has(needed):
			return "The ruin needs a %s room." % needed
	var logs: int = lower.logs.size() + upper.logs.size()
	if logs < 8 or logs > 10:
		return "The ruin has 8-10 logs, not %d." % logs
	for area: WalkArea in [lower, upper]:
		for entry: Dictionary in area.logs:
			if ColonyRuin.log_entry(str(entry["id"])).is_empty():
				return "Log %s has no text in the data file." % entry["id"]
	return ""


func test_the_entrance_is_kept_clear_and_parking_is_checked() -> String:
	var foot: Rect2 = ColonyRuin.landmark_footprints().get("ColonyRuin", Rect2())
	if not foot.has_point(ColonyRuin.ENTRANCE_AT):
		return "The footprint must cover the airlock."
	var park := Vector3(ColonyRuin.PARK_AT.x, 0.0, ColonyRuin.PARK_AT.y)
	if not ColonyRuin.parked_at_entrance(park, 0.0):
		return "A stopped rover on the pad is parked."
	if ColonyRuin.parked_at_entrance(park, ColonyRuin.PARK_STOPPED_MPS + 1.0):
		return "A moving rover is not parked."
	if ColonyRuin.parked_at_entrance(park + Vector3(ColonyRuin.PARK_REACH_M + 1.0, 0.0, 0.0), 0.0):
		return "A rover off the pad is not parked."
	# The whole park circle, and the pad's far corner, are inside what scatter keeps clear.
	var circle := Rect2(ColonyRuin.PARK_AT - Vector2.ONE * ColonyRuin.PARK_REACH_M, Vector2.ONE * ColonyRuin.PARK_REACH_M * 2.0)
	if not foot.encloses(circle):
		return "The footprint must cover the whole parking circle."
	var corner: float = Vector2(ColonyRuin.PARK_PAD_SIZE.x, ColonyRuin.PARK_PAD_SIZE.z).length() * 0.5
	if corner > ColonyRuin.PARK_REACH_M - 1.0:
		return "A rover in the pad's corner must still be within the park radius (%.1f m)." % corner
	var entrance: Node3D = ColonyRuin.build_entrance()
	var pad: ParkingPad = ColonyRuin.build_pad()
	var problem: String = ""
	var body: StaticBody3D = entrance.get_node_or_null("OutcropBody") as StaticBody3D
	if body == null or body.get_child_count() != ColonyRuin.OUTCROP_BLOCKS.size() or body.collision_layer != ColonyRuin.OUTCROP_LAYER:
		problem = "The outcrop needs a solid body with one shape per block."
	var labels: int = 0
	for child: Node in entrance.get_children():
		if child is Label3D and (child as Label3D).text == ColonyRuin.ENTRANCE_LABEL:
			labels += 1
	if problem != "":
		pass
	elif labels != 1:
		problem = "The entrance needs its label."
	elif pad.collision_mask != 2:
		problem = "The pad senses the rover's layer."
	entrance.free()
	pad.free()
	return problem


## The boxes that stand in for the habitat's model, written down: middle, size and color.
const STAND_IN: Array = [
	[Vector3(1.5, 1.3, 0.0), Vector3(5.0, 2.6, 7.0), "7a4d38"],
	[Vector3(2.4, 1.7, -2.6), Vector3(2.2, 3.4, 2.4), "7a4d38"],
	[Vector3(0.6, 0.9, 3.0), Vector3(2.0, 1.8, 2.6), "7a4d38"],
	[Vector3(-1.4, 0.5, -3.4), Vector3(1.4, 1.0, 1.4), "7a4d38"],
	[Vector3(-0.4, 0.3, -0.2), Vector3(3.0, 0.6, 5.0), "b3805c"],
	[Vector3(-1.1, 0.6, 0.0), Vector3(0.4, 2.2, 2.6), "9e9e94"],
	[Vector3(-1.2, 0.3, 0.0), Vector3(0.5, 1.6, 1.6), "262629"],
	[Vector3(-2.0, 0.043867, 0.0), Vector3(1.0, 0.2, 1.8), "b3805c"],
	[Vector3(-3.0, 0.084687, 0.0), Vector3(1.0, 0.2, 1.8), "b3805c"],
	[Vector3(-4.0, 0.12375, 0.0), Vector3(1.0, 0.2, 1.8), "b3805c"],
]


func test_boxes_stand_in_when_the_habitats_model_is_missing() -> String:
	var held: String = ColonyRuin.hab_path
	ColonyRuin.hab_path = "res://assets/voxels_cute/no_such_hab.glb"
	var entrance: Node3D = ColonyRuin.build_entrance()
	ColonyRuin.hab_path = held
	var drawn: Array[Node] = entrance.find_children("*", "MeshInstance3D", true, false)
	var problem: String = ""
	if entrance.has_node("ColonyHab"):
		problem = "The habitat's model is drawn without its file."
	elif drawn.size() != STAND_IN.size():
		problem = "%d boxes stand in, not %d." % [drawn.size(), STAND_IN.size()]
	elif entrance.get_node("OutcropBody").get_child_count() != ColonyRuin.OUTCROP_BLOCKS.size():
		problem = "The stand-in has other solids than the habitat."
	else:
		for i: int in STAND_IN.size():
			var box := drawn[i] as MeshInstance3D
			var size: Vector3 = (box.mesh as BoxMesh).size
			var color: String = (box.material_override as StandardMaterial3D).albedo_color.to_html(false)
			if box.position.distance_to(STAND_IN[i][0]) > 0.0001 or not size.is_equal_approx(STAND_IN[i][1]) or color != STAND_IN[i][2] or not box.visible:
				problem = "Box %d is %s big at %s in %s." % [i, size, box.position, color]
	entrance.free()
	return problem


func _scene() -> WalkAreaScene:
	var scene: WalkAreaScene = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	var tree: SceneTree = Engine.get_main_loop()
	tree.root.add_child(scene)
	tree.current_scene = scene
	_scenes.append(scene)
	return scene


func _with_walk_state(body: Callable) -> String:
	var tree: SceneTree = Engine.get_main_loop()
	var held_scene: Node = tree.current_scene
	var held_areas: Dictionary = GameState.walk_areas
	var held_area: String = WalkAreaScene.area_id
	var held_cell: Vector2i = WalkAreaScene.arrive_cell
	var held_hook: Callable = SceneSwitcher.swap_hook
	var held_busy: bool = SceneSwitcher._busy
	var held_hover: Clickable = Clickable.hovered
	var held_pose: Transform3D = ZoneDepth.arrive_at
	var held_pending: bool = ZoneDepth.arrive_pending
	var held_from: String = ZoneDepth.arrive_from
	GameState.walk_areas = {}
	# With a pole, the pools offer fishing (slice 783: without one they say where to get it).
	var held_poles: Dictionary = GameState.fishing_poles
	GameState.fishing_poles = {GameState.local_player_id: {"kind": "spare"}}
	Clickable.hovered = null
	var held_airlock: bool = SceneSwitcher._airlock_pending
	var held_travel: bool = FastTravel.pending
	var problem: String = body.call()
	for made: Node in _scenes:
		if is_instance_valid(made):
			made.free()
	_scenes.clear()
	SceneSwitcher._airlock_pending = held_airlock
	FastTravel.pending = held_travel
	tree.current_scene = held_scene
	GameState.walk_areas = held_areas
	GameState.fishing_poles = held_poles
	WalkAreaScene.area_id = held_area
	WalkAreaScene.arrive_cell = held_cell
	SceneSwitcher.swap_hook = held_hook
	SceneSwitcher._busy = held_busy
	Clickable.hovered = held_hover
	ZoneDepth.arrive_at = held_pose
	ZoneDepth.arrive_pending = held_pending
	ZoneDepth.arrive_from = held_from
	return problem


func test_entry_stairs_and_exit() -> String:
	return _with_walk_state(_entry_stairs_and_exit)


func _entry_stairs_and_exit() -> String:
	var pose := Transform3D(Basis(Vector3.UP, 0.4), Vector3(ColonyRuin.PARK_AT.x, 3.0, ColonyRuin.PARK_AT.y))
	WalkAreaScene.begin(LOWER, pose)
	var exits: Array[String] = []
	var problem: String = ""
	SceneSwitcher.swap_hook = func(path: String) -> void: exits.append(path)
	var scene: WalkAreaScene = _scene()
	var lower: WalkArea = scene.area
	if lower.id != LOWER or scene.walker.position.distance_to(lower.cell_to_world(lower.spawn_cell)) > 0.1:
		problem = "The ruin must open on the lower floor at its start."
	elif scene.hatch_click == null:
		problem = "The lower floor has its airlock hatch."
	if problem == "":
		scene.walker.position = lower.cell_to_world(lower.stairs[0]["cell"])
		scene.use_nearest()
		if exits != [WalkAreaScene.SCENE_PATH] or WalkAreaScene.area_id != UPPER:
			problem = "The stairs up must reload the scene on the upper floor: %s" % [exits]
	scene.free()
	if problem == "":
		exits.clear()
		scene = _scene()
		var upper: WalkArea = scene.area
		var landing: Vector2i = lower.stairs[0]["to_cell"]
		if upper.id != UPPER or scene.walker.position.distance_to(upper.cell_to_world(landing)) > 0.1:
			problem = "The stairs must land on their cell upstairs."
		elif scene.hatch_click != null:
			problem = "The upper floor has no hatch of its own."
		elif not ZoneDepth.arrive_pending or ZoneDepth.arrive_at != pose or not ColonyRuin.is_ruin(ZoneDepth.arrive_from):
			problem = "The stairs must keep the rover's parked pose for the exit."
		if problem == "":
			scene.walker.position = upper.cell_to_world(upper.stairs[0]["cell"])
			scene.use_nearest()
			if exits != [WalkAreaScene.SCENE_PATH] or WalkAreaScene.area_id != LOWER:
				problem = "The stairs down must reload the lower floor."
		scene.free()
	if problem == "":
		exits.clear()
		scene = _scene()
		var back: Vector2i = WalkArea.get_area(UPPER).stairs[0]["to_cell"]
		if scene.walker.position.distance_to(lower.cell_to_world(back)) > 0.1:
			problem = "Coming down must land at the foot of the stairs."
		else:
			scene.walker.position = lower.cell_to_world(lower.hatch_cell)
			scene.use_nearest()
			if exits != [SceneSwitcher.FARM_SCENE]:
				problem = "The airlock must lead back to the farm: %s" % [exits]
			elif ZoneDepth.arrive_at != pose:
				problem = "The exit must keep the rover's pose."
		scene.free()
	if problem == "":
		# The farm then takes the arrival once, and only a ruin's.
		if not ColonyRuin.take_arrival() or ZoneDepth.arrive_pending or ColonyRuin.take_arrival():
			problem = "The farm takes a ruin visit's parked pose once."
	return problem


func test_scene_switcher_reloads_current_path_only_on_request() -> String:
	return _with_walk_state(func() -> String:
		WalkAreaScene.area_id = LOWER
		var scene: WalkAreaScene = _scene()
		var paths: Array[String] = []
		SceneSwitcher.swap_hook = func(path: String) -> void: paths.append(path)
		SceneSwitcher.go_to(WalkAreaScene.SCENE_PATH)
		var ignored: bool = paths.is_empty()
		SceneSwitcher.reload_to(WalkAreaScene.SCENE_PATH)
		scene.free()
		if not ignored or paths != [WalkAreaScene.SCENE_PATH]:
			return "Only reload_to should swap to the current scene's path: %s" % [paths]
		return "")


func test_stairs_keep_current_deck_when_swap_is_busy() -> String:
	return _with_walk_state(func() -> String:
		WalkAreaScene.area_id = LOWER
		WalkAreaScene.arrive_cell = Vector2i(-1, -1)
		var scene: WalkAreaScene = _scene()
		var held_cell: Vector2i = WalkAreaScene.arrive_cell
		var paths: Array[String] = []
		SceneSwitcher.swap_hook = func(path: String) -> void: paths.append(path)
		scene.walker.position = scene.area.cell_to_world(scene.area.stairs[0]["cell"])
		SceneSwitcher._busy = true
		scene.use_nearest()
		var refused: bool = not scene._leaving and paths.is_empty() and WalkAreaScene.area_id == LOWER and WalkAreaScene.arrive_cell == held_cell
		SceneSwitcher._busy = false
		scene.use_nearest()
		scene.free()
		if not refused:
			return "A busy swap must leave the current deck and arrival cell intact."
		if paths != [WalkAreaScene.SCENE_PATH] or WalkAreaScene.area_id != UPPER:
			return "The stairs must work on the next press after a busy swap."
		return "")


func test_airlock_exit_returns_to_overworld() -> String:
	return _with_walk_state(func() -> String:
		WalkAreaScene.area_id = LOWER
		var scene: WalkAreaScene = _scene()
		var paths: Array[String] = []
		SceneSwitcher.swap_hook = func(path: String) -> void: paths.append(path)
		scene.walker.position = scene.area.cell_to_world(scene.area.hatch_cell)
		scene.use_nearest()
		scene.free()
		if paths != [SceneSwitcher.FARM_SCENE]:
			return "The airlock must swap back to the overworld, got %s." % [paths]
		return "")


func test_airlock_works_after_a_stairs_press_that_never_swapped() -> String:
	return _with_walk_state(func() -> String:
		WalkAreaScene.area_id = LOWER
		WalkAreaScene.arrive_cell = Vector2i(-1, -1)
		var scene: WalkAreaScene = _scene()
		var paths: Array[String] = []
		# A hook that records but never swaps: the stairs press is lost, as in the bug.
		SceneSwitcher.swap_hook = func(path: String) -> void: paths.append(path)
		scene.walker.position = scene.area.cell_to_world(scene.area.stairs[0]["cell"])
		scene.use_nearest()
		if not scene._leaving:
			scene.free()
			return "The stairs press must start leaving."
		SceneSwitcher._busy = true
		scene._watch_leave(WalkAreaScene.LEAVE_STUCK_S * 3.0)
		var held_while_busy: bool = scene._leaving
		SceneSwitcher._busy = false
		scene._watch_leave(WalkAreaScene.LEAVE_STUCK_S + 0.1)
		var undone: bool = not scene._leaving and WalkAreaScene.area_id == LOWER and WalkAreaScene.arrive_cell == Vector2i(-1, -1)
		scene.walker.position = scene.area.cell_to_world(scene.area.hatch_cell)
		scene.use_nearest()
		scene.free()
		if not held_while_busy:
			return "The safety net must wait while a swap is running."
		if not undone:
			return "A way out that never swapped must be undone (deck and arrival cell back)."
		if paths.is_empty() or paths[-1] != SceneSwitcher.FARM_SCENE:
			return "After the safety net the airlock must still leave, got %s." % [paths]
		return "")


func test_swap_to_busy_calls_on_failure_without_a_hook() -> String:
	return _with_walk_state(func() -> String:
		SceneSwitcher.swap_hook = Callable()
		var failed: Array[bool] = []
		SceneSwitcher._busy = true
		SceneSwitcher.swap_to(WalkAreaScene.SCENE_PATH, func() -> void: failed.append(true))
		var still_busy: bool = SceneSwitcher._busy
		SceneSwitcher._busy = false
		if failed != [true] or not still_busy:
			return "A busy swap_to must call on_failure and leave the running swap alone."
		return "")


func test_safety_net_waits_while_a_swap_is_pending() -> String:
	return _with_walk_state(func() -> String:
		WalkAreaScene.area_id = LOWER
		WalkAreaScene.arrive_cell = Vector2i(-1, -1)
		var scene: WalkAreaScene = _scene()
		SceneSwitcher.swap_hook = func(_path: String) -> void: pass
		scene.walker.position = scene.area.cell_to_world(scene.area.stairs[0]["cell"])
		scene.use_nearest()
		var held: Array[bool] = []
		SceneSwitcher._airlock_pending = true
		held.append(SceneSwitcher.swap_pending())
		scene._watch_leave(WalkAreaScene.LEAVE_STUCK_S * 3.0)
		held.append(scene._leaving)
		SceneSwitcher._airlock_pending = false
		FastTravel.pending = true
		held.append(SceneSwitcher.swap_pending())
		scene._watch_leave(WalkAreaScene.LEAVE_STUCK_S * 3.0)
		held.append(scene._leaving)
		FastTravel.pending = false
		held.append(SceneSwitcher.swap_pending())
		scene._watch_leave(WalkAreaScene.LEAVE_STUCK_S + 0.1)
		held.append(scene._leaving)
		if held != [true, true, true, true, false, false]:
			return "The safety net must wait on a pending swap, then undo: %s" % [held]
		if scene._hint.text != "The way out didn't open. Try again.":
			return "An undone way out must say so."
		return "")


func test_looted_cache_is_skipped_and_hatch_wins_a_tie() -> String:
	return _with_walk_state(func() -> String:
		for id: String in [LOWER, UPPER]:
			WalkAreaScene.area_id = id
			WalkAreaScene.arrive_cell = Vector2i(-1, -1)
			var scene: WalkAreaScene = _scene()
			var area: WalkArea = scene.area
			if area.caches.is_empty():
				continue
			var cache: Dictionary = area.caches[0]
			scene.walker.position = area.cell_to_world(cache["cell"])
			var before: Dictionary = scene.nearest_target()
			scene.state.looted.append(str(cache["id"]))
			var after: Dictionary = scene.nearest_target()
			if before.is_empty() or after.get("hint", "") == before["hint"]:
				return "A looted cache must stop being the nearest target."
			if area.has_exit():
				# Standing on the hatch cell: the hatch is chosen over anything as near.
				scene.walker.position = area.cell_to_world(area.hatch_cell)
				if scene.nearest_target().get("hint", "") != scene.hatch_click.hint:
					return "Standing on the hatch must offer the hatch."
			return ""
		return "No floor with a cache to test.")


func test_stairs_hint_stays_steady_through_hover_and_toast() -> String:
	return _with_walk_state(func() -> String:
		WalkAreaScene.area_id = LOWER
		var scene: WalkAreaScene = _scene()
		scene.walker.position = scene.area.cell_to_world(scene.area.stairs[0]["cell"])
		var expected: String = "Stairs: press %s to take them." % Controls.prompt(&"interact")
		scene._toast_left = 0.0
		var problem: String = ""
		for frame: int in 30:
			Clickable.hovered = scene.hatch_click if frame % 2 == 0 else null
			scene._update_hint(1.0 / 60.0)
			if scene._hint.text != expected:
				problem = "The stairs hint changed on frame %d: %s" % [frame, scene._hint.text]
				break
		if problem == "":
			scene._toast("Toast")
			scene._update_hint(1.0 / 60.0)
			if scene._hint.text != "Toast":
				problem = "An active toast must take priority."
			else:
				scene._update_hint(WalkAreaScene.TOAST_SECONDS)
				if scene._hint.text != expected:
					problem = "The stairs hint must return when the toast expires."
		scene.free()
		return problem)


func test_nearest_hint_and_action_match_clickables() -> String:
	return _with_walk_state(func() -> String:
		for id: String in [LOWER, OlympusCrawl.ID]:
			WalkAreaScene.area_id = id
			WalkAreaScene.arrive_cell = Vector2i(-1, -1)
			var scene: WalkAreaScene = _scene()
			var problem: String = _check_target_clickables(scene)
			scene.free()
			if problem != "":
				return problem
		return "")


func _target_sources(scene: WalkAreaScene) -> Array:
	var area: WalkArea = scene.area
	var found: Array = []
	for target: Array in area.targets():
		if target[0] == "cache" and scene.state.is_looted(target[1]):
			continue
		found.append([target[0] + ":" + target[1], area.cell_to_world(target[2])])
	for piece: Dictionary in area.pieces:
		if scene.piece_nodes.has(piece.get("id", "")):
			found.append(["piece:" + str(piece.id), area.cell_to_world(scene.state.piece_cell(piece))])
	for cell: Vector2i in area.air_refills:
		found.append(["air:%s" % cell, area.cell_to_world(cell)])
	for pool: Dictionary in area.fishing_spots:
		found.append(["fish:" + str(pool["id"]), area.cell_to_world(pool["cell"])])
	if scene.vent_map != null and not scene.mapped:
		for piece: Dictionary in area.pieces:
			if piece.kind == "map":
				found.append(["map:" + str(piece.id), area.cell_to_world(piece.cell)])
	for piece: Dictionary in scene.pieces.usable():
		found.append(["mechanism:" + str(piece["id"]), area.cell_to_world(piece["cell"])])
	for piece: Array in scene._puzzle_pieces():
		found.append([piece[1], piece[0]])
	for node: Dictionary in area.nodes:
		if HandMining.available(scene.state, node, floori(GameClock.elapsed_days)):
			found.append(["deposit:" + str(node.id), area.cell_to_world(node.cell)])
	if area.has_exit():
		found.append(["hatch", area.cell_to_world(area.hatch_cell)])
	return found


func _check_target_clickables(scene: WalkAreaScene) -> String:
	for source: Array in _target_sources(scene):
		var key: String = source[0]
		if not scene._interactions.has(key):
			return "%s %s is a target with no registered interaction." % [scene.area.id, key]
		var click: Clickable = scene._interactions[key][1]
		scene.walker.position = source[1]
		var nearest: Dictionary = scene.nearest_target()
		if nearest.is_empty() or nearest.get("hint", "") == "":
			return "%s %s must show a hint when stood on." % [scene.area.id, key]
		# Whatever wins at a shared cell must be a registered interaction there.
		var matched: bool = false
		for other: String in scene._interactions:
			var entry: Array = scene._interactions[other]
			var other_click: Clickable = entry[1]
			if Vector2(other_click.global_position.x - source[1].x, other_click.global_position.z - source[1].z).length() < 0.5 and entry[0] == nearest["call"] and other_click.hint == nearest["hint"]:
				matched = true
		if not matched or (nearest["hint"] != click.hint and not _shares_cell(scene, source)):
			return "%s %s must show its clickable's hint and run its handler." % [scene.area.id, key]
	var ladder: Dictionary = scene.area.ladder_in("down_a")
	if not ladder.is_empty():
		scene.walker.position = scene.area.cell_to_world(ladder["cell"])
		scene.use_nearest()
		if scene.walker.position != scene.area.cell_to_world(ladder["to_cell"]):
			return "The ladder must move the walker to its other end."
	return ""


func _shares_cell(scene: WalkAreaScene, source: Array) -> bool:
	var count: int = 0
	for other: Array in _target_sources(scene):
		if (other[1] as Vector3).distance_to(source[1]) < 0.5:
			count += 1
	return count > 1


func test_breakers_go_on_in_order_and_survive_a_save() -> String:
	return _as_host(func(farm: Node) -> String:
		if farm.throw_walk_breaker(LOWER, "lab") == "":
			return "The lab breaker needs the hab's first."
		if farm.throw_walk_breaker(UPPER, "greenhouse") == "":
			return "The greenhouse breaker needs the lab's downstairs."
		if farm.walk_area_state(LOWER).door_open("d_lab"):
			return "The lab door is shut without power."
		if farm.throw_walk_breaker(LOWER, "hab") != "" or farm.throw_walk_breaker(LOWER, "lab") != "":
			return "Hab then lab must throw."
		if not farm.walk_area_state(LOWER).door_open("d_lab"):
			return "The powered lab door must open."
		if farm.throw_walk_breaker(UPPER, "command") == "":
			return "Command needs the greenhouse too."
		if farm.throw_walk_breaker(UPPER, "greenhouse") != "" or farm.throw_walk_breaker(UPPER, "command") != "":
			return "Greenhouse then command must throw."
		if farm.throw_walk_breaker(LOWER, "hab") == "":
			return "A thrown breaker is not thrown twice."
		var other: Node = _farm()
		var problem: String = other.farm_from_dict(farm.farm_to_dict())
		if problem == "" and (not other.walk_area_state(UPPER).is_thrown("command") or not other.walk_area_state(LOWER).door_open("d_lab")):
			problem = "The breakers must survive a save."
		other.free()
		return problem)


func test_the_keypad_code_is_in_the_logs() -> String:
	var found: Array[String] = []
	var digits := RegEx.create_from_string("\\b\\d{4}\\b")
	for log_id: Variant in ColonyRuin.logs_data().get("logs", {}):
		for hit: RegExMatch in digits.search_all(str(ColonyRuin.log_entry(str(log_id)).get("text", ""))):
			found.append(hit.get_string())
	if not found.has(ColonyRuin.KEYPAD_CODE):
		return "The keypad code must be readable in a log: %s" % [found]
	return _as_host(func(farm: Node) -> String:
		if farm.enter_walk_keypad(UPPER, "kp_command", ColonyRuin.KEYPAD_CODE) == "":
			return "A dead keypad must refuse even the right code."
		for step: Array in [[LOWER, "hab"], [LOWER, "lab"], [UPPER, "greenhouse"], [UPPER, "command"]]:
			farm.throw_walk_breaker(step[0], step[1])
		for attempt: int in 3:
			if farm.enter_walk_keypad(UPPER, "kp_command", "0000") == "":
				return "A wrong code must be refused."
		if farm.walk_area_state(UPPER).door_open("d_command"):
			return "A wrong code must not open the door."
		for code: String in found:
			if farm.enter_walk_keypad(UPPER, "kp_command", code) == "":
				break
		if not farm.walk_area_state(UPPER).door_open("d_command"):
			return "The code from the logs must open the door, with no lockout after wrong tries."
		if JSON.stringify(farm.walk_areas).contains(ColonyRuin.KEYPAD_CODE):
			return "The code must never be in the synced save."
		return "")


func test_the_bulkhead_needs_its_presses_then_stays_open() -> String:
	return _as_host(func(farm: Node) -> String:
		var area: WalkArea = WalkArea.get_area(LOWER)
		var store: Vector2i = area.cache_in("c_store")["cell"]
		for press: int in ColonyRuin.BULKHEAD_PRESSES - 1:
			if farm.pry_walk_bulkhead(LOWER, "bh_store") != "":
				return "Each heave must count."
		var state: WalkAreaState = farm.walk_area_state(LOWER)
		if state.bulkhead_open("bh_store") or state.reachable(area.spawn_cell).has(store):
			return "The bulkhead holds until its last heave."
		if state.presses_on("bh_store") != ColonyRuin.BULKHEAD_PRESSES - 1:
			return "The heaves so far must be kept."
		var parsed: Dictionary = _json_save(farm)
		var other: Node = _farm()
		var loaded: String = other.farm_from_dict(parsed)
		var kept: int = other.walk_area_state(LOWER).presses_on("bh_store") if loaded == "" else -1
		other.free()
		if loaded != "" or kept != ColonyRuin.BULKHEAD_PRESSES - 1:
			return "The heaves must survive a JSON save: %s %d" % [loaded, kept]
		farm.pry_walk_bulkhead(LOWER, "bh_store")
		state = farm.walk_area_state(LOWER)
		if not state.bulkhead_open("bh_store") or not state.reachable(area.spawn_cell).has(store):
			return "The last heave opens the storeroom."
		farm.pry_walk_bulkhead(LOWER, "bh_store")
		if not farm.walk_area_state(LOWER).bulkhead_open("bh_store"):
			return "The bulkhead stays open."
		return "")


func test_logs_are_collected_once_and_pay_once() -> String:
	return _as_host(func(farm: Node) -> String:
		if farm.read_walk_log(LOWER, "airlock_board") != "":
			return "A log must be collected."
		if farm.read_walk_log(LOWER, "airlock_board") == "":
			return "A log is collected once."
		if farm.read_walk_log(LOWER, "lab_terminal") == "":
			return "A terminal log needs power (and the lab door)."
		var solved: String = _solve(farm)
		if solved != "":
			return solved
		var before: int = farm.credits
		var total: int = farm.walk_logs_count(LOWER)[1]
		for area_id: String in ColonyRuin.area_ids():
			for entry: Dictionary in WalkArea.get_area(area_id).logs:
				if entry["id"] != "airlock_board" and farm.read_walk_log(area_id, entry["id"]) != "":
					return "Log %s must be readable once the puzzles are done." % entry["id"]
		if farm.walk_logs_count(LOWER) != [total, total]:
			return "Every log must count: %s" % [farm.walk_logs_count(LOWER)]
		var paid: int = int(ColonyRuin.ALL_LOGS_REWARD.get("credits", 0))
		if farm.credits != before + paid:
			return "All the logs pay their reward once: %d -> %d" % [before, farm.credits]
		var other: Node = _farm()
		var problem: String = other.farm_from_dict(farm.farm_to_dict())
		if problem == "":
			other.read_walk_log(LOWER, "airlock_board")
			other._reward_all_logs(LOWER)
			if other.credits != farm.credits:
				problem = "The reward must not pay again after a load."
		other.free()
		return problem)


func test_caches_are_looted_once_with_their_items() -> String:
	return _as_host(func(farm: Node) -> String:
		if farm.loot_walk_cache(LOWER, "c_lab") == "":
			return "The lab cache is behind the powered door."
		var solved: String = _solve(farm)
		if solved != "":
			return solved
		var before: int = farm.credits
		if farm.loot_walk_cache(LOWER, "c_lab") != "" or farm.credits != before + 30:
			return "The lab cache pays once."
		if farm.colony_item_count(ColonyRuin.OLD_STANDARDS[0]) != 1:
			return "The lab cache holds an old standard."
		if farm.loot_walk_cache(LOWER, "c_lab") == "" or farm.colony_item_count(ColonyRuin.OLD_STANDARDS[0]) != 1:
			return "A cache is looted once."
		if farm.loot_walk_cache(LOWER, "c_store") != "" or farm.colony_item_count(ColonyRuin.RECIPE_CARD) != 1:
			return "The storeroom holds the recipe card."
		if farm.loot_walk_cache(UPPER, "c_command") != "" or farm.decor_stock(ColonyRuin.DECOR_ITEMS[3]) != 1 or farm.colony_item_count(ColonyRuin.DECOR_ITEMS[3]) != 0:
			return "The command cache holds the plaque."
		for item_id: String in ColonyRuin.DECOR_ITEMS + ColonyRuin.OLD_STANDARDS + [ColonyRuin.RECIPE_CARD]:
			if DataManager.get_value(&"items", "%s/display_name" % item_id, "") == "":
				return "%s needs an entry in items.json." % item_id
		var other: Node = _farm()
		var problem: String = other.farm_from_dict(_json_save(farm))
		if problem == "" and (other.colony_item_count(ColonyRuin.RECIPE_CARD) != 1 or other.loot_walk_cache(LOWER, "c_lab") == ""):
			problem = "Found items and looted caches must survive a save."
		other.free()
		return problem)


func test_every_target_is_reachable_once_the_puzzles_are_done() -> String:
	return _as_host(func(farm: Node) -> String:
		var lower: WalkArea = WalkArea.get_area(LOWER)
		var upper: WalkArea = WalkArea.get_area(UPPER)
		var reach: Dictionary = farm.walk_area_state(LOWER).reachable(lower.spawn_cell)
		for cell: Vector2i in [lower.hatch_cell, lower.stairs[0]["cell"], lower.breaker_in("hab")["cell"], lower.breaker_in("lab")["cell"], lower.bulkhead_in("bh_store")["cell"]]:
			if not reach.has(cell):
				return "Downstairs %s must be reachable from the start." % cell
		for cell: Vector2i in [lower.cache_in("c_lab")["cell"], lower.cache_in("c_store")["cell"], lower.log_in("store_ledger")["cell"]]:
			if reach.has(cell):
				return "Downstairs %s must be locked away at first." % cell
		var up: Dictionary = farm.walk_area_state(UPPER).reachable(upper.spawn_cell)
		for cell: Vector2i in [upper.stairs[0]["cell"], upper.breaker_in("greenhouse")["cell"], upper.breaker_in("command")["cell"], upper.keypad_in("kp_command")["cell"]]:
			if not up.has(cell):
				return "Upstairs %s must be reachable from the landing." % cell
		if up.has(upper.cache_in("c_command")["cell"]):
			return "The command room is locked at first."
		var solved: String = _solve(farm)
		if solved != "":
			return solved
		for area: WalkArea in [lower, upper]:
			var after: Dictionary = farm.walk_area_state(area.id).reachable(area.spawn_cell)
			for target: Array in area.targets():
				if not after.has(target[2]):
					return "%s %s on %s must be reachable after the puzzles." % [target[0], target[1], area.id]
		return "")


func test_an_old_save_without_the_new_keys_loads() -> String:
	return _as_host(func(farm: Node) -> String:
		var saved: Dictionary = farm.farm_to_dict()
		saved.erase("walk_collectibles")
		saved["walk_areas"] = { MineCrawl.ID: { "levers": ["l0"], "looted": [] } }
		var old: Node = _farm()
		var problem: String = old.farm_from_dict(saved)
		if problem == "" and (old.walk_area_state(LOWER).is_thrown("hab") or old.colony_item_count(ColonyRuin.RECIPE_CARD) != 0):
			problem = "An old save loads with the ruin untouched."
		if problem == "" and not old.walk_area_state(MineCrawl.ID).door_open("d0"):
			problem = "An old save keeps its mine lever."
		old.free()
		if problem != "":
			return problem
		for bad: Array in [["walk_collectibles", "junk"], ["walk_collectibles", { "x": -1 }], ["walk_areas", { LOWER: { "breakers": "hab" } }], ["walk_areas", { LOWER: { "pry": { "bh_store": "two" } } }]]:
			var broken: Dictionary = farm.farm_to_dict()
			broken[bad[0]] = bad[1]
			var malformed: Node = _farm()
			var refused: bool = malformed.farm_from_dict(broken) != ""
			malformed.free()
			if not refused:
				return "A bad %s must be refused: %s" % [bad[0], bad[1]]
		if not GameStateScript.SAVED_LATER.has("walk_collectibles"):
			return "walk_collectibles must be in SAVED_LATER."
		for action: StringName in [&"throw_walk_breaker", &"enter_walk_keypad", &"pry_walk_bulkhead", &"read_walk_log"]:
			if not FarmCommands.ACTIONS.has(action):
				return "%s must be a host command." % action
		return "")


# --- co-op -----------------------------------------------------------------------

func _walkers(session: Node) -> Node:
	var state: Node = session.commands.state
	var rovers: Node = RoversScript.new()
	rovers.start(session, state)
	var walkers: Node = WalkersScript.new()
	walkers.start(session, state, rovers)
	session.commands.walkers = walkers
	_made.append_array([walkers, rovers])
	return walkers


func _guest(host: Node) -> Node:
	var session := _session()
	session.to = host
	session.id = 100 + _sessions.size()
	session.join("colony ruin")
	_until(func() -> bool: return _got(session, "joined"))
	return session


func _end_with(problem: String) -> String:
	for node: Node in _made:
		node.free()
	_made.clear()
	CoopWalkers.forget()
	return _finish(problem)


func test_a_guest_walks_in_only_beside_the_parked_rover() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	_guest(host)
	var lower: WalkArea = WalkArea.get_area(LOWER)
	var upper: WalkArea = WalkArea.get_area(UPPER)
	var spawn: Vector3 = lower.cell_to_world(lower.spawn_cell)
	var landing: Vector3 = upper.cell_to_world(lower.stairs[0]["to_cell"])
	var rover_id: String = mine.farm.rover_for(GUEST_ID)
	var now: int = Time.get_ticks_msec()
	var park := ColonyRuin.PARK_AT
	if host.commands.execute(GUEST_ID, &"throw_walk_breaker", [LOWER, "hab"]) == "":
		return _end_with("A guest outside the ruin threw a breaker.")
	mine.farm.player_places[GUEST_ID] = ["colony_mine", 0]
	mine.rovers._poses[rover_id] = [[park.x, 0.0, park.y, 0.0, 0.0, true], now]
	if mine._may_enter_area(GUEST_ID, lower, spawn):
		return _end_with("A guest not on the farm walked in.")
	mine.farm.player_places[GUEST_ID] = [ZonePresence.FARM, 0]
	mine.rovers._poses[rover_id] = [[0.0, 0.0, 0.0, 0.0, 0.0, true], now]
	if mine._may_enter_area(GUEST_ID, lower, spawn):
		return _end_with("A guest with the rover far from the ruin walked in.")
	# The host's last pose of the guest's rover predates the full stop (its speed is stale and the
	# guest's farm scene is gone, so it never updates): the place alone decides, or entry and every
	# stair change would be refused for good.
	mine.rovers._drivers[rover_id] = [GUEST_ID, now]
	mine.rovers._poses[rover_id] = [[park.x, 0.0, park.y, 0.0, ColonyRuin.PARK_STOPPED_MPS + 2.0, true], now - 60000]
	if not mine._may_enter_area(GUEST_ID, lower, spawn) or not mine._may_enter_area(GUEST_ID, upper, landing):
		mine.rovers._drivers.erase(rover_id)
		return _end_with("A stale moving pose at the pad must not lock the guest out.")
	mine.rovers._drivers.erase(rover_id)
	mine.rovers._poses[rover_id] = [[park.x + ColonyRuin.PARK_PAD_SIZE.x * 0.5, 0.0, park.y + ColonyRuin.PARK_PAD_SIZE.z * 0.5, 0.0, 0.0, true], now]
	if not mine._may_enter_area(GUEST_ID, lower, spawn):
		return _end_with("A rover in the pad's corner is parked.")
	mine.rovers._poses[rover_id] = [[park.x, 0.0, park.y, 0.0, 0.0, true], now]
	if mine._may_enter_area(GUEST_ID, lower, lower.cell_to_world(lower.cache_in("c_store")["cell"])):
		return _end_with("A guest appeared deep inside the ruin.")
	if not mine._may_enter_area(GUEST_ID, lower, spawn):
		return _end_with("A guest beside the parked rover must walk in at the airlock.")
	if not mine._may_enter_area(GUEST_ID, upper, landing):
		return _end_with("A guest taking the stairs must arrive on the landing.")
	if mine._may_enter_area(GUEST_ID, upper, upper.cell_to_world(upper.cache_in("c_command")["cell"])):
		return _end_with("A guest appeared in the command room.")
	mine.out[GUEST_ID] = [spawn.x, spawn.y, spawn.z, 0.0, 0.0]
	if mine._may_enter_area(GUEST_ID, lower, spawn):
		return _end_with("A guest walking on the farm is not in the ruin.")
	mine.out.erase(GUEST_ID)
	if mine._may_enter_area(GUEST_ID, WalkArea.get_area(MineCrawl.ID), WalkArea.get_area(MineCrawl.ID).cell_to_world(WalkArea.get_area(MineCrawl.ID).spawn_cell)):
		return _end_with("The mine rule must still refuse a guest on the farm.")
	return _end_with("")


## Slice 1237: the doors also take someone on foot, and put them back in front of the door.
func test_a_guest_walks_in_from_the_doorstep() -> String:
	var held: Array[String] = CoopSession.players.duplicate()
	CoopSession.players.assign([GameState.local_player_id, GUEST_ID])
	var problem: String = _from_the_doorstep()
	CoopSession.players.assign(held)
	return problem


func _from_the_doorstep() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	_guest(host)
	mine.farm.player_places[GUEST_ID] = [ZonePresence.FARM, 0]
	var now: int = Time.get_ticks_msec()
	for id: String in [MaybeShed.ID, LOWER]:
		var area: WalkArea = WalkArea.get_area(id)
		var spawn: Vector3 = area.cell_to_world(area.spawn_cell)
		var door: Vector3 = FootDoor.spot_of(id, mine.farm.dug)
		mine.rovers._poses[mine.farm.rover_for(GUEST_ID)] = [[0.0, 0.0, 0.0, 0.0, 0.0, true], now]
		mine.stand(GUEST_ID, door + Vector3(FootDoor.HOST_REACH_M + 1.0, 0, 0))
		if mine._may_enter_area(GUEST_ID, area, spawn):
			return _end_with("A guest far from the door of %s walked in." % id)
		mine.stand(GUEST_ID, door)
		if mine._may_enter_area(GUEST_ID, area, spawn + Vector3(8, 0, 0)):
			return _end_with("A guest appeared deep inside %s." % id)
		if not mine._may_enter_area(GUEST_ID, area, spawn):
			return _end_with("A guest at the door of %s must walk in." % id)
		# Their computer can be slow to open the room, so the host hears nothing for a while.
		mine._heard_at[GUEST_ID] = now - WalkersScript.SILENT_MS - 1000
		mine.tick(now)
		if mine.is_out(GUEST_ID) or not mine._may_enter_area(GUEST_ID, area, spawn):
			return _end_with("A slow guest at the door of %s must still walk in." % id)
		mine.enter_area(GUEST_ID, id, [spawn.x, spawn.y, spawn.z, 0.0, 0.0])
		if id == LOWER:
			var upper: WalkArea = WalkArea.get_area(UPPER)
			if not mine._may_enter_area(GUEST_ID, upper, upper.cell_to_world(area.stairs[0]["to_cell"])):
				return _end_with("A guest who walked in must be able to take the stairs.")
		mine.leave_area(GUEST_ID)
		if not mine.is_out_on_farm(GUEST_ID) or mine.spot(mine.out[GUEST_ID]).distance_to(door) > 0.1:
			return _end_with("A guest who walked into %s must come out at its door." % id)
		# A driver comes out in the rover, as before.
		mine.out.erase(GUEST_ID)
		mine.enter_area(GUEST_ID, id, [spawn.x, spawn.y, spawn.z, 0.0, 0.0])
		mine.leave_area(GUEST_ID)
		if mine.is_out(GUEST_ID):
			return _end_with("A guest who drove to %s came out on foot." % id)
	return _end_with("")


func test_only_someone_on_foot_gets_the_door() -> String:
	for id: String in [MaybeShed.ID, LOWER]:
		var step: Vector2 = FootDoor.step_of(id)
		if FootDoor.door_near(step + Vector2(0, 1)).get("area") != id or not FootDoor.door_near(step + Vector2(0, 9)).is_empty():
			return "The door of %s should be in reach at its step only." % id
	return "" if FootDoor.step_of(MineCrawl.ID) == Vector2.INF else "The mine has no door to walk in by."


## Puts the guest in `area` standing on `cell`, as the host holds a walker who got there.
func _stand(mine: Node, area: WalkArea, cell: Vector2i) -> void:
	var at: Vector3 = area.cell_to_world(cell)
	mine.enter_area(GUEST_ID, area.id, [at.x, at.y, at.z, 0.0, 0.0])


func test_a_guest_works_the_puzzles_through_the_host() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	_guest(host)
	var lower: WalkArea = WalkArea.get_area(LOWER)
	var upper: WalkArea = WalkArea.get_area(UPPER)
	var run := func(action: StringName, args: Array) -> String: return str(host.commands.execute(GUEST_ID, action, args))
	var farm: Node = mine.farm
	# Reach: at the airlock start every target is too far, and nothing changed.
	_stand(mine, lower, lower.spawn_cell)
	if run.call(&"throw_walk_breaker", [LOWER, "hab"]) == "" or farm.walk_area_state(LOWER).is_thrown("hab"):
		return _end_with("A breaker out of reach was thrown.")
	if run.call(&"pry_walk_bulkhead", [LOWER, "bh_store"]) == "" or run.call(&"enter_walk_keypad", [UPPER, "kp_command", ColonyRuin.KEYPAD_CODE]) == "":
		return _end_with("A bulkhead or keypad out of reach (or out of the area) was used.")
	# The breakers, one floor each way.
	_stand(mine, lower, lower.breaker_in("hab")["cell"])
	if run.call(&"throw_walk_breaker", [LOWER, "hab"]) != "":
		return _end_with("The hab breaker must throw from beside it.")
	_stand(mine, lower, lower.breaker_in("lab")["cell"])
	if run.call(&"throw_walk_breaker", [LOWER, "lab"]) != "":
		return _end_with("The lab breaker must throw after the hab's.")
	_stand(mine, upper, upper.breaker_in("greenhouse")["cell"])
	if run.call(&"throw_walk_breaker", [UPPER, "greenhouse"]) != "":
		return _end_with("The greenhouse breaker needs the lab breaker downstairs, which is on.")
	# The command keypad is dead until the command breaker is thrown.
	_stand(mine, upper, upper.keypad_in("kp_command")["cell"])
	if run.call(&"enter_walk_keypad", [UPPER, "kp_command", ColonyRuin.KEYPAD_CODE]) == "" or farm.walk_area_state(UPPER).door_open("d_command"):
		return _end_with("A dead keypad must refuse even the right code.")
	_stand(mine, upper, upper.breaker_in("command")["cell"])
	if run.call(&"throw_walk_breaker", [UPPER, "command"]) != "":
		return _end_with("The command breaker needs hab, lab and greenhouse.")
	_stand(mine, upper, upper.keypad_in("kp_command")["cell"])
	var wrong: String = run.call(&"enter_walk_keypad", [UPPER, "kp_command", "0000"])
	if wrong == "" or wrong.contains(ColonyRuin.KEYPAD_CODE):
		return _end_with("A wrong code is refused without giving the code away: %s" % wrong)
	if run.call(&"enter_walk_keypad", [UPPER, "kp_command", ColonyRuin.KEYPAD_CODE]) != "" or not farm.walk_area_state(UPPER).door_open("d_command"):
		return _end_with("The right code must open the command door.")
	# The bulkhead takes its presses, one request each.
	_stand(mine, lower, lower.bulkhead_in("bh_store")["cell"])
	for press: int in ColonyRuin.BULKHEAD_PRESSES:
		if run.call(&"pry_walk_bulkhead", [LOWER, "bh_store"]) != "":
			return _end_with("Heave %d on the bulkhead was refused." % press)
	if not farm.walk_area_state(LOWER).bulkhead_open("bh_store"):
		return _end_with("The guest's heaves must open the bulkhead.")
	# The keypad's code never leaves the host: not in the farm sent to guests, nor in a refusal.
	var sent: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "The guest's farm")
	if sent.has("problem"):
		return _end_with(sent["problem"])
	# A guest's hashed id is 64 random hex digits, which hold the code by chance in one run of about a
	# thousand. So only the ids that are plain hashes are left out; everything else sent is searched.
	var ids: Dictionary = sent["data"]["farm"]["guest_ids"]
	for hashed: String in ids.keys():
		if hashed.length() != 64 or not hashed.is_valid_hex_number():
			return _end_with("A guest's id is a hash, not %s." % hashed)
	sent["data"]["farm"]["guest_ids"] = ids.values()
	var hex: String = var_to_bytes(sent["data"]).hex_encode()
	if not hex.contains("kp_command".to_utf8_buffer().hex_encode()):
		return _end_with("The sync check must see the walk areas it is checking.")
	if hex.contains(ColonyRuin.KEYPAD_CODE.to_utf8_buffer().hex_encode()):
		return _end_with("The keypad code is in the farm sent to guests.")
	return _end_with("")


func test_a_pending_arrival_of_another_flow_is_not_the_ruins() -> String:
	var held_pending: bool = ZoneDepth.arrive_pending
	var held_from: String = ZoneDepth.arrive_from
	var pose := Transform3D(Basis.IDENTITY, Vector3(5.0, 1.0, 5.0))
	var problem: String = ""
	WalkAreaScene.begin(MineCrawl.ID, pose)
	if ColonyRuin.take_arrival() or not ZoneDepth.arrive_pending:
		problem = "The mine crawl's pending arrival is not the farm's."
	WalkAreaScene.begin(LOWER, pose)
	if problem == "" and ZoneDepth.arrive_from != LOWER:
		problem = "A ruin visit tags its arrival."
	# A load (or a join) forgets a visit left unfinished.
	var farm: Node = _farm()
	if problem == "" and (farm.farm_from_dict(farm.farm_to_dict()) != "" or ColonyRuin.take_arrival()):
		problem = "A load must not put a rover back at another save's pose."
	farm.free()
	ZoneDepth.arrive_pending = held_pending
	ZoneDepth.arrive_from = held_from
	return problem


func test_nothing_is_dug_or_built_on_the_ruin() -> String:
	return _as_host(func(farm: Node) -> String:
		# The spots are in metres; a farm cell is Terrain.CELL_M across (slice 352).
		var inside := Terrain.cell_at(ColonyRuin.ENTRANCE_AT)
		var park := Terrain.cell_at(ColonyRuin.PARK_AT)
		for cell: Vector2i in [inside, park]:
			if not ColonyRuin.on_footprint(cell) or farm.dig_problem(cell) != ColonyRuin.DIG_REFUSAL:
				return "Digging at %s must be refused." % cell
			farm.stone = 99
			if farm.place_stone(Vector3i(cell.x, 0, cell.y), StonePieces.PAD) != ColonyRuin.DIG_REFUSAL:
				return "Building at %s must be refused." % cell
		if ColonyRuin.on_footprint(Vector2i(0, 0)):
			return "The ruin's footprint must not reach the farm."
		return "")


func test_a_cross_floor_breaker_that_is_not_there_is_an_error() -> String:
	for area_id: String in ColonyRuin.area_ids():
		if WalkArea.get_area(area_id).problem() != "":
			return "The shipped %s must be valid." % area_id
	var upper: WalkArea = ColonyRuin.build_upper()
	for bad: String in [LOWER + ":nope", "no_such_area:hab", LOWER + ":hab:extra", UPPER + ":command"]:
		var command: Dictionary = upper.breakers[1]
		upper.breakers.assign([{ "id": "greenhouse", "cell": Vector2i(5, 4), "needs": [bad] }, command])
		if upper.problem() == "":
			return "A breaker need '%s' that is not a breaker of another area must be a problem." % bad
	return ""
