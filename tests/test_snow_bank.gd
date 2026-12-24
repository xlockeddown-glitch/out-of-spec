extends RefCounted

const Old: GDScript = preload("res://tests/test_umbra_site.gd")
const Site: GDScript = preload("res://scripts/world/snow_bank.gd")
const Room: GDScript = preload("res://scripts/world/white_walk.gd")
const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
var foot: Rect2 = Site.footprint()

func test_nearest_clear_site() -> String:
	var candidates: Array[Vector2] = []
	for x: int in range(12, -13, -2):
		for z: int in range(-12, 13, 2):
			if Vector2(x, z).length() <= 12:
				candidates.append(Vector2(x, z))
	candidates.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return a.length_squared() < b.length_squared() if a.length_squared() != b.length_squared() else a > b)
	var actual: Rect2 = foot
	var why: String = "No site"
	for shift: Vector2 in candidates:
		foot = Rect2(Vector2(18, -106) + shift - Site.HALF, Site.HALF * 2)
		SnowBank._foot = foot
		SnowBank._cells.clear()
		why = _blocked()
		if why == "":
			why = "" if actual == foot else "Nearest clear site is %s" % foot
			break
	foot = actual
	SnowBank._foot = actual
	SnowBank._cells.clear()
	return why

func _blocked() -> String:
	var edge: float = Terrain.HALF_M
	if not Rect2(-edge, -edge, edge * 2, edge * 2).encloses(foot.grow(5)):
		return "Off map"
	for places: Dictionary in [Old.Patch.new()._others(), ClaimPatch.landmark_footprints(), RiverPumpSite.landmark_footprints(),
			SurveyPins.landmark_footprints(), GroundfallCamp.landmark_footprints(), BShiftHatch.landmark_footprints(),
			QuietHouseDoor.landmark_footprints(), QuillShip.landmark_footprints(), BurrowEndDoor.landmark_footprints(), UmbraCamp.landmark_footprints(), CupboardCrack.landmark_footprints()]:
		for label: String in places:
			if foot.grow(3).intersects(places[label]):
				return "Too near " + label
	if FrostDressing.on_quiet_ground(foot):
		return "Quiet House approach"
	for way: Vector2 in PathNetwork.entrances():
		if Site.covers(way, 3):
			return "Entrance"
	var other: Array[Vector2] = [ClaimCase.CENTER, ColonyRuin.ENTRANCE_AT, MaybeShed.ENTRANCE_AT, RiverPump.PUMP_AT,
		RiverPump.METER_AT, Terrain.RELAY, Shuttle.TERMINAL_AT, LandingDressing.SLAB_AT, DoorGrease.spot(), SticksCase.HATCH_AT,
		QuietCase.CENTER, BridgeCase.CENTER, BridgeCase.TABLE_AT, BurrowCase.CENTER, UmbraCamp.CENTER, Old.WELL_AT]
	for stop: Dictionary in CoffeeTruck.stops():
		other.append(stop.at)
	for district: Dictionary in StationLayout.districts():
		for id: String in district.get("sites", []):
			other.append(StationLayout.site_at(id))
	for at: Vector2 in other + [GroundfallCase.CENTER, RingCase.TAMSIN_AT, RingCase.RADIO_AT, VoteCase.TABLE_AT]:
		if at.distance_to(at.clamp(foot.position, foot.end)) < (15.0 if at in other else 3.0):
			return "Too close to %s" % at
	for stroke: Array in DrawnPaths.strokes():
		if Site.covers(stroke[0], stroke[2]) or Site.covers(stroke[1], stroke[3]):
			return "Path at %s" % stroke[0]
	for x: int in range(-2, int(foot.size.x * 2 + 3)):
		for z: int in range(-2, int(foot.size.y * 2 + 3)):
			var at: Vector2 = foot.position + Vector2(x, z) / 2
			var c: Vector2i = Terrain.cell_at(at)
			if BiomeData.biome_at(at) != &"frost_flats" or BiomeData.road_gap(at) <= BiomeData.ROAD_HALF_M + 1 or DrawnPaths.on_drawn_path(at) or BiomeMarkers.is_pad_cell(c) or BiomeMarkers.is_blocked_cell(c) or BiomeData.is_plaza_cell(c) or Terrain.is_near_water(c) or WestRiver.is_near(c) or Terrain.in_old_land(c):
				return "Occupied at %s" % at
	return ""

