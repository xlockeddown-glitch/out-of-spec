class_name LayoutSweep
extends RefCounted
## Seed measurements for layout_density.md sections 2 and 6.

const DIRECTIONS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const FALLBACK_DEPTHS: Dictionary[String, int] = {
	MineDepth.ZONE: MineDepth.MAX_DEPTH,
	IceDepth.ZONE: IceDepth.MAX_DEPTH,
	AquiferDepth.ZONE: AquiferDepth.MAX_DEPTH,
}


static func open_band_cells() -> int:
	var count: int = 0
	var edge: int = SurfaceScatter._floor_div(Terrain.HALF_M, SurfaceScatter.CELL_M)
	for z: int in range(-edge, edge):
		for x: int in range(-edge, edge):
			var at: Vector2 = (Vector2(x, z) + Vector2.ONE * 0.5) * SurfaceScatter.CELL_M
			if SurfaceScatter.in_open_band(at, BiomeData.biome_at(at)):
				count += 1
	return count


static func lane_context(world_seed: int = GameState.world_seed) -> Dictionary:
	var farm: Node = (load(LandMeasure.SCENE_PATH) as PackedScene).instantiate()
	var world: Node3D = farm.get_node("WorldView/WorldViewport/World")
	var first: Dictionary[Vector2i, String] = {}
	var fixed: Dictionary[Vector2i, String] = _fixed_obstacles(world, world_seed, first)
	var targets: Dictionary[String, Vector2] = _targets(world)
	farm.free()
	var lane: Dictionary[Vector2i, bool] = BigScatter.lane_cells()
	lane.merge(BigScatter.branch_cells())
	return {"fixed": fixed, "first": first, "targets": targets, "lane": lane}


static var _fixed_cells: Dictionary[Vector2i, String] = {}
static var _fixed_seed: int = 0
static var _first_cells: Dictionary[Vector2i, String] = {}
static var _first_seed: int = 0


## The fixed cells of a fresh farm of a world seed (the hill rocks shift with it), kept until another
## seed asks: a scene build costs about 0.4 s, so call this while a farm loads and not on a night or a
## click. Shared; duplicate it before changing it.
static func fixed_cells(world_seed: int = GameState.world_seed) -> Dictionary[Vector2i, String]:
	if _fixed_cells.is_empty() or _fixed_seed != world_seed:
		_fixed_seed = world_seed
		var context: Dictionary = lane_context(world_seed)
		_fixed_cells = context["fixed"]
		_first_cells = context["first"]
		_first_seed = world_seed
	return _fixed_cells


## The same with the dome that stood there first: what a farm's finds and games are dealt round (FirstDome).
static func first_cells(world_seed: int) -> Dictionary[Vector2i, String]:
	if _fixed_cells.is_empty() or _first_cells.is_empty() or _first_seed != world_seed:
		_first_cells = lane_context(world_seed)["first"]
		_first_seed = world_seed
	return _first_cells


static func lane_result(world_seed: int, context: Dictionary) -> Dictionary:
	var fixed: Dictionary[Vector2i, String] = context["fixed"]
	var obstacles: Dictionary[Vector2i, String] = fixed.duplicate()
	for prop: Dictionary in BigScatter.props(world_seed):
		if prop.cells.any(SnowBank.on_footprint) or prop.cells.any(func(cell: Vector2i) -> bool: return cell in SnowPlay.cells()) or prop.cells.any(func(cell: Vector2i) -> bool: return Structures.Lots.cells().has(cell)):
			continue
		var size: Vector3 = prop["size"]
		_box(obstacles, prop["at"], Vector2(size.x, size.z) * 0.5, str(prop["kind"]))
	var targets: Dictionary[String, Vector2] = context["targets"]
	var visited: Dictionary[Vector2i, bool] = _reachable(obstacles)
	var unreachable: Array[String] = []
	var target_problem: String = ""
	for label: String in targets:
		var at: Vector2 = targets[label]
		if not _has_approach(visited, at):
			unreachable.append(label)
			if target_problem.is_empty():
				var cell: Vector2i = Terrain.cell_at(at)
				target_problem = "Seed %d cannot reach %s at %s (%s)" % [world_seed, label, at, obstacles.get(cell, "disconnected")]
	var lane: Dictionary[Vector2i, bool] = context["lane"]
	var lane_problem: String = ""
	for cell: Vector2i in lane:
		if obstacles.has(cell):
			lane_problem = "Seed %d has %s in lane/turning cell %s (world %s)" % [world_seed, obstacles[cell], cell, _centre(cell)]
			break
	if lane_problem.is_empty():
		lane_problem = target_problem
	if lane_problem.is_empty():
		for cell: Vector2i in lane:
			if not visited.has(cell):
				lane_problem = "Seed %d cannot reach lane/turning cell %s" % [world_seed, cell]
				break
	return {"unreachable": unreachable, "problem": lane_problem}


