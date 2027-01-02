extends RefCounted
## The Umbra Society's camp (slice 561): its kept ground on new and old farms, the hidden camp and its
## pegs, and the solids that wait for whoever stands there.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const Patch: GDScript = preload("res://tests/test_claim_patch.gd")
const Paths: GDScript = preload("res://tests/test_drawn_paths.gd")
const ORE_SEEDS: int = 50
const SEEDS: Array[int] = [0, 7, 99, 357, 424242]
const BOULDER_SEEDS: int = 60
const FAR_M: float = 5.0  # A piece this far off the circle is none of the camp's business.
const QUEST_GAP_M: float = 8.0
const RISE_M: float = 0.58
const PARTS: Array[String] = ["Desk", "Board", "PonchoLine", "Tent1", "Tent2", "Tent3", "MeterRack", "SunCard", "SocietyRover"]
const WELL_AT := Vector2(-71.0, 91.0)


## Cells whose square the circle touches, worked out here so on_footprint() is checked too.
func _cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var foot: Rect2 = UmbraCamp.footprint().grow(Terrain.CELL_M)
	for x: int in range(floori(foot.position.x / Terrain.CELL_M), ceili(foot.end.x / Terrain.CELL_M)):
		for z: int in range(floori(foot.position.y / Terrain.CELL_M), ceili(foot.end.y / Terrain.CELL_M)):
			var square := Rect2(Vector2(x, z) * Terrain.CELL_M, Vector2.ONE * Terrain.CELL_M)
			if UmbraCamp.CENTER.distance_to(UmbraCamp.CENTER.clamp(square.position, square.end)) < UmbraCamp.CLEAR_M:
				out.append(Vector2i(x, z))
	return out


