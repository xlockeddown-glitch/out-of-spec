extends RefCounted
## The Tollivers' circus tank on the farm (slice 1030): its ground in every seed, old saves, and who
## may go in.

const Old: GDScript = preload("res://tests/test_umbra_site.gd")
const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const First := preload("res://tests/test_barrel_case.gd")
const Lots := preload("res://scripts/world/empty_lots.gd")
const Before: GDScript = preload("res://tests/helpers/before_circus.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const SEEDS: Array[int] = [1, 7, 42, 99, 357, 765, 1234, 2043, 424242]
var foot: Rect2 = CircusFront.footprint()


## Neighbors by their own footprints, roads by their half width, and the steps to the door.
func test_the_ground_is_free() -> String:
	for places: Dictionary in [Old.Patch.new()._others(), ClaimPatch.landmark_footprints(), RiverPumpSite.landmark_footprints(),
			SurveyPins.landmark_footprints(), GroundfallCamp.landmark_footprints(), BShiftHatch.landmark_footprints(),
			QuietHouseDoor.landmark_footprints(), QuillShip.landmark_footprints(), BurrowEndDoor.landmark_footprints(),
			UmbraCamp.landmark_footprints(), CupboardCrack.landmark_footprints(), SnowBank.landmark_footprints(), LandingDressing.landmark_footprints()]:
		for label: String in places:
			if foot.grow(1.0).intersects(places[label]):
				return "Too near " + label
	for id: String in Lots.ROWS:
		if foot.intersects(Lots.ground(id)):
			return "On " + id
	for at: Vector2 in PathNetwork.entrances() + [Shuttle.TERMINAL_AT, Old.WELL_AT]:
		if CircusFront.covers(at, 3.0):
			return "Entrance at %s" % at
	for x: int in 25:
		for z: int in 29:
			var at: Vector2 = foot.position + Vector2(x, z) / Vector2(24, 28) * foot.size
			var c: Vector2i = Terrain.cell_at(at)
			if BiomeData.road_gap(at) <= BiomeData.ROAD_HALF_M or DrawnPaths.on_drawn_path(at) or BiomeMarkers.is_pad_cell(c) or BiomeMarkers.is_blocked_cell(c) or BiomeData.is_plaza_cell(c) or Terrain.is_near_water(c) or WestRiver.is_near(c):
				return "Occupied at %s" % at
	# The wall goes half a meter into the ground, so no edge of the tank floats and none is buried.
	var middle: float = Terrain.height(CircusFront.CENTER, {}, true)
	for at: Vector2 in CircusFront.plan():
		var rise: float = Terrain.height(at, {}, true) - middle
		if absf(rise) > 0.4:
			return "The ground is %.2f m off at %s." % [rise, at]
	return ""


func _forget(paths: RefCounted) -> void:
	Lots._cells.clear()
	paths._forget()
	FrostDressing.reset()
	SurfaceScatter.reset()
	MapFillNear.reset()
	OrePocket.reset()


func _layers(world: int, paths: RefCounted, old: RefCounted) -> Array:
	_forget(paths)
	var out: Array = old._laid(world, [])
	for piece: Array in out:
		piece.resize(4)
	for rock: Vector2i in HillDressing.rocks(world):
		var half: Vector2 = HillDressing.rock_half_m(rock, world)
		out.append(["rock", Vector2(rock), maxf(half.x, half.y), true])
	for plant: HillDressing.Placed in HillDressing.plants(world):
		out.append(["plant", Vector2(plant.at.x, plant.at.z), plant.half_m(), true])
	var fill: Array[Dictionary] = MapFillNear.dealt_layout(world)
	for piece: Dictionary in MapFillNear.rolled_layout(world):
		out.append([piece.kind, piece.at, piece.radius, fill.has(piece)])
	for cell: Vector2i in OrePocket.cells(world):
		out.append(["ore", Vector2(cell) + Vector2.ONE * 0.5, 0.0, true])
	return out


## Other farms look the same as before, except that nothing lies where the tank stands.
func test_no_seed_puts_anything_there_and_nothing_else_moves() -> String:
	var paths: RefCounted = Old.Paths.new()
	var old: RefCounted = Old.new()
	var was: int = GameState.world_seed
	var why: String = ""
	var hidden: int = 0
	for world: int in SEEDS:
		paths._enter_world(world)
		CircusFront._foot = Rect2(Vector2.ONE * 1000, Vector2.ONE)
		var before: Array = _layers(world, paths, old)
		CircusFront._foot = foot
		var after: Array = _layers(world, paths, old)
		var stood: Dictionary = {}
		for piece: Array in after:
			stood[piece] = true
			if piece[3] and CircusFront.covers(piece[1], 0.0):
				why = "Seed %d leaves %s under the tank" % [world, piece]
		for piece: Array in before:
			if stood.has(piece):
				continue
			if not CircusFront.covers(piece[1], piece[2] + 3.0):
				why = "Seed %d moved %s" % [world, piece]
			hidden += 1
		if why != "":
			break
	CircusFront._foot = foot
	paths._enter_world(was)
	_forget(paths)
	return why if why != "" or hidden > 0 else "No seed ever put anything here, so this shows nothing."


func _finds(day: int) -> Array[Array]:
	var out: Array[Array] = []
	var forage: Dictionary = {"find": Forage.layout(GameState.world_seed, day), "early find": Forage.layout(GameState.world_seed, day, true)}
	for name: String in forage:
		var at: Array = []
		for group: Array in forage[name].values():
			for row: Dictionary in group:
				at.append(row.at)
		out.append([name, at])
	out.append(["old shape", OldShapes.sites(GameState.world_seed, day)])
	out.append(["nail", SurveyNails.spots(GameState, day)])
	out.append(["stone", KnockStones.spots(GameState.world_seed, day)])
	return out


## A day's finds are drawn from the ground that is left: as many as before, none of them on the tank,
## and nobody loses a way through to anywhere else.
func test_daily_finds_keep_off_the_tank() -> String:
	var was: int = GameState.world_seed
	GameState.new_farm()
	var bad: PackedStringArray = []
	for world: int in [0, 7, 384]:
		GameState.world_seed = world
		Before.place(Before.AWAY)
		var before: Array[Array] = []
		for day: int in 12:
			before.append_array(_finds(day))
		var open: Dictionary[Vector2i, bool] = SurveyNails.paths(GameState).duplicate()
		Before.place(foot)
		var after: Array[Array] = []
		for day: int in 12:
			after.append_array(_finds(day))
		for i: int in after.size():
			if after[i][1].size() != before[i][1].size() or after[i][1].is_empty():
				bad.append("seed %d %s: %d, not %d" % [world, after[i][0], after[i][1].size(), before[i][1].size()])
			for at: Vector2 in after[i][1]:
				if CircusFront.covers(at, 0.0):
					bad.append("seed %d %s on the tank at %s" % [world, after[i][0], at])
		if not before.any(func(row: Array) -> bool: return row[1].any(func(at: Vector2) -> bool: return CircusFront.covers(at, 0.0))) and world == 7:
			bad.append("seed 7 has nothing under the tank, so this says nothing")
		var left: Dictionary[Vector2i, bool] = SurveyNails.paths(GameState)
		for cell: Vector2i in open:
			if not left.has(cell) and not CircusFront.covers((Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M, 4.0):
				bad.append("seed %d no way to %s" % [world, cell])
	GameState.world_seed = was
	Before.place(foot)
	return ", ".join(bad.slice(0, 8))


func test_an_old_farm_gets_back_what_it_built_there() -> String:
	var farm: Node = Farm.new()
	farm.build_registry()
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	var center: Vector2i = Terrain.cell_at(CircusFront.CENTER)
	var stock: int = farm.stone + int(Structures.cost_of("storage_crate").stone) + StonePieces.cost(StonePieces.WALL)
	var credits: int = farm.credits + int(Structures.cost_of("storage_crate").credits)
	farm.structures[center] = {"kind": "storage_crate", "rot": 0, "day_built": 1, "wear": 0}
	farm.stone_pieces[center + Vector2i(0, 2)] = StonePieces.WALL
	farm.dug[center + Vector2i(2, 0)] = 1
	farm.rover_transforms[farm.ROVER] = Transform3D(Basis.IDENTITY, ClaimPatch.ground(CircusFront.CENTER + Vector2(3, 0)))
	var why: String = ""
	for load_number: int in 2:
		why += farm.farm_from_dict(farm.farm_to_dict())
		if farm.structures or farm.stone_pieces or farm.dug or farm.stone != stock or farm.credits != credits:
			why += "Load %d left something or paid wrong. " % load_number
		for key: String in ["cleared", "moved"]:
			if farm.phone_log.count(CircusTank.line(key)) != 1:
				why += "Load %d: %s told %d times. " % [load_number, key, farm.phone_log.count(CircusTank.line(key))]
	var parked: Transform3D = farm.rover_transforms[farm.ROVER]
	if CircusFront.CENTER.distance_to(Vector2(parked.origin.x, parked.origin.z)) < CircusFront.TANK_R + 1.0:
		why += "The rover is still in the tank."
	if farm.dig_problem(center) != CircusTank.line("keep") or StonePieces.problem(center, StonePieces.PAD, {}, [], {}, 5) != CircusTank.line("keep"):
		why += "Digging or paving is still allowed."
	farm.free()
	return why


## A hole is only filled, and nobody is told that something was given back.
func test_a_filled_hole_is_not_called_a_building() -> String:
	var farm: Node = Farm.new()
	farm.build_registry()
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	var center: Vector2i = Terrain.cell_at(CircusFront.CENTER)
	farm.dug[center] = 1
	var stock: Array = [farm.stone, farm.credits]
	var why: String = farm.farm_from_dict(farm.farm_to_dict())
	if farm.dug or [farm.stone, farm.credits] != stock:
		why += "The hole is still there, or something was paid. "
	for key: String in ["cleared", "moved"]:
		if CircusTank.line(key) in farm.phone_log:
			why += "Told of %s. " % key
	# The field with its crops is far away: planted ground was never possible here.
	if farm.field_problem(Vector3i(center.x, 0, center.y)) == "" or farm.PLOT.has_point(center):
		why += "Crops could grow here."
	farm.free()
	return why


func test_who_may_go_in() -> String:
	return First.new()._with_farm(func(farm: Node, w: Node) -> String:
		var level: int = farm.lab_level()
		if level >= CircusTank.LAB_LEVEL:
			return "This farm starts too far along."
		w.stand(HOST, ClaimPatch.ground(CircusFront.FRONT))
		var shut: Dictionary = farm.circus_enter(HOST)
		if shut.ok or "10" not in shut.line:
			return "Opened early: %s" % shut
		Offers._before_circus(farm)
		farm.side_quests()
		w.stand(HOST, ClaimPatch.ground(CircusFront.FRONT + Vector2(0, WalkArea.REACH_M + 0.3)))
		if farm.circus_enter(HOST).ok:
			return "Opened from too far away."
		w.out.erase(HOST)
		farm.rover_transforms[farm.rover_for(HOST)] = Transform3D(Basis.IDENTITY, ClaimPatch.ground(CircusFront.FRONT))
		if farm.circus_enter(HOST).ok:
			return "Drove in."
		w.stand(HOST, ClaimPatch.ground(CircusFront.FRONT))
		if farm.circus_enter("nobody").ok:
			return "Let a stranger in."
		FarmCommands.guest = true
		var stale: bool = farm.circus_enter(HOST).ok
		FarmCommands.guest = false
		if stale or not farm.circus_enter(HOST).ok:
			return "Wrong side decides, or the door stays shut."
		return "")


func test_the_way_in_is_free_and_the_tank_is_solid() -> String:
	var fixed: Dictionary = LayoutSweep.lane_context().fixed
	if not fixed.has(Terrain.cell_at(CircusFront.CENTER)) or fixed.has(Terrain.cell_at(CircusFront.FRONT + Vector2.DOWN * 3.0)):
		return "The sweep has %s at the tank and %s at the door." % [fixed.get(Terrain.cell_at(CircusFront.CENTER)), fixed.get(Terrain.cell_at(CircusFront.FRONT + Vector2.DOWN * 3.0))]
	var tree := Engine.get_main_loop() as SceneTree
	var front: CircusFront = CircusFront.build()
	tree.root.add_child(front)
	var walker := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = Walker.capsule()
	walker.add_child(shape)
	walker.position = front.position + Vector3.UP
	tree.root.add_child(walker)
	await Old.new()._step_physics(8)
	var why: String = "Solid over somebody inside it." if front._body.collision_layer != 0 else ""
	walker.free()
	await Old.new()._step_physics(8)
	if front._body.collision_layer != 1:
		why += "Never turned solid."
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = CylinderShape3D.new()
	ask.shape.radius = 0.5
	ask.shape.height = 1.4
	for i: int in 40:
		ask.transform.origin = ClaimPatch.ground(CircusFront.FRONT + Vector2(0, i * 0.1)) + Vector3.UP
		if front.get_world_3d().direct_space_state.intersect_shape(ask):
			why = "Blocked %.1f m before the door." % (i * 0.1)
	front.free()
	return why


## A ring to walk in, with everything within reach and nobody under the net.
func test_the_room() -> String:
	var area: WalkArea = WalkArea.get_area(CircusTank.ID)
	var why: String = area.problem()
	for at: Vector2i in CircusTank.CELLS.values() + [CircusTank.IN, CircusTank.OUT]:
		if area.is_solid(at):
			why += "Not on the floor: %s. " % at
		elif area.cell_to_world(at).z - 1.0 < CatchAct.tune().row_z_m + CatchAct.tune().net_z_m - 0.6:
			why += "Under the net: %s. " % at
	return why
