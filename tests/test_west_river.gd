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


func test_the_water_is_drawn_in_both_looks() -> String:
	for is_soft: bool in [false, true]:
		var root := Node3D.new()
		RiverLook.add_water(root, is_soft)
		var drawn: int = 0
		for part: Node in root.get_children():
			if part is VoxelWater:
				drawn += (part as VoxelWater).places.size()
				for i: int in (part as VoxelWater).places.size():
					var at := Vector2((part as VoxelWater).places[i].origin.x, (part as VoxelWater).places[i].origin.z)
					if WestRiver.shore_m(at) >= 0.0:
						root.free()
						return "Water is drawn off the river at %s." % at
			elif part is MeshInstance3D:
				drawn += (part as MeshInstance3D).mesh.get_faces().size()
		root.free()
		if drawn < 10000:
			return "The river is not drawn (%s): %d." % ["soft" if is_soft else "voxel", drawn]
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