static func lane_sweep(seeds: Array[int]) -> Dictionary:
	var context: Dictionary = lane_context()
	var passed: int = 0
	var failures: Dictionary[int, String] = {}
	for world_seed: int in seeds:
		var result: Dictionary = lane_result(world_seed, context)
		var problem: String = result["problem"]
		if problem.is_empty():
			passed += 1
		elif failures.size() < 5:
			failures[world_seed] = problem
	return {"passed": passed, "seeds": seeds.size(), "failures": failures}


static func budget_sweep(seeds: Array[int]) -> Dictionary:
	var biomes: Dictionary = {}
	for biome: StringName in BiomeData.ids():
		biomes[String(biome)] = {"small": _new_tally(), "big": _new_tally()}
	for world_seed: int in seeds:
		var counts: Dictionary = LandMeasure.scatter_counts(world_seed)
		for biome: String in counts:
			var tally: Dictionary = biomes[biome]
			var count: Dictionary = counts[biome]
			_record(tally["small"], count["small"], LandMeasure.SMALL_BUDGET)
			_record(tally["big"], count["big"], LandMeasure.BIG_BUDGET)
	return biomes


static func basalt_grade_five_coverage(seeds: Array[int]) -> Vector3:
	var cells: int = 0
	var edge: int = SurfaceScatter._floor_div(Terrain.HALF_M, SurfaceScatter.CELL_M)
	for z: int in range(-edge, edge):
		for x: int in range(-edge, edge):
			var at: Vector2 = (Vector2(x, z) + Vector2.ONE * 0.5) * SurfaceScatter.CELL_M
			if BiomeData.biome_at(at) == &"basalt_ridge" and SurfaceScatter.grade_for(at) == 5:
				cells += 1
	if cells == 0 or seeds.is_empty():
		return Vector3.ZERO
	var minimum: float = INF
	var maximum: float = 0.0
	var sum: float = 0.0
	for world_seed: int in seeds:
		var area: float = 0.0
		for prop: Dictionary in BigScatter.props(world_seed):
			if prop["biome"] == &"basalt_ridge" and SurfaceScatter.grade_for(prop["at"]) == 5:
				var size: Vector3 = prop["size"]
				area += size.x * size.z
		minimum = minf(minimum, area)
		maximum = maxf(maximum, area)
		sum += area
	var land_area: float = cells * SurfaceScatter.CELL_M * SurfaceScatter.CELL_M
	return Vector3(minimum, sum / seeds.size(), maximum) * (100.0 / land_area)


static func zone_sweep(seeds: Array[int], days: Array[int]) -> Dictionary:
	var fallback: Dictionary = {}
	var scatter: Dictionary = {}
	for zone: String in ZoneScatter.ZONES:
		var depths: Dictionary = {}
		scatter[zone] = depths
		var fallback_depths: Dictionary = {}
		if FALLBACK_DEPTHS.has(zone):
			fallback[zone] = fallback_depths
		# Depth 0 is the hub (zone_props handles the moons too); depths 1.. are below.
		var hub: Dictionary = _new_tally()
		for world_seed: int in seeds:
			_record(hub, ZoneScatter.zone_props(zone, 0, world_seed, 0).size(), ZoneScatter.BUDGET)
		depths[0] = hub
		for depth: int in range(1, ZoneDepth.max_depth_of(zone) + 1):
			var props: Dictionary = _new_tally()
			depths[depth] = props
			var measure_fallback: bool = depth >= 2 and depth <= FALLBACK_DEPTHS.get(zone, 0)
			var attempts: Dictionary = {"tries": 0, "fallbacks": 0}
			if measure_fallback:
				fallback_depths[depth] = attempts
			for world_seed: int in seeds:
				for day: int in days:
					var layout_data: Dictionary = ZoneScatter._plain_layout(zone, depth, world_seed, day)
					if measure_fallback:
						attempts["tries"] += 1
						attempts["fallbacks"] += int(fell_back(zone, depth, world_seed, day, layout_data))
					var count: int = ZoneScatter.zone_props(zone, depth, world_seed, day, layout_data).size()
					_record(props, count, ZoneScatter.BUDGET)
	return {"fallback": fallback, "scatter": scatter}


