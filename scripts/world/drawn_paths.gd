class_name DrawnPaths
extends RefCounted
## The cute look's paths as they are drawn (slice 364): where each line runs, how wide it is and
## the doorstep it ends on. RoadSurface bakes this onto the ground, and lamps, signs and scatter
## ask the same data where the path is, so a prop and the path can never disagree.
## Display only. Digging, building and driving read the gameplay lines (PathNetwork), and this
## file adjusts only copies of them. It depends on the layout data alone, never on the world seed,
## the clock or build order.

const FootPaths: GDScript = preload("res://scripts/world/foot_paths.gd")

## Half the width of a short branch to one target.
const SPUR_HALF_M: float = 1.25
## A path is never drawn narrower than this, half across.
const NARROWEST_HALF_M: float = 1.0
## The ground shader wobbles a sandy edge by up to this much.
const WOBBLE_M: float = 0.12
## The straight run before a doorstep.
const LEAD_M: float = 2.4
const APRON_HALF_M: float = 2.0
const APRON_DEPTH_M: float = 1.6
## Short steps where the full depth would reach diggable ground or crowd a bend.
const SHORT_APRON_DEPTH_M: float = 1.0
## A doorstep runs this far under its target, so no rim shows along the shared edge.
const TUCK_M: float = 0.3
## Width is worked out at knots this far apart.
const KNOT_M: float = 3.0
## The stone map stores distances up to this far each side of a paved edge.
const STONE_BAND_M: float = 0.5
## Beyond this from any drawn edge the baked field says only "far".
const FIELD_REACH_M: float = 0.65
## How far off the path a distance is still measured, and the size of the lookup squares.
const FAR_M: float = 8.0
const BUCKET_M: float = 8.0

## One key per drawn path end: "site", or "site/other end" where a site has several doors.
##   at     the middle of the target's edge that the path meets
##   out    the way that edge faces
##   half   half the doorstep's width
##   depth  how far the doorstep comes out from the edge
##   tuck   how far it runs on under the target
##   lead   the straight run before it
##   via    bends that replace the gameplay line's
##   fork   [from, to, axis, value]: leave that gameplay line where it crosses the value,
##          not at the shared junction, so a short branch does not melt into its neighbours
##   cut    the target's own floor, where no path is drawn
static var _targets: Dictionary[String, Dictionary] = {}
static var _key: Array = []
static var _drawn: Array[Array] = []
static var _strokes: Array[Array] = []
static var _field: Image
static var _stone: Image
static var _cuts: Image
static var _protected: Dictionary[Vector2i, bool] = {}
static var _step_list: Array[Dictionary] = []
## Each doorstep's place (x, z) and a bit more than its size, in _step_list's order.
static var _step_reach := PackedVector3Array()
static var _buckets: Dictionary[Vector2i, PackedInt32Array] = {}
## The same drawing as it was by the first, smaller dome (FirstDome): [strokes, buckets, field, steps, step reach].
## Only the day's dealing reads it, so that no find, stone or game on a saved farm shifts.
static var _first: Array = []
## Farther than this from the dome the two drawings are the same, FAR_M off any path included.
const FIRST_NEAR_M: float = 24.0


## Forget everything when the layout table has been read again.
static func _sync() -> void:
	var now: Array[Array] = PathNetwork.lines()
	if is_same(now, _key):
		return
	_key = now
	_targets = _make_targets()
	_protected.clear()
	_buckets.clear()
	_first.clear()
	_field = null
	_stone = null
	_cuts = null
	_drawn.clear()
	_strokes.clear()
	for i: int in now.size():
		_drawn.append(_make_line(i))


static func _edge(box: Rect2, out: Vector2) -> Dictionary:
	return {"at": box.get_center() + out * box.size * 0.5, "out": out, "cut": box}


static func _pad_edge(id: String, out: Vector2, more: Dictionary = {}) -> Dictionary:
	return _edge(LandmarkDressing.footprint(PathNetwork.node_at(id), Vector2.ONE * BiomeData.PAD_HALF_M), out).merged(more)


