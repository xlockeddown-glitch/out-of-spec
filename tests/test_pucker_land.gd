extends RefCounted
## Slice 480: the shared pucker bowl and the old land around it.

const OldLand: GDScript = preload("res://tests/helpers/old_land.gd")
const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")

func test_depth_matches_bowl_formula() -> String:
	for local: Vector2 in [Vector2.ZERO, Vector2(2, 1), Vector2(-4, 2), Vector2(0, 3), Vector2(5, 0), Vector2(-6, -2), Vector2(7, 3), Vector2(9, 0), Vector2(0, -6), Vector2(10, 0)]:
		var at: Vector2 = PuckerLake.CENTER + local
		var expected: float = maxf(0.0, PuckerLake.DEPTH_M * (1.0 - pow(local.x / PuckerLake.RADII.x, 2.0) - pow(local.y / PuckerLake.RADII.y, 2.0)))
		if absf(PuckerLake.depth_m(at) - expected) > 0.00001:
			return "Depth at %s is %.4f, expected %.4f." % [at, PuckerLake.depth_m(at), expected]
		if expected > 0.0 and absf(Terrain.water_depth_m(at) - expected) > 0.05:
			return "The cut bed does not give the specified depth at %s." % at
	return ""


func test_land_outside_pucker_reach_is_unchanged() -> String:
	return OldLand.check(func() -> String:
		for z: int in range(-110, -73):
			for x: int in range(72, 111):
				var at := Vector2(x, z)
				if PuckerLake.shore_m(at) <= PuckerLake.REACH_M or PuckerLake.in_groove(at):
					continue
				if Terrain.natural(Vector2i(x, z)) != Terrain._uncut(x, z):
					return "Pucker changed ground beyond its ring at %s." % at
		return "")


func test_pucker_is_clear_of_fixed_places() -> String:
	var farm := FarmScene.instantiate()
	var world: Node3D = farm.get_node("WorldView/WorldViewport/World")
	var fixed: Dictionary[Vector2i, String] = LayoutSweep._fixed_obstacles(world)
	for cell: Vector2i in fixed:
		var at := (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
		if _bowl_gap(at) < 3.0:
			farm.free()
			return "Pucker overlaps fixed obstacle %s at %s." % [fixed[cell], at]
	farm.free()
	for row: Dictionary in BiomeData.rows():
		for point: Vector2 in [BiomeData.raw_centre(StringName(row["id"])), BiomeData.raw_marker(StringName(row["id"]))]:
			if point.is_finite() and _bowl_gap(point) < 3.0:
				return "Pucker is within 3 m of biome place %s at %s." % [row["id"], point]
	for cross: Vector2 in SurveyCase.CROSSES:
		if _bowl_gap(cross) < 3.0:
			return "Pucker is within 3 m of map cross at %s." % cross
	for pin: int in SurveyCase.FLAGGED:
		var true_at: Vector2 = SurveyCase.true_pin(SurveyCase.draw_secret(1), pin)
		if _bowl_gap(true_at) < 3.0:
			return "Pucker is within 3 m of true survey pin %d at %s." % [pin, true_at]
	for id: String in StationLayout.site_ids():
		var at: Vector2 = StationLayout.site_at(id)
		if at.is_finite() and _bowl_gap(at) < 3.0:
			return "Pucker is within 3 m of station site %s at %s." % [id, at]
	for character: String in NpcRounds.ids():
		for point: Dictionary in NpcRounds.route_points(character):
			if point["zone"] == NpcRounds.FARM and _bowl_gap(point["at"]) < 3.0:
				return "Pucker is within 3 m of NPC route %s." % character
	return ""


func _bowl_gap(at: Vector2) -> float:
	var n: float = ((at - PuckerLake.CENTER) / Vector2(PuckerLake.RADII.x + 3.0, PuckerLake.RADII.y + 3.0)).length()
	return maxf(0.0, n - 1.0) * minf(PuckerLake.RADII.x, PuckerLake.RADII.y)


func test_bowl_and_grooves_are_walkable_out() -> String:
	for x: int in range(-10, 11):
		for z: int in range(-7, 8):
			var at := PuckerLake.CENTER + Vector2(x, z)
			if PuckerLake.depth_m(at) <= 0.5:
				continue
			var clear: Vector2 = Walker.clear_of_deep_water(at)
			if clear == at or Terrain.is_deep(clear):
				return "Walker cannot leave pucker at %s." % at
			var rover_clear: Vector2 = Terrain.clear_of_deep(at)
			if rover_clear == at or Terrain.is_deep(rover_clear):
				return "Rover cannot leave pucker at %s." % at
	for groove: PackedVector2Array in [PackedVector2Array([PuckerLake.GROOVE_WEST_A, PuckerLake.GROOVE_WEST_B]), PackedVector2Array([PuckerLake.GROOVE_NORTH_A, PuckerLake.GROOVE_NORTH_B]), PackedVector2Array([PuckerLake.GROOVE_EAST_A, PuckerLake.GROOVE_EAST_B])]:
		for step: int in 11:
			var at: Vector2 = groove[0].lerp(groove[1], float(step) / 10.0)
			if PuckerLake.groove_depth_m(at) <= 0.05 or Terrain.is_deep(at):
				return "The groove at %s is blocked or not cut." % at
	return ""


func test_pucker_refuses_building_and_digging() -> String:
	var cell := Terrain.cell_at(PuckerLake.CENTER)
	if Terrain.dig_problem(cell, {}, 1, {}) != PuckerLake.DIG_REFUSAL:
		return "Digging in the pucker did not explain the refusal."
	if StonePieces.problem(cell, StonePieces.WALL, {}, [], {}, 1) != PuckerLake.DIG_REFUSAL:
		return "Building in the pucker did not explain the refusal."
	return ""


func test_scatter_keeps_the_pucker_bare() -> String:
	for seed: int in [1, 42, 173, 480, 98765]:
		for prop: Dictionary in BigScatter.props(seed):
			var at: Vector3 = prop["at"]
			if PuckerLake.reserved(Vector2(at.x, at.z), 6.0):
				return "Seed %d scattered %s in the pucker clear ring." % [seed, prop["kind"]]
		for plant: HillDressing.Placed in HillDressing.plants(seed):
			if PuckerLake.reserved(Vector2(plant.at.x, plant.at.z), 6.0):
				return "Seed %d grew a plant in the pucker clear ring." % seed
	return ""


func test_both_water_looks() -> String:
	for is_soft: bool in [false, true]:
		var root := Node3D.new()
		RiverLook.add_pucker_water(root, is_soft)
		var water: VoxelWater = root.get_node("PuckerWater")
		var found: bool = not water.places.is_empty() and water.colors.any(func(color: Color) -> bool: return color.r > color.g * 1.7)
		root.free()
		if not found:
			return "Pucker water is not visible in look soft=%s." % is_soft
	return ""
