extends RefCounted
## Slice 388: the west river. An older farm built on its route loads and loses nothing,
## the land beside it is the old land, deep water stops a rover, the ford and the bridge
## go over, and what is drawn and stood by it agrees with it.

const OldLand: GDScript = preload("res://tests/helpers/old_land.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")
const SEED: int = 424242
## Every whole meter of the river's land in 1/256 m, hashed as 17 * 31 + height each.
const RIVER_HASH: int = 3897554678
## The drawn water's and the bank's squares, half a meter wide, on the whole course.
const SHEET_SQUARES: int = 4516
const BANK_SQUARES: int = 3434
const SQUARE_M: float = 0.5
## Down the course, a drawn corner by each point of its line: x, z, the water's height, and
## how far down the river it says it is.
const COURSE: Array[Vector4] = [
	Vector4(-50.0, -31.0, -0.07, 0.0), Vector4(-51.0, -24.0, -0.12, 7.079), Vector4(-54.0, -16.5, -0.2671, 15.16),
	Vector4(-56.5, -9.0, -0.32, 23.182), Vector4(-51.5, -1.0, -0.33, 32.677), Vector4(-46.5, 7.5, -0.34, 42.547),
	Vector4(-43.5, 14.0, -0.35, 49.707), Vector4(-44.5, 21.5, -0.3698, 57.351), Vector4(-52.0, 27.0, -0.3898, 66.706),
	Vector4(-60.0, 33.0, -0.4097, 76.697), Vector4(-67.0, 41.0, -0.4303, 87.346), Vector4(-71.0, 49.0, -0.45, 96.351),
	Vector4(-71.5, 58.0, -0.47, 105.41), Vector4(-70.5, 66.0, -0.47, 113.428)]
## Every reed and stone by the river: x, z, its turn and its size. The draws are seeded, so
## one place that is off means that a draw was added, dropped or moved.
const PLANTS_AT: Dictionary[String, Array] = {
	"river_reeds": [
		Vector4(-47.535, -32.867, -1.443, 0.962), Vector4(-48.681, -32.706, 2.336, 0.789), Vector4(-41.185, 17.144, 0.144, 1.043), Vector4(-41.616, 17.673, -2.390, 1.023),
		Vector4(-49.915, -5.314, -2.982, 0.848), Vector4(-73.240, 48.075, 0.332, 1.145), Vector4(-69.954, 40.630, -0.867, 1.002),
		Vector4(-70.577, 42.187, -1.418, 0.936), Vector4(-70.028, 40.161, 2.621, 0.953), Vector4(-63.192, 40.508, -1.430, 0.939), Vector4(-66.687, 36.090, -2.376, 1.082),
		Vector4(-66.840, 36.730, 0.549, 0.896), Vector4(-51.667, 23.702, -2.069, 1.089), Vector4(-51.303, -13.140, -1.534, 0.887), Vector4(-66.312, 56.847, -1.280, 0.812),
		Vector4(-47.139, 1.133, -1.295, 0.947), Vector4(-54.902, -0.726, 0.971, 1.105), Vector4(-68.996, 38.944, 2.428, 1.124), Vector4(-69.407, 40.395, -1.879, 0.862),
		Vector4(-76.046, 54.213, 0.570, 1.048), Vector4(-74.320, 49.309, -0.788, 1.010), Vector4(-73.814, 48.076, -1.623, 1.028), Vector4(-74.298, 50.560, 0.546, 1.025),
		Vector4(-57.784, -17.230, 0.215, 0.977), Vector4(-51.677, 30.291, -0.953, 1.141), Vector4(-57.044, -1.471, 0.639, 0.835), Vector4(-57.582, 34.278, 2.582, 1.071),
		Vector4(-55.950, -19.774, 2.993, 0.758), Vector4(-60.561, 36.137, -1.469, 0.881), Vector4(-54.784, 31.567, 0.458, 0.938), Vector4(-41.653, 17.586, 1.349, 0.988),
		Vector4(-52.279, -29.086, 1.954, 1.017), Vector4(-53.505, 30.712, 0.216, 0.897), Vector4(-51.849, 29.582, 0.021, 0.977), Vector4(-59.320, 29.460, 0.497, 0.751),
		Vector4(-48.183, -0.557, 0.612, 0.985), Vector4(-48.210, -0.557, -2.794, 1.138), Vector4(-47.532, 0.680, 1.042, 0.810), Vector4(-55.461, 26.803, 0.428, 0.917),
		Vector4(-68.492, 49.360, 0.610, 0.966), Vector4(-73.445, 46.610, -2.216, 0.859), Vector4(-52.997, -28.060, 2.017, 0.850), Vector4(-76.105, 55.294, 1.081, 1.012),
		Vector4(-46.717, 25.921, -0.554, 1.104), Vector4(-47.676, -26.937, -2.335, 0.809), Vector4(-58.168, 29.135, -0.490, 1.104), Vector4(-49.783, -19.534, -1.862, 0.758),
		Vector4(-55.846, -18.757, -1.203, 0.790), Vector4(-72.104, 43.489, -0.119, 0.795), Vector4(-71.325, 42.583, -2.447, 0.971)],
	"river_sedge": [
		Vector4(-49.814, -34.578, -2.426, 0.841), Vector4(-49.253, -34.686, 1.813, 1.075), Vector4(-47.667, -34.216, 2.818, 0.767), Vector4(-74.858, 48.443, 2.354, 0.997),
		Vector4(-53.393, -27.582, 0.662, 0.991), Vector4(-50.735, -14.129, 1.370, 0.982), Vector4(-65.378, 58.985, 2.978, 1.066), Vector4(-47.538, -1.183, -0.919, 0.973),
		Vector4(-76.794, 55.434, -0.270, 0.858), Vector4(-77.130, 56.047, -2.751, 0.862), Vector4(-75.470, 49.053, -0.995, 1.013), Vector4(-59.818, -17.249, -2.237, 0.953),
		Vector4(-50.336, -14.197, -3.090, 0.985), Vector4(-44.730, 25.494, 2.764, 0.827), Vector4(-40.299, 14.299, -1.685, 0.916), Vector4(-53.405, -29.006, 1.028, 0.855),
		Vector4(-57.929, -0.571, 1.950, 0.943), Vector4(-60.777, 30.338, -0.102, 0.800), Vector4(-57.798, -18.746, 1.685, 1.037), Vector4(-55.193, -22.484, -2.170, 0.910),
		Vector4(-72.005, 42.576, 2.386, 0.912)],
	"river_pebbles": [
		Vector4(-74.119, 47.849, 0.873, 0.826), Vector4(-53.410, -29.422, -2.376, 0.942), Vector4(-49.493, 22.934, -2.376, 1.070), Vector4(-52.180, 23.639, -1.582, 0.937),
		Vector4(-66.231, 56.521, 2.578, 0.925), Vector4(-66.024, 59.340, 0.831, 1.084), Vector4(-58.883, -16.781, -1.044, 0.877), Vector4(-52.880, -25.181, -3.110, 0.921),
		Vector4(-62.018, 38.322, -0.766, 0.766), Vector4(-47.044, -32.589, 1.451, 0.946), Vector4(-40.884, 14.866, -2.798, 0.934), Vector4(-52.308, 31.256, -1.354, 1.093),
		Vector4(-53.134, -27.283, -0.935, 0.818), Vector4(-53.623, -29.122, 2.484, 1.149), Vector4(-56.597, -19.465, -1.354, 0.918)],
}
## The bridge of sticks: the middle of its deck, 0.5 m over the highest ground under it.
const DECK_AT := Vector3(81.0, 2.0859, -49.0)
const DECK_UNDER := Rect2i(79, -65, 4, 32)

