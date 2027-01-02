extends RefCounted
## Footways share the ground material, never the vehicle network or its reserved cells.

const HALF_M: float = 0.55
## The long country trails: a gravel lane, and a faint one that hardly anybody walks. Half the width of each.
const LANE_HALF_M: float = 0.8
const FAINT_HALF_M: float = 0.5
## The most paint a faint trail gets, so the ground shows through it in places.
const FAINT_PAINT: float = 0.49
## The most a bend is cut back on each side.
const BEND_M: float = 2.5
static var _near: Dictionary[Vector2i, Array] = {}
static var _key: Array = []
static var _lines: Dictionary[String, Array] = {}
static var _trails: Dictionary[String, Array] = {}
static var _trail_rows: Dictionary[String, Dictionary] = {}
## Every piece of a trail as [from, to, half width], under each bucket it comes near.
static var _trails_near: Dictionary[Vector2i, Array] = {}


static func lines() -> Dictionary[String, Array]:
	var roads: Array = PathNetwork.lines()
	if not is_same(_key, roads):
		_key = roads
		_lines = read(StationLayout._table().get("foot_paths"))
		_lines.make_read_only()
		_near.clear()
		for line: Array in _lines.values():
			_index(line, HALF_M, _near)
	return _lines


static func _index(line: Array, half: float, near: Dictionary[Vector2i, Array]) -> void:
	for i: int in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		var reach: Vector2 = Vector2.ONE * (DrawnPaths.FAR_M + half)
		var low := Vector2i(((a.min(b) - reach) / DrawnPaths.BUCKET_M).floor())
		var high := Vector2i(((a.max(b) + reach) / DrawnPaths.BUCKET_M).floor())
		for z: int in range(low.y, high.y + 1):
			for x: int in range(low.x, high.x + 1):
				near.get_or_add(Vector2i(x, z), []).append([a, b, half])


static func inset(at: Vector2) -> float:
	lines()  # Re-reads the trails first if the roads changed under it.
	var best: float = -DrawnPaths.FAR_M
	for piece: Array in _near.get(Vector2i((at / DrawnPaths.BUCKET_M).floor()), []):
		best = maxf(best, HALF_M - BiomeData.segment_gap(at, piece[0], piece[1]))
	return best


## The country trails of slice 1254. They are paint and nothing else: the rules that deal finds, set posts and
## time the wheels ask lines() and inset(), and never see these, so old farms keep everything where it was.
static func trails() -> Dictionary[String, Array]:
	if _trails.is_empty():
		var rows: Variant = StationLayout._table().get("trails")
		_trails = read(rows)
		for id: String in _trails:
			_trails[id] = _rounded(_trails[id])
		_trails.make_read_only()
		for id: String in _trails:
			for row: Dictionary in rows:
				if row.id == id:
					_trail_rows[id] = row
			_index(_trails[id], FAINT_HALF_M if _trail_rows[id].get("faint") == true else LANE_HALF_M, _trails_near)
	return _trails


## Nobody walks in straight lines with sharp corners: every bend is cut twice, and the ends stay put.
static func _rounded(line: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	out.assign(line)
	for again: int in 2:
		var next: Array[Vector2] = [out[0]]
		for i: int in range(1, out.size() - 1):
			for other: Vector2 in [out[i - 1], out[i + 1]]:
				next.append(out[i].move_toward(other, minf(BEND_M, out[i].distance_to(other) * 0.25)))
		next.append(out[-1])
		out = next
	out.make_read_only()
	return out


static func is_faint(id: String) -> bool:
	return trails().has(id) and _trail_rows[id].get("faint") == true


static func trail_half(id: String) -> float:
	return FAINT_HALF_M if is_faint(id) else LANE_HALF_M


## Metres inside the nearest country trail, below zero outside. Only for how things look.
static func trail_inset(at: Vector2) -> float:
	var best: float = -DrawnPaths.FAR_M
	trails()
	for piece: Array in _trails_near.get(Vector2i((at / DrawnPaths.BUCKET_M).floor()), []):
		best = maxf(best, piece[2] - BiomeData.segment_gap(at, piece[0], piece[1]))
	return best


static func _point(value: Variant) -> Vector2:
	if value is String and not value.is_empty():
		return PathNetwork.node_at(value)
	return StationLayout.point(value) if value is Array and value.size() == 2 else Vector2.INF


## Reject the whole optional list if a branch can't meet its neighbours.
static func read(raw: Variant) -> Dictionary[String, Array]:
	var out: Dictionary[String, Array] = {}
	if not raw is Array:
		return out
	for row: Variant in raw:
		if not row is Dictionary or not row.get("id") is String or row.id.is_empty() or out.has(row.id):
			return {}
		if not PathNetwork._valid_via(row.get("via")):
			return {}
		var line: Array[Vector2] = []
		for value: Variant in [row.get("from")] + row.via + [row.get("to")]:
			var at: Vector2 = _point(value)
			if not at.is_finite() or maxf(absf(at.x), absf(at.y)) >= Terrain.HALF_M:
				return {}
			if not line.is_empty() and at.is_equal_approx(line.back()):
				return {}
			line.append(at)
		line.make_read_only()
		out[row.id] = line
	return out


## The paving map's spare channels carry distance to the trail and flat stones.
static func bake(image: Image) -> void:
	for line: Array in lines().values():
		var fork: bool = false
		for branch: Array in _lines.values():
			if not is_same(branch, line) and line.front() in branch:
				fork = true
		_paint(image, line, HALF_M, 1.0, fork)
	for id: String in trails():
		_paint(image, _trails[id], trail_half(id), FAINT_PAINT if is_faint(id) else 1.0, false)


## Measure along the whole line so a bend doesn't restart the pattern.
static func _paint(image: Image, line: Array, half_m: float, most: float, fork: bool) -> void:
	var scale: int = RoadSurface.SCALE
	var reach: float = half_m + 0.4
	var walked: float = 0.0
	for i: int in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		var low := Vector2i(((a.min(b) + RoadSurface.ORIGIN - Vector2.ONE * (reach + 0.05)) * scale).floor()).maxi(0)
		var high := Vector2i(((a.max(b) + RoadSurface.ORIGIN + Vector2.ONE * (reach + 0.05)) * scale).ceil()).mini(image.get_width())
		var way: Vector2 = a.direction_to(b)
		var length: float = a.distance_to(b)
		for z: int in range(low.y, high.y):
			for x: int in range(low.x, high.x):
				var delta: Vector2 = (Vector2(x, z) + Vector2.ONE * 0.5) / scale - RoadSurface.ORIGIN - a
				var along: float = clampf(delta.dot(way), 0.0, length)
				var gap: float = (delta - way * along).length()
				if gap > reach:
					continue
				var tint: Color = image.get_pixel(x, z)
				tint.b = maxf(tint.b, minf(most, reach - gap))
				var run: float = walked + along
				var side: float = delta.cross(way) + 0.12 * sin(run * 3.4)
				var stone: float = Vector2(side, fposmod(run + 0.35, 3.7) - 0.9).length()
				if fork and i == 0:
					tint.a = maxf(tint.a, 1.0 - smoothstep(0.16, 0.4, delta.length()))
				# A faint trail has no laid stones.
				if most >= 1.0 and along > 0.0 and along < length:
					tint.a = maxf(tint.a, 1.0 - smoothstep(0.1, 0.35, stone))
				image.set_pixel(x, z, tint)
		walked += length
