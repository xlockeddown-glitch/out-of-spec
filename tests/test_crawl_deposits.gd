extends RefCounted

const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const Miner: GDScript = preload("res://tests/helpers/miner.gd")
const ME: String = "player_1"
const LEVELS: Dictionary = {
	SingingCave.ID: [2, 24, 49, 69], LowerGallery.ID: [9, 34, 59, 84],
	DeepLockers.ID: [12, 37, 54, 79],
	VallesCrawl.ID: [4, 18, 48, 73], AquiferCrawl.ID: [8, 23, 43, 63],
	OlympusCrawl.ID: [13, 33, 53, 78], PolarCrawl.ID: [28, 58, 83, 93],
}
const REWARDS: Dictionary = {"ore": "stone", "crystal": "crystal_ore", "ice": "ice_shard"}


func _xp(row: Dictionary) -> int:
	return int(DataManager.get_record(&"skills", row.source, "xp_sources").xp)


func _daily(row: Dictionary) -> float:
	return float(row.count) / row.respawn_days


func test_deposit_curve_and_yields() -> String:
	var old: Dictionary[int, Dictionary] = {}
	var names: Dictionary = {}
	var ids: Dictionary = {}
	var sources: Dictionary = {}
	for id: String in HandMining.NODES:
		var area: WalkArea = WalkArea.get_area(id)
		if area.nodes != HandMining.nodes_for(id) or area.problem() != "":
			return "Invalid or missing deposits in " + id
		for row: Dictionary in area.nodes:
			if ids.has(row.id) or sources.has(row.source) or names.has(row.display_name):
				return "Repeated deposit, name or source for " + row.id
			ids[row.id] = true
			names[row.display_name] = true
			sources[row.source] = row.min_level
			if not LEVELS.has(id):
				old[row.min_level] = row
	# Slice 930: drip marbles pay a little too, and are no deposit.
	for rarity: String in ["common", "uncommon", "rare", "legendary"]:
		sources["marble_" + rarity] = 1
	var training: Array = DataManager.get_record(&"skills", "hand_mining", "skills").training
	if training.size() != sources.size():
		return "Every deposit needs one training row."
	for entry: Dictionary in training:
		if sources.get(entry.source) != int(entry.min_level) or not sources.erase(entry.source):
			return "Training mismatch for " + entry.source
	for id: String in LEVELS:
		var area: WalkArea = WalkArea.get_area(id)
		if area.nodes.size() != 4:
			return "Expected four deposits in " + id
		for i: int in area.nodes.size():
			var row: Dictionary = area.nodes[i]
			var level: int = LEVELS[id][i]
			if row.min_level != level or REWARDS.get(row.kind) != row.reward:
				return "Wrong level or material for " + row.id
			var low: int = level - (level - 1) % 5
			var below: Dictionary = old[low]
			var above: Dictionary = old[low + 5]
			var nearest: Dictionary = below if level - low < 3 else above
			var expected: int = roundi(_xp(below) * pow(float(_xp(above)) / _xp(below), (level - low) / 5.0))
			if _xp(row) != expected:
				return "%s should give %d XP." % [row.id, expected]
			if row.respawn_days != nearest.respawn_days:
				return "Wrong return day for " + row.id
			# Judge pay and tool by the older deposits of the same material on each side.
			var easier: Dictionary = {}
			var harder: Dictionary = {}
			for step: int in old:
				if old[step].reward != row.reward:
					continue
				if step < level and (easier.is_empty() or step > easier.min_level):
					easier = old[step]
				elif step > level and (harder.is_empty() or step < harder.min_level):
					harder = old[step]
			# Night Quartz is above the last crystal. Keep Fire Quartz's daily yield and tool.
			if level == 84 and easier == old[81] and harder.is_empty():
				harder = easier
			if easier.is_empty() or harder.is_empty():
				return "No older neighbors for " + row.id
			var pay: float = _daily(row)
			if pay < minf(_daily(easier), _daily(harder)) - 0.001 or pay > maxf(_daily(easier), _daily(harder)) + 0.001:
				return "%s pays %.2f a day beside %.2f and %.2f." % [row.id, pay, _daily(easier), _daily(harder)]
			if row.tool not in [easier.tool, harder.tool]:
				return "Wrong tool for " + row.id
	return ""