var _none: Dictionary[Vector2i, int] = {}


func _make() -> Node:
	var gs: Node = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	gs.local_player_id = "player_1"
	return gs


func _middle(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M


## A point on the river's middle line, `index` stretches down from the spring.
func _line_at(index: int) -> Vector2:
	return Vector2(WestRiver.LINE[index].x, WestRiver.LINE[index].y)


## Points across the river at a road, `step_m` apart, `half_m` each way from the middle.
func _across(middle: Vector2, way: Vector2, half_m: float, step_m: float = 0.25) -> PackedVector2Array:
	var out := PackedVector2Array()
	for step: int in range(-roundi(half_m / step_m), roundi(half_m / step_m) + 1):
		out.append(middle + way * (step * step_m))
	return out


## What stops a rover along a way over the river, or "".
func _way_problem(points: PackedVector2Array, called: String) -> String:
	var steepest: float = 0.25 * tan(deg_to_rad(30.0))
	var last: float = Terrain.height(points[0], _none)
	for at: Vector2 in points:
		var ground_m: float = Terrain.height(at, _none)
		if Terrain.is_deep(at) or WestRiver.gap_m(at) < Terrain.ROVER_HALF_WIDTH_M + 0.1:
			return "Deep water stops a rover on the %s at %s." % [called, at]
		if absf(ground_m - last) > steepest:
			return "The %s is too steep at %s." % [called, at]
		last = ground_m
	return ""


func test_the_land_beyond_the_river_is_the_old_land() -> String:
	var cut: Dictionary[Vector2i, float] = {}
	var hashed: int = 17
	for z: int in range(WestRiver.AREA.position.y - 2, WestRiver.AREA.end.y + 3):
		for x: int in range(WestRiver.AREA.position.x - 2, WestRiver.AREA.end.x + 3):
			var height_m: float = Terrain.natural(Vector2i(x, z))
			hashed = (hashed * 31 + roundi(height_m * 256.0)) & 0xffffffff
			if WestRiver.shore_m(Vector2(x, z)) >= WestRiver.REACH_M:
				cut[Vector2i(x, z)] = height_m
	var changed: String = OldLand.check(func() -> String:
		for at: Vector2i in cut:
			# The road's hump runs a little past the water's reach.
			if cut[at] != Terrain.natural(at) and Vector2(at).distance_to(WestRiver.bridge_at()) > WestRiver.BRIDGE_HUMP_LONG_M + WestRiver.BRIDGE_CUT_M:
				return "The land at %s changed, away from the river." % at
		return "")
	if changed != "":
		return changed
	return "" if hashed == RIVER_HASH else "The river's land is not the same on every PC: its hash is %d." % hashed


func test_the_banks_can_be_driven_but_for_the_bridge_walls() -> String:
	var steepest: float = tan(deg_to_rad(40.0))
	for z: int in range(WestRiver.AREA.position.y, WestRiver.AREA.end.y):
		for x: int in range(WestRiver.AREA.position.x, WestRiver.AREA.end.x):
			var at := Vector2(x + 0.5, z + 0.5)
			if WestRiver.shore_m(at) > WestRiver.REACH_M or WestRiver.on_bridge(at, 1.5):
				continue
			var a: float = Terrain.natural(Vector2i(x, z))
			var rise := Vector2(Terrain.natural(Vector2i(x + 1, z)) - a, Terrain.natural(Vector2i(x, z + 1)) - a)
			if rise.length() > steepest:
				return "The bank at (%d, %d) is steeper than 40 degrees." % [x, z]
	return ""


func test_the_ford_and_the_bridge_go_over_and_the_rest_does_not() -> String:
	var over: String = _way_problem(_across(_line_at(3), Vector2.RIGHT, 13.0), "ford")
	if over != "":
		return over
	var wet: int = 0
	for at: Vector2 in _across(_line_at(3), Vector2.RIGHT, 13.0):
		wet += int(Terrain.water_depth_m(at) > 0.0)
	if wet < 30:
		return "The ford has water for only %d steps." % wet
	var road: PackedVector2Array = WestRiver.bridge_road()
	var way: Vector2 = (road[1] - road[0]).normalized()
	for beside: float in [-3.0, 0.0, 3.0]:
		over = _way_problem(_across(WestRiver.bridge_at() + way.orthogonal() * beside, way, 14.0), "bridge")
		if over != "":
			return over
	for at: Vector2 in _across(WestRiver.bridge_at(), way, 14.0):
		if Terrain.water_depth_m(at) > 0.0:
			return "The bridge is wet at %s." % at
	for index: int in [0, 1, 4, 6, 8, 10, 12, 13]:
		if not Terrain.is_deep(_line_at(index)):
			return "The river must be deep at %s." % _line_at(index)
	return ""


func test_deep_water_and_the_walls_have_bodies() -> String:
	var river := WestRiver.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(river)
	var problems: Array[String] = []
	var area_m2: float = 0.0
	var walls: Array[Vector2] = []
	for body: Node in river.get_children():
		if not body is StaticBody3D:
			continue
		if (body as StaticBody3D).collision_layer != Ford.LAYER_WORLD:
			problems.append("A block is on layer %d." % (body as StaticBody3D).collision_layer)
		var at: Vector3 = (body as StaticBody3D).position
		if String(body.name).begins_with("BridgeWall"):
			walls.append(Vector2(at.x, at.z))
			for hull: Node in body.get_children():
				if hull is CollisionShape3D:
					var box := (hull as CollisionShape3D).shape as BoxShape3D
					var top := (body as StaticBody3D).transform * ((hull as CollisionShape3D).position + Vector3.UP * box.size.y * 0.5)
					var road_y: float = Terrain.height(WestRiver.bridge_at() + Vector2(top.x, top.z) - walls[-1], _none)
					if top.y < road_y + 0.5 or top.y > road_y + 1.6:
						problems.append("A wall's top is %.2f m over the road." % (top.y - road_y))
			continue
		var size: Vector3 = ((body.get_child(0) as CollisionShape3D).shape as BoxShape3D).size
		area_m2 += size.x * size.z
	var listed: float = 0.0
	for box: Rect2 in WestRiver.blocks():
		listed += box.get_area()
	if absf(area_m2 - listed) > 0.01 or listed < 200.0:
		problems.append("%s m2 of blocks, %s listed." % [area_m2, listed])
	var expected: PackedVector2Array = WestRiver.bridge_walls()
	if walls.size() != 2 or not walls[0].is_equal_approx(expected[0]) or not walls[1].is_equal_approx(expected[1]):
		problems.append("The walls stand at %s, not %s." % [walls, expected])
	# Every way off the bridge's side into the water meets a wall.
	var road: PackedVector2Array = WestRiver.bridge_road()
	var way: Vector2 = (road[1] - road[0]).normalized()
	for at: Vector2 in _across(WestRiver.bridge_at(), way, WestRiver.BRIDGE_WALL_LONG_M * 0.5 + 1.0):
		for side: float in [-1.0, 1.0]:
			var from: Vector2 = at + way.orthogonal() * side * WestRiver.BRIDGE_UNCUT_M
			var off: Vector2 = at + way.orthogonal() * side * WestRiver.BRIDGE_CUT_M
			if Terrain.height(from, _none) - Terrain.height(off, _none) > 0.75 and not WestRiver.on_bridge(at):
				problems.append("The bridge's side is open at %s." % at)
	river.free()
	return "" if problems.is_empty() else "\n".join(problems.slice(0, 5))


func test_every_deep_place_is_blocked() -> String:
	var blocks: Array[Rect2] = WestRiver.blocks()
	for z: int in range(WestRiver.AREA.position.y * 2, WestRiver.AREA.end.y * 2):
		for x: int in range(WestRiver.AREA.position.x * 2, WestRiver.AREA.end.x * 2):
			var at: Vector2 = Vector2(x, z) * 0.5 + Vector2.ONE * 0.25
			if WestRiver.shore_m(at) < 0.0 and Terrain.is_deep(at) and not blocks.any(func(box: Rect2) -> bool: return box.has_point(at)):
				return "Deep water at %s doesn't stop a rover." % at
	return ""


func test_a_rover_in_the_river_is_put_on_the_bank() -> String:
	for mark: Vector3 in WestRiver.line_points():
		var at := Vector2(mark.x, mark.y)
		var out: Vector2 = Terrain.clear_of_deep(at)
		if Terrain.is_deep(at) and out == at:
			return "A rover at %s stays in the deep." % at
		if out.distance_to(at) > 12.0 or WestRiver.gap_m(out) < Terrain.ROVER_HALF_WIDTH_M - 0.05:
			return "A rover at %s goes to %s." % [at, out]
	return ""


func test_no_digging_in_or_beside_the_river() -> String:
	for mark: Vector3 in WestRiver.line_points():
		var at := Vector2(mark.x, mark.y)
		if Terrain.dig_problem(Terrain.cell_at(at), _none, SEED, {}) == "":
			return "Digging the river at %s must be refused." % at
	var far: Vector2i = Terrain.cell_at(Vector2(-76.0, 6.0))
	return "" if WestRiver.cap(far) == Terrain.MAX_DIG_STEPS else "Digging far from the river is held to %d steps." % WestRiver.cap(far)


## The old farm: pits, a fence, a wall, a pocket and two rovers where the river is now.
func test_an_old_farm_on_the_route_loads_and_loses_nothing() -> String:
	var gs: Node = _make()
	var saved_clock: float = GameClock.elapsed_days
	var pits: Array[Vector2i] = [Terrain.cell_at(_line_at(5)), Terrain.cell_at(_line_at(9)), Terrain.cell_at(_line_at(13))]
	for cell: Vector2i in pits:
		for neighbor: Vector2i in Terrain.neighbors(cell):
			gs.dug[neighbor] = 1
		gs.dug[cell] = 2
	var fence: Vector2i = Terrain.cell_at(_line_at(10))
	var wall: Vector2i = Terrain.cell_at(_line_at(11))
	var kept_wall: Vector2i = Terrain.cell_at(Vector2(-62.0, 8.0))
	gs.structures[fence] = {"kind": "fence", "rot": 0, "level": 1, "wear": 0}
	gs.stone_pieces[wall] = StonePieces.WALL
	gs.stone_pieces[kept_wall] = StonePieces.WALL
	var pocket: Vector2i = Terrain.cell_at(_line_at(12))
	gs.found_pockets[Vector2i(3, 28)] = true
	gs.new_pockets.append(pocket)
	gs.stone = 3
	gs.credits = 100
	var in_deep: Vector2 = _line_at(6)
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, Vector3(in_deep.x, 0.6, in_deep.y))
	# An upgraded fence is another kind, which is paid back for all that kind costs.
	gs.structures[Terrain.cell_at(_line_at(8))] = {"kind": "long_fence", "rot": 0, "wear": 0, "upgraded": true}
	var data: Dictionary = gs.farm_to_dict().duplicate(true)
	var problem: String = _old_farm_problem(data, pits, fence, wall, kept_wall, pocket, in_deep)
	GameClock.elapsed_days = saved_clock
	gs.free()
	return problem


