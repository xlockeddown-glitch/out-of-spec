extends RefCounted
## Slice 311: icicles never hang from a low wall, lava finds leave the lift ring, the polar
## snow drift is three mounds, not one flat disc, and icicles hang below the lowest tall wall.

const SEEDS: Array[int] = [1, 7, 77, 1210, 4242, 31337]


func test_icicles_hang_only_from_tall_walls() -> String:
	var placed: int = 0
	for seed_value: int in SEEDS:
		for depth: int in range(0, 4):
			var data: Dictionary = {} if depth == 0 else IceDepth.layout(seed_value, depth, 2)
			var grid: PackedStringArray = ZoneDepth.grid_for(0, seed_value, 0, "ice_caves") if depth == 0 else data["grid"]
			for entry: Dictionary in IceDressing.icicles(seed_value, "ice_caves", depth, 2, grid, data):
				placed += 1
				var rock: Vector2i = (entry["cell"] as Vector2i) + (entry["dir"] as Vector2i)
				if IceDressing.low_wall(grid, rock):
					return "seed %d depth %d: icicle on the low wall at %s" % [seed_value, depth, rock]
	return "" if placed > 0 else "no icicles placed at all"


func test_low_wall_matches_a_wall_with_floor_to_its_north_west() -> String:
	var grid: PackedStringArray = PackedStringArray(["#######", "#######", "#######", "###.###", "#######", "#######", "#######"])
	if IceDressing.low_wall(grid, Vector2i(6, 6)):
		return "a wall deep in rock is low"
	# Floor at (3, 3): a wall up to two steps east or south of it (the floor is up to two steps
	# north or west of the wall) is low.
	for cell: Vector2i in [Vector2i(4, 3), Vector2i(5, 3), Vector2i(3, 4), Vector2i(3, 5), Vector2i(4, 4), Vector2i(5, 5)]:
		if not IceDressing.low_wall(grid, cell):
			return "the wall at %s, with floor north or west of it, is not low" % cell
	for cell: Vector2i in [Vector2i(3, 2), Vector2i(2, 3), Vector2i(6, 3), Vector2i(3, 6)]:
		if IceDressing.low_wall(grid, cell):
			return "the wall at %s, with no floor north or west of it within two steps, is low" % cell
	return ""


func test_icicles_hang_below_the_lowest_tall_wall() -> String:
	if IceDressing.HANG_M >= 2.2:
		return "icicles hang at or above the lowest tall wall (2.2 m)"
	return ""


func test_snow_drift_is_three_grounded_mounds() -> String:
	var host := Node3D.new()
	var drift: Node3D = PolarLook.add_snow_drift(host, Vector3.ZERO, 1.1)
	var problem: String = ""
	var yaws: Dictionary = {}
	if drift.get_child_count() != 3:
		problem = "the drift has %d parts, not 3" % drift.get_child_count()
	for child: Node in drift.get_children():
		var mound := child as MeshInstance3D
		if mound == null or mound.mesh == null:
			problem = "a drift part has no shape"
			break
		var box: AABB = mound.transform * mound.mesh.get_aabb()
		yaws[snappedf(mound.rotation_degrees.y, 0.1)] = true
		# The thin edge goes a little into the floor, and each mound still stands up from it.
		if box.position.y > 0.001 or box.position.y < -0.03:
			problem = "a mound is off the floor"
		if box.end.y < 0.12:
			problem = "a mound is as flat as the old disc"
		if box.end.y > 0.6 or maxf(maxf(-box.position.x, box.end.x), maxf(-box.position.z, box.end.z)) > 1.1 * 1.4:
			problem = "a mound is bigger than the drift's place"
	if problem == "" and yaws.size() != 3:
		problem = "the mounds are not turned differently"
	host.free()
	return problem


func test_lava_finds_stay_out_of_the_lift_ring() -> String:
	for seed_value: int in SEEDS:
		for depth: int in range(3, 7):
			var ring: Dictionary[Vector2i, bool] = ZoneDepth.ring_cells(depth, ZoneDepth.FIND_RING)
			var layout: Dictionary = ZoneDepth.layout(seed_value, ZoneDepth.ZONE, depth, 3)
			if (layout.get("finds", []) as Array).is_empty():
				return "seed %d depth %d has no finds" % [seed_value, depth]
			for find: Dictionary in layout.get("finds", []):
				if ring.has(find["cell"]):
					return "seed %d depth %d: find %s in the ring at %s" % [seed_value, depth, find["id"], find["cell"]]
	return ""