static func _make_targets(first: bool = false) -> Dictionary[String, Dictionary]:
	var plot := LandmarkDressing.footprint(Vector2.ZERO, Vector2.ONE * BiomeData.PLOT_HALF_M)
	var plot_m: float = BiomeData.PLOT_HALF_M
	var board: Vector2 = PathNetwork.node_at("notice_board")
	var aquifer := Vector2(GameState.AQUIFER_PAD.x, GameState.AQUIFER_PAD.z)
	var mine := Vector2(GameState.MINE_PAD.x, GameState.MINE_PAD.z)
	var ice := Vector2(GameState.ICE_PAD.x, GameState.ICE_PAD.z)
	var valles := Vector2(GameState.VALLES_PAD.x, GameState.VALLES_PAD.z)
	var olympus := Vector2(GameState.OLYMPUS_PAD.x, GameState.OLYMPUS_PAD.z)
	var polar := Vector2(GameState.POLAR_PAD.x, GameState.POLAR_PAD.z)
	var slab: Rect2 = LandmarkDressing.footprint(LandingDressing.SLAB_AT, Vector2.ONE * LandingDressing.SLAB_HALF_M)
	var terminal: Rect2 = LandmarkDressing.footprint(LandingDressing.TERMINAL_AT, LandingDressing.TERMINAL_HALF)
	var ruin: Rect2 = LandmarkDressing.footprint(ColonyRuin.FOOTPRINT_AT, ColonyRuin.FOOTPRINT_HALF)
	var to_aquifer: Vector2 = (PathNetwork.node_at("gate_northwest") - aquifer).normalized()
	var diagonal: Vector2 = Vector2.ONE.normalized()
	var wide: float = 1.0 if first else LabDome.SCALE
	var dome: Rect2 = LandmarkDressing.footprint(FirstDome.CENTER, Vector2.ONE * FirstDome.R) if first \
		else LandmarkDressing.footprint(LabDome.CENTER, Vector2.ONE * LabDome.R)
	return {
		"farm/gate_west": {"at": Vector2(-plot_m, -2.5), "out": Vector2.LEFT, "cut": plot},
		"farm/gate_north": {"at": Vector2(9.4, -plot_m), "out": Vector2.UP, "cut": plot},
		"farm/gate_south": {"at": Vector2(8.0, plot_m), "out": Vector2.DOWN, "cut": plot},
		"farm/works_gate": {"at": Vector2(plot_m, -9.6), "out": Vector2.RIGHT, "cut": plot},
		"cal_lab": {"at": FirstDome.DOOR if first else LandMeasure.AIRLOCK, "out": diagonal, "half": 1.65 * wide, "tuck": 1.2 * wide,
			"cut": dome, "round": true},
		"field_cal_pad": _pad_edge("field_cal_pad", Vector2.RIGHT, {
			"lead": 3.0, "fork": ["gate_south", "lab_yard", 0, 25.2]}),
		"notice_board": _edge(LandmarkDressing.footprint(board, Vector2(1.35, 0.25)), Vector2.DOWN).merged({
			"half": 1.6, "lead": 5.5}),
		# The east-facing deck ends a metre inside the parking trigger.
		"bram_bay": {"at": Vector2(17.5, -2), "out": Vector2.RIGHT, "half": 2.5, "lead": 6.3,
			"cut": Rect2(13.5, -4.4, 4.0, 4.8), "via": []},
		"tunnel_pad": _pad_edge("tunnel_pad", Vector2.DOWN, {"fork": ["farm", "works_gate", 0, 20.5]}),
		"basalt_ridge": _pad_edge("basalt_ridge", Vector2.DOWN, {"lead": 3.0, "via": []}),
		# The pad's fixed sign stands at its east edge, so the branch comes in from the north.
		"lab_quarter": _pad_edge("lab_quarter", Vector2.UP, {"lead": 3.0, "depth": SHORT_APRON_DEPTH_M,
			"fork": ["gate_west", "gate_northwest", 1, PathNetwork.node_at("lab_quarter").y - BiomeData.PAD_HALF_M - 3.0]}),
		"badlands": _pad_edge("badlands", Vector2.LEFT, {"fork": ["wash_fork", "east_hub", 1, 21.0]}),
		"landing_field": _pad_edge("landing_field", Vector2.DOWN),
		"frost_flats": _pad_edge("frost_flats", Vector2.DOWN, {"lead": 1.7, "depth": SHORT_APRON_DEPTH_M}),
		"landing_slab": _edge(slab, Vector2.UP).merged({"depth": SHORT_APRON_DEPTH_M}),
		"shuttle_terminal": _edge(terminal, Vector2.UP).merged({
			"half": 1.5, "depth": SHORT_APRON_DEPTH_M,
			"via": [Vector2(terminal.get_center().x, PathNetwork.node_at("port_gate").y)]}),
		# The hole's rim is round, so any side is square on: the doorstep faces the path and runs
		# in under the rim's widest part.
		"aquifer_pad": {"at": aquifer + to_aquifer * 2.6, "out": to_aquifer, "tuck": 1.5, "depth": SHORT_APRON_DEPTH_M},
		# The doors face the farm, so the branch leaves the trunk south of them and turns in.
		"mine_pad": {"at": mine + Vector2(0.0, 0.3), "out": Vector2.DOWN, "half": 1.95, "lead": 1.6,
			"depth": SHORT_APRON_DEPTH_M, "fork": ["farm", "gate_north", 1, mine.y + 3.0], "via": [mine + Vector2(0.0, 3.0)]},
		"ice_pad": {"at": ice + Vector2(0.0, 2.7), "out": Vector2.DOWN, "tuck": 0.5,
			"depth": SHORT_APRON_DEPTH_M, "fork": ["science_hub", "frost_gate", 0, ice.x]},
		"olympus_pad": {"at": olympus + Vector2(0.0, -0.4), "out": Vector2.UP, "tuck": 0.4, "half": 1.95},
		# These two gates stand end on to their road, so the road runs onto a paved sill that
		# carries both posts.
		"valles_pad": {"at": valles + Vector2(-2.4, 0.0), "out": Vector2.LEFT, "half": 1.6, "tuck": 5.1},
		"polar_pad": {"at": polar + Vector2(2.4, 0.0), "out": Vector2.RIGHT, "half": 1.6, "tuck": 5.1},
		"satellite_relay": {"at": PathNetwork.node_at("satellite_relay") + diagonal * 2.3, "out": diagonal, "half": 1.7, "tuck": 1.0, "lead": 3.5},
		# The last protected ground before the ruin: a paved stop facing it.
		"colony_ruin": {"at": Vector2(PathNetwork.node_at("east_hub").x, ruin.end.y), "out": Vector2.DOWN, "tuck": 0.0, "depth": 1.4},
		# Paved across the parking pad and up to the shed's front steps.
		"the_maybe": {"at": MaybeShed.ENTRANCE_AT + Vector2(2.6, 0.0), "out": Vector2.RIGHT, "lead": 9.0},
	}