func _old_farm_problem(data: Dictionary, pits: Array[Vector2i], fence: Vector2i, wall: Vector2i, kept_wall: Vector2i, pocket: Vector2i, in_deep: Vector2) -> String:
	var probe: Node = _make()
	var refused: String = str(probe.farm_dict_problem(data))
	probe.free()
	if refused != "":
		return "The old farm must still load: %s" % refused
	var gs: Node = _make()
	gs.farm_from_dict(data)
	var problems: Array[String] = []
	for cell: Vector2i in pits:
		if gs.dug.get(cell, 0) != 2:
			problems.append("The save forgot the pit at %s." % cell)
		var corner: Vector2i = cell * Terrain.CELL_M + Vector2i.ONE
		if Terrain.point_height(corner, gs.dug) != Terrain.natural(corner):
			problems.append("The pit at %s lowers the river's bed." % cell)
	var stone_back: int = int(Structures.cost_of("fence").get("stone", 0)) + int(Structures.cost_of("long_fence").get("stone", 0)) + StonePieces.cost(StonePieces.WALL)
	var credits_back: int = int(Structures.cost_of("fence").get("credits", 0)) + int(Structures.cost_of("long_fence").get("credits", 0))
	if gs.structures.has(fence) or gs.stone_pieces.has(wall):
		problems.append("What stood in the river must be taken up.")
	if not gs.stone_pieces.has(kept_wall):
		problems.append("A wall away from the river must stay.")
	if gs.stone != 3 + stone_back or gs.credits != 100 + credits_back:
		problems.append("Got back %d stone and %d credits, not %d and %d." % [gs.stone - 3, gs.credits - 100, stone_back, credits_back])
	if gs.new_pockets.size() != 1 or gs.new_pockets[0] == pocket or WestRiver.is_near(gs.new_pockets[0]):
		problems.append("The pocket in the river must grow elsewhere: %s." % [gs.new_pockets])
	var rover_at: Vector3 = gs.rover_transforms[gs.ROVER].origin
	var clear := Vector2(rover_at.x, rover_at.z)
	if WestRiver.gap_m(clear) < Terrain.ROVER_HALF_WIDTH_M or clear.distance_to(in_deep) > 12.0:
		problems.append("The rover in the river is at %s." % clear)
	# Settled once, a farm stays as it is.
	var before: String = JSON.stringify(gs.farm_to_dict())
	if RiverSave.settle(gs) != 0 or JSON.stringify(gs.farm_to_dict()) != before:
		problems.append("Settling a settled farm changed it.")
	# Nor does saving it and loading it again.
	var settled: Dictionary = gs.farm_to_dict().duplicate(true)
	var again: Node = _make()
	again.farm_from_dict(settled)
	if again.structures != gs.structures or again.stone_pieces != gs.stone_pieces or again.stone != gs.stone or again.credits != gs.credits or again.new_pockets != gs.new_pockets or again.rover_transforms != gs.rover_transforms or again.dug != gs.dug:
		problems.append("The settled farm changed when it was loaded again.")
	# A guest is sent the settled farm: it settles nothing, and stands on the same land.
	var held: bool = FarmCommands.guest
	FarmCommands.guest = true
	if RiverSave.settle(again) != 0:
		problems.append("A guest must leave settling to the host.")
	FarmCommands.guest = held
	again.free()
	gs.free()
	return "" if problems.is_empty() else "\n".join(problems)


