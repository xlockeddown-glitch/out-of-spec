extends RefCounted
## Footways share the ground material, never the vehicle network or its reserved cells.

const HALF_M: float = 0.55
static var _near: Dictionary[Vector2i, Array] = {}
static var _key: Array = []
static var _lines: Dictionary[String, Array] = {}


static func lines() -> Dictionary[String, Array]:
	var roads: Array = PathNetwork.lines()
	if not is_same(_key, roads):
		_key = roads
		_lines = read(StationLayout._table().get("foot_paths"))
		_lines.make_read_only()
		_near.clear()
		for line: Array in _lines.values():
			for i: int in line.size() - 1:
				var a: Vector2 = line[i]
				var b: Vector2 = line[i + 1]
				var reach: Vector2 = Vector2.ONE * (DrawnPaths.FAR_M + HALF_M)
				var low := Vector2i(((a.min(b) - reach) / DrawnPaths.BUCKET_M).floor())
				var high := Vector2i(((a.max(b) + reach) / DrawnPaths.BUCKET_M).floor())
				for z: int in range(low.y, high.y + 1):
					for x: int in range(low.x, high.x + 1):
						_near.get_or_add(Vector2i(x, z), []).append([a, b])
	return _lines


static func inset(at: Vector2) -> float:
	lines()  # Re-reads the trails first if the roads changed under it.
	var best: float = -DrawnPaths.FAR_M
	for piece: Array in _near.get(Vector2i((at / DrawnPaths.BUCKET_M).floor()), []):
		best = maxf(best, HALF_M - BiomeData.segment_gap(at, piece[0], piece[1]))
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
## Measure along the whole line so a bend doesn't restart the pattern.
static func bake(image: Image) -> void:
	var scale: int = RoadSurface.SCALE
	for line: Array in lines().values():
		var fork: bool = false
		for branch: Array in _lines.values():
			if not is_same(branch, line) and line.front() in branch:
				fork = true
		var walked: float = 0.0
		for i: int in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var low := Vector2i(((a.min(b) + RoadSurface.ORIGIN - Vector2.ONE) * scale).floor()).maxi(0)
			var high := Vector2i(((a.max(b) + RoadSurface.ORIGIN + Vector2.ONE) * scale).ceil()).mini(image.get_width())
			var way: Vector2 = a.direction_to(b)
			var length: float = a.distance_to(b)
			for z: int in range(low.y, high.y):
				for x: int in range(low.x, high.x):
					var delta: Vector2 = (Vector2(x, z) + Vector2.ONE * 0.5) / scale - RoadSurface.ORIGIN - a
					var along: float = clampf(delta.dot(way), 0.0, length)
					var gap: float = (delta - way * along).length()
					if gap > 0.95:
						continue
					var tint: Color = image.get_pixel(x, z)
					tint.b = maxf(tint.b, HALF_M - gap + 0.4)
					var run: float = walked + along
					var side: float = delta.cross(way) + 0.12 * sin(run * 3.4)
					var stone: float = Vector2(side, fposmod(run + 0.35, 3.7) - 0.9).length()
					if fork and i == 0:
						tint.a = maxf(tint.a, 1.0 - smoothstep(0.16, 0.4, delta.length()))
					if along > 0.0 and along < length:
						tint.a = maxf(tint.a, 1.0 - smoothstep(0.1, 0.35, stone))
					image.set_pixel(x, z, tint)
			walked += length