# Keep each stage so we can check the floor on both sides of every gate.
static func stages(area: WalkArea) -> Array[WalkAreaState]:
	var state := WalkAreaState.new(area)
	var result: Array[WalkAreaState] = [WalkAreaState.new(area)]
	match area.id:
		VallesCrawl.ID:
			for turn: int in state.winch_turns_left("winch"):
				state.use_piece("winch")
			result.append(WalkAreaState.new(area, state.to_dict()))
			state.use_piece("ladder")
		AquiferCrawl.ID:
			state.pull_lever("sluice_lever")
			result.append(WalkAreaState.new(area, state.to_dict()))
			state.use_piece("inlet")
			state.use_piece("outlet")
			result.append(WalkAreaState.new(area, state.to_dict()))
			state.use_piece("panel", area.piece_in("panel").code)
		PolarCrawl.ID:
			state.use_piece("heater")
			state.thaw("d_frost")
			result.append(WalkAreaState.new(area, state.to_dict()))
			state.throw_breaker("generator")
			result.append(WalkAreaState.new(area, state.to_dict()))
			state.enter_code("kp_locker", PolarCrawl.KEYPAD_CODE)
		OlympusCrawl.ID:
			state.pull_lever("l0")
			for gate: String in ["d_steam", "d_plate", "d_pair"]:
				result.append(WalkAreaState.new(area, state.to_dict()))
				state.solved.append(gate)
	result.append(state)
	return result


func _used(area: WalkArea) -> Array[Vector2i]:
	var used: Array[Vector2i] = [area.spawn_cell, area.hatch_cell]
	used.append_array(area.high_cells)
	used.append_array(area.air_refills)
	for target: Array in area.targets():
		used.append(target[2])
	for group: Array in [area.pieces, area.doors, area.fishing_spots, area.scenery, area.ladders,
			area.refills, area.valves, area.plates, area.pair_switches, area.look.get("lights", [])]:
		for part: Dictionary in group:
			used.append(part.cell)
			used.append_array(part.get("covers", []))
			if part.has("to_cell"):
				used.append(part.to_cell)
	for door: Dictionary in SideRooms.doors_of(area.id, true):
		used.append(SideRooms.end_in(door, area.id).cell)
	for y: int in area.height():
		for x: int in area.width():
			if area.rows[y][x] == "F":
				used.append(Vector2i(x, y))
	return used


# Removing a deposit cell must leave every other reachable cell connected, including ladders.
class Blocked extends WalkAreaState:
	var excluded: Vector2i

	func passable(cell: Vector2i) -> bool:
		return cell != excluded and super.passable(cell)


func test_wall_shelves_keep_all_routes_open() -> String:
	for id: String in LEVELS:
		var area: WalkArea = WalkArea.get_area(id)
		var used: Array[Vector2i] = _used(area)
		var route: Array[WalkAreaState] = stages(area)
		var previous: int = 0
		for row: Dictionary in area.nodes:
			var cell: Vector2i = row.cell
			for other: Vector2i in used:
				if (cell - other).length_squared() <= 2:
					return "%s crowds %s." % [row.id, other]
			used.append(cell)
			var walls: Array[Vector2i] = []
			for side: Vector2i in WalkAreaState.DIRS:
				if area.char_at(cell + side) == WalkArea.WALL:
					walls.append(side)
			if area.char_at(cell) != WalkArea.FLOOR or walls.is_empty() or walls.size() > 2 or -walls[0] in walls:
				return "%s must be on a wall shelf outside the corridor." % row.id
			var steps: int = WalkPuzzles.steps(route.back(), area.spawn_cell, cell)
			if steps <= previous:
				return "Unreachable or out of depth order at " + row.id
			previous = steps
			if id == OlympusCrawl.ID and 2.0 * steps * WalkArea.CELL_M / PhobosWalker.SPEED_MPS + 5.0 > area.air_limit_s:
				return "No time to mine and walk back from " + row.id
			for state: WalkAreaState in route:
				var before: Dictionary = state.reachable(area.spawn_cell)
				before.erase(cell)
				var blocked := Blocked.new(area, state.to_dict())
				blocked.excluded = cell
				if blocked.reachable(area.spawn_cell) != before:
					return "Losing a route at " + row.id
	return ""