func test_pockets_out_of_the_river_stay_where_they_were() -> String:
	var seeds: Array[int] = [SEED, 7, 99, 2026, 31337]
	var old: Dictionary = {}
	OldLand.check(func() -> String:
		for world_seed: int in seeds:
			old[world_seed] = OrePocket.cells(world_seed).duplicate()
		return "")
	var moved: int = 0
	for world_seed: int in seeds:
		var now: Array[Vector2i] = OrePocket.cells(world_seed)
		if now.size() != (old[world_seed] as Array).size():
			return "Seed %d has %d pockets, not %d." % [world_seed, now.size(), (old[world_seed] as Array).size()]
		for cell: Vector2i in old[world_seed]:
			if not now.has(cell):
				moved += 1
				if WestRiver.shore_m(_middle(cell)) > WestRiver.REACH_M + 4.0:
					return "The pocket at %s moved, away from the river." % cell
		for cell: Vector2i in now:
			if WestRiver.is_near(cell):
				return "A pocket at %s is in the river." % cell
	return ""


## The walking figures' rounds, and their ways round long walls that end by the river
## (NpcDetours): the first two walls bring them nearest to it.
func test_no_figure_walks_through_the_river() -> String:
	var none: Array[Rect2] = []
	var walls: Array[Array] = [
		[],
		[Rect2(-38.0, 10.0, 128.0, 2.0)],
		[Rect2(-36.0, 14.0, 126.0, 2.0), Rect2(-36.0, 14.0, 2.0, 30.0)],
		[Rect2(-36.0, 16.0, 90.0, 2.0)],
		[Rect2(-60.0, -4.0, 90.0, 2.0)],
	]
	var walked: int = 0
	var by_river: int = 0
	for id: String in NpcRounds.ids():
		var points: Array[Dictionary] = NpcRounds.route_points(id)
		for wall: Array in walls:
			var built: Array[Rect2] = []
			built.assign(wall)
			var legs: Dictionary = NpcDetours.compute(points, built, none).get("legs", {})
			for i: int in points.size():
				var to: Dictionary = points[(i + 1) % points.size()]
				if points[i]["zone"] != NpcRounds.FARM or to["zone"] != NpcRounds.FARM:
					continue
				var line: PackedVector2Array = legs.get(i, PackedVector2Array([points[i]["at"], to["at"]]))
				var length: float = NpcDetours.length_of(line)
				for step: int in ceili(length / 0.25) + 1:
					var at: Vector2 = NpcDetours.along(line, minf(step * 0.25, length))["at"]
					var shore: float = WestRiver.shore_m(at)
					walked += 1
					by_river += 1 if shore < 8.0 else 0
					if shore < 1.0:
						return "%s walks %.1f m from the river's shore at %s round %s" % [id, shore, at, wall]
	if walked == 0 or by_river == 0:
		return "The walls must send a figure by the river (%d places, %d by it)" % [walked, by_river]
	return ""