func test_seed_layers_with_and_without_the_site() -> String:
	var guest: bool = FarmCommands.guest
	var was: int = GameState.world_seed
	var paths: RefCounted = Old.Paths.new()
	var old: RefCounted = Old.new()
	var problem: String = ""
	var tracks: Dictionary[String, Vector2] = {}
	var farm: Node = Farm.new()
	farm.well_state = {"site": [Old.WELL_AT.x, Old.WELL_AT.y]}
	for id: String in StoryTracks.IDS:
		tracks[id] = StoryTracks.door(id, farm)
	farm.free()
	for world: int in range(1, 51):
		paths._enter_world(world)
		paths._forget()
		SnowBank._foot = Rect2(Vector2.ONE * 1000, Vector2.ONE)
		var before: Array = _layers(world, paths, old)
		SnowBank._foot = foot
		var after: Array = _layers(world, paths, old)
		problem = _frost(world)
		FarmCommands.guest = true
		if _layers(world, paths, old) != after:
			problem = "Guest layers differ"
		FarmCommands.guest = false
		if world % 10 == 0:
			print("Compared farm layers through seed ", world)
		if before.size() != after.size():
			problem = "Layer count changed"
		for i: int in mini(before.size(), after.size()):
			var piece: Array = after[i]
			var at: Vector2 = piece[1]
			if piece.slice(0, 3) != before[i].slice(0, 3) or piece.slice(4) != before[i].slice(4) or (piece[3] != before[i][3] and not Site.covers(at, piece[2] + 3)):
				problem = "Moved %s to %s" % [before[i], piece]
			if piece[3] and Site.covers(at, piece[2]):
				problem = "Still drawn %s" % [piece]
		for cell: Vector2i in OrePocket.cells(world):
			if Site.on_footprint(cell):
				problem = "Ore at %s" % cell
		for path: PackedVector2Array in StoryTracks.plan(world, tracks).values():
			for point: Vector2 in path:
				if Site.covers(point, StoryTracks.HALF_M):
					problem = "Story track at %s" % point
		if problem != "":
			problem = "Seed %d: %s" % [world, problem]
			break
	FarmCommands.guest = guest
	paths._enter_world(was)
	paths._forget()
	MapFillNear.reset()
	OrePocket.reset()
	return problem

func _layers(world: int, paths: RefCounted, old: RefCounted) -> Array:
	Site._cells.clear()
	paths._forget()
	SurfaceScatter.reset()
	MapFillNear.reset()
	var out: Array = old._laid(world)
	out.append(["rolls", Vector2.ZERO, 0.0, false, hash([SurfaceScatter.props(world), BigScatter.props(world),
		EnvScatter.permanent_props(world), MapFillNear.rolled_layout(world), RoadEdges.pieces(world)])])
	out.append(["snow", Vector2.ZERO, 0.0, false, FrostDressing.rolled_footprints(world)])
	for rock: Vector2i in HillDressing.rocks(world):
		var half: Vector2 = HillDressing.rock_half_m(rock, world)
		out.append(["rock", Vector2(rock), maxf(half.x, half.y), true])
	for plant: HillDressing.Placed in HillDressing.plants(world):
		out.append(["plant", Vector2(plant.at.x, plant.at.z), plant.half_m(), true])
	var fill: Array[Dictionary] = MapFillNear.layout(world)
	for piece: Dictionary in MapFillNear.rolled_layout(world):
		out.append([piece.kind, piece.at, piece.radius, fill.has(piece)])
	for piece: Dictionary in RoadEdges.pieces(world):
		var reach: float = (piece.foot as Rect2).size.length() * 0.5
		out.append(["road", piece.at, reach, not Site.footprint().intersects(piece.foot)])
	for at: Vector2 in paths._all_posts():
		out.append(["post", at, 0.2, true])
	for seam: Array in ClaimCase.draw_secret(world).seams:
		out.append(["well", Vector2(seam[0], seam[1]), 15.0, true])
	return out

func test_no_work_for_host_or_guest() -> String:
	var farm: Node = Farm.new()
	farm.build_registry()
	farm.stone = 500
	var why: String = ""
	for world: int in range(1, 51):
		farm.world_seed = world
		for c: Vector2i in Site.cells():
			var at := Vector3i(c.x, 0, c.y)
			for who: String in [GameState.HOST_PLAYER_ID, "player_2"]:
				for answer: String in [farm.dig(at, who), farm.dig_problem(c), Terrain.dig_problem(c, {}, world, {}), farm.place_structure(at, "fence", 0, who),
						farm.preview_structure(at, "fence", 0, who), farm.place_stone(at, StonePieces.WALL, who),
						farm.place_stone(at, StonePieces.CHANNEL, who), farm.place_stone(at, StonePieces.PAD, who),
						StonePieces.problem(c, StonePieces.PAD, {}, [], {}, world)]:
					if answer != Room.line("dig"):
						why = "Seed %d %s at %s: %s" % [world, who, c, answer]
	var start: Vector2i = Terrain.cell_at(foot.position) + Vector2i.UP
	if Structures.problem(start, "wide_path", 1, {}, {}, [], {}, 1, [], 99) != Room.line("dig"):
		why += "Rotated path at the edge."
	if farm.stone != 500 or farm.structures or farm.stone_pieces or farm.dug:
		why = "A refusal changed the farm."
	farm.free()
	return why

func _frost(world: int) -> String:
	var first: FrostDressing.Layout = FrostDressing._rolled(world)
	var last: FrostDressing.Layout = FrostDressing._layout(world)
	if first.feet.keys() != last.feet.keys() or first.rocks.size() != last.rocks.size():
		return "Lost a feature"
	for label: String in first.feet:
		var box: Rect2 = last.feet[label]
		if foot.intersects(box) or FrostDressing.on_quiet_ground(box) or (box != first.feet[label] and not foot.intersects(first.feet[label])):
			return "Bad frost move " + label
	for shape: Vector4 in last.rocks:
		if not FrostDressing._footprint(shape) in last.feet.values():
			return "Missing rock"
	for piece: Dictionary in last.features:
		if last.feet[piece.label] != FrostDressing._footprint(piece.shape):
			return "Wrong drawing"
		if piece.kind == FrostDressing.Kind.POOL and FrostDressing.pool_near(last.feet[piece.label].get_center(), 0, world) != piece:
			return "Lost fishing"
	return ""

func test_other_frost_seeds() -> String:
	for world: int in [0, 2043]:
		var why: String = _frost(world)
		if why != "":
			return why
	return ""