func test_pumice_swing_cannot_cross_the_closed_corner() -> String:
	var farm: Farm = Farm.new()
	farm.build_registry()
	farm.add_skill_xp(ME, "hand_mining", farm.xp_for_level(13))
	var area := WalkArea.get_area(OlympusCrawl.ID)
	var held := CoopWalkers.in_area.duplicate()
	var corner := area.cell_to_world(Vector2i(9, 5))
	var clear := area.cell_to_world(Vector2i(10, 3))
	var pose := [corner.x, corner.y, corner.z, 0.0, 0.0]
	var before := farm.skill_xp("hand_mining", ME)
	var problems: Array[String] = []
	CoopWalkers.in_area[ME] = { "area": area.id, "pose": pose }
	if farm.mine_start(area.id, "pumice", MinigameSettings.Mode.STANDARD, ME).ok:
		problems.append("The swing started through two touching rocks.")
	CoopWalkers.in_area[ME].pose = [clear.x, clear.y, clear.z, 0.0, 0.0]
	if not farm.mine_start(area.id, "pumice", MinigameSettings.Mode.STANDARD, ME).ok:
		problems.append("The open side of the shelf must allow a swing.")
	else:
		Miner.wait(farm, ME)
		CoopWalkers.in_area[ME].pose = pose
		if farm.mine_finish(0, ME).ok or farm.stone != 0 or farm.skill_xp("hand_mining", ME) != before:
			problems.append("A swing finished through the corner.")
	CoopWalkers.in_area = held
	farm.free()
	return "\n".join(problems)


func test_gates_keep_their_deposits() -> String:
	var farm: Farm = Farm.new()
	farm.build_registry()
	farm.tools["ice_pickaxe"] = 1
	farm.add_skill_xp(ME, "hand_mining", farm.xp_for_level(99))
	var problems: Array[String] = []
	for id: String in LEVELS:
		var area: WalkArea = WalkArea.get_area(id)
		var route: Array[WalkAreaState] = stages(area)
		var bands: Dictionary = {}
		for row: Dictionary in area.nodes:
			var first: int = -1
			for i: int in route.size():
				var state: WalkAreaState = route[i]
				if state.reachable(area.spawn_cell).has(row.cell):
					first = i
					break
				farm.walk_areas[id] = state.to_dict()
				if Miner.mine(farm, id, row.id, ME) != "The deposit is inaccessible.":
					problems.append("Mined through a gate at " + row.id)
			var band: String = str(first)
			match id:
				VallesCrawl.ID:
					var height: int = 0
					for gap: Vector2i in area.piece_in("ladder").covers:
						if row.cell.y < gap.y:
							height += 1
					band = str(height)
					if height > 0 and first != 2:
						problems.append("Skipped the ladder at " + row.id)
				PolarCrawl.ID:
					band = area.room_at(row.cell).id
					if not ((band == "passage" and first == 0) or (band == "drill_well" and first == 2)):
						problems.append("Wrong room or power gate at " + row.id)
				OlympusCrawl.ID:
					if first != 0 or area.is_dark_cell(row.cell):
						problems.append("Outside the initial air route at " + row.id)
			bands[band] = true
		if id == VallesCrawl.ID and (bands.size() != 3 or route[0].reachable(area.spawn_cell).has(area.piece_in("ladder").cell)):
			problems.append("All three bands need mining and the winch must guard the ladder.")
		if id == PolarCrawl.ID and bands.size() != 2:
			problems.append("Mine in both the passage and the well.")
		if id == AquiferCrawl.ID and (not bands.has("0") or not bands.has("2") or route[1].door_open(area.flood_gate)):
			problems.append("Mine on both sides of the drain.")
	farm.free()
	return "\n".join(problems)


static func stock(farm: Farm, row: Dictionary) -> int:
	if row.reward == "ice_shard":
		return int(farm.walk_collectibles.get(row.reward, 0))
	return int(farm.get(row.reward))


func test_old_save_and_every_return_day() -> String:
	var farm: Farm = Farm.new()
	var loaded: Farm = Farm.new()
	farm.build_registry()
	loaded.build_registry()
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.0
	preload("res://tests/test_load_offers.gd")._done(farm, EchoCase.QUEST_ID)
	farm.side_state[GalleryQuests.ID].stage = "agreed"
	farm.side_state[DeepLockers.QUEST].merge({"stage": "told", "found": 7}, true)
	# A book that has already solved these puzzles, before there were deposits.
	for id: String in LEVELS:
		farm.walk_areas[id] = stages(WalkArea.get_area(id)).back().to_dict()
	var old: Dictionary = farm.farm_to_dict().duplicate(true)
	var problem: String = ""
	for id: String in LEVELS:
		for row: Dictionary in WalkArea.get_area(id).nodes:
			problem = _mine_and_load(farm, loaded, old, id, row)
			if problem != "":
				problem = "%s: %s" % [row.id, problem]
				break
		if problem != "":
			break
	GameClock.elapsed_days = held
	farm.free()
	loaded.free()
	return problem


