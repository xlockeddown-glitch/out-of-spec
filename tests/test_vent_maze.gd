extends RefCounted
## Slice 325. Check the generated floor graph independently of the carver.

## Godot's String.hash of seed 7's rows and prop cells (doors, levers, caches, pieces, tanks, blast).
const FINGERPRINT_SEED: int = 7
const FINGERPRINT: int = 751008440

func test_seeded_ducts() -> String:
	for seed_value: int in range(1, 201) + [4294967297, 888888888888888888, 9223372036854775807]:
		var area: WalkArea = VentMaze.build(seed_value)
		var problem: String = _check(area)
		if problem != "":
			return "Seed %d: %s" % [seed_value, problem]
		if seed_value <= 60 or seed_value > 200:
			var again: WalkArea = VentMaze.build(seed_value)
			for key: String in ["rows", "caches", "doors", "levers", "pieces", "blast", "thin_air", "air_refills"]:
				if area.get(key) != again.get(key):
					return "Seed %d changed %s." % [seed_value, key]
			if area.rows == VentMaze.build(seed_value - 1).rows:
				return "Adjacent seeds gave the same maze."
	return ""


func _check(area: WalkArea) -> String:
	if area.problem() != "":
		return area.problem()
	if area.allows_pets() or not area.needs_suit() or not area.has_hazard("dark"):
		return "The ducts are dark and require a suit."
	if area.doors.size() != 2 or area.caches.size() != 5 or area.air_refills.size() != 4:
		return "Wrong prop count."
	var far: Vector2i = area.cache_in("c4").cell
	for gate: Dictionary in area.doors:
		var blocked := WalkAreaState.new(area)
		for lever: Dictionary in area.levers:
			if lever.door != gate.id:
				blocked.pull_lever(lever.id)
		if blocked.passable(gate.cell) or blocked.reachable(area.spawn_cell).has(far):
			return "A fan can be bypassed."
	var state := WalkAreaState.new(area)
	var reach: Dictionary = state.reachable(area.spawn_cell)
	var before: int = -1
	while before != state.levers.size():
		before = state.levers.size()
		for lever: Dictionary in area.levers:
			if reach.has(lever.cell) and lever.id not in state.levers:
				state.pull_lever(lever.id)
		reach = state.reachable(area.spawn_cell)
	if not reach.has(area.hatch_cell):
		return "No way back."
	for cache: Dictionary in area.caches:
		if not reach.has(cache.cell) or _neighbors(state, cache.cell).size() != 1:
			return "A cache needs a reachable dead end."
	var queue: Array[Vector2i] = [area.spawn_cell]
	var distances: Dictionary = { area.spawn_cell: 0 }
	var edges: int = 0
	var i: int = 0
	while i < queue.size():
		var at: Vector2i = queue[i]
		i += 1
		for cell: Vector2i in _neighbors(state, at):
			edges += 1
			if not distances.has(cell):
				distances[cell] = distances[at] + 1
				queue.append(cell)
	if edges <= 2 * (reach.size() - 1) or distances[far] != distances[queue.back()]:
		return "Missing loop or far end."
	var path: Array[Vector2i] = [far]
	while path[0] != area.spawn_cell:
		for prev: Vector2i in _neighbors(state, path[0]):
			if distances[prev] == distances[path[0]] - 1:
				path.push_front(prev)
				break
	var blast: Dictionary = area.blast
	var run: Array[Vector2i] = blast.cells
	var start: int = path.find(blast.reset) + 1
	if start == 0 or run.size() < 3 or path.slice(start, start + run.size()) != run:
		return "Blast must follow the reset on the solution."
	for j: int in range(2, run.size()):
		if run[j] - run[j - 1] != run[1] - run[0]:
			return "Bent blast corridor."
	var step_s: float = WalkArea.CELL_M / Walker.SPEED_MPS
	if step_s * run.size() >= blast.period_s - blast.on_s - blast.warn_s:
		return "Too little time to cross."
	if area.thin_air.has(area.spawn_cell) or area.thin_air.has(area.hatch_cell):
		return "Unsafe entrance."
	var exposure: float = 0.0
	var patches: int = 0
	for j: int in path.size():
		if area.thin_air.has(path[j]):
			if exposure == 0.0:
				patches += 1
				if path[j - 1] not in area.air_refills:
					return "No refill before patch."
			exposure += step_s
			if exposure >= area.air_limit_s:
				return "Patch too long."
		else:
			exposure = 0.0
	return "" if patches == 3 else "Expected three patches."