## Asking far outside the river's land gives no river, and a broken-off test puts it back.
func test_far_off_and_after_a_broken_test() -> String:
	for far: Vector2 in [Vector2.ZERO, Vector2(-120.0, -120.0), Vector2(119.9, 119.9)]:
		if WestRiver.level_m(far) != -INF or WestRiver.along_m(far) != 0.0 or WestRiver.gap_m(far) != INF:
			return "There must be no river at %s" % far
	var said: String = OldLand.check(func() -> Variant: return null)
	if said == "" or not Terrain.river_cut:
		return "A test that breaks off must fail, and the river be put back"
	return ""


## Big props and the map's fill read the list for driving, small ones the full one.
func test_both_keep_clear_lists_hold_the_whole_river() -> String:
	var cells: int = 0
	for driving: bool in [false, true]:
		var clear: Dictionary[Vector2i, bool] = SurfaceScatter.shared_keep_clear(1, driving)
		for z: int in range(-60, 60):
			for x: int in range(-60, 60):
				var cell := Vector2i(x, z)
				if WestRiver.is_near(cell):
					cells += 1
					if not clear.has(cell):
						return "%s by the river isn't kept clear (driving %s)." % [cell, driving]
	return "" if cells > 1000 else "Only %d cells are by the river." % cells


func test_nothing_grows_or_lies_in_the_river() -> String:
	for placed: HillDressing.Placed in HillDressing.plants(SEED):
		if WestRiver.shore_m(Vector2(placed.at.x, placed.at.z)) < WestRiver.PLANTS_M:
			return "The plant at %s is in the river." % placed.at
	for rock: Vector2i in HillDressing.rocks(SEED):
		if WestRiver.shore_m(Vector2(rock)) < 0.0:
			return "The rock at %s is in the river." % rock
	return ""


func test_reeds_and_stones_keep_off_the_ways_over() -> String:
	var places: Dictionary[String, Array] = RiverLook.plant_places()
	var road: PackedVector2Array = WestRiver.bridge_road()
	var count: int = 0
	for model: String in places:
		if RiverLook.mesh_of(model) == null or places[model].size() < 10:
			return "%s stands %d times, or has no model." % [model, places[model].size()]
		for place: Transform3D in places[model]:
			var at := Vector2(place.origin.x, place.origin.z)
			count += 1
			if WestRiver.on_bridge(at) or absf(WestRiver.shore_m(at)) > 1.5 or absf(place.origin.y - Terrain.height(at, _none)) > 0.01:
				return "%s at %s is out of place." % [model, at]
			if at.distance_to(_line_at(3)) < 3.0:
				return "%s stands on the ford at %s." % [model, at]
	var again: Dictionary[String, Array] = RiverLook.plant_places()
	if again != places or road.size() != 2:
		return "The reeds are not the same on every PC."
	return "" if count > 80 else "Only %d plants and stones by the river." % count