## The target a path end meets, with every field filled in, or {} for a plain junction.
static func target(id: String, other: String) -> Dictionary:
	_sync()
	var found: Dictionary = _targets.get(id + "/" + other, _targets.get(id, {}))
	if found.is_empty() and PathNetwork.is_pad(id):
		# A new pad in the layout: meet the side its gameplay line comes from.
		var away: Vector2 = PathNetwork.node_at(other) - PathNetwork.node_at(id)
		var out := Vector2.ZERO
		var axis: int = away.abs().max_axis_index()
		out[axis] = signf(away[axis])
		found = _pad_edge(id, out)
	if found.is_empty():
		return found
	return found.merged({"half": APRON_HALF_M, "depth": APRON_DEPTH_M, "tuck": TUCK_M, "lead": LEAD_M})


## Every doorstep in the layout: the target records plus "id".
static func aprons() -> Array[Dictionary]:
	_sync()
	var out: Array[Dictionary] = []
	for path: Dictionary in PathNetwork.paths():
		for ends: Array in [[path.from, path.to], [path.to, path.from]]:
			var found: Dictionary = target(ends[0], ends[1])
			if not found.is_empty():
				out.append(found.merged({"id": ends[0]}))
	out.append(BurrowEndDoor.doorstep())
	return out


## The drawing's copy of line `index`, from its first end to its last.
static func line(index: int) -> Array[Vector2]:
	_sync()
	return _drawn[index]


