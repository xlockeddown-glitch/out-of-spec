extends RefCounted
## Slice 286: nothing scatters inside the ring round the lift, hatch, comms tower and landing pad;
## ice icicles hang from walls; finds avoid the ring without dropping.

const ZONES: Array[String] = [
	"lava_tubes", "flooded_aquifer", "colony_mine", "ice_caves", "valles_marineris", "olympus_caves", "polar_caps",
]
const SEEDS: Array[int] = [1, 7, 77, 99, 1210, 4242, 31337, 90001]


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		ZoneScatter.reset()


func test_no_scatter_inside_the_ring() -> String:
	for zone: String in ZONES:
		for seed_value: int in SEEDS:
			for depth: int in range(0, mini(ZoneDepth.max_depth_of(zone), 3) + 1):
				var data: Dictionary = {} if depth == 0 else ZoneScatter._plain_layout(zone, depth, seed_value, 3)
				if depth > 0 and data.is_empty():
					continue
				var ring: Dictionary[Vector2i, bool] = ZoneScatter.keep_ring(zone, depth, data, seed_value)
				if ring.is_empty():
					return "%s depth %d has no ring" % [zone, depth]
				for prop: Dictionary in ZoneScatter.zone_props(zone, depth, seed_value, 3, data):
					if ring.has(prop["cell"]):
						return "%s seed %d depth %d: %s in the ring at %s" % [zone, seed_value, depth, prop["kind"], prop["cell"]]
	return ""


func test_ring_is_three_in_a_hub_and_two_in_a_depth() -> String:
	var hub: Dictionary[Vector2i, bool] = ZoneScatter.keep_ring("ice_caves", 0)
	if not hub.has(ZoneDepth.START_CELL + Vector2i(3, 0)) or hub.has(ZoneDepth.START_CELL + Vector2i(4, 0)):
		return "hub ring is not three cells"
	var depth: Dictionary[Vector2i, bool] = ZoneScatter.keep_ring("ice_caves", 2, {"start": ZoneDepth.START_CELL})
	if depth.has(ZoneDepth.START_CELL + Vector2i(3, 0)) or not depth.has(ZoneDepth.START_CELL + Vector2i(2, 2)):
		return "depth ring is not two cells"
	return ""


func test_icicles_hang_on_walls_outside_the_ring_and_are_deterministic() -> String:
	var placed: int = 0
	for seed_value: int in SEEDS:
		for depth: int in range(0, 4):
			var data: Dictionary = {} if depth == 0 else IceDepth.layout(seed_value, depth, 2)
			var grid: PackedStringArray = ZoneDepth.grid_for(0, seed_value, 0, "ice_caves") if depth == 0 else data["grid"]
			var ring: Dictionary[Vector2i, bool] = ZoneScatter.keep_ring("ice_caves", depth, data)
			var a: Array[Dictionary] = IceDressing.icicles(seed_value, "ice_caves", depth, 2, grid, data)
			var b: Array[Dictionary] = IceDressing.icicles(seed_value, "ice_caves", depth, 2, grid, data)
			if str(a) != str(b):
				return "icicles differ between two runs (seed %d depth %d)" % [seed_value, depth]
			for entry: Dictionary in a:
				placed += 1
				var cell: Vector2i = entry["cell"]
				if ring.has(cell):
					return "icicle in the ring at %s" % cell
				if ZoneScatter._tile(grid, cell + (entry["dir"] as Vector2i)) != "#":
					return "icicle at %s has no wall on %s" % [cell, entry["dir"]]
			for entry: Dictionary in IceDressing.frost(seed_value, "ice_caves", depth, 2, grid, data):
				if ring.has(entry["cell"]):
					return "frost patch in the ring at %s" % entry["cell"]
	return "" if placed > 0 else "no icicle was ever placed"


func test_finds_keep_their_count_and_leave_the_ring_when_they_can() -> String:
	var free: Array[Vector2i] = [Vector2i(11, 18), Vector2i(11, 19)]
	if ZoneDepth.outer_ring(free, 2).size() != 2:
		return "outer_ring dropped every cell"
	var mixed: Array[Vector2i] = [Vector2i(11, 18), Vector2i(2, 2)]
	var kept: Array[Vector2i] = ZoneDepth.outer_ring(mixed, 2)
	if kept.size() != 1 or kept[0] != Vector2i(2, 2):
		return "outer_ring kept a ring cell while another was free"
	for seed_value: int in SEEDS:
		for depth: int in range(1, 4):
			for layout: Dictionary in [ZoneDepth.layout(seed_value, ZoneDepth.ZONE, depth, 2), IceDepth.layout(seed_value, depth, 2)]:
				if (layout["finds"] as Array).is_empty():
					return "seed %d depth %d has no finds" % [seed_value, depth]
	return ""