## True when a floor that should come from a drawn plan (Mine, Ice, Aquifer) fell back to its old carve.
static func fell_back(zone: String, depth: int, world_seed: int, day: int, layout_data: Dictionary) -> bool:
	if depth < 2 or depth > FALLBACK_DEPTHS.get(zone, 0):
		return false
	return not layout_data.has("plan")


## The grid the drawn plan (Mine, Ice) would give; empty for other zones.
static func candidate_grid(zone: String, depth: int, world_seed: int, day: int, layout_data: Dictionary) -> PackedStringArray:
	var base: int = ZoneDepth.stream(world_seed, zone, depth, day)
	if zone == MineDepth.ZONE:
		return MinePlans.floor_for(world_seed, depth, day)["grid"]
	if zone == IceDepth.ZONE:
		return MinePlans.build(IcePlans.plan_for(world_seed, depth, day), base, depth)["grid"]
	return PackedStringArray()


static func mean(tally: Dictionary) -> float:
	return float(tally["sum"]) / float(maxi(tally["n"], 1))


static func _new_tally() -> Dictionary:
	return {"min": 0, "max": 0, "sum": 0, "n": 0, "over": 0}


static func _record(tally: Dictionary, count: int, budget: int) -> void:
	tally["min"] = count if tally["n"] == 0 else mini(tally["min"], count)
	tally["max"] = maxi(tally["max"], count)
	tally["sum"] += count
	tally["n"] += 1
	tally["over"] += int(count > budget)


