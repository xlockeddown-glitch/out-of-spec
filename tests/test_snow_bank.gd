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
	var blockers: Dictionary[String, int] = {}
	for shift: Vector2 in candidates:
		foot = Rect2(Vector2(18, -106) + shift - Site.HALF, Site.HALF * 2)
		SnowBank._foot = foot
		SnowBank._cells.clear()
		why = _blocked()
		if why != "":
			var reason: String = why.get_slice(" at ", 0)
			blockers[reason] = blockers.get(reason, 0) + 1
		if why == "":
			print("Bank rejects ", blockers)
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
	FarmCommands.guest = false
	var paths: RefCounted = Old.Paths.new()
	var old: RefCounted = Old.new()
	var problem: String = ""
	var lanes: Dictionary = LayoutSweep.lane_context()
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
		# Even with the bank absent, the other patch has its own moves.
		var original: Dictionary = FrostDressing.rolled_footprints(world).duplicate()
		SnowBank._foot = foot
		var after: Array = _layers(world, paths, old)
		problem = _frost(world)
		if FrostDressing.rolled_footprints(world) != original:
			problem = "Original frost draw changed"
		var reach: Dictionary = LayoutSweep.lane_result(world, lanes)
		if reach.problem != "":
			problem = reach.problem
		FarmCommands.guest = true
		if _layers(world, paths, old) != after or _frost(world) != "":
			problem = "Guest layers differ"
		FarmCommands.guest = false
		if world % 10 == 0:
			print("Compared farm layers through seed ", world)
		if before.size() != after.size():
			problem = "Layer count changed"
		for i: int in mini(before.size(), after.size()):
			var piece: Array = after[i]
			var at: Vector2 = piece[1]
			if piece.slice(0, 3) != before[i].slice(0, 3) or (piece[0] in ["rolls", "snow"] and piece[4] != before[i][4]) or (piece[3] != before[i][3] and not Site.covers(at, piece[2] + 3)):
				problem = "Moved %s to %s" % [before[i], piece]
			if piece[3] and (Site.covers(at, piece[2]) or (piece.size() > 4 and piece[4])):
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
	_reset_layers(paths)
	OrePocket.reset()
	return problem

func _reset_layers(paths: RefCounted) -> void:
	Site._cells.clear()
	paths._forget()
	FrostDressing.reset()
	SurfaceScatter.reset()
	MapFillNear.reset()


func _layers(world: int, paths: RefCounted, old: RefCounted) -> Array:
	_reset_layers(paths)
	var rolls: Array = []
	var out: Array = old._laid(world, rolls)
	out.append(["rolls", Vector2.ZERO, 0.0, false, hash([rolls, SurfaceScatter.props(world), BigScatter.props(world),
		EnvScatter.permanent_props(world), MapFillNear.rolled_layout(world), RoadEdges.pieces(world)])])
	out.append(["final", Vector2.ZERO, 0.0, false, hash([FrostDressing.spots(world), FrostDressing._layout(world).features])])
	out.append(["snow", Vector2.ZERO, 0.0, false, FrostDressing.rolled_footprints(world)])
	for rock: Vector2i in HillDressing.rocks(world):
		var half: Vector2 = HillDressing.rock_half_m(rock, world)
		out.append(["rock", Vector2(rock), maxf(half.x, half.y), true])
	for plant: HillDressing.Placed in HillDressing.plants(world):
		out.append(["plant", Vector2(plant.at.x, plant.at.z), plant.half_m(), true])
	var fill: Array[Dictionary] = MapFillNear.dealt_layout(world)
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
						StonePieces.problem(c, StonePieces.PAD, {}, [], {}, world), StonePieces.problem(c, StonePieces.WALL, {}, [], {}, world),
						StonePieces.problem(c, StonePieces.CHANNEL, {}, [], {}, world)]:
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
	var patch := SnowPlay.PATCH.grow(2)
	var first: FrostDressing.Layout = FrostDressing._rolled(world)
	var last: FrostDressing.Layout = FrostDressing._layout(world)
	if first.feet.keys() != last.feet.keys() or first.rocks.size() != last.rocks.size():
		return "Lost a feature"
	for label: String in first.feet:
		var box: Rect2 = last.feet[label]
		if foot.intersects(box) or patch.intersects(box) or FrostDressing.on_quiet_ground(box):
			return "Blocked snow at " + label
		if box != first.feet[label] and not foot.intersects(first.feet[label]) and not patch.intersects(first.feet[label]):
			return "Bad frost move " + label
	var rocks: int = 0
	if first.features.size() != last.features.size():
		return "Feature count changed"
	for label: String in last.feet:
		if label.begins_with("Rock_"):
			if rocks >= last.rocks.size() or FrostDressing._footprint(last.rocks[rocks]) != last.feet[label]:
				return "Mismatched rock " + label
			rocks += 1
	if rocks != last.rocks.size() or rocks + last.features.size() != last.feet.size():
		return "Missing rock"
	for i: int in last.features.size():
		var piece: Dictionary = last.features[i]
		var prior: Dictionary = first.features[i]
		if piece.label != prior.label or (piece != prior and not foot.intersects(first.feet[prior.label]) and not patch.intersects(first.feet[prior.label])):
			return "Unrelated feature changed " + prior.label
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

