class_name IceDressing
extends RefCounted
## Slice 286: where the Ice Caves' frost patches and hanging icicles go, from the seed and the
## grid. Frost goes on open floor and icicles only on a floor cell that has a rock wall beside
## it, hung from that wall; both stay outside ZoneScatter.keep_ring (the lift, hatch, comms
## tower and landing pad). Pure and deterministic, so a host and a guest agree. [PLACEHOLDER]

const SALT: int = 0x1CE5286
const FROST_COUNT: int = 3
const ICICLE_COUNT: int = 3
## Width of one icicle cluster along its wall, in metres, and how far from the wall face its
## middle sits.
const ICICLE_WIDTH_M: float = 2.6
const WALL_INSET_M: float = 0.16
## Height of a cluster's cornice: a little under the lowest a tall wall is drawn (2.2 m, TunnelRock),
## so it always hangs from rock [PLACEHOLDER].
const HANG_M: float = 2.0
## Directions to a wall neighbour and the yaw (degrees) that turns a cluster's back to it:
## rotation 0 has the cornice on the -z side, matching the old hub clusters.
const WALLS: Array[Array] = [
	[Vector2i(0, -1), 0.0],
	[Vector2i(1, 0), -90.0],
	[Vector2i(0, 1), 180.0],
	[Vector2i(-1, 0), 90.0],
]


## Frost patches: [{ "cell": Vector2i, "size": Vector2, "yaw": float }].
static func frost(world_seed: int, zone_id: String, depth: int, day: int, grid: PackedStringArray, layout_data: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var base: int = ZoneDepth.mix(ZoneScatter.stream_seed(world_seed, zone_id, depth, day), SALT)
	var ring: Dictionary[Vector2i, bool] = ZoneScatter.keep_ring(zone_id, depth, layout_data)
	var free: Array[Vector2i] = []
	for cell: Vector2i in ZoneScatter.floor_cells(grid):
		if not ring.has(cell):
			free.append(cell)
	for i: int in FROST_COUNT:
		if free.is_empty():
			break
		var pick: int = ZoneDepth.draw(base, 10 + i, free.size())
		var cell: Vector2i = free[pick]
		free.remove_at(pick)
		var w: float = 2.2 + 0.2 * float(ZoneDepth.draw(base, 20 + i, 6))
		var d: float = 2.0 + 0.2 * float(ZoneDepth.draw(base, 30 + i, 6))
		out.append({ "cell": cell, "size": Vector2(w, d), "yaw": float(ZoneDepth.draw(base, 40 + i, 41)) - 20.0 })
	return out


## True where TunnelRock draws the wall at `cell` low (0.5 to 0.85 m), because a cell up to two
## steps north or west of it is not rock (TunnelRock._hides_floor). Icicles hung at head height
## from such a wall float in the air, so none go on one.
static func low_wall(grid: PackedStringArray, cell: Vector2i) -> bool:
	for y: int in range(-2, 1):
		for x: int in range(-2, 1):
			if ZoneScatter._tile(grid, cell + Vector2i(x, y)) != "#":
				return true
	return false


## Icicle clusters: [{ "cell": Vector2i, "dir": Vector2i, "yaw": float, "width": float }]; `dir`
## is the rock neighbour the cluster hangs from. Left out where no such floor cell is free.
static func icicles(world_seed: int, zone_id: String, depth: int, day: int, grid: PackedStringArray, layout_data: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var base: int = ZoneDepth.mix(ZoneScatter.stream_seed(world_seed, zone_id, depth, day), SALT + 1)
	var ring: Dictionary[Vector2i, bool] = ZoneScatter.keep_ring(zone_id, depth, layout_data)
	var options: Array[Array] = []
	for cell: Vector2i in ZoneScatter.floor_cells(grid):
		if ring.has(cell):
			continue
		for wall: Array in WALLS:
			var rock: Vector2i = cell + (wall[0] as Vector2i)
			if ZoneScatter._tile(grid, rock) == "#" and not low_wall(grid, rock):
				options.append([cell, wall])
	for i: int in ICICLE_COUNT:
		if options.is_empty():
			break
		var pick: int = ZoneDepth.draw(base, 10 + i, options.size())
		var chosen: Array = options[pick]
		var cell: Vector2i = chosen[0]
		options.remove_at(pick)
		# One cluster per cell, and none on a cell touching the last pick's cell.
		var keep: Array[Array] = []
		for other: Array in options:
			var gap: Vector2i = (other[0] as Vector2i) - cell
			if maxi(absi(gap.x), absi(gap.y)) > 1:
				keep.append(other)
		options = keep
		var wall: Array = chosen[1]
		out.append({ "cell": cell, "dir": wall[0], "yaw": wall[1], "width": ICICLE_WIDTH_M })
	return out


## The metre position of a cluster's anchor on a grid: against the wall face, at `height_m`.
static func icicle_position(grid: PackedStringArray, entry: Dictionary, height_m: float) -> Vector3:
	var at: Vector3 = TunnelRock.at_in(grid, entry["cell"])
	var dir: Vector2i = entry["dir"]
	var reach: float = TunnelRock.CELL_M * 0.5 - WALL_INSET_M
	return Vector3(at.x + dir.x * reach, height_m, at.z + dir.y * reach)
