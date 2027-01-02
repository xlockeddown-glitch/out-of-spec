class_name RoadEdges
extends LandmarkDressing
## Road edge dressing (slice 212): small posts and curbs beside the roads, at their bends and
## on their slopes, made from Ryan's terrace pieces drawn at EDGE_VOXEL_M (the full 0.2 m
## voxel pieces are 1.2 m to 2.4 m across, too big for a road side) [PLACEHOLDER].
## A bend is a waypoint where a road turns BEND_DEG or more: a switchback block stands on the
## outside of the turn with an endcap before and after it. A slope is a stretch where the
## natural ground climbs or falls SLOPE or more along the road: ramp blocks line the lower
## side, with endcaps at a run's two ends.
## Only to look at: no collision, as the other dressings (layout_density.md section 2,
## rule 4), so no lane or route changes. Pieces stay out of the 6 m lane strip, off road
## cells, pads, ways in, lamps, signposts and every other prop; a spot that is taken is
## left empty (the road and the ground never move).
## From the road data, the natural ground and the world seed alone, so host and guest build
## the same set and nothing is saved or sent. Digging or stone only hides a piece.

enum Kind { SWITCHBACK, RAMP, ENDCAP }

const MODELS: Dictionary[Kind, String] = {
	Kind.SWITCHBACK: "terrace_switchback_block",
	Kind.RAMP: "terrace_ramp_block",
	Kind.ENDCAP: "retaining_wall_endcap",
}
## Each model's size in voxels, across and along.
const VOXELS: Dictionary[Kind, Vector2i] = {
	Kind.SWITCHBACK: Vector2i(12, 12),
	Kind.RAMP: Vector2i(10, 10),
	Kind.ENDCAP: Vector2i(6, 10),
}
const EDGE_VOXEL_M: float = 0.07
## No part of a piece comes nearer a road line than this: half the 6 m lane, which is also
## well past the road's 1.5 m half strip plus the 0.7 m dash buffer.
const LANE_HALF_M: float = 3.0
## How far from the road line a piece's middle is tried, nearest first.
const SIDE_M: Array[float] = [3.7, 4.2, 4.7]
## How far along the road a bend's switchback slides when both sides of the bend are blocked.
const BEND_SLIDE_M: Array[float] = [1.5, 3.0, 3.5, 4.0, 4.5]
## A waypoint turning this much is a bend.
const BEND_DEG: float = 10.0
## How far before and after a bend its endcaps stand.
const BEND_FLANK_M: float = 3.5
## Rise per metre along a road that counts as a slope, measured over SLOPE_SPAN_M.
const SLOPE: float = 0.08
const SLOPE_SPAN_M: float = 4.0
const SLOPE_EVERY_M: float = 4.0
## Room kept round lamps, signposts, other props and one another.
const GAP_M: float = 0.3
const PIECE_APART_M: float = 1.6
const SINK_M: float = 0.05
const HASH_SALT: int = 212

var _built_seed: int = 0


## The furthest any piece's footprint reaches from its middle, at any turn: half the
## width plus half the length of the largest model.
static func piece_reach_m() -> float:
	var most: int = 0
	for size: Vector2i in VOXELS.values():
		most = maxi(most, size.x + size.y)
	return most * EDGE_VOXEL_M * 0.5


## pieces() for the latest farm only, by `slide`.
static var _kept: Dictionary[bool, Array] = {}
static var _kept_key: Array = []


## Every piece for a seed as {kind, at (x, z), yaw, foot (Rect2), why ("bend" or "slope"),
## road (index in BiomeData.road_lines()), on (the road line point it was laid from), along}.
## `slide` false skips the sliding of a blocked bend's switchback, for tests that compare
## against the layout without it.
## The pieces are shared by every caller and read-only; the list is the caller's own.
static func pieces(world_seed: int, slide: bool = true) -> Array[Dictionary]:
	# _taken asks for the active farm's rocks, vents and plants, and plants stand on its pads.
	var key: Array = [world_seed, GameState.world_seed, Terrain.level_points]
	if key != _kept_key:
		_kept.clear()
		_kept_key = key.duplicate(true)
	if not _kept.has(slide):
		var found: Array[Dictionary] = _work_out(world_seed, slide)
		for piece: Dictionary in found:
			piece.make_read_only()
		_kept[slide] = found
	return _kept[slide].duplicate()


