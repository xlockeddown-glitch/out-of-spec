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
		LayoutSweep._box(obstacles, at, Vector2.ONE, "tray")
		var visited := LayoutSweep._reachable(obstacles)
		if not LayoutSweep._has_approach(visited, ColonyRuin.PARK_AT) or not Terrain.neighbors(Terrain.cell_at(at)).any(func(cell: Vector2i) -> bool: return visited.has(cell)):
			why = "Blocked approach on seed %d." % world
			break
	farm.free()
	for at: Vector2 in C.SITES:
		if BiomeData.is_road_cell(Terrain.cell_at(at)) or DrawnPaths.on_drawn_path(at, 1.1):
			return "Road at %s." % at
		for x: int in [-1, 0, 1]:
			for z: int in [-1, 0, 1]:
				var point := at + Vector2(x, z)
				if absf(Terrain.height(point, {}) - Terrain.height(at, {})) > 0.04 or point.distance_to(ColonyRuin.PARK_AT) < 4 or point.distance_to(ColonyRuin.ENTRANCE_AT) < 7:
					return "Uneven or crowded ground at %s." % point
	return why

func _check(check: Callable) -> String:
	var farm := State.new()
	farm.build_registry()
	farm.set_world_seed(384)
	var clock: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.2
	farm.walkers_node = CoopWalkers.get_script().new()
	farm.walkers_node.stand(HOST, Vector3(83, 0, 15))
	var why: String = check.call(farm, C.pair(384, 1)[0])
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
		return "" if C.site(farm) == Vector2.INF and not farm.mend_crockery(item, 1, solution(item), 0).ok else "No free site.")

func test_host_replays_before_paying() -> String:
	return _check(func(farm: State, item: String) -> String:
		var right := solution(item)
		var miss := C.move(0, 0, 0)
		var before := farm.farm_to_dict()
		for moves: String in [right.left(5), right + miss, miss.repeat(2) + right, miss.repeat(59) + right, "?", right[0] + right]:
			if farm.mend_crockery(item, 1, moves, 0).ok:
				return "Host accepted an impossible or misgraded mend."
		for args: Array in [[item, NAN, right, 0], [item, 1, [], 0], [item, 1, right, NAN], []]:
			if FarmCommands.problem(&"mend_crockery", args) == "":
				return "Malformed command."
		farm.walkers_node.riding[HOST] = GameState.ROVER
		if farm.mend_crockery(item, 1, right, 0).ok:
			return "Paid a rider."
		farm.walkers_node.riding.clear()
		farm.walkers_node.stand(HOST, Vector3(86.01, 0, 15))
		if farm.mend_crockery(item, 1, right, 0).ok:
			return "Reached too far."
		farm.walkers_node.stand(HOST, Vector3(83, 0, 15))
		var tomorrow: String = C.pair(384, 2)[0]
		if farm.mend_crockery(tomorrow, 1, solution(tomorrow), 0).ok or farm.mend_crockery("?", 1, right, 0).ok or farm.farm_to_dict() != before:
			return "A refusal changed the farm."
		farm.walkers_node.stand(HOST, Vector3(85.99, 0, 15))
		if not farm.mend_crockery(item, 1, miss + right, 0).ok or farm.mend_crockery(item, 1, right, 0).ok:
			return "First miss, reach or repeat."
		if C.pair(384, 1).size() != 2:
			return "No second tray."
		var next: String = C.pair(384, 1)[1]
		if not farm.mend_crockery(next, 1, solution(next), 0).ok or farm.mend_crockery(next, 1, solution(next), 0).ok:
			return "Two per day."
		var xp := farm.skill_xp("archaeology", HOST)
		if xp != 8 or xp >= farm.WALK_XP_LOG or xp > 2 * Forage.KINDS.stone.xp or C.replay(item, miss.repeat(2) + right) != 1 or C.replay(item, miss.repeat(4) + right) != 2:
			return "Wrong grade or more than two stones."
		GameClock.elapsed_days = 1.2
		return "" if not farm.mend_crockery(next, 1, solution(next), 0).ok and C.paid(farm.crockery, HOST, 2).is_empty() else "Paid yesterday.")

