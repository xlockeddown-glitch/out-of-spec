extends RefCounted
## Slice 311: icicles never hang from a low wall, lava finds leave the lift ring, the polar
## snow drift is not one flat disc.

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
	var grid: PackedStringArray = PackedStringArray(["#####", "#####", "#####", "###.#", "#####"])
	if IceDressing.low_wall(grid, Vector2i(1, 1)):
		return "a wall deep in rock is low"
	if not IceDressing.low_wall(grid, Vector2i(3, 4)):
		return "a wall with floor two steps north is not low"
	return ""


func test_lava_finds_stay_out_of_the_lift_ring() -> String:
	for seed_value: int in SEEDS:
		for depth: int in range(2, 6):
			if not ZoneDepth.is_lift_depth(depth, ZoneDepth.ZONE) or ZoneDepth.max_depth_of(ZoneDepth.ZONE) < depth:
				continue
			var ring: Dictionary[Vector2i, bool] = ZoneDepth.ring_cells(depth, ZoneDepth.FIND_RING)
			var layout: Dictionary = ZoneDepth.layout(seed_value, ZoneDepth.ZONE, depth, 3)
			for find: Dictionary in layout.get("finds", []):
				if ring.has(find["cell"]):
					return "seed %d depth %d: find %s in the ring at %s" % [seed_value, depth, find["id"], find["cell"]]
	return ""
