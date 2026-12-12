extends RefCounted
## Slice 310: no big prop stands against the wind sock mast or a storm beacon, and the spots
## stay the same wherever they are first asked for.

const SEEDS: Array[int] = [11, 4444, 7, 99, 424242]
const MARGIN_M: float = EnvScatter.PROP_CLEAR_M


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
			var half: Vector3 = (big["size"] as Vector3) * 0.5 # "size" is the full box.
			var at: Vector2 = big["at"]
			for spot: Vector2 in spots:
				var gap := Vector2(maxf(absf(spot.x - at.x) - half.x, 0.0), maxf(absf(spot.y - at.y) - half.z, 0.0))
				if gap.length() < MARGIN_M - 0.05:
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


func test_small_props_stay_off_the_spots_and_permanents_off_the_margin() -> String:
	for world_seed: int in SEEDS:
		EnvScatter.reset()
		SurfaceScatter.reset()
		var reserved: Dictionary[Vector2i, bool] = EnvScatter.reserved_cells(world_seed)
		var spot_cells: Dictionary[Vector2i, bool] = {}
		for spot: Vector2 in _spots(world_seed):
			spot_cells[Terrain.cell_at(spot)] = true
		for small: Dictionary in SurfaceScatter.props(world_seed):
			for c: Vector2i in small["cells"]:
				if spot_cells.has(c):
					return "Seed %d: small prop %s stands on the sock or a beacon at %s." % [world_seed, small["kind"], c]
		for perm: Dictionary in EnvScatter.permanent_props(world_seed):
			if perm["model"] == &"env_wind_sock_mast":
				continue # The mast is what the margin is round.
			if reserved.has(Terrain.cell_at(perm["at"])):
				return "Seed %d: permanent prop %s stands in the sock or beacon margin." % [world_seed, perm["model"]]
	return ""


func test_default_keep_clear_leaves_the_spots_out() -> String:
	for world_seed: int in SEEDS:
		EnvScatter.reset()
		var before: int = BigScatter.keep_clear(world_seed).size()
		BigScatter.props(world_seed)
		if BigScatter.keep_clear(world_seed).size() != before:
			return "Seed %d: BigScatter.keep_clear changed after props ran." % world_seed
		var reserved: Dictionary[Vector2i, bool] = EnvScatter.reserved_cells(world_seed)
		var plain: Dictionary[Vector2i, bool] = BigScatter.keep_clear(world_seed)
		var extra: int = 0
		for c: Vector2i in reserved:
			if not plain.has(c):
				extra += 1
		if extra == 0:
			return "Seed %d: the default keep_clear already holds every reserved cell." % world_seed
	return ""


func test_the_spots_hold_whichever_layer_is_read_first() -> String:
	for world_seed: int in SEEDS:
		EnvScatter.reset()
		SurfaceScatter.reset()
		var a: String = JSON.stringify(BigScatter.props(world_seed)).sha256_text()
		EnvScatter.reset()
		SurfaceScatter.reset()
		EnvScatter.permanent_props(world_seed)
		SurfaceScatter.props(world_seed)
		if JSON.stringify(BigScatter.props(world_seed)).sha256_text() != a:
			return "Seed %d: the big props change with the order the layers are read." % world_seed
	return ""