func _mine_and_load(farm: Farm, loaded: Farm, old: Dictionary, id: String, row: Dictionary) -> String:
	GameClock.elapsed_days = 0.0
	var problem: String = farm.farm_from_dict(old.duplicate(true))
	if problem != "" or not HandMining.available(farm.walk_area_state(id), row, 0):
		return "Missing from an old save. " + problem
	var before: int = stock(farm, row)
	farm.add_skill_xp(ME, "hand_mining", farm.xp_for_level(row.min_level - 1))
	farm.tools["ice_pickaxe"] = 1
	if Miner.mine(farm, id, row.id, ME) != "Requires Hand Mining %d." % row.min_level:
		return "A good tool skipped the level."
	var xp: int = farm.xp_for_level(row.min_level)
	farm.add_skill_xp(ME, "hand_mining", xp - farm.skill_xp("hand_mining", ME))
	farm.tools.clear()
	# The first rocks have no tool gate. Try the tier below for the rest.
	if row.tool != "":
		var tier: int = HandMining.PICKAXES.find(row.tool)
		if tier > 0:
			farm.tools[HandMining.PICKAXES[tier - 1]] = 1
		if Miner.mine(farm, id, row.id, ME) != "Requires a %s." % FabRules.material_name(row.tool):
			return "Wrong tool accepted."
		farm.tools[row.tool] = 1
	if Miner.mine(farm, id, row.id, ME) != "" or Miner.mine(farm, id, row.id, ME) != Miner.TAKEN:
		return "Must pay exactly once on day zero."
	if stock(farm, row) != before + row.count or farm.skill_xp("hand_mining", ME) != xp + _xp(row):
		return "Wrong reward or XP."
	if not is_equal_approx(MechRules.condition(farm, "suit"), MechRules.FULL - MechRules.SUIT_WEAR_PER_NODE):
		return "Should wear the suit once."
	problem = loaded.farm_from_dict(farm.farm_to_dict().duplicate(true))
	if problem != "" or loaded.walk_area_state(id).node_taken_days.get(row.id) != 0:
		return "Lost the mining day. " + problem
	for day: int in row.respawn_days:
		GameClock.elapsed_days = float(day)
		if Miner.mine(loaded, id, row.id, ME) != Miner.TAKEN:
			return "Ready too early on day %d." % day
	GameClock.elapsed_days = float(row.respawn_days)
	if Miner.mine(loaded, id, row.id, ME) != "" or stock(loaded, row) != before + 2 * row.count:
		return "Missed its return day."
	return ""


func test_ready_marks_pick_and_mined_marks_disappear() -> String:
	var world: RefCounted = preload("res://tests/test_claim_world.gd").new()
	var saved: Dictionary = world._saved()
	var previous: String = WalkAreaScene.area_id
	var arrival: Vector2i = WalkAreaScene.arrive_cell
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var problem: String = ""
	for id: String in LEVELS:
		var area: WalkArea = WalkArea.get_area(id)
		GameState.walk_areas[id] = stages(area).back().to_dict()
		WalkAreaScene.area_id = id
		var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
		tree.root.add_child(scene)
		await tree.physics_frame
		await tree.physics_frame
		problem = _check_marks(scene)
		scene.free()
		if problem != "":
			break
	WalkAreaScene.area_id = previous
	WalkAreaScene.arrive_cell = arrival
	world._put_back(saved)
	return problem