## The river as the farm builds it.
func _river() -> WestRiver:
	var river := WestRiver.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(river)
	return river


## What the tiles named `called` draw. "corners" is Vector2 -> [height, color, uv, uv2], "squares"
## is a half-meter square -> how many triangles fill it, "problem" what is wrong with the net.
func _net(river: WestRiver, called: String) -> Dictionary:
	var corners: Dictionary[Vector2, Array] = {}
	var filled: Dictionary[Vector2i, Array] = {}
	var problem: String = ""
	var shared: Dictionary[float, int] = {}
	for part: MeshInstance3D in river.find_children(called + "*", "MeshInstance3D", false, false):
		if part.transform != Transform3D.IDENTITY or not part.visible or part.mesh.get_surface_count() != 1:
			problem = "%s isn't shown where it was made." % part.name
		var arrays: Array = part.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var uvs: Variant = arrays[Mesh.ARRAY_TEX_UV]
		var uv2s: Variant = arrays[Mesh.ARRAY_TEX_UV2]
		for i: int in points.size():
			var at := Vector2(points[i].x, points[i].z)
			var here: Array = [points[i].y, colors[i], uvs[i] if uvs != null else Vector2.ZERO, uv2s[i] if uv2s != null else Vector2.ZERO]
			if corners.has(at):
				shared[at.y] = shared.get(at.y, 0) + 1
				if corners[at] != here:
					problem = "Two tiles of %s differ at %s." % [called, at]
			corners[at] = here
		var turns: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i: int in range(0, turns.size(), 3):
			var sides: Array[Vector2] = []
			var middle := Vector2.ZERO
			for k: int in 3:
				sides.append(Vector2(points[turns[i + k]].x, points[turns[i + k]].z))
				middle += sides[k] / 3.0
			if absf((sides[1] - sides[0]).cross(sides[2] - sides[0]) - SQUARE_M * SQUARE_M) > 0.0001:
				problem = "A triangle of %s at %s isn't half a square, or faces down." % [called, middle]
			var square := Vector2i((middle / SQUARE_M).floor())
			if not filled.has(square):
				filled[square] = []
			filled[square].append(sides)
	var squares: Dictionary[Vector2i, int] = {}
	for square: Vector2i in filled:
		squares[square] = filled[square].size()
		var met: Dictionary[Vector2, bool] = {}
		for sides: Array in filled[square]:
			for side: Vector2 in sides:
				met[side] = true
		if squares[square] != 2 or met.size() != 4:
			problem = "The square of %s at %s is only half drawn, or drawn twice." % [called, Vector2(square) * SQUARE_M]
	if shared.size() != 5:
		problem = "%s must join at 5 seams, not at %s." % [called, shared.keys()]
	return {"corners": corners, "squares": squares, "problem": problem}


## The first of `problems`, with the river taken down.
func _done(river: WestRiver, problems: Array[String]) -> String:
	river.free()
	return "" if problems.is_empty() else "\n".join(problems.slice(0, 5))


func test_the_drawn_water_covers_the_whole_course() -> String:
	var river: WestRiver = _river()
	var problems: Array[String] = []
	var names: Array[String] = []
	var drawn: int = 0
	for part: Node in river.get_children():
		if part is VoxelWater:
			problems.append("%s is water in steps." % part.name)
		if part is MeshInstance3D and part.get_class() == "MeshInstance3D":
			drawn += (part as MeshInstance3D).mesh.get_faces().size()
			names.append(String(part.name).rstrip("0123456789"))
			var look: Material = (part as MeshInstance3D).mesh.surface_get_material(0)
			if names[-1] == "SoftWater" and (not look is ShaderMaterial or (look as ShaderMaterial).shader.resource_path != "res://scripts/world/river_soft.gdshader"):
				problems.append("%s isn't painted as water." % part.name)
	if names.count("SoftWater") != 6 or names.count("Bank") != 6 or names.count("LakeStones") != 1:
		problems.append("The river draws %s." % [names])
	if drawn < 10000:
		problems.append("The river is not drawn: %d." % drawn)
	var net: Dictionary = _net(river, "SoftWater")
	if net.problem != "":
		problems.append(net.problem)
	if net.squares.size() != SHEET_SQUARES:
		problems.append("%d squares of water, not %d." % [net.squares.size(), SHEET_SQUARES])
	# Four places in every square of the river's land: where it is wet, water is drawn, and
	# past its shore's margin none is.
	var wet: int = 0
	for z: int in range(WestRiver.AREA.position.y * 4, WestRiver.AREA.end.y * 4):
		for x: int in range(WestRiver.AREA.position.x * 4, WestRiver.AREA.end.x * 4):
			var at: Vector2 = Vector2(x, z) * 0.25 + Vector2.ONE * 0.125
			var here: bool = net.squares.has(Vector2i((at / SQUARE_M).floor()))
			var is_wet: bool = Terrain.water_depth_m(at) > 0.0 or WestRiver.shore_m(at) < 0.0
			wet += int(is_wet)
			if is_wet and not here:
				problems.append("The water has a gap at %s." % at)
			elif here and WestRiver.shore_m(at) > 1.31:
				problems.append("Water is drawn off the river at %s." % at)
	if wet < 14000:
		problems.append("Only %d wet places were looked at." % wet)
	return _done(river, problems)


