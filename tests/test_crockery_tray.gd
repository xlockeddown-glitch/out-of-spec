extends RefCounted

const C := preload("res://scripts/world/crockery.gd")
const State := preload("res://scripts/autoload/GameState.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const World := preload("res://tests/test_claim_world.gd")

static func solution(item: String) -> String:
	var moves: String = ""
	for i: int in C.PIECES:
		moves += C.move(i, C.turn(item, i), i)
	return moves

func test_six_days_every_piece_one_fit() -> String:
	for world: int in range(1, 61):
		var seen: Array = []
		for day: int in range(4, 10):
			var pair := C.pair(world, day)
			if pair.size() != 2 or pair != C.pair(world, day) or pair == C.pair(world, day + 1):
				return "Expected exactly two shared trays."
			for item: String in pair:
				if item in seen or not C.WARE.has(item):
					return "Repeated pot within six days."
				seen.append(item)
	for item: String in C.WARE:
		var right := solution(item)
		for i: int in C.PIECES:
			var fits: int = 0
			for place: int in C.PIECES:
				for rotation: int in 4:
					var trial := right.substr(0, i) + C.move(i, rotation, place) + right.substr(i + 1)
					fits += int(C.replay(item, trial) == 0)
			if fits != 1 or C.replay(item, right) != 0:
				return "Ambiguous or impossible %s." % item
	return ""

func test_level_reserved_and_reachable() -> String:
	var context := LayoutSweep.lane_context()
	var farm := State.new()
	var why: String = ""
	for world: int in range(1, 61):
		farm.set_world_seed(world)
		var obstacles: Dictionary[Vector2i, String] = context.fixed.duplicate()
		for prop: Dictionary in BigScatter.props(world):
			LayoutSweep._box(obstacles, prop.at, Vector2(prop.size.x, prop.size.z) * 0.5, "rock")
		var at := C.site(farm)
		if at != C.SITES.front() or Terrain.cell_at(at) in obstacles:
			why = "Missing or obstructed table on seed %d." % world
			break
		LayoutSweep._box(obstacles, at, Vector2(1, 0.44), "tray")
		var visited := LayoutSweep._reachable(obstacles)
		if not LayoutSweep._has_approach(visited, ColonyRuin.PARK_AT) or not Terrain.neighbors(Terrain.cell_at(at)).any(func(cell: Vector2i) -> bool: return visited.has(cell)):
			why = "Blocked approach on seed %d." % world
			break
	farm.free()
	for at: Vector2 in C.SITES:
		if BiomeData.is_road_cell(Terrain.cell_at(at)) or DrawnPaths.on_drawn_path(at, 1.1):
			return "Road at %s." % at
		for x: int in [-1, 0, 1]:
			for z: float in [-0.44, 0.0, 0.44]:
				var point := at + Vector2(x, z)
				if absf(Terrain.height(point, {}) - Terrain.height(at, {})) > 0.04 or point.distance_to(ColonyRuin.PARK_AT) < 4 or point.distance_to(ColonyRuin.ENTRANCE_AT) < 7:
					return "Uneven or crowded ground at %s." % point
	return why

func _check(check: Callable) -> String:
	var farm := State.new()
	farm.build_registry()
	farm.set_world_seed(384)
	var clock: float = GameClock.elapsed_days
	GameClock.elapsed_days = -0.1
	farm.walkers_node = CoopWalkers.get_script().new()
	farm.walkers_node.stand(HOST, Vector3(83, 0, 15))
	var why: String = check.call(farm, C.pair(384, 0)[0])
	farm.walkers_node.free()
	farm.free()
	GameClock.elapsed_days = clock
	return why

func test_old_ground_and_cached_fallback() -> String:
	return _check(func(farm: State, item: String) -> String:
		for at: Vector2 in C.SITES:
			var cell := Terrain.cell_at(at)
			var spot := Vector3i(cell.x, 0, cell.y)
			if C.site(farm) != at or farm.dig_problem(cell) != ColonyRuin.DIG_REFUSAL or farm.place_structure(spot, "fence", 0) != ColonyRuin.DIG_REFUSAL or farm.place_stone(spot, StonePieces.PAD) != ColonyRuin.DIG_REFUSAL:
				return "Unguarded or missing table."
			if at == C.SITES[0]:
				farm.stone_pieces[cell] = StonePieces.PAD
			else:
				farm.dug[cell] = 1
			for frame: int in 50:
				if C.site(farm) != at:
					return "Rescanned before the change signal."
			var saved := farm.farm_to_dict()
			saved.erase("crockery")
			var problem := farm.farm_from_dict(saved)
			if problem != "" or farm.crockery != {}:
				return "Old book failed. " + problem
		return "" if C.site(farm) == Vector2.INF and not farm.mend_crockery(item, 0, solution(item), 0).ok else "No free site.")

func test_host_replays_before_paying() -> String:
	return _check(func(farm: State, item: String) -> String:
		var right := solution(item)
		var miss := C.move(0, 0, 0)
		var before := farm.farm_to_dict()
		for moves: String in [right.left(5), right + miss, miss.repeat(2) + right, miss.repeat(59) + right, "?", right[0] + right]:
			if farm.mend_crockery(item, 0, moves, 0).ok:
				return "Host accepted an impossible or misgraded mend."
		for args: Array in [[item, NAN, right, 0], [item, 0, [], 0], [item, 0, right, NAN], []]:
			if FarmCommands.problem(&"mend_crockery", args) == "":
				return "Malformed command."
		farm.walkers_node.riding[HOST] = GameState.ROVER
		if farm.mend_crockery(item, 0, right, 0).ok:
			return "Paid a rider."
		farm.walkers_node.riding.clear()
		farm.walkers_node.stand(HOST, Vector3(86.01, 0, 15))
		if farm.mend_crockery(item, 0, right, 0).ok:
			return "Reached too far."
		farm.walkers_node.stand(HOST, Vector3(83, 0, 15))
		var tomorrow: String = C.pair(384, 1)[0]
		if farm.mend_crockery(tomorrow, 0, solution(tomorrow), 0).ok or farm.mend_crockery("?", 0, right, 0).ok or farm.farm_to_dict() != before:
			return "A refusal changed the farm."
		farm.walkers_node.stand(HOST, Vector3(85.99, 0, 15))
		if not farm.mend_crockery(item, 0, miss + right, 0).ok or farm.mend_crockery(item, 0, right, 0).ok:
			return "First miss, reach or repeat."
		if C.pair(384, 0).size() != 2:
			return "No second tray."
		var next: String = C.pair(384, 0)[1]
		if not farm.mend_crockery(next, 0, solution(next), 0).ok or farm.mend_crockery(next, 0, solution(next), 0).ok:
			return "Two per day."
		var xp := farm.skill_xp("archaeology", HOST)
		if xp != 8 or xp >= farm.WALK_XP_LOG or xp > 2 * Forage.KINDS.stone.xp or C.replay(item, miss.repeat(2) + right) != 1 or C.replay(item, miss.repeat(4) + right) != 2:
			return "Wrong grade or more than two stones."
		GameClock.elapsed_days = 0.0
		return "" if not farm.mend_crockery(next, 0, solution(next), 0).ok and C.paid(farm.crockery, HOST, 1).is_empty() else "Paid yesterday.")

func test_shelf_survives_save() -> String:
	return _check(func(farm: State, item: String) -> String:
		if not farm.mend_crockery(item, 0, solution(item), 0).ok:
			return "Missing first mend."
		var saved := farm.farm_to_dict()
		farm.crockery = {}
		if farm.farm_from_dict(saved) != "" or farm.crockery.get("shelf") != [item] or farm.crockery.done[HOST] != {item: 0} or farm.crockery.counts[HOST] != 1:
			return "Lost shelf, daily limit or count on load."
		for bad: Variant in [null, 3, NAN, "pot", [], {"shelf": []}]:
			if farm.farm_dict_problem(saved.merged({"crockery": bad}, true)) == "":
				return "Accepted broken record."
		for wrong: Dictionary in [{"shelf": [item, item]}, {"shelf": [NAN]}, {"day": -1}, {"counts": {HOST: C.MAX_COUNT + 1}}, {"done": {HOST: {item: 3}}}, {"done": {HOST: false}}]:
			saved.crockery = farm.crockery.merged(wrong, true)
			if farm.farm_dict_problem(saved) == "":
				return "Accepted %s." % wrong
		return "")

func test_shelf_cost_and_tally() -> String:
	var view := CrockeryView.new()
	var held: Dictionary = GameState.crockery
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	var why: String = ""
	var last: int = 0
	for n: int in [0, 1, 11, 12]:
		GameState.crockery = {"shelf": C.WARE.keys().slice(0, n), "day": 0, "done": {}, "counts": {HOST: 3, "player_2": 2, "player_3": 1, "player_4": 6}}
		GameState.crockery_changed.emit()
		var triangles: int = view.display.mesh.get_faces().size() / 3
		print("  Shelf %d uses %d triangles." % [n, triangles])
		var section: Dictionary = Notebook.sections(Notebook.COLONY, GameState, HOST).back()
		if triangles <= last or triangles > 5000 or Notebook.tally([section]) != [n, 12] or view.sign.visible != (n == 12):
			why = "Shelf cost, sign or tally at %d." % n
		last = triangles
	if view.sign.text.split("\n").size() != 3 or "PLAYER 3" in view.sign.text:
		why = "Wrong names."
	view.free()
	GameState.crockery = held
	return why

func test_prompt_controls_refusal_and_interruptions() -> String:
	var world := World.new()
	var saved := world._saved()
	var root := world._tree().root
	var scale: float = root.content_scale_factor
	root.content_scale_factor = GameSettings.TEXT_SIZES.max()
	var paused: bool = GameClock.paused
	GameClock.paused = true
	GameClock.elapsed_days = 0.2
	GameState.set_world_seed(384)
	GameState.crockery = {}
	var farm: Node = await world._open_farm()
	var why: String = await _play(world, farm)
	world._end_farm(farm)
	world._put_back(saved)
	GameClock.paused = paused
	root.content_scale_factor = scale
	return why

func _play(world: World, farm: Node) -> String:
	var root := world._tree().root
	var at := C.site(GameState)
	await world._stand(at + Vector2.DOWN * 1.6)
	var view: ForageView = farm._forage
	view.left.assign([{"at": at + Vector2.DOWN * 1.9, "id": "packet_0", "kind": "packet"}])
	view._last_at = Vector2.INF
	if not farm.verb_target().has("forage"):
		return "Lost the closer find."
	GameState.walk_collectibles.seed_stock = WalkAreaState.COUNT_MAX
	if world._verb(farm) != "Piece something together" or not farm._crockery.visible:
		return "A full pack hid the tray. " + world._verb(farm)
	var camera: Camera3D = farm._world_camera
	var door := camera.unproject_position(farm._ruin_pad.global_position + Vector3.RIGHT * 5)
	if camera.unproject_position(farm._crockery.global_position).distance_to(door) < 80:
		return "In front of the door."
	root.push_input(world._press(KEY_E))
	await world._frames()
	var page := farm.get_node_or_null("CrockeryUI") as CrockeryUI
	if page == null or not root.get_visible_rect().encloses(page.shell.panel.get_global_rect()):
		return "No page or too large."
	var push := InputEventJoypadMotion.new()
	push.axis = JOY_AXIS_LEFT_X
	push.axis_value = 0.9
	page._input(push)
	page._input(push)
	var press := InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_A
	press.pressed = true
	page._input(press)
	if page.turns[page.piece] != 1:
		return "One push should select Turn."
	press.button_index = JOY_BUTTON_DPAD_RIGHT
	page._input(press)
	if root.gui_get_focus_owner() != page.keys[2]:
		return "D-pad did not move to the place key."
	for pot: String in C.WARE:
		var original: String = page.item
		page.item = pot
		for i: int in 6:
			if Geometry2D.triangulate_polygon(page._shape(i)).is_empty():
				return "Broken outline on %s piece %d." % [pot, i]
		page.item = original
	page.turns[page.piece] = 0
	page.attempt()
	if page.misses != 1 or not page.fixed.is_empty() or GameState.crockery != {}:
		return "Miss did more than count."
	page.back = 0
	page.place = page.piece
	page.turns[page.piece] = C.turn(page.item, page.piece)
	page.attempt()
	if page.fixed.size() != 1 or not page.keys[0].has_focus():
		return "No settled mark or lost focus."
	page._input(world._press(KEY_ESCAPE))
	await world._frames()
	if is_instance_valid(page) or not GameState.crockery.is_empty():
		return "Kept a draft."
	for reason: String in ["move", "ride", "menu", "talk", "lost", "storm", "dawn", "refusal"]:
		page = CrockeryUI.new()
		farm.add_child(page)
		var modal := Control.new()
		farm.add_child(modal)
		match reason:
			"move": CoopWalkers.out[HOST][0] = 0.0
			"ride": CoopWalkers.riding[HOST] = GameState.ROVER
			"menu": modal.add_to_group(QuestsUI.MODAL_GROUP)
			"talk": modal.add_to_group(ConversationUI.GROUP)
			"lost":
				# Deliver just the tray's connection so the runner stays on the farm.
				for hook: Dictionary in CoopSession.lost.get_connections():
					if hook.callable.get_object() == page:
						hook.callable.call()
			"storm":
				while not StormLook.storm_today():
					GameState.world_seed += 1
			"dawn": GameClock.elapsed_days = 1.0
			"refusal":
				page.moves = "?"
				for i: int in 6:
					page.place = page.piece
					page.turns[page.piece] = C.turn(page.item, page.piece)
					await page.attempt()
				if page.fixed.size() == 6 or page.shell.note.text != C.REFUSED or GameState.crockery != {}:
					return "Showed a refused mend as finished."
				page.moves = ""
				for index: int in page.fixed:
					page.moves += C.move(index, C.turn(page.item, index), index)
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = true
				click.position = page.board.size / 2 + (page.ORIGIN + page._middle(page.place) - Vector2(480, 262)) * page._scale()
				page._click(click)
				if page.fixed.size() != 6 or GameState.crockery.get("shelf") != [page.item]:
					return "Mouse could not finish the mend."
				page.queue_free()
		await world._frames()
		modal.free()
		if is_instance_valid(page):
			return "Still open after " + reason
		CoopWalkers.riding.clear()
		GameClock.elapsed_days = 0.2
		GameState.world_seed = 384
		await world._stand(at + Vector2.DOWN * 1.6)
	return ""