func _check_marks(scene: WalkAreaScene) -> String:
	var camera: IsoCamera = scene.camera
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	for row: Dictionary in scene.area.nodes:
		var click: Clickable = scene.deposit_clicks[row.id]
		var mark: MeshInstance3D = click.get_node("Deposit") as MeshInstance3D
		var at: Vector3 = scene.area.cell_to_world(row.cell)
		var bounds: AABB = mark.global_transform * mark.get_aabb()
		var half: float = WalkArea.CELL_M / 2.0
		if not AABB(at - Vector3(half, 0.05, half), Vector3(2 * half, 1, 2 * half)).encloses(bounds):
			return "Overhang at " + row.id
		scene.walker.position = at
		if not mark.is_visible_in_tree() or not click.enabled or scene.nearest_target().get("hint") != click.hint:
			return "Missing mark or prompt for " + row.id
		# Aim from the walker's camera at the raised face, with the walker one step away.
		for step: Vector2i in WalkAreaState.DIRS:
			if scene.state.passable(row.cell + step):
				scene.walker.position = scene.area.cell_to_world(row.cell + step)
				break
		camera.global_position = camera._desired_position()
		var pixel: Vector2 = camera.unproject_position(at + Vector3.UP * bounds.end.y * 0.9)
		var origin: Vector3 = camera.project_ray_origin(pixel)
		var ray := PhysicsRayQueryParameters3D.create(origin, origin + camera.project_ray_normal(pixel) * camera.far)
		ray.collide_with_areas = true
		if space.intersect_ray(ray).get("collider") != click:
			return "Blocked camera click at " + row.id
		scene.state.node_taken_days[row.id] = floori(GameClock.elapsed_days)
		GameState.save_walk_area(scene.area.id, scene.state)
		if mark.is_visible_in_tree() or click.enabled or click.collision_layer != 0:
			return "Mined mark still present at " + row.id
		if row == scene.area.nodes.front():
			# Guests get a clock update without a new copy of the room.
			var before: float = GameClock.elapsed_days
			GameClock.elapsed_days += int(row.respawn_days)
			GameClock.guest_time_shown.emit()
			var back: bool = mark.is_visible_in_tree() and click.enabled and click.collision_layer != 0
			GameClock.elapsed_days = before
			GameClock.guest_time_shown.emit()
			if not back or mark.is_visible_in_tree() or click.enabled:
				return "The mark did not follow the clock alone at " + row.id
		scene.state.node_taken_days[row.id] = floori(GameClock.elapsed_days) - int(row.respawn_days)
		GameState.save_walk_area(scene.area.id, scene.state)
		if not mark.is_visible_in_tree() or not click.enabled or click.collision_layer == 0:
			return "No mark on its return day at " + row.id
	return ""


func _paint(mesh: ArrayMesh) -> Color:
	var colors: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var sum := Vector3.ZERO
	for tint: Color in colors:
		sum += Vector3(tint.r, tint.g, tint.b)
	sum /= maxi(1, colors.size())
	return Color(sum.x, sum.y, sum.z)


## The Polar crawl's floor is pale, so its ice has to read as blue and not as one more stone.
func test_polar_ice_reads_blue_on_its_floor() -> String:
	var area: WalkArea = WalkArea.get_area(PolarCrawl.ID)
	var ice: Color = _paint(CrawlMarks.ore("ice", area))
	if ice.b - ice.r < 0.2:
		return "Polar ice is not blue: %s" % ice
	var floor_tint: Color = area.look.floor
	var apart: float = Vector3(ice.r - floor_tint.r, ice.g - floor_tint.g, ice.b - floor_tint.b).length()
	if apart < 0.2:
		return "Polar ice is too close to its floor: %s on %s" % [ice, floor_tint]
	return ""


## Rock deposits have to stand out from the Valles and Olympus floors. The other crawls keep the usual marks.
func test_ore_stands_out_and_other_crawls_keep_their_marks() -> String:
	for id: String in [VallesCrawl.ID, OlympusCrawl.ID]:
		var area: WalkArea = WalkArea.get_area(id)
		var ore: Color = _paint(CrawlMarks.ore("ore", area))
		var ground: Color = area.look.get("floor", WalkAreaScene.FLOOR_COLOR)
		if CrawlMarks.ore("ore", area) == CrawlMarks.ore("ore"):
			return "Usual ore tint in " + id
		var apart: float = Vector3(ore.r - ground.r, ore.g - ground.g, ore.b - ground.b).length()
		if apart < 0.2:
			return "Ore is too close to the floor in %s: %s on %s" % [id, ore, ground]
	for id: String in ["mine_crawl", "lava_crawl", "ice_crawl", AquiferCrawl.ID]:
		for kind: String in CrawlMarks.PAINT:
			if CrawlMarks.ore(kind, WalkArea.get_area(id)) != CrawlMarks.ore(kind):
				return "Changed %s mark in %s" % [kind, id]
	return ""