## Spots inside the circle, `step` meters apart.
func _spots(step: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var half: int = ceili(UmbraCamp.CLEAR_M / step)
	for x: int in range(-half, half + 1):
		for z: int in range(-half, half + 1):
			var at: Vector2 = UmbraCamp.CENTER + Vector2(x, z) * step
			if UmbraCamp.covers(at):
				out.append(at)
	return out


func _ground(at: Vector2) -> float:
	return Terrain.height(at, {}, true)


func _reaches(at: Vector2, radius: float) -> bool:
	return UmbraCamp.CENTER.distance_to(at) < UmbraCamp.CLEAR_M + radius


func _box_reaches(box: Rect2) -> bool:
	return UmbraCamp.CENTER.distance_to(UmbraCamp.CENTER.clamp(box.position, box.end)) < UmbraCamp.CLEAR_M


func test_the_circle_is_clear_of_landmarks_roads_pads_and_water() -> String:
	var edge: float = float(Terrain.HALF_M)
	if not Rect2(-edge, -edge, edge * 2.0, edge * 2.0).encloses(UmbraCamp.footprint().grow(5.0)):
		return "The camp is too near the edge of the map."
	var others: Dictionary[String, Rect2] = Patch.new()._others()
	for more: Dictionary in [ClaimPatch.landmark_footprints(), RiverPumpSite.landmark_footprints(), SurveyPins.landmark_footprints(),
			GroundfallCamp.landmark_footprints(), BShiftHatch.landmark_footprints(), QuietHouseDoor.landmark_footprints(),
			QuillShip.landmark_footprints(), BurrowEndDoor.landmark_footprints()]:
		for label: String in more:
			others[label] = more[label]
	for label: String in others:
		if _box_reaches(others[label]):
			return "The camp reaches the landmark %s." % label
	for at: Vector2 in _spots(0.5):
		if BiomeData.road_gap(at) <= BiomeData.ROAD_HALF_M + 1.0:
			return "A road runs through the camp at %s." % at
		var cell: Vector2i = Terrain.cell_at(at)
		if BiomeMarkers.is_pad_cell(cell) or BiomeMarkers.is_blocked_cell(cell) or BiomeData.is_plaza_cell(cell):
			return "A pad or plaza is on the camp at %s." % at
		if Terrain.is_near_water(cell) or WestRiver.is_near(cell) or Terrain.in_old_land(cell):
			return "The camp touches water or the old land at %s." % at
	var places: Dictionary[String, Vector2] = {
		"claim": ClaimCase.CENTER, "ruin": ColonyRuin.ENTRANCE_AT, "shed": MaybeShed.ENTRANCE_AT,
		"pump": RiverPump.PUMP_AT, "meter": RiverPump.METER_AT, "relay": Terrain.RELAY, "terminal": Shuttle.TERMINAL_AT,
		"laundry pod": GroundfallCase.CENTER, "landing slab": LandingDressing.SLAB_AT, "door": DoorGrease.spot(),
		"b shift": SticksCase.HATCH_AT, "quiet house": QuietCase.CENTER, "bridge": BridgeCase.CENTER,
		"bridge table": BridgeCase.TABLE_AT, "burrow end": BurrowCase.CENTER,
	}
	for stop: Dictionary in CoffeeTruck.stops():
		places["coffee truck stop " + str(stop["id"])] = stop["at"]
	for district: Dictionary in StationLayout.districts():
		for site: String in district.get("sites", []):
			places[site] = StationLayout.site_at(site)
	for label: String in places:
		var gap: float = UmbraCamp.CENTER.distance_to(places[label]) - UmbraCamp.CLEAR_M
		if gap < QUEST_GAP_M:
			return "The %s is only %.1f m from the camp." % [label, gap]
	return ""


func test_the_cells_are_the_ones_the_circle_touches() -> String:
	var want: Array[Vector2i] = _cells()
	for x: int in range(-60, -34):
		for z: int in range(-48, -22):
			var cell := Vector2i(x, z)
			if UmbraCamp.on_footprint(cell) != want.has(cell):
				return "on_footprint(%s) is wrong." % cell
	return ""


func test_the_camp_is_flat_and_stands_on_the_ground() -> String:
	var low: float = INF
	var high: float = -INF
	for at: Vector2 in _spots(0.5):
		low = minf(low, _ground(at))
		high = maxf(high, _ground(at))
	if high - low > RISE_M:
		return "The ground rises %.2f m under the camp." % (high - low)
	var site: UmbraCamp = UmbraCamp.build()
	var problem: String = _standing_problem(site)
	site.free()
	return problem


func _standing_problem(site: UmbraCamp) -> String:
	for part_name: String in PARTS + ["Pegs"]:
		var part := site.get_node_or_null(part_name) as Node3D
		if part == null:
			return "There is no %s." % part_name
		if absf(part.position.y - _ground(Vector2(part.position.x, part.position.z))) > 0.001:
			return "%s is not at the ground's height." % part_name
		var shape := part.get_node("Shape") as MeshInstance3D
		var pose: Transform3D = _pose(shape)
		var lowest: float = INF
		for vertex: Vector3 in shape.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var at: Vector3 = pose * vertex
			lowest = minf(lowest, at.y - _ground(Vector2(at.x, at.z)))
		if lowest > 0.0 or lowest < -0.2:
			return "%s reaches down to %.3f m from the ground." % [part_name, lowest]
	for i: int in range(1, 4):
		var floor_mesh := site.get_node("Tent%d/Floor" % i) as MeshInstance3D
		var box: AABB = _pose(floor_mesh) * floor_mesh.mesh.get_aabb()
		for x: int in 11:
			for z: int in 11:
				var at := Vector2(box.position.x + box.size.x * x / 10.0, box.position.z + box.size.z * z / 10.0)
				if box.end.y - _ground(at) < 0.03:
					return "Tent%d's floor is only %.3f m over the ground at %s." % [i, box.end.y - _ground(at), at]
	return ""


func _pose(node: Node) -> Transform3D:
	var out := Transform3D.IDENTITY
	while node is Node3D:
		out = (node as Node3D).transform * out
		node = node.get_parent()
	return out


func test_no_farm_has_ore_or_rocks_under_the_camp() -> String:
	var bad: Array[String] = []
	for world_seed: int in range(1, ORE_SEEDS + 1):
		for cell: Vector2i in OrePocket.cells(world_seed):
			if UmbraCamp.on_footprint(cell):
				bad.append("seed %d ore at %s" % [world_seed, cell])
		var rocks: Dictionary[Vector2i, HillDressing.Rock] = HillDressing.rocks(world_seed)
		for rock: Vector2i in rocks:
			var half: Vector2 = HillDressing.rock_half_m(rock, world_seed)
			if _reaches(Vector2(rock), maxf(half.x, half.y)):
				bad.append("seed %d rock at %s" % [world_seed, rock])
	OrePocket.reset()
	return "" if bad.is_empty() else "%d things are under the camp: %s" % [bad.size(), ", ".join(bad.slice(0, 6))]


## Everything a farm's seed draws, looked at piece by piece so that a failure names what was there. What is
## laid on the circle stays in the layouts (nothing else may move for the camp) and is only not drawn.
func test_nothing_a_seed_puts_out_is_on_the_camp() -> String:
	var bad: Array[String] = []
	var left_out: Dictionary[String, int] = {}
	var was: int = GameState.world_seed
	var paths: RefCounted = Paths.new()
	for world_seed: int in SEEDS:
		paths._enter_world(world_seed)
		paths._forget()
		for thing: Array in _laid(world_seed):
			var layer: String = thing[0]
			var at: Vector2 = thing[1]
			var on_camp: bool = _reaches(at, thing[2])
			var drawn: bool = thing[3]
			if on_camp and drawn:
				bad.append("seed %d %s at %s" % [world_seed, layer, at])
			elif on_camp:
				left_out[layer] = left_out.get(layer, 0) + 1
			elif thing.size() > 4 and thing[4]:
				if drawn:
					bad.append("seed %d %s still drawn on reserved cells at %s" % [world_seed, layer, at])
			elif not drawn and layer not in ["scatter", "env"] and not UmbraCamp.covers(at, FAR_M):
				bad.append("seed %d %s missing at %s, off the camp" % [world_seed, layer, at])
		for plant: HillDressing.Placed in HillDressing.plants(world_seed):
			if _reaches(Vector2(plant.at.x, plant.at.z), plant.half_m()):
				bad.append("seed %d plant at %s" % [world_seed, plant.at])
		for piece: Dictionary in MapFillNear.layout(world_seed):
			if _reaches(piece["at"], piece["radius"]):
				bad.append("seed %d map fill %s at %s" % [world_seed, piece["kind"], piece["at"]])
		for piece: Dictionary in RoadEdges.pieces(world_seed):
			if _box_reaches(piece["foot"]):
				bad.append("seed %d road edge at %s" % [world_seed, piece["at"]])
		var posts: Dictionary[Vector2, String] = paths._all_posts()
		for at: Vector2 in posts:
			if UmbraCamp.covers(at, 0.2):
				bad.append("seed %d %s at %s" % [world_seed, posts[at], at])
	paths._enter_world(was)
	paths._forget()
	OrePocket.reset()
	print("Left out on the camp, seeds %s: %s" % [SEEDS, left_out])
	for layer: String in ["scatter", "big", "env", "border stone", "edge"]:
		if not left_out.has(layer):
			bad.append("no seed here lays any %s on the camp, so this says nothing about it" % layer)
	return "" if bad.is_empty() else "%d problems: %s" % [bad.size(), ", ".join(bad.slice(0, 8))]


func _reserved(cell: Vector2i) -> bool:
	return SnowBank.on_footprint(cell) or Structures.Lots.cells().has(cell) or SnowPlay.cells().has(cell) or GameState.Castles.clearing().has(cell) or GameState.Shoes.clearing().has(cell)


## What `world_seed` lays on the whole map, as built: [layer, at, reach, whether it is drawn].
func _laid(world_seed: int, rolls: Array = []) -> Array[Array]:
	var out: Array[Array] = []
	var land := Node3D.new()
	var scatter := SurfaceScatter.new()
	land.add_child(scatter)
	scatter.build(world_seed)
	for i: int in scatter._transforms.size():
		var at: Vector3 = scatter._transforms[i].origin
		out.append(["scatter", Vector2(at.x, at.z), 0.0, not scatter._hidden.has(i)])
	var big: Array[Dictionary] = BigScatter.props(world_seed)
	for i: int in big.size():
		var size: Vector3 = big[i]["size"]
		var shown: bool = scatter.big._bodies[i].visible or not scatter.big._shapes[i].disabled
		out.append(["big", big[i]["at"], minf(size.x, size.z) * 0.5, shown, big[i].cells.any(_reserved)])
	var env := EnvDressing.new()
	land.add_child(env)
	env.build(world_seed, 1)
	for group: Node3D in [env._permanent, env._season]:
		for prop: Node3D in group.get_children():
			out.append(["env", Vector2(prop.position.x, prop.position.z), 0.5, prop.visible])
	var outer := OuterFill.new()
	outer.name = "OuterFill"
	land.add_child(outer)
	outer.build(world_seed)
	for i: int in outer.pieces.size():
		out.append(["outer", outer.pieces[i]["at"], outer.pieces[i]["radius"], not outer._hidden.has(i),
			outer.pieces[i].cells.any(_reserved) or outer.on_trail(outer.pieces[i])])
	var edges := FarmEdges.new()
	edges.name = "FarmEdges"
	land.add_child(edges)
	edges.build(world_seed)
	for i: int in edges.feet.size():
		out.append(["edge", edges.feet[i]["at"], 0.0, not edges._hidden.has(i),
			edges.feet[i].cells.any(CupboardCrack.on_footprint) or edges.feet[i].cells.any(_reserved)])
	var borders := FarmBorders.new()
	land.add_child(borders)
	borders.build(world_seed)
	for i: int in borders.stones.size():
		var half: Vector3 = borders.stones[i]["size"]
		out.append(["border stone", borders.stones[i]["at"], maxf(half.x, half.z), not borders._hidden.has(i), borders.stones[i].cells.any(_reserved)])
	for i: int in borders.drifts.size():
		out.append(["border drift", borders.drifts[i]["at"], 0.0, not borders._hidden.has(borders.stones.size() + i), borders.drifts[i].cells.any(_reserved)])
	rolls.append(hash([scatter._transforms, outer.pieces, edges.feet, borders.stones, borders.drifts]))
	land.free()
	return out


## No seed here lays far fill or a weather patch on the circle, so one of each is moved there.
func test_far_fill_and_weather_patches_are_not_drawn_on_the_camp() -> String:
	var outer := OuterFill.new()
	outer.build(SEEDS[0])
	# The red sand's clearing hides a few of its own.
	var before: Array = outer._hidden.keys()
	outer.pieces[0]["cells"] = [Terrain.cell_at(UmbraCamp.CENTER)]
	outer._refresh()
	var problem: String = ""
	var gone: Array = outer._hidden.keys().filter(func(i: int) -> bool: return not i in before)
	if 0 in before or gone != [0] or outer._hidden.size() != before.size() + 1:
		problem = "Only the piece moved to the camp should go: %s before, %s after." % [before, outer._hidden.keys()]
	outer.free()
	var env := EnvDressing.new()
	env.build(SEEDS[0], 1)
	var spots: Array[Dictionary] = [{"kind": &"sand", "at": UmbraCamp.CENTER + Vector2(9.5, 0), "rx": 1.0, "rz": 1.0, "yaw": 0.0},
			{"kind": &"sand", "at": UmbraCamp.CENTER + Vector2(14, 0), "rx": 1.0, "rz": 1.0, "yaw": 0.0}]
	env._build_decals(spots)
	env._refresh_visibility()
	if problem == "" and (env._decal_groups.is_empty() or _patches(env) != 1):
		problem = "One of two sand patches should be drawn, not %d." % _patches(env)
	env.free()
	return problem


func _patches(env: EnvDressing) -> int:
	var count: int = 0
	for group: Dictionary in env._decal_groups:
		count += (group["multi"] as MultiMesh).visible_instance_count
	return count


func test_no_story_track_or_footpath_crosses_the_camp() -> String:
	for at: Vector2 in _spots(0.5):
		if DrawnPaths.on_drawn_path(at):
			return "A footpath is drawn on the camp at %s." % at
	var farm: Node = GameStateScript.new()
	farm.well_state = { "site": [WELL_AT.x, WELL_AT.y] }
	var open: Dictionary[String, Vector2] = {}
	for id: String in StoryTracks.IDS:
		open[id] = StoryTracks.door(id, farm)
	farm.free()
	for world_seed: int in SEEDS:
		var lines: Dictionary[String, PackedVector2Array] = StoryTracks.plan(world_seed, open)
		for id: String in lines:
			for at: Vector2 in lines[id]:
				if UmbraCamp.covers(at, StoryTracks.HALF_M):
					return "Seed %d: the track to the %s crosses the camp at %s. StoryTracks needs UmbraCamp.landmark_footprints() among its landmarks." % [world_seed, id, at]
	return ""


func test_digging_building_and_stone_are_refused_for_host_and_guest() -> String:
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	farm.stone = 100
	var problem: String = _refusal_problem(farm)
	farm.free()
	FarmCommands.guest = held_guest
	return problem


func _refusal_problem(farm: Node) -> String:
	var cells: Array[Vector2i] = _cells()
	for cell: Vector2i in cells:
		var at := Vector3i(cell.x, 0, cell.y)
		for who: String in [GameState.HOST_PLAYER_ID, "player_9"]:
			for answer: String in [farm.dig_problem(cell), Terrain.dig_problem(cell, {}, farm.world_seed, {}),
					farm.place_stone(at, StonePieces.PAD, who), farm.place_stone(at, StonePieces.WALL, who),
					farm.place_stone(at, StonePieces.CHANNEL, who), farm.preview_structure(at, "fence", 0, who),
					farm.place_structure(at, "fence", 0, who)]:
				if answer != UmbraCamp.DIG_REFUSAL:
					return "Cell %s answered %s '%s'." % [cell, who, answer]
	if not farm.stone_pieces.is_empty() or not farm.structures.is_empty() or not farm.dug.is_empty() or farm.stone != 100:
		return "A refused job wrote something."
	var open: int = 0
	for cell: Vector2i in cells:
		for by: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = cell + by
			if cells.has(next):
				continue
			if farm.dig_problem(next) == UmbraCamp.DIG_REFUSAL or farm.preview_structure(Vector3i(next.x, 0, next.y), "fence", 0) == UmbraCamp.DIG_REFUSAL:
				return "Cell %s outside the circle is refused." % next
			if open == 0 and farm.dig_problem(next) == "" and farm.place_stone(Vector3i(next.x, 0, next.y), StonePieces.WALL) == "":
				open += 1
	return "" if open > 0 else "No cell beside the camp takes a wall."


func test_an_old_farm_that_built_there_gets_it_all_back() -> String:
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(561)
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	RiverSave.settle(farm)  # what any new farm moves goes first, so only what is built here counts
	var hole: Vector2i = Terrain.cell_at(UmbraCamp.CENTER + Vector2(8.5, 0))
	var fence: Vector2i = Terrain.cell_at(UmbraCamp.CENTER)
	var crate: Vector2i = Terrain.cell_at(UmbraCamp.CENTER + Vector2(-4, 2))
	var wall: Vector2i = Terrain.cell_at(UmbraCamp.CENTER + Vector2(3, 5))
	var outside: Vector2i = Terrain.cell_at(UmbraCamp.CENTER + Vector2(0, 14))
	farm.dug[hole] = 2
	farm.dug[outside] = 1
	farm.structures[fence] = { "kind": "fence", "rot": 0, "wear": 0 }
	farm.structures[crate] = { "kind": "storage_crate", "rot": 0, "wear": 0 }
	farm.stone_pieces[wall] = StonePieces.WALL
	farm.stone = 5
	var parked := Transform3D(Basis.IDENTITY, Vector3(UmbraCamp.CENTER.x, _ground(UmbraCamp.CENTER), UmbraCamp.CENTER.y))
	farm.rover_transforms[farm.ROVER] = parked
	var stone: int = farm.stone + StonePieces.cost(StonePieces.WALL)
	var credits: int = farm.credits
	for kind: String in ["fence", "storage_crate"]:
		stone += int(Structures.cost_of(kind).get("stone", 0))
		credits += int(Structures.cost_of(kind).get("credits", 0))
	var phoned: int = farm.phone_count
	var settled: int = RiverSave.settle(farm)
	var problem: String = ""
	if settled != 4 or farm.dug.has(hole) or farm.structures.has(fence) or farm.structures.has(crate) or farm.stone_pieces.has(wall):
		problem = "The hole, fence, crate and wall should go: %d settled." % settled
	elif farm.stone != stone or farm.credits != credits:
		problem = "There should be %d stone and %d credits, got %d and %d." % [stone, credits, farm.stone, farm.credits]
	elif not farm.dug.has(outside):
		problem = "A hole off the camp is none of our business."
	elif farm.rover_transforms[farm.ROVER].origin.distance_to(parked.origin) > 0.3:
		problem = "A rover may stay parked there."
	elif farm.phone_count != phoned + 1 or not UmbraCamp.SETTLE_PHONE in farm.phone_log:
		problem = "One phone message should say so."
	elif RiverSave.settle(farm) != 0 or farm.phone_count != phoned + 1 or farm.stone != stone:
		problem = "A second load should change nothing."
	farm.free()
	FarmCommands.guest = held_guest
	return problem


## Every kind of structure and stone piece, holes, a rover down in one and a walker, all on the circle or over
## its rim, through a real save: it loads, all of it is given back once, and a guest's copy matches the host's.
func test_a_crowded_old_farm_loads_and_is_paid_once() -> String:
	var held_guest: bool = FarmCommands.guest
	var held_walkers: Dictionary = CoopWalkers.out.duplicate(true)
	FarmCommands.guest = false
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var farms: Array[Node] = []
	for i: int in 3:
		var farm: Node = GameStateScript.new()
		farm.build_registry()
		farm.set_world_seed(561)
		root.add_child(farm)
		farms.append(farm)
	var problem: String = _crowded_problem(farms[0], farms[1], farms[2])
	for farm: Node in farms:
		farm.free()
	CoopWalkers.out.assign(held_walkers)
	Terrain.use_pads([] as Array[Vector2i], {} as Dictionary[Vector2i, int])
	FarmCommands.guest = held_guest
	return problem


## Puts one of everything on `farm`. Returns how many things, or -1 when one had no room.
func _crowd(farm: Node, rover_hole: Vector2i) -> int:
	var used: Dictionary[Vector2i, bool] = {rover_hole: true}
	farm.dug[rover_hole] = 1
	var free: Array[Vector2i] = _cells()
	for piece: int in [StonePieces.WALL, StonePieces.PAD, StonePieces.CHANNEL]:
		var at: Vector2i = free[piece * 2]
		farm.stone_pieces[at] = piece
		used[at] = true
	var count: int = 4
	var kinds: Array[String] = []
	for spec: Dictionary in Structures.KINDS:
		kinds.append(spec["id"])
	kinds.sort_custom(func(a: String, b: String) -> bool:
		return Structures.footprint(Vector2i.ZERO, a, 0).size() > Structures.footprint(Vector2i.ZERO, b, 0).size())
	for kind: String in kinds:
		var put: bool = false
		for cell: Vector2i in free:
			var cells: Array = Structures.footprint(cell, kind, 0)
			if cells.any(func(c: Vector2i) -> bool: return used.has(c)):
				continue
			for c: Vector2i in cells:
				used[c] = true
			farm.structures[cell] = {"kind": kind, "rot": 0, "day_built": 1, "wear": 0}
			count += 1
			put = true
			break
		if not put:
			return -1
	return count


func _crowded_problem(old: Node, host: Node, joiner: Node) -> String:
	var hole: Vector2i = Terrain.cell_at(UmbraCamp.CENTER)
	var count: int = _crowd(old, hole)
	if count < 0:
		return "The circle has no room for one of everything."
	var at: Vector2 = (Vector2(hole) + Vector2.ONE * 0.5) * Terrain.CELL_M
	var flat: float = Terrain.height(at, {} as Dictionary[Vector2i, int])
	old.rover_transforms[old.ROVER] = Transform3D(Basis.IDENTITY, Vector3(at.x, Terrain.height(at, old.dug), at.y))
	CoopWalkers.out.assign({"friend": [at.x, Terrain.height(at, old.dug), at.y, 0.0, 0.0]})
	old.stone = 7
	var stone: int = 7
	var credits: int = old.credits
	for record: Dictionary in old.structures.values():
		stone += int(Structures.cost_of(record["kind"]).get("stone", 0))
		credits += int(Structures.cost_of(record["kind"]).get("credits", 0))
	for piece: int in old.stone_pieces.values():
		stone += StonePieces.cost(piece)
	var why: String = host.farm_from_dict(old.farm_to_dict())
	if why != "":
		return "The old farm no longer loads: %s" % why
	if not host.structures.is_empty() or not host.stone_pieces.is_empty() or not host.dug.is_empty():
		return "Left on the camp: %s, %s, %s." % [host.structures, host.stone_pieces, host.dug]
	if host.stone != stone or host.credits != credits:
		return "%d things should pay %d stone and %d credits, got %d and %d." % [count, stone, credits, host.stone, host.credits]
	var rover_y: float = (host.rover_transforms[host.ROVER] as Transform3D).origin.y
	if rover_y < flat - 0.01:
		return "The rover is %.2f m under the filled hole." % (flat - rover_y)
	if float(CoopWalkers.out["friend"][1]) < flat - 0.01:
		return "The walker is under the filled hole."
	if (host.phone_log as Array).count(UmbraCamp.SETTLE_PHONE) != 1:
		return "One phone message should say so."
	var saved: Dictionary = host.farm_to_dict()
	why = host.farm_from_dict(saved)
	if why != "" or host.stone != stone or host.credits != credits or (host.phone_log as Array).count(UmbraCamp.SETTLE_PHONE) != 1:
		return "A second load changed the farm: %d stone, %d credits. %s" % [host.stone, host.credits, why]
	FarmCommands.guest = true
	why = joiner.farm_from_dict(saved)
	FarmCommands.guest = false
	if why != "" or joiner.stone != stone or joiner.credits != credits or not joiner.structures.is_empty() or not joiner.dug.is_empty():
		return "A guest's copy differs from the host's. %s" % why
	return ""


## A boulder two cells wide is taken away whole when one of its cells is the camp's, so the cells it had
## outside the circle must be free too: to dig, to build on, and for a parked rover to stay where it is.
func test_a_boulder_the_camp_hid_blocks_nothing_beside_it() -> String:
	var none: Dictionary[Vector2i, int] = {}
	var looked: int = 0
	var problem: String = ""
	for world_seed: int in BOULDER_SEEDS:
		for prop: Dictionary in BigScatter.props(world_seed):
			var cells: Array[Vector2i] = prop["cells"]
			if not cells.any(UmbraCamp.on_footprint):
				continue
			for cell: Vector2i in cells:
				if UmbraCamp.on_footprint(cell) or problem != "":
					continue
				looked += 1
				var at: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
				var pose := Transform3D(Basis.IDENTITY, Vector3(at.x, _ground(at), at.y))
				if HillDressing.clear_of_rocks(at, world_seed) != at or FarmBoulders.clear_of_rocks(at, world_seed) != at:
					continue
				var answer: String = SurfaceScatter.ground_edit_problem(cell, none, none, world_seed)
				if answer == "A boulder is in the way.":
					problem = "Seed %d: cell %s is kept by a boulder nobody sees." % [world_seed, cell]
				elif SurfaceScatter.nudge_saved_pose(pose, world_seed, none, none) != pose:
					problem = "Seed %d: a rover at %s is moved for a boulder nobody sees." % [world_seed, cell]
	if problem != "":
		return problem
	return "" if looked > 0 else "No seed has a boulder over the camp's rim."


## Ore that grew under the camp before the society came could never be dug: it moves, once.
func test_ore_grown_under_the_camp_moves_off_it() -> String:
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(561)
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	RiverSave.settle(farm)  # what any new farm moves goes first, so only what is built here counts
	var under: Vector2i = Terrain.cell_at(UmbraCamp.CENTER)
	farm.new_pockets.assign([under])
	var phoned: int = farm.phone_count
	var settled: int = RiverSave.settle(farm)
	var problem: String = ""
	if settled != 1 or farm.new_pockets.size() != 1 or farm.new_pockets[0] == under or UmbraCamp.on_footprint(farm.new_pockets[0]):
		problem = "The ore should move off the camp: %d settled, %s." % [settled, farm.new_pockets]
	elif farm.phone_count != phoned:
		problem = "Nothing of the player's was taken up, so nobody phones."
	elif RiverSave.settle(farm) != 0:
		problem = "A second load should change nothing."
	farm.free()
	FarmCommands.guest = held_guest
	return problem


func test_a_farm_with_nothing_there_gets_no_message() -> String:
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(561)
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	var phoned: int = farm.phone_count
	RiverSave.settle(farm)
	var problem: String = ""
	if farm.phone_count != phoned or UmbraCamp.SETTLE_PHONE in farm.phone_log:
		problem = "A farm that built nothing there was phoned."
	farm.free()
	FarmCommands.guest = held_guest
	return problem


func test_hidden_it_has_pegs_and_no_solids() -> String:
	var site: UmbraCamp = UmbraCamp.build()
	var problem: String = _hidden_problem(site)
	site.free()
	return problem


func _hidden_problem(site: UmbraCamp) -> String:
	for part_name: String in PARTS + ["NameTag"]:
		if (site.get_node(part_name) as Node3D).visible:
			return "%s shows while the camp is hidden." % part_name
	if not (site.get_node("Pegs") as Node3D).visible:
		return "The pegs should show."
	for body: StaticBody3D in _bodies(site):
		if body.collision_layer != 0 or not (body.get_child(0) as CollisionShape3D).disabled:
			return "A solid is on while the camp is hidden."
	return ""


func _bodies(under: Node) -> Array[StaticBody3D]:
	var out: Array[StaticBody3D] = []
	for node: Node in under.find_children("*", "StaticBody3D", true, false):
		out.append(node as StaticBody3D)
	return out


## Every solid of the open camp: its part, size and middle in meters, as measured in slice 592.
const SOLIDS := [
	["Desk", Vector3(1.6, 1.75, 1.0), Vector3(-94, 0.86328, -70.125)],
	["PonchoLine", Vector3(0.2, 1.7, 0.2), Vector3(-98, 0.70156, -74)],
	["PonchoLine", Vector3(0.2, 1.7, 0.2), Vector3(-90, 0.85391, -74)],
	["Tent1", Vector3(2.2, 1.3, 2.0), Vector3(-100, 0.54844, -69)],
	["Tent2", Vector3(2.2, 1.3, 2.0), Vector3(-99, 0.66562, -65)],
	["Tent3", Vector3(2.0, 1.3, 2.2), Vector3(-94, 0.71641, -64)],
	["MeterRack", Vector3(1.0, 1.45, 0.4), Vector3(-91, 0.73672, -69)],
	["SocietyRover", Vector3(1.75, 1.45, 2.4), Vector3(-88, 0.72891, -72)],
]


func test_open_it_has_every_part_within_its_limits() -> String:
	var site: UmbraCamp = UmbraCamp.build()
	site.set_open(true)
	var problem: String = _open_problem(site)
	if problem == "":
		problem = _solids_problem(site)
	site.free()
	return problem


func _solids_problem(site: UmbraCamp) -> String:
	var left: Array = SOLIDS.duplicate()
	for body: StaticBody3D in _bodies(site):
		var part: Node = body
		while part.get_parent() != site:
			part = part.get_parent()
		var shape := body.get_child(0) as CollisionShape3D
		var size: Vector3 = (shape.shape as BoxShape3D).size
		var middle: Vector3 = _pose(shape).origin
		var same: Array = left.filter(func(solid: Array) -> bool:
			return solid[0] == str(part.name) and size.is_equal_approx(solid[1]) and middle.distance_to(solid[2]) < 0.001)
		if same.is_empty():
			return "%s has a solid of %s at %s." % [part.name, size, middle]
		left.erase(same[0])
	return "" if left.is_empty() else "These solids are gone: %s" % [left]


func _open_problem(site: UmbraCamp) -> String:
	for part_name: String in PARTS + ["NameTag"]:
		if not (site.get_node(part_name) as Node3D).visible:
			return "%s does not show." % part_name
	if (site.get_node("Pegs") as Node3D).visible:
		return "The pegs should be gone."
	var lamp: Node = site.find_child("DesmondLamp", true, false)
	if lamp == null or lamp.get_parent().name != "Tent2":
		return "DesmondLamp should be in Tent2."
	var colors: Dictionary[Color, bool] = {}
	for i: int in range(1, 12):
		var poncho := site.get_node_or_null("PonchoLine/Poncho%d" % i) as MeshInstance3D
		if poncho == null:
			return "There is no Poncho%d." % i
		colors[(poncho.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray)[0]] = true
	if colors.size() != 11 or site.get_node_or_null("PonchoLine/Poncho12") != null:
		return "There should be eleven ponchos of eleven colors, got %d colors." % colors.size()
	if not site.find_children("*", "Light3D", true, false).is_empty():
		return "The camp has a light."
	var triangles: int = 0
	var draws: int = site.find_children("*", "Label3D", true, false).size()
	for node: Node in site.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		if mesh is BoxMesh:
			return "%s is a plain box." % node.name
		for surface: int in mesh.get_surface_count():
			var arrays: Array = mesh.surface_get_arrays(surface)
			var index: Variant = arrays[Mesh.ARRAY_INDEX]
			var corners: int = (index as PackedInt32Array).size() if index != null else 0
			if corners == 0:
				corners = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			triangles += corners / 3
			draws += 1
	if triangles > 25000 or draws > 40:
		return "%d triangles in %d draws." % [triangles, draws]
	for body: StaticBody3D in _bodies(site):
		body.collision_layer = 1
	site.set_open(true)
	for body: StaticBody3D in _bodies(site):
		if body.collision_layer != 1:
			return "Opening twice should change nothing."
	site.set_open(false)
	return _hidden_problem(site)


func _step_physics(frames: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in frames:
		await tree.physics_frame


func test_the_solids_wait_for_a_parked_rover_and_a_player() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var site: UmbraCamp = UmbraCamp.build()
	tree.root.add_child(site)
	var desk: StaticBody3D = _bodies(site.get_node("Desk"))[0]
	var rover_prop: StaticBody3D = _bodies(site.get_node("SocietyRover"))[0]
	var problem: String = ""
	for is_rover: bool in [true, false]:
		var who: String = "rover" if is_rover else "player"
		var body: PhysicsBody3D = RigidBody3D.new() if is_rover else CharacterBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.0, 2.0, 2.0)
		shape.shape = box
		body.add_child(shape)
		body.position = ClaimPatch.ground(UmbraCamp.CENTER) + Vector3.UP
		tree.root.add_child(body)
		site.set_open(false)
		site.set_open(true)
		if desk.collision_layer != 0 or rover_prop.collision_layer != 0:
			problem = "A solid turned on at once."
		await _step_physics(UmbraCamp.SETTLE_FRAMES + 3)
		if problem == "" and desk.collision_layer != 0:
			problem = "The desk turned solid over a %s." % who
		if problem == "" and rover_prop.collision_layer != 1:
			problem = "A clear solid stayed off."
		body.free()
		await _step_physics(3)
		if problem == "" and desk.collision_layer != 1:
			problem = "The desk stayed off after the %s left." % who
		if problem != "":
			break
	site.free()
	return problem


## Walks from the camp's south edge in 0.2 m steps, never nearer than 0.6 m to a solid.
func test_the_desk_rack_and_sun_card_can_be_walked_to() -> String:
	var site: UmbraCamp = UmbraCamp.build()
	var blocks: Array[Rect2] = []
	for body: StaticBody3D in _bodies(site):
		var shape := body.get_child(0) as CollisionShape3D
		var size: Vector3 = (shape.shape as BoxShape3D).size
		var middle: Vector3 = _pose(shape).origin
		blocks.append(Rect2(middle.x - size.x * 0.5, middle.z - size.z * 0.5, size.x, size.z))
	site.free()
	const STEP: float = 0.2
	var from := Vector2i(0, roundi(UmbraCamp.CLEAR_M / STEP))
	var queue: Array[Vector2i] = [from]
	var seen: Dictionary[Vector2i, bool] = { from: true }
	while not queue.is_empty():
		var spot: Vector2i = queue.pop_back()
		for by: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = spot + by
			var at: Vector2 = UmbraCamp.CENTER + Vector2(next) * STEP
			if seen.has(next) or not UmbraCamp.covers(at, 1.0):
				continue
			if blocks.any(func(block: Rect2) -> bool: return at.distance_to(at.clamp(block.position, block.end)) < 0.6):
				continue
			seen[next] = true
			queue.append(next)
	for goal: Array in [["desk", Vector2(0, 1.2)], ["meter rack", Vector2(3, 2.0)], ["Sun card", Vector2(3, 4.8)]]:
		if not seen.has(Vector2i((goal[1] / STEP).round())):
			return "The %s can't be walked to." % goal[0]
	return ""


func test_the_layout_sweep_knows_the_solids() -> String:
	var fixed: Dictionary[Vector2i, String] = LayoutSweep.lane_context()["fixed"]
	for cell: Vector2i in _cells():
		if str(fixed.get(cell, "")).begins_with("Solid/"):
			return ""
	return "The sweep sees no solid on the camp."


func test_the_hill_dressing_has_nothing_the_camp_could_move() -> String:
	for world_seed: int in SEEDS:
		var before: Array = HillDressing.rocks(world_seed).keys()
		var site: UmbraCamp = UmbraCamp.build()
		site.set_open(true)
		var after: Array = HillDressing.rocks(world_seed).keys()
		site.free()
		if before != after:
			return "Seed %d: the camp changed the rocks." % world_seed
		for plant: HillDressing.Placed in HillDressing.plants(world_seed):
			if _reaches(Vector2(plant.at.x, plant.at.z), plant.half_m()):
				return "Seed %d grows a plant on the camp at %s." % [world_seed, plant.at]
		for rock: Vector2i in HillDressing.rocks(world_seed):
			var half: Vector2 = HillDressing.rock_half_m(rock, world_seed)
			if _reaches(Vector2(rock), maxf(half.x, half.y)):
				return "Seed %d has a rock on the camp at %s." % [world_seed, rock]
	return ""