static func _make_line(index: int) -> Array[Vector2]:
	var path: Dictionary = PathNetwork.paths()[index]
	var play: Array = PathNetwork.lines()[index]
	var start: Dictionary = target(path.from, path.to)
	var finish: Dictionary = target(path.to, path.from)
	var half: float = half_of(index)
	var out: Array[Vector2] = []
	if start.is_empty():
		out.append(_fork(finish, play[0]))
	else:
		out.append(start.at + start.out * half)
		out.append(start.at + start.out * maxf(start.lead, half + 0.2))
	var bends: Array = finish.get("via", play.slice(1, play.size() - 1))
	for bend: Vector2 in bends:
		out.append(bend)
	if finish.is_empty():
		out.append(play.back())
	else:
		out.append(finish.at + finish.out * maxf(finish.lead, half + 0.2))
		out.append(finish.at + finish.out * half)
	return out


## Where a branch leaves its trunk: the point on the trunk's gameplay line at the given x or z.
static func _fork(found: Dictionary, fallback: Vector2) -> Vector2:
	var fork: Array = found.get("fork", [])
	if fork.is_empty():
		return fallback
	var axis: int = fork[2]
	var value: float = fork[3]
	for i: int in PathNetwork.paths().size():
		var path: Dictionary = PathNetwork.paths()[i]
		if path.from != fork[0] or path.to != fork[1]:
			continue
		var trunk: Array = PathNetwork.lines()[i]
		# Later runs first: a trunk that doubles back is joined nearest its far end.
		for j: int in range(trunk.size() - 2, -1, -1):
			var a: Vector2 = trunk[j]
			var b: Vector2 = trunk[j + 1]
			if (a[axis] - value) * (b[axis] - value) <= 0.0 and a[axis] != b[axis]:
				return a.lerp(b, (value - a[axis]) / (b[axis] - a[axis]))
	return fallback


## A trunk's half width, or a short branch's.
static func half_of(index: int) -> float:
	var path: Dictionary = PathNetwork.paths()[index]
	var branch: bool = PathNetwork.is_pad(path.to) or path.to in ["cal_lab", "field_cal_pad", "shuttle_terminal", "bram_bay", "notice_board"]
	return SPUR_HALF_M if branch else BiomeData.ROAD_HALF_M


# --- Ground the rules protect. ---

## Whether nobody can dig `cell` in any world: the same checks as Terrain.dig_problem, less the
## rocks and clutter, which move with the seed. The drawing fits inside this ground; it never adds to it.
static func is_protected(cell: Vector2i) -> bool:
	if not _protected.has(cell):
		_protected[cell] = not Terrain.can_dig(cell) or BiomeMarkers.is_blocked_cell(cell) \
			or BiomeMarkers.is_pad_cell(cell) \
			or BiomeData.is_road_cell(cell) or BiomeData.is_plaza_cell(cell) \
			or BurrowEndDoor.on_footprint(cell)
	return _protected[cell]


## How far `at` is from the nearest ground someone may dig, up to one cell.
static func protected_m(at: Vector2) -> float:
	var home: Vector2i = Terrain.cell_at(at)
	if not is_protected(home):
		return 0.0
	var nearest: float = Terrain.CELL_M
	for dz: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var cell := home + Vector2i(dx, dz)
			if not is_protected(cell):
				var low: Vector2 = Vector2(cell) * Terrain.CELL_M
				nearest = minf(nearest, at.distance_to(at.clamp(low, low + Vector2.ONE * Terrain.CELL_M)))
	return nearest