## Forgets the pieces; SurfaceScatter.reset() and EnvScatter.reset() ask for it.
static func reset() -> void:
	_kept.clear()


static func _work_out(world_seed: int, slide: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var taken: Array[Rect2] = _taken(world_seed)
	var lines: Array[Array] = BiomeData.road_lines()
	# Bends first, so a slope never takes a bend's place.
	for i: int in lines.size():
		_bends(out, i, lines[i], world_seed, taken, slide)
	for i: int in lines.size():
		_slopes(out, i, lines[i], world_seed, taken)
	return out


## The waypoints of `line` that turn BEND_DEG or more.
static func bends(line: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i: int in range(1, line.size() - 1):
		if absf(_turn(line, i)) >= deg_to_rad(BEND_DEG):
			out.append(line[i])
	return out


## Rise per metre of the natural ground along `direction` at `at`.
static func grade(at: Vector2, direction: Vector2) -> float:
	var half: Vector2 = direction * SLOPE_SPAN_M * 0.5
	return (_ground(at + half) - _ground(at - half)) / SLOPE_SPAN_M


static func _ground(at: Vector2) -> float:
	var none: Dictionary[Vector2i, int] = {}
	return Terrain.height(at, none, true)


static func _turn(line: Array, i: int) -> float:
	return ((line[i] as Vector2) - (line[i - 1] as Vector2)).angle_to((line[i + 1] as Vector2) - (line[i] as Vector2))


static func _bends(out: Array[Dictionary], road: int, line: Array, world_seed: int, taken: Array[Rect2],
		slide: bool) -> void:
	for i: int in range(1, line.size() - 1):
		var turn: float = _turn(line, i)
		if absf(turn) < deg_to_rad(BEND_DEG):
			continue
		var into: Vector2 = ((line[i] as Vector2) - (line[i - 1] as Vector2)).normalized()
		var onward: Vector2 = ((line[i + 1] as Vector2) - (line[i] as Vector2)).normalized()
		# The outside of the turn is away from the way the road swings.
		var side: float = -signf(turn)
		var middle: Vector2 = (into.orthogonal() * -1.0 + onward.orthogonal() * -1.0).normalized() * side
		var along: Vector2 = (into + onward).normalized()
		# The outer side first; the inner side where a landmark or another road has it.
		if not _try(out, Kind.SWITCHBACK, "bend", road, line[i], middle, along, taken):
			if not _try(out, Kind.SWITCHBACK, "bend", road, line[i], -middle, along, taken):
				if slide:
					_slide_switchback(out, road, line, i, side, taken)
		var flank: float = BEND_FLANK_M + _jitter(world_seed, line[i])
		# A flank never passes the neighbouring waypoint of a short leg.
		var before: float = minf(flank, (line[i] as Vector2).distance_to(line[i - 1]))
		var after: float = minf(flank, (line[i] as Vector2).distance_to(line[i + 1]))
		for leg: Array in [[-into * before, into], [onward * after, onward]]:
			var on_line: Vector2 = (line[i] as Vector2) + (leg[0] as Vector2)
			var out_way: Vector2 = (leg[1] as Vector2).orthogonal() * -side
			if not _try(out, Kind.ENDCAP, "bend", road, on_line, out_way, leg[1], taken):
				_try(out, Kind.ENDCAP, "bend", road, on_line, -out_way, leg[1], taken)


## A bend blocked on both sides (placed before the bend's own endcaps, so they take what it leaves): the switchback slides along the road, nearest first, back along
## the incoming leg then onward along the outgoing one, outer side then inner. It stays on a leg
## so the piece is still laid from a point on the road line, within the 6 m bend tolerance.
static func _slide_switchback(out: Array[Dictionary], road: int, line: Array, i: int, side: float,
		taken: Array[Rect2]) -> void:
	var at: Vector2 = line[i]
	var into: Vector2 = (at - (line[i - 1] as Vector2)).normalized()
	var onward: Vector2 = ((line[i + 1] as Vector2) - at).normalized()
	for slide: float in BEND_SLIDE_M:
		for leg: Array in [[-into * slide, into, at.distance_to(line[i - 1])], [onward * slide, onward, at.distance_to(line[i + 1])]]:
			# Strictly short of the leg's far waypoint, which may be a bend itself.
			if slide >= (leg[2] as float):
				continue
			var on_line: Vector2 = at + (leg[0] as Vector2)
			var out_way: Vector2 = (leg[1] as Vector2).orthogonal() * -side
			if _try(out, Kind.SWITCHBACK, "bend", road, on_line, out_way, leg[1], taken):
				return
			if _try(out, Kind.SWITCHBACK, "bend", road, on_line, -out_way, leg[1], taken):
				return


static func _slopes(out: Array[Dictionary], road: int, line: Array, world_seed: int, taken: Array[Rect2]) -> void:
	for i: int in range(line.size() - 1):
		var from: Vector2 = line[i]
		var run: Vector2 = (line[i + 1] as Vector2) - from
		var length: float = run.length()
		if length <= 0.0:
			continue
		var along: Vector2 = run / length
		var across: Vector2 = Vector2(-along.y, along.x)
		var stretch: Array[Vector2] = []
		var walked: float = 1.0 + _jitter(world_seed, from)
		while walked < length:
			var on_line: Vector2 = from + along * walked
			if absf(grade(on_line, along)) >= SLOPE:
				stretch.append(on_line)
			else:
				_line_stretch(out, road, stretch, along, across, taken)
				stretch.clear()
			walked += SLOPE_EVERY_M
		_line_stretch(out, road, stretch, along, across, taken)


static func _line_stretch(out: Array[Dictionary], road: int, stretch: Array[Vector2], along: Vector2,
		across: Vector2, taken: Array[Rect2]) -> void:
	for i: int in stretch.size():
		var at: Vector2 = stretch[i]
		var lower: Vector2 = across if _ground(at + across * SIDE_M[0]) <= _ground(at - across * SIDE_M[0]) else -across
		var end: bool = stretch.size() > 1 and (i == 0 or i == stretch.size() - 1)
		var kind: Kind = Kind.ENDCAP if end else Kind.RAMP
		if not _try(out, kind, "slope", road, at, lower, along, taken):
			_try(out, kind, "slope", road, at, -lower, along, taken)


## 0 up to 1 m in sixteenths, from the seed and the place alone.
static func _jitter(world_seed: int, at: Vector2) -> float:
	var whole := Vector2i(at.floor())
	return float(SurfaceScatter.cell_hash(world_seed, whole.x, whole.y, HASH_SALT) & 15) / 16.0


static func _try(out: Array[Dictionary], kind: Kind, why: String, road: int, on_line: Vector2,
		away: Vector2, along: Vector2, taken: Array[Rect2]) -> bool:
	var yaw: float = atan2(along.x, along.y)
	for side: float in SIDE_M:
		var at: Vector2 = on_line + away * side
		var foot: Rect2 = footprint_of(kind, at, yaw)
		if not _clear(foot, at, yaw, kind) or _hits(taken, foot):
			continue
		if out.any(func(other: Dictionary) -> bool: return (other["at"] as Vector2).distance_to(at) < PIECE_APART_M):
			continue
		out.append({"kind": kind, "at": at, "yaw": yaw, "foot": foot, "why": why, "road": road,
				"on": on_line, "along": along})
		return true
	return false


static func _hits(taken: Array[Rect2], foot: Rect2) -> bool:
	for other: Rect2 in taken:
		if other.intersects(foot):
			return true
	return false


## How near the turned piece comes to any road line: its sides against every segment.
static func lane_gap(kind: Kind, at: Vector2, yaw: float) -> float:
	var round_it: Array[Vector2] = corners(kind, at, yaw)
	var best: float = INF
	for line: Array in BiomeData.road_lines():
		for i: int in range(line.size() - 1):
			for side: int in 4:
				var near: PackedVector2Array = Geometry2D.get_closest_points_between_segments(
						round_it[side], round_it[(side + 1) % 4], line[i], line[i + 1])
				best = minf(best, near[0].distance_to(near[1]))
	return best


## The turned piece's four corners (x, z).
static func corners(kind: Kind, at: Vector2, yaw: float) -> Array[Vector2]:
	var half: Vector2 = Vector2(VOXELS[kind]) * EDGE_VOXEL_M * 0.5
	var along := Vector2(sin(yaw), cos(yaw))
	var across := Vector2(along.y, -along.x)
	var out: Array[Vector2] = []
	for sign: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append(at + across * half.x * sign.x + along * half.y * sign.y)
	return out


## The box along x and z round the turned piece.
static func footprint_of(kind: Kind, at: Vector2, yaw: float) -> Rect2:
	var round_it: Array[Vector2] = corners(kind, at, yaw)
	var out := Rect2(round_it[0], Vector2.ZERO)
	for corner: Vector2 in round_it:
		out = out.expand(corner)
	return out


## Off the land's edge, the plot, the lanes and their ends' turning room, road cells,
## pad and sign cells and the wash.
static func _clear(foot: Rect2, at: Vector2, yaw: float, kind: Kind) -> bool:
	var checked: Array[Vector2] = corners(kind, at, yaw)
	checked.append(at)
	for point: Vector2 in checked:
		if maxf(absf(point.x), absf(point.y)) > Terrain.HALF_M - 1.0:
			return false
		if maxf(absf(point.x), absf(point.y)) < BiomeData.PLOT_HALF_M + BiomeData.PLOT_CLEAR_M:
			return false
		if Terrain.wash_out(point) < Terrain.WASH_REACH or WestRiver.shore_m(point) < WestRiver.PROPS_M or PuckerLake.barren(point):
			return false
	if lane_gap(kind, at, yaw) < LANE_HALF_M:
		return false
	# Off the plazas (slice 335).
	if StationPlazas.near(at, maxf(foot.size.x, foot.size.y) * 0.5):
		return false
	var first: Vector2i = Terrain.cell_at(foot.position)
	var last: Vector2i = Terrain.cell_at(foot.end)
	for x: int in range(first.x, last.x + 1):
		for z: int in range(first.y, last.y + 1):
			var cell := Vector2i(x, z)
			if BiomeData.is_road_cell(cell) or BiomeMarkers.is_blocked_cell(cell):
				return false
	for line: Array in BiomeData.road_lines():
		# A road's far end is its pad: keep the turning room there.
		if at.distance_to(line.back()) < BigScatter.TURN_RADIUS_M + 1.0:
			return false
	return true


## Everything already standing (or found in the ground) that a piece must not touch, as
## x, z boxes grown by GAP_M.
static func _taken(world_seed: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var boxes: Array[Vector4] = BiomeData.spots()
	boxes.append_array(LandingDressing.parts().values())
	for box: Vector4 in boxes:
		out.append(footprint(Vector2(box.x, box.y), Vector2(box.z, box.w)))
	for feet: Dictionary in [LabQuarterDressing.landmark_footprints(), FrostDressing.landmark_footprints(),
			LandingDressing.landmark_footprints(), BasaltDressing.landmark_footprints(),
			BasaltDressing.landmark_footprints(SurfaceScatter.SMALL_BASALT_LANE), FarmYard.landmark_footprints(),
			RelayArchLandmarks.landmark_footprints(), ColonyRuin.landmark_footprints(), MaybeShed.landmark_footprints(),
			ClaimPatch.landmark_footprints(), RiverPumpSite.landmark_footprints(),
			GroundfallCamp.landmark_footprints(), BShiftHatch.landmark_footprints(),
			QuietHouseDoor.landmark_footprints(), QuillShip.landmark_footprints(), BurrowEndDoor.landmark_footprints()]:
		for foot: Rect2 in feet.values():
			out.append(foot)
	out.append_array(FrostDressing.rolled_footprints(world_seed).values())
	for vent: Vector2 in BasaltDressing.spots():
		out.append(footprint(vent, Vector2.ONE * BasaltDressing.FOOT_RADIUS_M))
	for id: StringName in RoadLamps.lamp_ids():
		for lamp: Vector2 in RoadLamps.spots(id):
			out.append(footprint(lamp, Vector2.ONE * RoadLamps.HEAD_SIZE_M * 0.5))
	for entry: Dictionary in ExitSignposts.signs():
		out.append(footprint(entry["at"], Vector2.ONE * ExitSignposts.FOOTPRINT_HALF_M))
	for id: StringName in BiomeData.ids():
		out.append(footprint(BiomeData.marker(id), Vector2.ONE * (BiomeData.PAD_HALF_M + BiomeData.PAD_CLEAR_M)))
		for zone: StringName in BiomeData.zones(id):
			var entrance: Variant = BiomeData.entrance_at(id, zone)
			if entrance is Vector2:
				out.append(footprint(entrance, Vector2.ONE * SurfaceScatter.ENTRANCE_CLEAR_M))
	for entry: Vector3 in BigScatter.surface_ways_in():
		out.append(footprint(Vector2(entry.x, entry.z), Vector2.ONE * SurfaceScatter.ENTRANCE_CLEAR_M))
	for plant: HillDressing.Placed in HillDressing.plants():
		out.append(footprint(Vector2(plant.at.x, plant.at.z), Vector2.ONE * plant.half_m()))
	for prop: Dictionary in BigScatter.props(world_seed):
		var size: Vector3 = prop["size"]
		out.append(footprint(prop["at"], Vector2(size.x, size.z) * 0.5))
	for prop: Dictionary in SurfaceScatter.props(world_seed):
		out.append(footprint(Vector2(prop["at"]), Vector2.ONE * 0.2))
	# Ore pockets and reference blocks are there to be dug up.
	for cell: Vector2i in SurfaceScatter._seed_delta(world_seed):
		out.append(Rect2(Vector2(cell) * Terrain.CELL_M, Vector2.ONE * Terrain.CELL_M))
	# Only boxes a piece beside a road could reach: the farm-wide scatter is mostly far off.
	var near: Array[Rect2] = []
	var reach: float = SIDE_M[-1] + piece_reach_m()
	for box: Rect2 in out:
		var grown: Rect2 = box.grow(GAP_M)
		if BiomeData.road_gap(grown.get_center()) <= reach + grown.size.length() * 0.5:
			near.append(grown)
	return near


func _ready() -> void:
	name = "RoadEdges"
	build(GameState.world_seed, GameState.dug)
	cover(GameState.stone_pieces)
	GameState.terrain_changed.connect(func() -> void: settle(GameState.dug))
	GameState.stone_changed.connect(func() -> void: cover(GameState.stone_pieces))
	# Loading puts the seed in before the farm fields, as SurfaceScatter.
	GameState.world_seed_changed.connect(_rebuild_on_seed, CONNECT_DEFERRED)


func _rebuild_on_seed() -> void:
	if _built_seed != GameState.world_seed:
		build(GameState.world_seed, GameState.dug)
		cover(GameState.stone_pieces)


func build(world_seed: int, dug: Dictionary[Vector2i, int]) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.free()
	_feet.clear()
	_built_seed = world_seed
	var index: int = 0
	for entry: Dictionary in pieces(world_seed):
		var kind: Kind = entry["kind"]
		var yaw: float = entry["yaw"]
		if corners(kind, entry["at"], yaw).any(DrawnPaths.on_dealt_path.bind(0.3)):
			continue
		var piece: Node3D = place("Edge_%d" % index, entry["foot"])
		var at: Vector2 = entry["at"]
		# Sunk to the lowest ground under it, so no corner is in the air on a slope.
		var low: float = _ground(at)
		for corner: Vector2 in corners(kind, at, yaw):
			low = minf(low, _ground(corner))
		piece.position = Vector3(at.x, low - SINK_M, at.y)
		piece.rotation.y = yaw
		model(piece, MODELS[kind], EDGE_VOXEL_M)
		index += 1
	settle(dug)


## Again when a shop front comes or goes.
func refresh() -> void:
	_refresh()


func _refresh() -> void:
	super._refresh()
	var fronts: Dictionary[Vector2i, bool] = TownFronts.shown_cells()
	for piece: Node3D in _feet:
		if Structures.Lots.footprints().values().any(func(box: Rect2) -> bool: return box.intersects(_feet[piece])) or CupboardCrack.footprint().intersects(_feet[piece]) or SnowBank.footprint().intersects(_feet[piece]) or SnowPlay.PATCH.grow(2).intersects(_feet[piece]) \
				or StreetKit.cells(_feet[piece]).any(func(cell: Vector2i) -> bool: return fronts.has(cell)):
			piece.hide()