func test_crowded_save_and_guest() -> String:
	var farm: Node = Farm.new()
	farm.build_registry()
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	var wheel: Vector2 = Site.CENTER + Vector2(3.4, 0)
	farm.rover_transforms[farm.ROVER] = Transform3D(Basis.IDENTITY, ClaimPatch.ground(wheel))
	var stock: int = farm.stone
	var credits: int = farm.credits
	var edge: Vector2i = Terrain.cell_at(foot.position) + Vector2i.UP
	farm.structures[edge] = {"kind": "wide_path", "rot": 1, "day_built": 1, "wear": 0}
	stock += int(Structures.cost_of("wide_path").stone)
	var was_guest: bool = FarmCommands.guest
	var cells: Array[Vector2i] = Site.cells().keys()
	cells.erase(edge + Vector2i.DOWN)
	var hole: Vector2i = cells.pop_back()
	farm.dug[hole] = 1
	farm.pit_seep[hole] = 0.2
	for kind: int in [StonePieces.WALL, StonePieces.PAD, StonePieces.CHANNEL]:
		farm.stone_pieces[cells.pop_back()] = kind
		stock += StonePieces.cost(kind)
	for c: Vector2i in cells:
		farm.structures[c] = {"kind": "storage_crate", "rot": 0, "day_built": 1, "wear": 0}
		stock += int(Structures.cost_of("storage_crate").stone)
		credits += int(Structures.cost_of("storage_crate").credits)
	var why: String = ""
	for guest: bool in [false, false, true]:
		FarmCommands.guest = guest
		why = farm.farm_from_dict(farm.farm_to_dict())
		if why != "" or farm.dug or farm.structures or farm.stone_pieces or farm.stone != stock or farm.credits != credits or farm.phone_log.count(Room.line("phone")) != 1:
			why = "Wrong refund or message. " + why
			break
	FarmCommands.guest = was_guest
	var parked: Transform3D = farm.rover_transforms[farm.ROVER]
	if RiverSave._touches(Site.plan(), Vector2(parked.origin.x, parked.origin.z), 0, parked.basis) or farm.pit_seep or Terrain.dug_problem(farm.dug) != "":
		why += "Trapped rover or bad ground."
	farm.new_pockets.assign([hole])
	if RiverSave.settle(farm) != 1 or Site.on_footprint(farm.new_pockets[0]) or RiverSave.settle(farm) != 0:
		why += " Ore did not move once."
	farm.free()
	return why