func test_shelf_survives_save() -> String:
	return _check(func(farm: State, item: String) -> String:
		if not farm.mend_crockery(item, 1, solution(item), 0).ok:
			return "Missing first mend."
		var saved := farm.farm_to_dict()
		farm.crockery = {}
		if farm.farm_from_dict(saved) != "" or farm.crockery.get("shelf") != [item] or farm.crockery.done[HOST] != {item: 0} or farm.crockery.counts[HOST] != 1:
			return "Lost shelf, daily limit or count on load."
		for bad: Variant in [null, 3, NAN, "pot", [], {"shelf": []}]:
			if farm.farm_dict_problem(saved.merged({"crockery": bad}, true)) == "":
				return "Accepted broken record."
		for wrong: Dictionary in [{"shelf": [item, item]}, {"shelf": [NAN]}, {"day": -1}, {"day": 0}, {"counts": {HOST: C.MAX_COUNT + 1}}, {"done": {HOST: {item: 3}}}, {"done": {HOST: false}}]:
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
		GameState.crockery = {"shelf": C.WARE.keys().slice(0, n), "day": 1, "done": {}, "counts": {HOST: 3, "player_2": 2, "player_3": 1, "player_4": 6}}
		GameState.crockery_changed.emit()
		var triangles: int = view.display.mesh.get_faces().size() / 3
		print("  Shelf %d uses %d triangles." % [n, triangles])
		var section: Dictionary = _section("CROCKERY", GameState, HOST)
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
	for reason: String in ["move", "ride", "menu", "talk", "lost", "storm", "dawn", "bed", "refusal"]:
		if reason == "storm":
			# A farm's first days never have one.
			GameClock.elapsed_days = Weather.CALM_DAYS + 1.2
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
			"bed":
				# Alone, the farm empties this list again within the frame.
				CoopBeds.in_bed.append(HOST)
				page._process(0.0)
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
		CoopBeds.in_bed.erase(HOST)
		CoopWalkers.riding.clear()
		GameClock.elapsed_days = 0.2
		GameState.world_seed = 384
		await world._stand(at + Vector2.DOWN * 1.6)
	return ""

func test_days_clock_and_seed() -> String:
	return _check(func(farm: State, item: String) -> String:
		for elapsed: float in [-1.8, -0.8, C.MAX_COUNT + 0.2]:
			GameClock.elapsed_days = elapsed
			var day: int = GameClock.get_day_index()
			var pot: String = C.pair(384, day)[0]
			if (day >= 1 and day <= C.MAX_COUNT) or farm.mend_crockery(pot, day, solution(pot), 0).ok or farm.crockery != {}:
				return "Mended on day %d." % day
		GameClock.elapsed_days = 1.2
		var later: String = C.pair(384, 2)[0]
		if not farm.mend_crockery(later, 2, solution(later), 0).ok:
			return "No mend on day 2."
		var book: Dictionary = farm.crockery.duplicate(true)
		GameClock.elapsed_days = 0.2
		if farm.mend_crockery(item, 1, solution(item), 0).ok or farm.farm_from_dict(farm.farm_to_dict()) != "" or farm.crockery != book:
			return "A clock set back paid again or cleared the day."
		GameClock.elapsed_days = 1.2
		if farm.mend_crockery(later, 2, solution(later), 0).ok or farm.skill_xp("archaeology", HOST) != C.PAY[0]:
			return "Paid twice for one day."
		var saved := farm.farm_to_dict()
		farm.set_world_seed(385)
		if farm.crockery.done != {} or farm.crockery.shelf != [later] or farm.farm_dict_problem(farm.farm_to_dict()) != "":
			return "A new seed left a record that can't be loaded."
		if farm.farm_from_dict(saved) != "" or farm.crockery != book:
			return "Loading a farm with another seed lost its day."
		GameClock.elapsed_days = 2.2
		return "" if farm.farm_from_dict(saved) == "" and farm.crockery.done == {} and farm.crockery.counts == {HOST: 1} else "Kept yesterday's trays.")

func test_replay_edges() -> String:
	var item: String = C.WARE.keys()[0]
	var right := solution(item)
	var miss := C.move(0, 0, 0)
	for row: Array in [[0, 0], [1, 0], [2, 1], [3, 1], [4, 2], [58, 2], [59, -1], [60, -1]]:
		if C.replay(item, miss.repeat(row[0]) + right) != row[1]:
			return "%d misses." % row[0]
	for bad: String in ["", right + right[0], right.left(5) + C.move(5, C.turn(item, 5), 0) + right[5], String.chr(255) + right,
			String.chr(256 + 24 * C.PIECES) + right, String.chr(0xFFFD) + right, String.chr(0x10FFFF) + right]:
		if C.replay(item, bad) != -1:
			return "Accepted moves %s." % bad.to_utf32_buffer().hex_encode()
	return ""

func test_bad_records() -> String:
	var pair := C.pair(384, 1)
	var other: String = C.pair(384, 2)[0]
	var players: Array = [HOST, "player_2"]
	var good := {"day": 1, "shelf": [pair[0], pair[1], other], "counts": {HOST: 2, "player_2": 1}, "done": {HOST: {pair[0]: 0, pair[1]: 2}}}
	if not C.valid(good, 384, players) or not C.valid({}, 384, players) or C.valid(good, 385, players):
		return "A good record or another world's."
	for wrong: Dictionary in [{"counts": {HOST: 2, "player_9": 1}}, {"done": {"player_3": {pair[0]: 0}}},
			{"counts": {HOST: 2}, "done": {HOST: {}, "player_2": {}}}, {"counts": {HOST: 1}},
			{"shelf": [pair[0], other]}, {"done": {HOST: {other: 0}}}, {"counts": {HOST: 0}, "done": {}},
			{"day": C.MAX_COUNT + 1, "done": {}}, {"day": 0, "done": {}}, {"extra": 1}]:
		if C.valid(good.merged(wrong, true), 384, players):
			return "Accepted %s." % wrong
	return ""

func test_nobody_in_bed_mends() -> String:
	return _check(func(farm: State, item: String) -> String:
		var beds: Array[String] = CoopBeds.in_bed.duplicate()
		CoopBeds.in_bed.assign([HOST])
		var slept: bool = farm.mend_crockery(item, 1, solution(item), 0).ok
		CoopBeds.in_bed.clear()
		var up: bool = farm.mend_crockery(item, 1, solution(item), 0).ok
		CoopBeds.in_bed.assign(beds)
		return "" if up and not slept else "Bed %s, up %s." % [slept, up])

# Counts how often the quests were looked at.
class Looked extends "res://scripts/autoload/GameState.gd":
	var looks: Array = []
	func update_quests(present: Array[String] = [], offers: bool = true, played: Dictionary = {}) -> void:
		looks.append(offers)
		super.update_quests(present, offers, played)

func test_mend_moves_quests_but_a_refusal_does_not() -> String:
	var clock: float = GameClock.elapsed_days
	var beds: Array[String] = CoopBeds.in_bed.duplicate()
	GameClock.elapsed_days = 0.2
	var farm := Looked.new()
	farm.build_registry()
	farm.set_world_seed(384)
	farm.walkers_node = CoopWalkers.get_script().new()
	farm.walkers_node.stand(HOST, Vector3(83, 0, 15))
	var commands: Node = FarmCommands.get_script().new()
	commands.state = farm
	commands.walkers = farm.walkers_node
	var item: String = C.pair(384, 1)[0]
	var args: Array = [item, 1, solution(item), 0]
	farm.looks.clear()
	CoopBeds.in_bed.assign([HOST])
	var why: String = ""
	if commands.execute(HOST, &"mend_crockery", args).ok or not farm.looks.is_empty() or HOST not in CoopBeds.in_bed:
		why = "A refusal woke the player or touched quests."
	CoopBeds.in_bed.clear()
	if why == "" and (not commands.execute(HOST, &"mend_crockery", args).ok or farm.looks != [false]):
		why = "A mend must look at quests once. %s" % [farm.looks]
	CoopBeds.in_bed.assign(beds)
	commands.free()
	farm.walkers_node.free()
	farm.free()
	GameClock.elapsed_days = clock
	return why

func test_awning_leaves_every_name_clear() -> String:
	var held: Dictionary = GameState.crockery
	# The awning's crest over the middle of the sign, from the shelf with no pots and no plaque.
	var crest: float = -INF
	var bare: PackedVector3Array = CrockeryView.build([]).get_faces()
	for v: Vector3 in bare:
		if absf(v.x) < 0.7 and v.z < -0.3 and v.y > 1.6:
			crest = maxf(crest, v.y)
	var why: String = ""
	var all: Dictionary = {HOST: 3, "player_2": 2, "player_3": 1}
	for n: int in [1, 2, 3]:
		var counts: Dictionary = {}
		for who: String in all.keys().slice(0, n):
			counts[who] = all[who]
		GameState.crockery = {"shelf": C.WARE.keys(), "day": 1, "done": {}, "counts": counts}
		var view := CrockeryView.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(view)
		var lines: int = view.sign.text.split("\n").size()
		var size: Vector2 = view.sign.font.get_multiline_string_size(view.sign.text, HORIZONTAL_ALIGNMENT_CENTER, -1, 40) * view.sign.pixel_size
		var bottom: float = view.sign.position.y - size.y * 0.5
		if not view.sign.visible or lines != n or crest < 1.9:
			why = "No sign with %d names." % n
		elif bottom < crest + 0.01:
			why = "The awning (%.3f) covers the bottom of %d names (%.3f)." % [crest, n, bottom]
		elif size.x > CrockeryView.PLAQUE_SIZE.x - 0.1 or view.sign.position.y + size.y * 0.5 > CrockeryView.PLAQUE_AT.y + CrockeryView.PLAQUE_SIZE.y * 0.5:
			why = "%d names run off the plaque." % n
		view.free()
		if why != "":
			break
	GameState.crockery = held
	return why

func test_full_shelf_without_names() -> String:
	var held: Dictionary = GameState.crockery
	GameState.crockery = {"shelf": C.WARE.keys(), "day": 1, "done": {}, "counts": {HOST: 1}}
	var view := CrockeryView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	var named: int = view.display.mesh.get_faces().size()
	var shown: bool = view.sign.visible
	GameState.crockery.counts = {}
	GameState.crockery_changed.emit()
	var bare: int = view.display.mesh.get_faces().size()
	var why: String = "" if shown and not view.sign.visible and bare < named else "A plaque with no name."
	view.free()
	GameState.crockery = held
	return why

func test_table_moves_and_waits_for_room() -> String:
	var world := World.new()
	var saved := world._saved()
	GameState.set_world_seed(384)
	var farm: Node = await world._open_farm()
	var why: String = await _room(world, farm._crockery)
	world._end_farm(farm)
	world._put_back(saved)
	return why

func _room(world: World, view: CrockeryView) -> String:
	var tree := world._tree()
	await world._stand(Vector2.ZERO)
	await tree.physics_frame
	await tree.physics_frame
	if not view.visible or view.collision_layer != 1:
		return "Not solid on clear ground."
	# Every corner stays in the cell that is kept free.
	for part: AABB in [CrockeryView.SHELF, CrockeryView.TABLE]:
		for i: int in 8:
			var corner: Vector3 = view.to_global(part.get_endpoint(i)) - view.global_position
			if absf(corner.x) > 1.0 or absf(corner.z) > 1.0:
				return "Out of its cell at %s." % corner
	var next: Vector2 = C.SITES[1]
	await world._stand(next)
	GameState.stone_pieces[Terrain.cell_at(C.SITES[0])] = StonePieces.PAD
	GameState.stone_changed.emit()
	for frame: int in 4:
		await tree.physics_frame
	if Vector2(view.position.x, view.position.z) != next or view.collision_layer != 0:
		return "Solid on top of a walker."
	await world._stand(next + Vector2(2, 0))
	for frame: int in 4:
		await tree.physics_frame
	if view.collision_layer != 1:
		return "Never turned solid."
	var rover := Node3D.new()
	rover.add_to_group(GameState.LIVE_ROVER_GROUP)
	tree.root.add_child(rover)
	rover.global_position = Vector3(C.SITES[2].x + 1.5, 0, C.SITES[2].y)
	GameState.stone_pieces[Terrain.cell_at(next)] = StonePieces.PAD
	GameState.stone_changed.emit()
	for frame: int in 4:
		await tree.physics_frame
	var parked: int = view.collision_layer
	rover.free()
	for frame: int in 4:
		await tree.physics_frame
	if parked != 0 or view.collision_layer != 1:
		return "A parked rover."
	GameState.stone_pieces[Terrain.cell_at(C.SITES[2])] = StonePieces.PAD
	GameState.stone_changed.emit()
	for frame: int in 4:
		await tree.physics_frame
	return "" if not view.visible and view.collision_layer == 0 else "Still there with no room."

func test_screen_answers_and_held_stick() -> String:
	var world := World.new()
	var saved := world._saved()
	var paused: bool = GameClock.paused
	var remote: Callable = FarmCommands.remote
	var list: Callable = Pads.list
	GameClock.paused = true
	GameClock.elapsed_days = 0.2
	GameState.set_world_seed(384)
	GameState.crockery = {}
	var farm: Node = await world._open_farm()
	await world._stand(C.site(GameState) + Vector2.DOWN * 1.6)
	var why: String = await _answers(world, farm)
	FarmCommands.remote = remote
	FarmCommands.guest = false
	Pads.list = list
	_stick(0.0)
	world._end_farm(farm)
	world._put_back(saved)
	GameClock.paused = paused
	return why

func _stick(pushed: float) -> InputEventJoypadMotion:
	var push := InputEventJoypadMotion.new()
	push.axis = JOY_AXIS_LEFT_X
	push.axis_value = pushed
	Input.parse_input_event(push)
	Input.flush_buffered_events()
	return push

# A page with only its last piece left to set.
func _last_piece(farm: Node) -> CrockeryUI:
	var page := CrockeryUI.new()
	farm.add_child(page)
	for i: int in 5:
		page.place = page.piece
		page.turns[page.piece] = C.turn(page.item, page.piece)
		page.attempt()
	page.place = page.piece
	page.turns[page.piece] = C.turn(page.item, page.piece)
	return page

func _answers(world: World, farm: Node) -> String:
	var pair := C.pair(384, 1)
	Pads.list = func() -> Array[int]: return [0] as Array[int]
	var push := _stick(0.9)
	var page := CrockeryUI.new()
	farm.add_child(page)
	page._input(push)
	if not page.keys[0].has_focus():
		return "A stick held from before moved the focus."
	page._input(_stick(0.0))
	page._input(_stick(0.9))
	if not page.keys[1].has_focus():
		return "A new push did nothing."
	_stick(0.0)
	page.free()
	# The host's answer comes when the test says so.
	var gate := Gate.new()
	FarmCommands.guest = true
	FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant:
		return await gate.open
	page = _last_piece(farm)
	page.keys[3].grab_focus()
	page.attempt()
	page._input(world._press(KEY_RIGHT))
	if not page.busy or not page.keys[3].has_focus():
		return "Focus moved during a save."
	gate.open.emit({"ok": false, "line": C.REFUSED})
	if page.busy or page.shell.note.text != C.REFUSED or page.fixed.size() == 6 or not page.keys[3].has_focus():
		return "Refused: " + page.shell.note.text
	page.attempt()
	gate.open.emit(null)
	if page.busy or page.shell.note.text != CrockeryUI.UNSURE or page.fixed.size() == 6:
		return "No answer: " + page.shell.note.text
	# The first request was saved. The book comes late, and the second one is refused.
	page.attempt()
	gate.open.emit({"ok": false, "line": C.REFUSED})
	if page.shell.note.text != CrockeryUI.UNSURE:
		return "Said a mend that may be saved was not."
	GameState.crockery = {"day": 1, "shelf": [pair[0]], "counts": {HOST: 1}, "done": {HOST: {pair[0]: 1}}}
	GameState.crockery_changed.emit()
	if page.fixed.size() != 6 or not page.keys[3].disabled or not page.shell.note.text.begins_with("Mended, good. " + Winnings.LOST) or not page.shell.note.text.ends_with("One more tray today."):
		return "A lost answer left it unfinished: " + page.shell.note.text
	page.free()
	# The book comes first, while the answer is still on its way.
	page = _last_piece(farm)
	if page.item != pair[1]:
		return "Not the second tray."
	page.attempt()
	GameState.crockery.done[HOST][pair[1]] = 0
	GameState.crockery.shelf.append(pair[1])
	GameState.crockery.counts[HOST] = 2
	GameState.crockery_changed.emit()
	var early: String = page.shell.note.text
	gate.open.emit(null)
	if page.busy or page.fixed.size() != 6 or not early.ends_with("Come back tomorrow.") or page.shell.note.text != early:
		return "The late answer undid it: " + page.shell.note.text
	page.free()
	page = CrockeryUI.new()
	farm.add_child(page)
	if page.fixed.size() != 6 or page.shell.note.text != CrockeryUI.DONE:
		return "Both done: " + page.shell.note.text
	page.free()
	# Closing, a talk above and the next morning, each while a save is out.
	GameState.crockery = {}
	page = _last_piece(farm)
	page.attempt()
	page._input(world._press(KEY_ESCAPE))
	gate.open.emit({"ok": true, "grade": 0})
	if page.fixed.size() == 6 or not page.is_queued_for_deletion():
		return "Went on after closing."
	await world._frames()
	page = _last_piece(farm)
	page.keys[0].grab_focus()
	var talk := Control.new()
	farm.add_child(talk)
	talk.add_to_group(ConversationUI.GROUP)
	page._input(world._press(KEY_RIGHT))
	talk.free()
	if not page.keys[0].has_focus():
		return "Took a key from the talk above."
	page.attempt()
	GameClock.elapsed_days = 1.2
	gate.open.emit({"ok": true, "grade": 0})
	if page.busy or page.fixed.size() == 6:
		return "Yesterday's answer was shown."
	await world._frames()
	return "" if not is_instance_valid(page) else "Still open in the morning."

class Gate:
	signal open(answer: Variant)


func _section(title: String, farm: Node, who: String) -> Dictionary:
	for section: Dictionary in Notebook.sections(Notebook.COLONY, farm, who):
		if section.title == title:
			return section
	return {"title": title, "rows": []}