## `first` is filled with the cells as they were round the first dome.
static func _fixed_obstacles(world: Node3D, world_seed: int = GameState.world_seed, first: Dictionary[Vector2i, String] = {}) -> Dictionary[Vector2i, String]:
	var result: Dictionary[Vector2i, String] = {}
	var half_cell: float = Terrain.CELL_M * 0.5
	var edge: int = SurfaceScatter._floor_div(Terrain.HALF_M, Terrain.CELL_M)
	for z: int in range(-edge, edge):
		for x: int in range(-edge, edge):
			var cell := Vector2i(x, z)
			# The bridge's walls (below) keep a rover off the steep land under and behind them.
			if not WestRiver.on_bridge(_centre(cell), BigScatter.ROVER_HALF_M) and SurfaceScatter._rough_ground(cell, Terrain.PAD_STEP_M):
				_box(result, _centre(cell), Vector2.ONE * half_cell, "steep/deep ground")
	for rock: Vector2i in HillDressing.rocks(world_seed):
		_box(result, Vector2(rock), HillDressing.rock_half_m(rock, world_seed), "hill rock")
	var walls: Array[Node] = world.get_node("Airlock/Lab/Body").get_children().filter(func(part: Node) -> bool: return part is CollisionShape3D)
	for wall: CollisionShape3D in walls:
		wall.disabled = true
	_scene_colliders(result, world, Transform3D.IDENTITY)
	for wall: CollisionShape3D in walls:
		wall.disabled = false
	# Runtime-built surface colliders (the scene is never in the tree here, so _ready does
	# not run): HillDressing rocks are above; the Ford's deep-water blockers are these.
	# Pit water and stone pieces are save state, which the BFS ignores (layout_density §2.3).
	for block: Rect2 in Ford.blocks():
		_box(result, block.get_center(), block.size * 0.5, "ford deep water")
	for block: Rect2 in WestRiver.blocks():
		_box(result, block.get_center(), block.size * 0.5, "river deep water")
	for block: Rect2 in PuckerLake.blocks():
		_box(result, block.get_center(), block.size * 0.5, "pucker deep water")
	for at: Vector2 in WestRiver.bridge_wall_points():
		_box(result, at, Vector2.ONE * WestRiver.BRIDGE_WALL_THICK_M * 0.5, "bridge wall")
	# Slice 772: the bay builds its job board at run time.
	var board_pose := Transform3D(Basis(Vector3.UP, deg_to_rad(BramBay.BOARD_TURN)), BramBay.BOARD)
	var board: AABB = (world.get_node("BramBay") as Node3D).transform * board_pose * AABB(-BramBay.BOARD_SIZE * 0.5, BramBay.BOARD_SIZE)
	_box(result, _xz(board.get_center()), _xz(board.size) * 0.5, "job board")
	_box(result, LinBasketProp.footprint().get_center(), LinBasketProp.footprint().size * 0.5, "Lin's basket")
	# These authored footprints are also treated as obstacles for clear routes.
	for fissure: Node3D in world.get_node("Fissures").get_children():
		_box(result, _xz(fissure.position), Vector2.ONE * OreFissure.FOOTPRINT_HALF_M, str(fissure.name))
	for biome: StringName in BiomeMarkers.spoke_ids():
		var sign: Vector2 = BiomeData.marker(biome) + Vector2.RIGHT * BiomeMarkers.SIGN_OFFSET_M
		_box(result, sign, Vector2(BiomeMarkers.BOARD_SIZE.x, BiomeMarkers.SIGN_DEPTH_M) * 0.5, "sign")
	for id: StringName in RoadLamps.lamp_ids():
		for lamp: Vector2 in RoadLamps.spots(id):
			_box(result, lamp, Vector2.ONE * RoadLamps.HEAD_SIZE_M * 0.5, "road lamp")
	for entry: Dictionary in ExitSignposts.signs():
		_box(result, entry["at"], Vector2.ONE * ExitSignposts.FOOTPRINT_HALF_M, "exit signpost")
	# Slice 381: the Marmalade Patch's solid props are built at run time.
	var patch: ClaimPatch = ClaimPatch.build()
	_scene_colliders(result, patch, Transform3D.IDENTITY)
	patch.free()
	var pump_site: RiverPumpSite = RiverPumpSite.build()  # slice 389
	_scene_colliders(result, pump_site, Transform3D.IDENTITY)
	pump_site.free()
	var meter: BuyingMeter = BuyingMeter.build()  # slice 407, with its bench out
	meter.refresh("quiet", { "ending": "quiet", "bench_day": 0 }, 0)
	_scene_colliders(result, meter, Transform3D.IDENTITY)
	meter.free()
	var camp: GroundfallCamp = GroundfallCamp.build()  # slice 416
	_scene_colliders(result, camp, Transform3D.IDENTITY)
	camp.free()
	var b_shift: BShiftHatch = BShiftHatch.build()  # slice 420
	_scene_colliders(result, b_shift, Transform3D.IDENTITY)
	b_shift.free()
	var cold_bridge: SticksBridge = SticksBridge.build()  # slice 421
	_scene_colliders(result, cold_bridge, Transform3D.IDENTITY)
	cold_bridge.free()
	var quiet_house: QuietHouseDoor = QuietHouseDoor.build()  # slice 422
	_scene_colliders(result, quiet_house, Transform3D.IDENTITY)
	quiet_house.free()
	var burrow_end: BurrowEndDoor = BurrowEndDoor.build()  # slice 510
	_scene_colliders(result, burrow_end, Transform3D.IDENTITY)
	burrow_end.free()
	var umbra: UmbraCamp = UmbraCamp.build()  # slice 561: as it stands once open
	umbra.set_open(true)
	_scene_colliders(result, umbra, Transform3D.IDENTITY)
	umbra.free()
	var crack: CupboardCrack = CupboardCrack.build()
	_scene_colliders(result, crack, Transform3D.IDENTITY)
	crack.free()
	var bank := SnowBank.build()
	var bounds: AABB = bank.transform * bank._drawn.mesh.get_aabb()
	_box(result, _xz(bounds.get_center()), _xz(bounds.size) * 0.5, "SnowBank")
	bank.free()
	var quill_ship: QuillShip = QuillShip.build()  # slice 408
	_scene_colliders(result, quill_ship, Transform3D.IDENTITY)
	quill_ship.free()
	for box: Rect2 in Structures.Lots.footprints().values():
		_box(result, box.get_center(), box.size * 0.5, "house lot")
	for prop: Rect2 in WonkyColony.footprints():  # the collapse: not solid, but nobody wants them in a lane
		_box(result, prop.get_center(), prop.size * 0.5, "wonky colony")
	_box(result, FirstDome.TIN.get_center(), FirstDome.TIN.size * 0.5, "honesty tin")  # not solid either
	_box(result, RobotStand.FOOTPRINT.get_center(), RobotStand.FOOTPRINT.size * 0.5, "robot stand")  # nor are these
	_box(result, Fishing.BENCH_FOOT.get_center(), Fishing.BENCH_FOOT.size * 0.5, "rod bench")
	for project: Rect2 in [ProjectBoard.footprint(), Footbridge.footprint()]:
		_box(result, project.get_center(), project.size * 0.5, "station project")
	for id: String in StationGifts.ids():  # as if the farm had given all of them
		for part: Dictionary in StationGifts.parts(id):
			var ground: Rect2 = StationGifts.footprint(part)
			_box(result, ground.get_center(), ground.size * 0.5, "station gift " + id)
	# Landing slab edge lights are low, noncolliding parts of the slab dressing.
	# The first dome's ground and the tin's old ground stay closed, or a place that was skipped before could be dealt there now.
	_box(result, FirstDome.CENTER, Vector2.ONE * FirstDome.R, "Body/Dome", true)
	_box(result, FirstDome.PORCH_AT, Vector2.ONE * (FirstDome.PORCH_HALF.x + FirstDome.PORCH_HALF.y) * sqrt(0.5), "Body/Vestibule")
	_box(result, FirstDome.TIN.get_center(), FirstDome.TIN.size * 0.5, "honesty tin")
	first.merge(result)
	_scene_colliders(result, world.get_node("Airlock/Lab/Body"), (world.get_node("Airlock") as Node3D).transform * (world.get_node("Airlock/Lab") as Node3D).transform)
	_box(result, HonestyTin.FOOTPRINT.get_center(), HonestyTin.FOOTPRINT.size * 0.5, "honesty tin")
	return result