func test_bank_waits_and_front_is_free() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var fixed: Dictionary = LayoutSweep.lane_context().fixed
	if not fixed.has(Terrain.cell_at(Site.CENTER)) or fixed.has(Terrain.cell_at(Site.FRONT + Vector2.DOWN * 2)):
		return "Missing rock or blocked approach"
	var rock: SnowBank = Site.build()
	var why: String = preload("res://tests/test_airing_cupboard.gd").new()._cost(rock, 6000, 0)
	if not rock._drawn.material_override is ShaderMaterial:
		why += "Missing walker fade"
	var dug: Dictionary[Vector2i, int] = {}
	for cell: Vector2i in Site.cells():
		for other: Vector2i in Terrain.neighbors(cell):
			if not Site.on_footprint(other):
				dug[other] = 1
	for point: Vector3 in Site._rim(0):
		var xz := Vector2(point.x, point.z)
		if not foot.has_point(Site.CENTER + xz) or rock.position.y + point.y >= Terrain.height(Site.CENTER + xz, dug):
			why += "Skirt above ground"
	SideRooms.set_arrival(WhiteWalk.DOOR)
	if SideRooms.take_arrival().spot != WhiteWalk.spot(GameState) or not SideRooms.take_arrival().is_empty():
		why += "Bad arrival"
	for rover: bool in [true, false]:
		var body: PhysicsBody3D = RigidBody3D.new() if rover else CharacterBody3D.new()
		var shape := CollisionShape3D.new()
		if rover:
			var chassis := BoxShape3D.new()
			chassis.size = Vector3(1.6, 1.0, 2.4)
			shape.shape = chassis
		else:
			shape.shape = Walker.capsule()
		body.add_child(shape)
		body.position = rock.position + Vector3.UP
		tree.root.add_child(body)
		if rover:
			tree.root.add_child(rock)
		await Old.new()._step_physics(8)
		if rock._body.collision_layer != 0:
			why = "Solid over an arrival"
		if body.test_move(body.global_transform, Vector3.BACK * 5):
			why += "Trapped on the way out"
		body.free()
	var old: Dictionary = CoopWalkers.out.duplicate(true)
	CoopWalkers.out[GameState.local_player_id] = [Site.CENTER.x, 0.0, Site.CENTER.y, 0.0, 0.0]
	await Old.new()._step_physics(3)
	if rock._body.collision_layer:
		why += "Layer zero walker trapped"
	CoopWalkers.out.assign(old)
	await Old.new()._step_physics(3)
	if rock._body.collision_layer != 1:
		why = "Still soft"
	var space: PhysicsDirectSpaceState3D = rock.get_world_3d().direct_space_state
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = CylinderShape3D.new()
	ask.shape.radius = 1.0
	ask.shape.height = 1.4
	for i: int in 100:
		var p: Vector2 = Site.FRONT + Vector2.DOWN * i * 0.05
		for at: Vector2 in [p, Site.CENTER + Vector2.from_angle(i * TAU / 100) * Vector2(4.6, 4.4)]:
			ask.transform.origin = ClaimPatch.ground(at) + Vector3.UP
			if space.intersect_shape(ask):
				why = "Blocked at %s" % at
	# What stops a walker is what is drawn, all round, as high as a walker is.
	var faces := TriangleMesh.new()
	faces.create_from_faces(rock._drawn.mesh.get_faces())
	for i: int in 180:
		for tall: float in [0.4, 0.8, 1.2, 1.6]:
			var from := Vector3(cos(i * TAU / 180) * 8, tall, sin(i * TAU / 180) * 8)
			var into := Vector3(-from.x, 0, -from.z)
			var drawn: Dictionary = faces.intersect_ray(from, into.normalized())
			var solid: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(rock.to_global(from), rock.to_global(from + into)))
			if drawn.is_empty() or solid.is_empty():
				why = "A hole in the rock at %d" % (i * 2)
			elif (drawn.position as Vector3).distance_to(rock.to_local(solid.position)) > 0.15:
				why = "Solid misses the rock at %d degrees, %s m up" % [i * 2, tall]
	rock.free()
	return why

## Holes in four kept places of one old save: each says so once, and a second load says nothing.
func test_neighbors_settle_in_one_save() -> String:
	var farm: Node = Farm.new()
	farm.build_registry()
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	var lines: Array[String] = [Room.line("phone"), AiringCupboard.line("phone"), UmbraCamp.SETTLE_PHONE, BurrowCase.line("settle_phone")]
	for at: Vector2 in [Site.CENTER, CupboardCrack.CENTER, UmbraCamp.footprint().get_center(), BurrowEndDoor.footprint().get_center()]:
		farm.dug[Terrain.cell_at(at)] = 1
	var why: String = ""
	for i: int in 2:
		why += farm.farm_from_dict(farm.farm_to_dict())
		for said: String in lines:
			if farm.phone_log.count(said) != 1:
				why += "Load %d: %d times: %s. " % [i, farm.phone_log.count(said), said]
	if farm.dug:
		why += "Holes left."
	farm.free()
	return why


func test_old_pit_eases_only_the_steep_side() -> String:
	var farm: Node = Farm.new()
	farm.build_registry()
	var outside: Vector2i = Terrain.cell_at(Site.CENTER + Vector2(5, 1))
	farm.dug[outside] = 2
	for cell: Vector2i in Terrain.neighbors(outside):
		farm.dug[cell] = 1
	var why: String = Terrain.dug_problem(farm.dug)
	for load_number: int in 2:
		why += farm.farm_from_dict(farm.farm_to_dict())
		if farm.dug.get(outside) != 1 or Terrain.dug_problem(farm.dug) != "":
			why += "Steep pit beside the bank on load %d" % load_number
		for cell: Vector2i in Terrain.neighbors(outside):
			if farm.dug.get(cell, 0) != (0 if Site.on_footprint(cell) else 1):
				why += "Wrong depth at %s" % cell
	farm.free()
	return why