func test_the_water_reads_as_deep_as_it_is() -> String:
	var river: WestRiver = _river()
	var problems: Array[String] = []
	var corners: Dictionary = _net(river, "SoftWater").corners
	var waded: int = 0
	var deep: int = 0
	for at: Vector2 in corners:
		var height_m: float = corners[at][0]
		var color: Color = corners[at][1]
		var uv: Vector2 = corners[at][2]
		var uv2: Vector2 = corners[at][3]
		var depth: float = Terrain.water_depth_m(at)
		if depth > 0.0 and absf(height_m - Terrain.height(at, _none) - depth - 0.03) > 0.001:
			problems.append("The water at %s is %.2f m over a bed that is %.2f m down." % [at, height_m - Terrain.height(at, _none), depth])
		if Terrain.is_deep(at):
			deep += 1
			if uv2.y > 0.06:
				problems.append("The deep water at %s looks shallow (%.2f)." % [at, uv2.y])
		elif depth > 0.0 and depth <= 0.48:
			waded += 1
			if uv2.y < 0.999:
				problems.append("A rover can wade at %s, but it looks deep (%.2f)." % [at, uv2.y])
		if absf(uv.x + WestRiver.shore_m(at)) > 0.001 or absf(uv.y - WestRiver.along_m(at)) > 0.01:
			problems.append("The water at %s says it is at %s." % [at, uv])
		var flow: float = 1.0 if at.y <= 50.0 else (0.0 if at.y >= 58.0 else (58.0 - at.y) / 8.0)
		if absf(uv2.x - flow) > 0.001:
			problems.append("The current at %s is %.2f, not %.2f." % [at, uv2.x, flow])
		# Pale by the shore, dark in the middle.
		var shore: float = WestRiver.shore_m(at)
		if (shore > -0.2 and not color.is_equal_approx(_painted("#5FA3A3"))) or (shore < -2.2 and not color.is_equal_approx(_painted("#2F7482"))):
			problems.append("The water at %s has the wrong color: %s." % [at, color])
	if waded < 400 or deep < 1000:
		problems.append("Only %d shallow and %d deep corners." % [waded, deep])
	for mark: Vector4 in COURSE:
		var here: Array = corners.get(Vector2(mark.x, mark.y), [INF, Color.BLACK, Vector2.INF, Vector2.INF])
		if absf(here[0] - mark.z) > 0.001 or absf(here[2].y - mark.w) > 0.01:
			problems.append("The water at (%s, %s) is %s high, %s m down the river." % [mark.x, mark.y, here[0], here[2].y])
	# All across the ford the bed shows, over a rover's width.
	for x: int in range(-24, 25):
		for z: int in range(-2, 3):
			var at := Vector2(-56.5 + x * SQUARE_M, -9.0 + z * SQUARE_M)
			if WestRiver.shore_m(at) < 0.0 and corners.get(at, [0.0, Color.BLACK, Vector2.ZERO, Vector2.ZERO])[3].y < 0.999:
				problems.append("The ford looks deep at %s." % at)
	return _done(river, problems)


## A color as a mesh keeps it: linear, in steps of 1/255.
func _painted(html: String) -> Color:
	var linear: Color = Color(html).srgb_to_linear()
	return Color(floorf(linear.r * 255.0) / 255.0, floorf(linear.g * 255.0) / 255.0, floorf(linear.b * 255.0) / 255.0)


func test_the_sand_bank_hides_the_waters_edge() -> String:
	var river: WestRiver = _river()
	var problems: Array[String] = []
	var water: Dictionary = _net(river, "SoftWater")
	var bank: Dictionary = _net(river, "Bank")
	if bank.problem != "":
		problems.append(bank.problem)
	if bank.squares.size() != BANK_SQUARES:
		problems.append("%d squares of bank, not %d." % [bank.squares.size(), BANK_SQUARES])
	for z: int in range(WestRiver.AREA.position.y * 4, WestRiver.AREA.end.y * 4):
		for x: int in range(WestRiver.AREA.position.x * 4, WestRiver.AREA.end.x * 4):
			var at: Vector2 = Vector2(x, z) * 0.25 + Vector2.ONE * 0.125
			var shore: float = WestRiver.shore_m(at)
			if shore > -1.0 and shore < 1.6 and not bank.squares.has(Vector2i((at / SQUARE_M).floor())):
				problems.append("The bank has a gap at %s." % at)
	var edge: int = 0
	for at: Vector2 in bank.corners:
		var shore: float = WestRiver.shore_m(at)
		var height_m: float = bank.corners[at][0]
		var solid: float = (bank.corners[at][1] as Color).a
		if height_m < Terrain.height(at, _none) + 0.05:
			problems.append("The bank at %s is in the ground." % at)
		if WestRiver.on_bridge(at) and solid > 0.01:
			problems.append("The bank lies on the bridge's road at %s." % at)
		elif not WestRiver.on_bridge(at, 0.8) and shore > -0.6 and shore < 0.8 and solid < 0.99:
			problems.append("The bank at %s is thin (%.2f)." % [at, solid])
		# The water runs on under the sand, and comes to its square edge there.
		if shore > 0.6 and water.corners.has(at) and not WestRiver.on_bridge(at, 0.8):
			edge += 1
			if height_m <= water.corners[at][0]:
				problems.append("The water's edge shows over the bank at %s." % at)
	if edge < 100:
		problems.append("Only %d corners of the water's edge." % edge)
	return _done(river, problems)


func test_the_bridges_road_is_over_the_drawn_water() -> String:
	var river: WestRiver = _river()
	var problems: Array[String] = []
	var corners: Dictionary = _net(river, "SoftWater").corners
	var under: int = 0
	for at: Vector2 in corners:
		if not WestRiver.on_bridge(at):
			continue
		under += 1
		if Terrain.height(at, _none) - corners[at][0] < 0.2:
			problems.append("The bridge's road is only %.2f m over the water at %s." % [Terrain.height(at, _none) - corners[at][0], at])
	if under != 287:
		problems.append("%d corners of water are under the bridge, not 287." % under)
	return _done(river, problems)