static func _scene_colliders(out: Dictionary[Vector2i, String], node: Node3D, parent_pose: Transform3D) -> void:
	var pose: Transform3D = parent_pose * node.transform
	if node is CollisionShape3D and node.get_parent() is StaticBody3D and not node.disabled:
		var collider: CollisionShape3D = node
		var label: String = str(node.get_parent().name) + "/" + str(node.name)
		if collider.shape is BoxShape3D:
			var size: Vector3 = (collider.shape as BoxShape3D).size
			var bounds: AABB = pose * AABB(-size * 0.5, size)
			_box(out, _xz(bounds.get_center()), _xz(bounds.size) * 0.5, label)
		elif collider.shape is CylinderShape3D:
			var radius: float = (collider.shape as CylinderShape3D).radius
			_box(out, _xz(pose.origin), Vector2.ONE * radius, label, true)
		elif collider.shape is ConvexPolygonShape3D:
			var points: PackedVector3Array = pose * (collider.shape as ConvexPolygonShape3D).points
			var bounds := AABB(points[0], Vector3.ZERO)
			for point: Vector3 in points:
				bounds = bounds.expand(point)
			_box(out, _xz(bounds.get_center()), _xz(bounds.size) * 0.5, label)
	for child: Node in node.get_children():
		if child is Node3D:
			_scene_colliders(out, child, pose)


