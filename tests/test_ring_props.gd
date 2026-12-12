extends RefCounted
## Slice 310: no big prop stands against the wind sock mast or a storm beacon, and the spots
## stay the same wherever they are first asked for.

const SEEDS: Array[int] = [11, 4444, 7, 99, 424242]
const MARGIN_M: float = 3.0 # [PLACEHOLDER] Matches EnvScatter.PROP_CLEAR_M.


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		EnvScatter.reset()
		SurfaceScatter.reset()
		HillDressing.reset()


func _spots(world_seed: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for prop: Dictionary in EnvScatter.fixed_props(world_seed):
		out.append(prop["at"])
	for day: int in range(1, 40):
		var beacons: Array[Dictionary] = EnvScatter.storm_props(world_seed, day)
		if not beacons.is_empty():
			for prop: Dictionary in beacons:
				out.append(prop["at"])
			break
	return out


func test_no_big_prop_touches_the_sock_or_a_beacon() -> String:
	for world_seed: int in SEEDS:
		EnvScatter.reset()
		var spots: Array[Vector2] = _spots(world_seed)
		if spots.size() < 2:
			return "Seed %d has no storm day in 40 days to read beacons from." % world_seed
		for big: Dictionary in BigScatter.props(world_seed):
			var half: Vector3 = big["size"]
			var at: Vector2 = big["at"]
			for spot: Vector2 in spots:
				var gap := Vector2(maxf(absf(spot.x - at.x) - half.x, 0.0), maxf(absf(spot.y - at.y) - half.z, 0.0))
				if gap.length() < MARGIN_M - 1.0:
					return "Seed %d: %s at %s stands %.1f m from the prop at %s." % [world_seed, big["kind"], at, gap.length(), spot]
	return ""


func test_the_spots_do_not_depend_on_who_asks_first() -> String:
	for world_seed: int in SEEDS:
		EnvScatter.reset()
		SurfaceScatter.reset()
		var first: Array[Vector2] = _spots(world_seed)
		EnvScatter.reset()
		SurfaceScatter.reset()
		BigScatter.props(world_seed)
		var second: Array[Vector2] = _spots(world_seed)
		if first != second:
			return "Seed %d: the sock and beacons move with the order the layers are read." % world_seed
	return ""


func test_the_basalt_anchor_is_not_a_big_prop_cell() -> String:
	for world_seed: int in SEEDS:
		SurfaceScatter.reset()
		var anchor: Vector2i = SurfaceScatter._basalt_anchor(world_seed)
		if anchor == SurfaceScatter.NO_ANCHOR:
			continue
		for big: Dictionary in BigScatter.props(world_seed, true):
			var cell := Vector2i(SurfaceScatter._floor_div(floori(big["at"].x), SurfaceScatter.CELL_M), SurfaceScatter._floor_div(floori(big["at"].y), SurfaceScatter.CELL_M))
			if cell == anchor:
				return "Seed %d: the anchor cell %s holds a %s." % [world_seed, anchor, big["kind"]]
	return ""