func test_every_reed_and_stone_stands_at_its_place() -> String:
	var problems: Array[String] = []
	var places: Dictionary[String, Array] = RiverLook.plant_places()
	if places.keys() != PLANTS_AT.keys():
		return "The river grows %s." % [places.keys()]
	var river: WestRiver = _river()
	for model: String in PLANTS_AT:
		var expected: Array = PLANTS_AT[model]
		if places[model].size() != expected.size():
			problems.append("%d of %s, not %d." % [places[model].size(), model, expected.size()])
			continue
		for i: int in expected.size():
			var place: Transform3D = places[model][i]
			var mark: Vector4 = expected[i]
			if Vector2(place.origin.x, place.origin.z).distance_to(Fishing.RACK) < 1.1:
				problems.append("%s at the fishing rack." % model)
			var turned: float = absf(angle_difference(place.basis.get_euler().y, mark.z))
			if Vector2(place.origin.x, place.origin.z).distance_to(Vector2(mark.x, mark.y)) > 0.002 or turned > 0.002 or absf(place.basis.get_scale().x - mark.w) > 0.002:
				problems.append("%s %d stands at %s, not at %s." % [model, i, place, mark])
		# The nodes the farm draws them with hold each one, of the right model.
		var shown := river.get_node_or_null(NodePath(model.to_pascal_case())) as MultiMeshInstance3D
		if shown == null or not shown.visible or shown.multimesh.instance_count != expected.size() or not shown.multimesh.visible_instance_count in [-1, expected.size()]:
			problems.append("%s is not all drawn." % model)
		elif not shown.multimesh.mesh.resource_path.begins_with("res://assets/voxels_cute/%s.glb::" % model):
			problems.append("%s is drawn as %s." % [model, shown.multimesh.mesh.resource_path])
	return _done(river, problems)


## The other bridge, of sticks: its deck clears all the ground under it, and the hut beside it
## is the real model at its place, not the box that stands in for a missing file.
func test_the_deck_of_sticks_clears_the_ground() -> String:
	var site: SticksBridge = SticksBridge.build()
	(Engine.get_main_loop() as SceneTree).root.add_child(site)
	var problem: String = _deck_problem(site)
	site.free()
	return problem


func _deck_problem(site: SticksBridge) -> String:
	var deck := site.get_node_or_null("Bridge/Deck") as Node3D
	var hut := site.get_node_or_null("Called/WarmHut") as Node3D
	if deck == null or hut == null:
		return "The bridge of sticks has no deck or no hut."
	if deck.global_position.distance_to(DECK_AT) > 0.001:
		return "The deck is at %s, not at %s." % [deck.global_position, DECK_AT]
	var highest: float = -INF
	for z: int in range(DECK_UNDER.position.y, DECK_UNDER.end.y + 1):
		for x: int in range(DECK_UNDER.position.x, DECK_UNDER.end.x + 1):
			highest = maxf(highest, Terrain.natural(Vector2i(x, z)))
	if absf(deck.global_position.y - highest - 0.5) > 0.001:
		return "The deck is %.2f m over the highest ground under it, not 0.5." % (deck.global_position.y - highest)
	var plates := deck.get_node_or_null("Plates") as MeshInstance3D
	var box: AABB = plates.global_transform * plates.mesh.get_aabb() if plates != null else AABB()
	if absf(box.position.x - 78.995) > 0.01 or absf(box.end.x - 83.005) > 0.01 or absf(box.position.z + 61.0) > 0.01 or absf(box.end.z + 37.0) > 0.01 or absf(box.end.y - DECK_AT.y - 0.12) > 0.01:
		return "The deck's plates are at %s." % box
	if hut.global_position.distance_to(Vector3(84.7, 1.441, -38.5)) > 0.001:
		return "The hut is at %s." % hut.global_position
	var prop := hut.find_child("prop", true, false) as MeshInstance3D
	if prop == null or not prop.mesh.resource_path.begins_with("res://assets/voxels_cute/cute_fill_shelter.glb::") or not prop.global_transform.is_equal_approx(hut.global_transform):
		return "The hut isn't the real model at its place."
	# With its file gone a box of the hut's size stands on the same spot.
	var alone := Node3D.new()
	SticksBridge._prop(alone, "no_such_model", SticksBridge.HUT_SIZE, SticksBridge.CREAM)
	var spare: MeshInstance3D = alone.get_child(0) as MeshInstance3D if alone.get_child_count() == 1 else null
	var stand_in: AABB = spare.transform * spare.mesh.get_aabb() if spare != null else AABB()
	alone.free()
	if not stand_in.is_equal_approx(AABB(Vector3(-1.4, 0.0, -0.8), Vector3(2.8, 2.1, 1.6))):
		return "The box for a missing hut is %s." % stand_in
	return ""


func test_a_leaping_fish_keeps_to_the_deep_river() -> String:
	var spots: PackedVector3Array = RiverLeaper.spots()
	for spot: Vector3 in spots:
		if not Terrain.is_deep(Vector2(spot.x, spot.z)):
			return "A fish leaps from the shallows at %s." % spot
	return "" if spots.size() > 30 and RiverLook.mesh_of(RiverLeaper.MODEL) != null else "Only %d places to leap." % spots.size()


func test_the_farm_scene_has_the_river() -> String:
	var state: SceneState = FarmScene.get_state()
	for i: int in state.get_node_count():
		if String(state.get_node_name(i)) == "WestRiver":
			return ""
	return "The farm scene has no WestRiver."
