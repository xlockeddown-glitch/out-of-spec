extends RefCounted

const Old: GDScript = preload("res://tests/test_umbra_site.gd")
const Site: GDScript = preload("res://scripts/world/cupboard_crack.gd")
const Room: GDScript = preload("res://scripts/world/airing_cupboard.gd")
const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
var foot: Rect2 = Site.footprint()

func test_all_landmarks_and_paths() -> String:
	var edge: float = Terrain.HALF_M
	if not Rect2(-edge, -edge, edge * 2, edge * 2).encloses(foot.grow(5)):
		return "Off map"
	for places: Dictionary in [Old.Patch.new()._others(), ClaimPatch.landmark_footprints(), RiverPumpSite.landmark_footprints(),
			SurveyPins.landmark_footprints(), GroundfallCamp.landmark_footprints(), BShiftHatch.landmark_footprints(),
			QuietHouseDoor.landmark_footprints(), QuillShip.landmark_footprints(), BurrowEndDoor.landmark_footprints(), UmbraCamp.landmark_footprints()]:
		for label: String in places:
			if foot.grow(3).intersects(places[label]):
				return "Too near " + label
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
	for x: int in int(foot.size.x * 2 + 1):
		for z: int in int(foot.size.y * 2 + 1):
			var at: Vector2 = foot.position + Vector2(x, z) / 2
			var c: Vector2i = Terrain.cell_at(at)
			if BiomeData.road_gap(at) <= BiomeData.ROAD_HALF_M + 1 or DrawnPaths.on_drawn_path(at) or BiomeMarkers.is_pad_cell(c) or BiomeMarkers.is_blocked_cell(c) or BiomeData.is_plaza_cell(c) or Terrain.is_near_water(c) or WestRiver.is_near(c) or Terrain.in_old_land(c):
				return "Occupied at %s" % at
	return ""

func test_seed_layers_with_and_without_the_site() -> String:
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
		CupboardCrack._foot = Rect2(Vector2.ONE * 1000, Vector2.ONE)
		var before: Array = _layers(world, paths, old)
		CupboardCrack._foot = foot
		var after: Array = _layers(world, paths, old)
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
			if piece.slice(0, 3) != before[i].slice(0, 3) or (piece[3] != before[i][3] and not Site.covers(at, piece[2] + 3)):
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
	paths._enter_world(was)
	paths._forget()
	MapFillNear.reset()
	OrePocket.reset()
	return problem

func _layers(world: int, paths: RefCounted, old: RefCounted) -> Array:
	Site._cells.clear()
	var out: Array = old._laid(world)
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
				for answer: String in [farm.dig_problem(c), Terrain.dig_problem(c, {}, world, {}), farm.place_structure(at, "fence", 0, who),
						farm.preview_structure(at, "fence", 0, who), farm.place_stone(at, StonePieces.WALL, who),
						farm.place_stone(at, StonePieces.CHANNEL, who), farm.place_stone(at, StonePieces.PAD, who)]:
					if answer != Room.line("dig"):
						why = "Seed %d %s at %s: %s" % [world, who, c, answer]
	if farm.stone != 500 or farm.structures or farm.stone_pieces or farm.dug:
		why = "A refusal changed the farm."
	farm.free()
	return why

func test_crowded_save_and_guest() -> String:
	var farm: Node = Farm.new()
	farm.build_registry()
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	var stock: int = farm.stone
	var credits: int = farm.credits
	var cells: Array[Vector2i] = Site.cells().keys()
	var hole: Vector2i = cells.pop_back()
	farm.dug[hole] = 1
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
	FarmCommands.guest = false
	farm.new_pockets.assign([hole])
	if RiverSave.settle(farm) != 1 or Site.on_footprint(farm.new_pockets[0]) or RiverSave.settle(farm) != 0:
		why += " Ore did not move once."
	farm.free()
	return why

func test_rock_waits_and_both_spots_are_free() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var fixed: Dictionary = LayoutSweep.lane_context().fixed
	if not fixed.has(Terrain.cell_at(Site.CENTER)) or fixed.has(Terrain.cell_at(Site.FRONT.lerp(VoteCase.TABLE_AT, 0.25))):
		return "Missing rock or blocked approach"
	var rock: CupboardCrack = Site.build()
	var why: String = ""
	for rover: bool in [true, false]:
		var body: PhysicsBody3D = RigidBody3D.new() if rover else CharacterBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		body.add_child(shape)
		body.position = rock.position + Vector3.UP
		tree.root.add_child(body)
		if rover:
			tree.root.add_child(rock)
		await Old.new()._step_physics(8)
		if rock._body.collision_layer != 0:
			why = "Solid over an arrival"
		body.free()
	await Old.new()._step_physics(3)
	if rock._body.collision_layer != 1:
		why = "Still soft"
	var space: PhysicsDirectSpaceState3D = rock.get_world_3d().direct_space_state
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = CylinderShape3D.new()
	ask.shape.radius = 1.0
	ask.shape.height = 1.4
	for i: int in 100:
		var p: Vector2 = Site.FRONT.lerp(Vector2(GroundfallCamp.YARD.position.x, Site.FRONT.y), i * 0.01)
		for at: Vector2 in [p, Site.BACK, Site.CENTER + Vector2.from_angle(i * TAU / 100) * Vector2(6.7, 5.7)]:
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
			elif absf(from.z) > 1.2 and (drawn.position as Vector3).distance_to(rock.to_local(solid.position)) > 0.15:
				why = "Solid misses the rock at %d degrees, %s m up" % [i * 2, tall]
	rock.free()
	return why

## Holes in three kept places of one old save: each says so once, and a second load says nothing.
func test_neighbors_settle_in_one_save() -> String:
	var farm: Node = Farm.new()
	farm.build_registry()
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	var lines: Array[String] = [Room.line("phone"), UmbraCamp.SETTLE_PHONE, BurrowCase.line("settle_phone")]
	for at: Vector2 in [Site.CENTER, UmbraCamp.footprint().get_center(), BurrowEndDoor.footprint().get_center()]:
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