func _neighbors(state: WalkAreaState, at: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if state.passable(at + step):
			out.append(at + step)
	return out


func test_blast_phases_and_hits() -> String:
	var area: WalkArea = VentMaze.build(7)
	var state := WalkAreaState.new(area)
	var inside: Vector2i = area.blast.cells[0]
	for sample: Array in [[0.0, "off"], [5.4, "off"], [5.6, "warn"], [6.9, "warn"], [7.1, "on"], [9.9, "on"], [10.0, "off"], [17.2, "on"]]:
		state.clock_s = sample[0]
		if state.blast_phase() != sample[1]:
			return "Clock %s should be %s, was %s." % [sample[0], sample[1], state.blast_phase()]
	state.clock_s = 8.0
	if not state.blast_hits(inside) or state.blast_hits(area.blast.reset):
		return "A blast hits only its own cells."
	state.clock_s = 2.0
	if state.blast_hits(inside):
		return "No hit while the vent is off."
	state.tick_clock(1.5)
	return "" if is_equal_approx(state.clock_s, 3.5) else "tick_clock must add the delta."


func test_thin_air_drains_only_in_a_patch_and_refills() -> String:
	var area: WalkArea = VentMaze.build(7)
	var state := WalkAreaState.new(area)
	state.tick_air_at(1.0, area.spawn_cell)
	if state.air_used_s != 0.0:
		return "Air must not drain outside a patch."
	var patch: Vector2i = area.thin_air.keys()[0]
	state.tick_air_at(1.0, patch)
	if not is_equal_approx(state.air_used_s, 1.0):
		return "Air must drain inside a patch."
	state.refill_air()
	if state.air_used_s != 0.0 or state.air_out():
		return "A refill must reset the air."
	state.air_used_s = area.air_limit_s
	if not state.air_out():
		return "The air limit must come from the area."
	var plain: WalkArea = MineCrawl.build()
	plain.hazards.air = true
	var plain_state := WalkAreaState.new(plain)
	plain_state.tick_air_at(1.0, plain.spawn_cell)
	return "" if plain.thin_air.is_empty() and plain_state.air_used_s == 1.0 else "An area without patches drains everywhere."


func test_old_vent_mazes_are_released() -> String:
	var first := VentMaze.for_seed(FINGERPRINT_SEED)
	for world_seed: int in range(910, 920):
		VentMaze.for_seed(world_seed)
	if VentMaze._areas.size() != 4 or VentMaze._areas.has(FINGERPRINT_SEED):
		return "The maze cache kept old farms."
	var recent := VentMaze.for_seed(918)
	if recent != VentMaze.for_seed(918):
		return "A recent maze was made twice."
	var again := VentMaze.for_seed(FINGERPRINT_SEED)
	return "" if first != again and _fingerprint(again) == FINGERPRINT else "The rebuilt maze changed."


func test_the_vent_maze_is_registered_per_seed() -> String:
	var held: int = GameState.world_seed
	GameState.world_seed = 11
	var first: WalkArea = WalkArea.get_area(VentMaze.ID)
	GameState.world_seed = 12
	var second: WalkArea = WalkArea.get_area(VentMaze.ID)
	GameState.world_seed = 11
	var again: WalkArea = WalkArea.get_area(VentMaze.ID)
	GameState.world_seed = held
	if first == second or first.rows == second.rows or first != again:
		return "Each world seed needs its own cached maze."
	if not WalkArea.ids().has(VentMaze.ID):
		return "The vent maze must be listed."
	return "" if first.exit_scene == SceneSwitcher.MINE_SCENE and not first.allows_pets() else "Exit to the mine, no pets."


func test_the_hub_vent_hatch_is_free_and_apart() -> String:
	var grid: PackedStringArray = MineDepth.hub_grid()
	var cell: Vector2i = VentMaze.HUB_HATCH_CELL
	if grid[cell.y][cell.x] == "#" or cell == MineCrawl.HUB_HATCH_CELL:
		return "The vent hatch needs its own floor cell."
	if cell == MineDepth.HATCH_CELL:
		return "The vent hatch sits on the mine hatch."
	var vent: Vector3 = VentMaze.hub_position()
	var crawl: Vector3 = MineCrawl.hub_position()
	var lift: Vector3 = ZoneDepth.lift_position(0)
	var mine: Vector3 = MineDepth.hatch_position()
	var apart: float = 2.0 * ZoneDepth.REACH_M
	if vent.distance_to(lift) <= apart or ZoneDepth.near_lift(vent, 0):
		return "The lift reach covers the vent hatch."
	if vent.distance_to(mine) <= apart or MineDepth.near_hatch(vent):
		return "The mine hatch reach covers the vent hatch."
	if not VentMaze.near_hub_hatch(vent) or VentMaze.near_hub_hatch(crawl):
		return "near_hub_hatch must match its own hatch."
	if ColonyMine.nearest_hub_hatch(vent) != ColonyMine.VENT:
		return "Standing on the vent hatch must offer the vent."
	if ColonyMine.nearest_hub_hatch(crawl) != ColonyMine.CRAWL:
		return "Standing on the crawl hatch must offer the crawlspace."
	if ColonyMine.nearest_hub_hatch(lift) != ColonyMine.LIFT:
		return "Standing on the lift must offer the lift."
	if ColonyMine.nearest_hub_hatch(mine) != ColonyMine.HATCH:
		return "Standing on the mine hatch must offer the way down."
	if vent.distance_to(crawl) <= apart:
		var by_crawl: Vector3 = crawl.lerp(vent, 0.35)
		var by_vent: Vector3 = crawl.lerp(vent, 0.65)
		if by_crawl.distance_to(crawl) > ZoneDepth.REACH_M or by_crawl.distance_to(vent) > ZoneDepth.REACH_M:
			return "The crawl-side sample is outside a shared reach."
		if by_vent.distance_to(crawl) > ZoneDepth.REACH_M or by_vent.distance_to(vent) > ZoneDepth.REACH_M:
			return "The vent-side sample is outside a shared reach."
		if ColonyMine.nearest_hub_hatch(by_crawl) != ColonyMine.CRAWL:
			return "The nearer crawl hatch must win where the reaches overlap."
		if ColonyMine.nearest_hub_hatch(by_vent) != ColonyMine.VENT:
			return "The nearer vent hatch must win where the reaches overlap."
	return ""


func test_the_scene_builds_leaves_on_air_out_and_maps() -> String:
	var held_seed: int = GameState.world_seed
	var held_areas: Dictionary = GameState.walk_areas
	var held_area_id: String = WalkAreaScene.area_id
	var held_arrive: Transform3D = ZoneDepth.arrive_at
	var held_pending: bool = ZoneDepth.arrive_pending
	GameState.world_seed = 5
	GameState.walk_areas = {}
	WalkAreaScene.begin(VentMaze.ID, Transform3D.IDENTITY)
	var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	var exits: Array[String] = []
	scene.change_scene = func(path: String) -> void: exits.append(path)
	var problem: String = ""
	if scene.area.id != VentMaze.ID or scene.vent_map == null:
		problem = "The scene must build the vent maze with a map."
	if problem == "":
		scene.walker.position = scene.area.cell_to_world(scene.area.spawn_cell)
		scene.tick_hazards(0.5)
		if scene.state.air_used_s != 0.0 or scene.mapped or scene.vent_map.mapped:
			problem = "Spawn is outside a patch and unmapped."
	if problem == "":
		scene.walker.position = scene.area.cell_to_world(scene.area.blast.cells[0])
		scene.state.clock_s = 6.0
		if scene.state.blast_phase() != "warn":
			problem = "Clock 6 should be the warn phase, was %s." % scene.state.blast_phase()
		else:
			scene.tick_hazards(0.0)
			if scene.area.world_to_cell(scene.walker.global_position) != scene.area.blast.cells[0]:
				problem = "A warning must not blow the walker back."
	if problem == "":
		scene.walker.position = scene.area.cell_to_world(scene.area.blast.cells[0])
		scene.state.clock_s = 8.0
		scene.tick_hazards(0.0)
		if scene.area.world_to_cell(scene.walker.global_position) != scene.area.blast.reset:
			problem = "A blast must send the walker back to the reset cell."
	if problem == "":
		scene.state.clock_s = 4.25
		scene.state.air_used_s = 3.5
		scene.refresh()
		if not is_equal_approx(scene.state.clock_s, 4.25) or not is_equal_approx(scene.state.air_used_s, 3.5):
			problem = "refresh() must keep the visit clock and the air used."
	if problem == "":
		var patch: Vector2i = scene.area.thin_air.keys()[0]
		scene.walker.position = scene.area.cell_to_world(patch)
		if not scene.readout_text().contains("THIN AIR"):
			problem = "The readout must say THIN AIR inside a patch."
	if problem == "":
		scene.walker.position = scene.area.cell_to_world(scene.area.spawn_cell)
		scene.state.air_used_s = scene.area.air_limit_s - 0.05
		scene.tick_hazards(0.1)
		if not exits.is_empty() or scene.state.air_out():
			problem = "Air just under the limit must not run out at spawn."
	if problem == "":
		scene.walker.position = scene.area.cell_to_world(scene.area.thin_air.keys()[0])
		scene.state.air_used_s = scene.area.air_limit_s - 0.05
		scene.tick_hazards(0.1)
		if exits != [SceneSwitcher.MINE_SCENE]:
			problem = "Running out of air in a patch must leave to the mine: %s" % [exits]
	if problem == "":
		var terminal: Dictionary = {}
		for piece: Dictionary in scene.area.pieces:
			if piece.kind == "map":
				terminal = piece
		scene.walker.position = scene.area.cell_to_world(terminal.cell)
		scene.use_nearest()
		if not scene.mapped or not scene.vent_map.mapped:
			problem = "The map terminal must reveal the map."
	scene.free()
	GameState.world_seed = held_seed
	GameState.walk_areas = held_areas
	WalkAreaScene.area_id = held_area_id
	ZoneDepth.arrive_at = held_arrive
	ZoneDepth.arrive_pending = held_pending
	return problem


func test_one_seed_keeps_its_fingerprint() -> String:
	var got: int = _fingerprint(VentMaze.build(FINGERPRINT_SEED))
	if got != FINGERPRINT:
		return "Seed %d fingerprint is %d." % [FINGERPRINT_SEED, got]
	return ""


func _fingerprint(area: WalkArea) -> int:
	var text: String = "|".join(area.rows)
	for cell: Vector2i in _prop_cells(area):
		text += "|%d,%d" % [cell.x, cell.y]
	return text.hash()


func _prop_cells(area: WalkArea) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for door: Dictionary in area.doors:
		cells.append(door.cell)
	for lever: Dictionary in area.levers:
		cells.append(lever.cell)
	for cache: Dictionary in area.caches:
		cells.append(cache.cell)
	for piece: Dictionary in area.pieces:
		cells.append(piece.cell)
	for cell: Vector2i in area.air_refills:
		cells.append(cell)
	for cell: Vector2i in area.blast.get("cells", []):
		cells.append(cell)
	cells.append(area.blast.reset)
	return cells


func test_a_rover_at_a_hatch_may_enter_only_that_area() -> String:
	var player := "vent_maze_guest"
	var had_place: bool = GameState.player_places.has(player)
	var held_place: Variant = GameState.player_places.get(player)
	var had_out: bool = CoopWalkers.out.has(player)
	var held_out: Variant = CoopWalkers.out.get(player)
	var had_pose: bool = CoopRovers._poses.has(GameState.TUNNEL_ROVER)
	var held_pose: Variant = CoopRovers._poses.get(GameState.TUNNEL_ROVER)
	CoopWalkers.out.erase(player)
	GameState.player_places[player] = ["colony_mine", 0]
	var vent: WalkArea = WalkArea.get_area(VentMaze.ID)
	var crawl: WalkArea = WalkArea.get_area(MineCrawl.ID)
	var vent_at: Vector3 = vent.cell_to_world(vent.spawn_cell)
	var crawl_at: Vector3 = crawl.cell_to_world(crawl.spawn_cell)
	var problem: String = ""
	_park_tunnel(VentMaze.hub_position())
	if not CoopWalkers._may_enter_area(player, vent, vent_at):
		problem = "A rover parked at the vent hatch must be let into the vent maze."
	elif CoopWalkers._may_enter_area(player, crawl, crawl_at):
		problem = "A rover parked at the vent hatch must not enter the crawlspace."
	if problem == "":
		_park_tunnel(MineCrawl.hub_position())
		if not CoopWalkers._may_enter_area(player, crawl, crawl_at):
			problem = "A rover parked at the crawl hatch must be let into the crawlspace."
		elif CoopWalkers._may_enter_area(player, vent, vent_at):
			problem = "A rover parked at the crawl hatch must not enter the vent maze."
	if had_place:
		GameState.player_places[player] = held_place
	else:
		GameState.player_places.erase(player)
	if had_out:
		CoopWalkers.out[player] = held_out
	else:
		CoopWalkers.out.erase(player)
	if had_pose:
		CoopRovers._poses[GameState.TUNNEL_ROVER] = held_pose
	else:
		CoopRovers._poses.erase(GameState.TUNNEL_ROVER)
	return problem


func _park_tunnel(at: Vector3) -> void:
	CoopRovers._poses[GameState.TUNNEL_ROVER] = [[at.x, at.y, at.z, 0.0, 0.0, true], Time.get_ticks_msec()]