static func _targets(world: Node3D) -> Dictionary[String, Vector2]:
	var result: Dictionary[String, Vector2] = {}
	for biome: StringName in BiomeData.ids():
		result["%s pad" % biome] = BiomeData.marker(biome)
		var density: Dictionary = BiomeData.density(biome)
		for clearing: Dictionary in DensityData.clearings(density):
			result[clearing["id"]] = clearing["at"]
		for lane: Dictionary in DensityData.lanes(density):
			var points: Array[Vector2] = lane["points"]
			for i: int in points.size():
				result["%s waypoint %d" % [lane["id"], i]] = points[i]
		for zone: StringName in BiomeData.zones(biome):
			var at: Variant = BiomeData.entrance_at(biome, zone)
			if at is Vector2:
				# The mouth has a solid back and sides. Its surface approach is the parking pad.
				result["%s way in" % zone] = _xz(GameState.TUNNEL_PAD) if zone == &"lava_tubes" else at
	for entry: Vector3 in BigScatter.surface_ways_in():
		result["surface way in %s" % entry] = _xz(entry)
	# No 2 m cell centre lies down the middle between the two posts.
	# Sweep the last stretch with the actual box in test_drawn_paths.
	result["BramBay"] = DrawnPaths.target("bram_bay", "works_gate").at + Vector2.RIGHT * 2.0
	for pad: String in ["FieldCalPad", "TunnelPad"]:
		result[pad] = _xz((world.get_node(pad) as Node3D).position)
	result["The Maybe"] = MaybeShed.PARK_AT
	result["Marmalade sighting mark"] = ClaimCase.MARK_AT  # slice 381
	result["laundry pod hatch"] = GroundfallCase.HATCH_AT  # slice 416
	result["camp table"] = VoteCase.TABLE_AT + Vector2(-4.75, 3.0)  # slice 418: where a rover parks for it
	result["B Shift hatch"] = SticksCase.HATCH_AT  # slice 420
	result["long table"] = SticksBridge.TABLE_STAND_AT  # slice 421
	result["Quiet House door"] = QuietCase.DOOR_AT  # slice 422: a player on foot goes the last 2 m
	result["Burrow End door"] = BurrowCase.DOOR_AT  # slice 510: the same
	result["Quill ship"] = SecondCase.spot(SecondCase.CLOCK_KEEPER) + Vector2(0.0, 1.5)  # in front of Ballast, not inside it  # slice 408: a player on foot goes the last 2 m
	result["snow patch"] = SnowPlay.CENTER
	result["snow bank"] = SnowBank.FRONT + Vector2.DOWN * 2
	result["circus tank"] = CircusFront.FRONT + Vector2.DOWN * 3
	result["landing slab"] = LandingDressing.SLAB_AT
	result["shuttle arrival"] = Shuttle.RETURN_AT
	# Lifts begin below the surface. Their surface routes lead to the zone entrances above.
	return result


static func _box(out: Dictionary[Vector2i, String], at: Vector2, half: Vector2, label: String, circle: bool = false) -> void:
	var grow: float = BigScatter.ROVER_HALF_M
	var extent: Vector2 = half + Vector2.ONE * grow
	var first: Vector2i = Terrain.cell_at(at - extent)
	var last: Vector2i = Terrain.cell_at(at + extent)
	for z: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			var cell := Vector2i(x, z)
			var offset: Vector2 = (_centre(cell) - at).abs()
			var distance: float = offset.length() - half.x if circle else (offset - half).max(Vector2.ZERO).length()
			if distance <= grow:
				out[cell] = label


static func _centre(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M


static func _xz(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


## At a cell boundary, either adjacent rover centre can serve the destination.
static func _has_approach(visited: Dictionary[Vector2i, bool], at: Vector2) -> bool:
	var radius: float = BigScatter.CELL_CORNER_M
	var low: Vector2i = Terrain.cell_at(at - Vector2.ONE * radius)
	var high: Vector2i = Terrain.cell_at(at + Vector2.ONE * radius)
	for z: int in range(low.y, high.y + 1):
		for x: int in range(low.x, high.x + 1):
			var cell := Vector2i(x, z)
			if visited.has(cell) and _centre(cell).distance_squared_to(at) <= radius * radius:
				return true
	return false


static func _reachable(obstacles: Dictionary[Vector2i, String], start: Vector2i = Terrain.cell_at(BiomeData.centre(BiomeData.FARM))) -> Dictionary[Vector2i, bool]:
	if obstacles.has(start):
		return {}
	var seen: Dictionary[Vector2i, bool] = {start: true}
	var pending: Array[Vector2i] = [start]
	var edge: int = SurfaceScatter._floor_div(Terrain.HALF_M, Terrain.CELL_M)
	var cursor: int = 0
	while cursor < pending.size():
		var cell: Vector2i = pending[cursor]
		cursor += 1
		for step: Vector2i in DIRECTIONS:
			var next: Vector2i = cell + step
			if next.x < -edge or next.x >= edge or next.y < -edge or next.y >= edge:
				continue
			if not obstacles.has(next) and not seen.has(next):
				seen[next] = true
				pending.append(next)
	return seen