## The path as [from, to, half width at from, half width at to] pieces: narrowed smoothly where the
## protected strip is narrow, and full width on.
static func strokes() -> Array[Array]:
	_sync()
	if not _strokes.is_empty():
		return _strokes
	# Burrow End's footpath (slice 510) comes last. It is no road, so the network doesn't know it.
	for i: int in _drawn.size() + 1:
		var footpath: bool = i == _drawn.size()
		var half: float = SPUR_HALF_M if footpath else half_of(i)
		var knots: Array[Vector2] = []
		var rows: Array[Array] = RoadSurface._rounded_samples(BurrowEndDoor.path_line() if footpath else _drawn[i], true)
		for j: int in rows.size() - 1:
			var a: Vector2 = rows[j][0]
			var b: Vector2 = rows[j + 1][0]
			var count: int = maxi(1, roundi(a.distance_to(b) / KNOT_M))
			for k: int in count:
				knots.append(a.lerp(b, float(k) / count))
		knots.append(rows.back()[0])
		# Each knot takes the narrowest place on either side of it.
		var room := PackedFloat32Array()
		for j: int in knots.size() - 1:
			var narrow: float = half
			var steps: int = maxi(1, ceili(knots[j].distance_to(knots[j + 1]) / 0.75))
			for k: int in steps + 1:
				narrow = minf(narrow, protected_m(knots[j].lerp(knots[j + 1], float(k) / steps)) - WOBBLE_M)
			room.append(maxf(NARROWEST_HALF_M, narrow))
		for j: int in room.size():
			var from: float = minf(room[j], room[maxi(0, j - 1)])
			var to: float = minf(room[j], room[mini(room.size() - 1, j + 1)])
			_strokes.append([knots[j], knots[j + 1], from, to])
	return _strokes


# --- The drawing itself. ---

static func plaza_m(plaza: Dictionary) -> float:
	return maxf(2.0 * BiomeData.ROAD_HALF_M, StationLayout.plaza_radius(plaza) * 0.625)


## How far inside a doorstep `at` is (negative outside).
static func apron_inset(apron: Dictionary, at: Vector2) -> float:
	var out: Vector2 = apron.out
	var from: Vector2 = at - apron.at
	var across: float = absf(from.dot(out.orthogonal())) - apron.half
	var along: float = absf(from.dot(out) - (apron.depth - apron.tuck) * 0.5) - (apron.depth + apron.tuck) * 0.5
	return -(Vector2(maxf(across, 0.0), maxf(along, 0.0)).length() + minf(maxf(across, along), 0.0))


## Signed depth inside the drawn path (roads, plazas and doorsteps), in metres: positive on it,
## negative off it, never less than -FAR_M. Targets' own floors count as path.
static func road_inset(at: Vector2) -> float:
	var field: Image = field_image()
	var spot := Vector2i(((at + RoadSurface.ORIGIN) * RoadSurface.SCALE).floor())
	if spot.x >= 0 and spot.y >= 0 and spot.x < RoadSurface.SIDE and spot.y < RoadSurface.SIDE:
		var near: float = _smooth(field, at)
		if near > -FIELD_REACH_M:
			return near
	# Too far out for the baked strip: measure the shapes themselves.
	var best: float = -FAR_M
	for i: int in _buckets.get(Vector2i((at / BUCKET_M).floor()), PackedInt32Array()):
		var piece: Array = _strokes[i]
		best = maxf(best, stroke_inset(at, piece[0], piece[1], piece[2], piece[3]))
	for plaza: Dictionary in StationLayout.plazas():
		best = maxf(best, plaza_m(plaza) - at.distance_to(StationLayout.point(plaza.at)))
	for i: int in _step_list.size():
		# Nowhere is further inside a doorstep than its size less the way to it, so most are
		# passed over without measuring them.
		var step: Vector3 = _step_reach[i]
		if step.z - at.distance_to(Vector2(step.x, step.y)) > best:
			best = maxf(best, apron_inset(_step_list[i], at))
	return minf(best, -FIELD_REACH_M)


static func inset_at(at: Vector2) -> float:
	var road: float = road_inset(at)
	return maxf(road, FootPaths.inset(at))


## The one shared check: is `at` on the drawn path, or within `margin_m` of it?
static func on_drawn_path(at: Vector2, margin_m: float = 0.0) -> bool:
	return inset_at(at) > -margin_m


## on_drawn_path for whatever is dealt or scattered over the farm. See dealt_inset.
static func on_dealt_path(at: Vector2, margin_m: float = 0.0) -> bool:
	return dealt_inset(at) > -margin_m


## inset_at for whatever is dealt or scattered over the farm: by the lab it goes by the path as it was
## drawn to the first dome's door. The real path only differs in front of the real door. That is road
## ground, where nothing is dealt anyway.
static func dealt_inset(at: Vector2, walks: bool = true) -> float:
	if at.distance_to(LabDome.CENTER) > FIRST_NEAR_M:
		return inset_at(at) if walks else road_inset(at)
	field_image()
	if _first.is_empty():
		_bake_first()
	_swap_first()
	var inset: float = inset_at(at) if walks else road_inset(at)
	_swap_first()
	return inset


static func _swap_first() -> void:
	var now: Array = [_strokes, _buckets, _field, _step_list, _step_reach]
	_strokes = _first[0]
	_buckets = _first[1]
	_field = _first[2]
	_step_list = _first[3]
	_step_reach = _first[4]
	_first = now


static func _bake_first() -> void:
	var real: Array = [_targets, _drawn, _stone, _cuts]
	var strokes_then: Array[Array] = []
	var buckets_then: Dictionary[Vector2i, PackedInt32Array] = {}
	var steps_then: Array[Dictionary] = []
	_first = [strokes_then, buckets_then, null, steps_then, PackedVector3Array()]
	_targets = _make_targets(true)
	_drawn = []
	for i: int in real[1].size():
		_drawn.append(_make_line(i))
	_swap_first()
	_bake()
	_swap_first()
	_targets = real[0]
	_drawn = real[1]
	_stone = real[2]
	_cuts = real[3]


static func stroke_inset(at: Vector2, a: Vector2, b: Vector2, from: float, to: float) -> float:
	var span: Vector2 = b - a
	var t: float = clampf((at - a).dot(span) / maxf(span.length_squared(), 0.000001), 0.0, 1.0)
	return lerpf(from, to, t) - at.distance_to(a + span * t)


## The baked field between texel middles, as the shader reads it.
static func _smooth(field: Image, at: Vector2) -> float:
	var grid: Vector2 = (at + RoadSurface.ORIGIN) * RoadSurface.SCALE - Vector2.ONE * 0.5
	var low := Vector2i(grid.floor())
	var part: Vector2 = grid - Vector2(low)
	var top := Vector2i.ONE * (RoadSurface.SIDE - 1)
	var value: float = 0.0
	for dz: int in 2:
		for dx: int in 2:
			var share: float = (part.x if dx == 1 else 1.0 - part.x) * (part.y if dz == 1 else 1.0 - part.y)
			value += share * field.get_pixelv((low + Vector2i(dx, dz)).clamp(Vector2i.ZERO, top)).r
	return value * 2.0 - 1.0


## The baked distance field: red is the inset in metres over -1..1.
static func field_image() -> Image:
	_sync()
	if _field == null:
		_bake()
	return _field


## Stone paving: red is the depth inside a paved edge over -STONE_BAND_M..STONE_BAND_M,
## green the nearness to a plaza's middle in metres.
static func stone_image() -> Image:
	field_image()
	return _stone


## The targets' own floors, where no path is drawn.
static func cut_image() -> Image:
	field_image()
	return _cuts


static func _bake() -> void:
	var side: int = RoadSurface.SIDE
	var scale: int = RoadSurface.SCALE
	var field := PackedFloat32Array()
	field.resize(side * side)
	field.fill(-3.0)
	var active := PackedInt32Array()
	_cuts = Image.create_empty(side, side, false, Image.FORMAT_R8)
	_stone = Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	_step_list = aprons()
	_step_reach.clear()
	for apron: Dictionary in _step_list:
		_step_reach.append(Vector3(apron.at.x, apron.at.y, apron.half + apron.depth + apron.tuck + 0.01))
	var pieces: Array[Array] = strokes()
	for i: int in pieces.size():
		var piece: Array = pieces[i]
		RoadSurface._stroke(field, active, piece[0], piece[1], piece[2], piece[3])
		var low := Vector2i((((piece[0] as Vector2).min(piece[1]) - Vector2.ONE * FAR_M) / BUCKET_M).floor())
		var high := Vector2i((((piece[0] as Vector2).max(piece[1]) + Vector2.ONE * FAR_M) / BUCKET_M).floor())
		for z: int in range(low.y, high.y + 1):
			for x: int in range(low.x, high.x + 1):
				var bucket: PackedInt32Array = _buckets.get(Vector2i(x, z), PackedInt32Array())
				bucket.append(i)
				_buckets[Vector2i(x, z)] = bucket
	for plaza: Dictionary in StationLayout.plazas():
		var at: Vector2 = StationLayout.point(plaza.at)
		var radius: float = plaza_m(plaza)
		RoadSurface._stroke(field, active, at, at, radius)
		_pave(at, radius + STONE_BAND_M, func(p: Vector2) -> float: return radius - p.distance_to(at), at)
	for apron: Dictionary in _step_list:
		var middle: Vector2 = apron.at + apron.out * (apron.depth - apron.tuck) * 0.5
		var reach: float = Vector2(apron.half, (apron.depth + apron.tuck) * 0.5).length()
		var inset: Callable = func(p: Vector2) -> float: return apron_inset(apron, p)
		_step(field, active, middle, reach + RoadSurface.FILLET_M + 0.5, inset)
		_pave(middle, reach + STONE_BAND_M, inset)
		if apron.has("cut"):
			_cut(apron.cut, apron.get("round", false))
	FootPaths.bake(_stone)
	_field = RoadSurface.close_field(field, active)


## One doorstep's box into the field, alongside RoadSurface._stroke's capsules.
static func _step(field: PackedFloat32Array, active: PackedInt32Array, middle: Vector2, reach: float, inset: Callable) -> void:
	var side: int = RoadSurface.SIDE
	var band: float = -RoadSurface.FILLET_M - 1.0 / RoadSurface.SCALE
	var low := Vector2i(((middle + RoadSurface.ORIGIN - Vector2.ONE * reach) * RoadSurface.SCALE).floor()).maxi(0)
	var high := Vector2i(((middle + RoadSurface.ORIGIN + Vector2.ONE * reach) * RoadSurface.SCALE).ceil()).mini(side)
	for z: int in range(low.y, high.y):
		for x: int in range(low.x, high.x):
			var depth: float = inset.call((Vector2(x, z) + Vector2.ONE * 0.5) / RoadSurface.SCALE - RoadSurface.ORIGIN)
			var i: int = z * side + x
			if depth > field[i]:
				if field[i] < band and depth >= band:
					active.append(i)
				field[i] = depth


## Paints one paved shape into the stone map, with the inlay nearness round `inlay`.
static func _pave(middle: Vector2, reach: float, inset: Callable, inlay: Vector2 = Vector2.INF) -> void:
	var low := Vector2i(((middle + RoadSurface.ORIGIN - Vector2.ONE * reach) * RoadSurface.SCALE).floor()).maxi(0)
	var high := Vector2i(((middle + RoadSurface.ORIGIN + Vector2.ONE * reach) * RoadSurface.SCALE).ceil()).mini(RoadSurface.SIDE)
	for z: int in range(low.y, high.y):
		for x: int in range(low.x, high.x):
			var at: Vector2 = (Vector2(x, z) + Vector2.ONE * 0.5) / RoadSurface.SCALE - RoadSurface.ORIGIN
			var depth: float = inset.call(at)
			if depth <= -STONE_BAND_M:
				continue
			var was: Color = _stone.get_pixel(x, z)
			var near: float = 0.0 if inlay == Vector2.INF else maxf(0.0, 1.0 - at.distance_to(inlay))
			_stone.set_pixel(x, z, Color(maxf(was.r, minf(1.0, 0.5 + depth * 0.5 / STONE_BAND_M)), maxf(was.g, near), 0.0, 0.0))


## Rounded inwards, so a path always reaches its target.
static func _cut(box: Rect2, dome: bool) -> void:
	var low := Vector2i(((box.position + RoadSurface.ORIGIN) * RoadSurface.SCALE).ceil())
	var high := Vector2i(((box.end + RoadSurface.ORIGIN) * RoadSurface.SCALE).floor())
	if not dome:
		_cuts.fill_rect(Rect2i(low, high - low), Color.WHITE)
		return
	# The cylindrical lab leaves room for the diagonal vestibule.
	for z: int in range(low.y, high.y):
		for x: int in range(low.x, high.x):
			var at := (Vector2(x, z) + Vector2.ONE * 0.5) / RoadSurface.SCALE - RoadSurface.ORIGIN
			if at.distance_to(box.get_center()) <= box.size.x * 0.5:
				_cuts.set_pixel(x, z, Color.WHITE)
