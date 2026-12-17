class_name RoadSurface
extends Node3D
## A crisp road surface (slice 317): one flat-coloured ribbon along every road line
## (BiomeData.road_lines()), so a road reads with sharp edges at any zoom instead of the
## 1 m vertex-colour blur under it. Across the road, from the middle out: the sand body,
## a darker edge line just inside each edge, and a lighter kerb strip just outside it.
## Each band has its own vertices, so the colours meet in a hard line.
## The ribbon follows the ground (Terrain.height) every STEP_M along and at most STEP_M
## across, lifted a few cm so it never z-fights; where two roads meet the bodies sit
## highest, so one road's body covers the other's lines.
## Display only: no collision, no shadows, no height change, nothing saved or sent. It
## uses the ground's own material, so it lights and takes the season tint like the ground.
## A quad over a dug cell is left out, so a pit beside the road shows as a pit.
## All sizes and colours [PLACEHOLDER].

const STEP_M: float = 0.5
const EDGE_LINE_M: float = 0.15
const KERB_M: float = 0.25
## How far each band sits over the ground.
const BODY_LIFT_M: float = 0.05
const LINE_LIFT_M: float = 0.045
const KERB_LIFT_M: float = 0.035
## Vertex colours in the ground's own space (TerrainGround tints, times the shader base).
## Zero alpha keeps the ground shader's surface detail off every band.
const BODY_TINT: Color = TerrainGround.ROAD_TINT
const LINE_TINT := Color(0.56, 0.42, 0.24, 0.0)
const KERB_TINT := Color(0.84, 0.72, 0.5, 0.0)
## The sharpest corner mitre stretch at a waypoint.
const MITRE_MAX: float = 1.4

## The ground's material; left empty, the sibling Ground's is used.
var material: Material

var _dug: Dictionary[Vector2i, int] = {}
var _lines: Array[Array] = []


## The bands across a road as [from, to, lift, tint], from one side to the other.
static func bands() -> Array[Array]:
	var half: float = BiomeData.ROAD_HALF_M
	var inner: float = half - EDGE_LINE_M
	return [
		[-half - KERB_M, -half, KERB_LIFT_M, KERB_TINT],
		[-half, -inner, LINE_LIFT_M, LINE_TINT],
		[-inner, inner, BODY_LIFT_M, BODY_TINT],
		[inner, half, LINE_LIFT_M, LINE_TINT],
		[half, half + KERB_M, KERB_LIFT_M, KERB_TINT],
	]


## How far the ribbon reaches from a road line.
static func reach_m() -> float:
	return BiomeData.ROAD_HALF_M + KERB_M


## The across offsets of every column edge, band by band (each band split to <= STEP_M).
static func _columns(band: Array) -> PackedFloat32Array:
	var from: float = band[0]
	var to: float = band[1]
	var count: int = maxi(1, ceili((to - from) / STEP_M - 0.001))
	var out := PackedFloat32Array()
	for k: int in count + 1:
		out.append(lerpf(from, to, float(k) / count))
	return out


## A line resampled every STEP_M or less, keeping its waypoints, as [point, side] pairs:
## `side` is the unit across vector, stretched at a waypoint so the bands keep their width.
static func samples(line: Array) -> Array[Array]:
	var out: Array[Array] = []
	var count: int = line.size()
	if count < 2:
		return out
	for i: int in count - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		var steps: int = maxi(1, ceili(a.distance_to(b) / STEP_M))
		var last: int = steps if i == count - 2 else steps - 1
		for k: int in range(0, last + 1):
			var at: Vector2 = a.lerp(b, float(k) / steps)
			var side: Vector2 = (b - a).normalized().orthogonal()
			if k == 0 and i > 0:
				side = _mitre(line[i - 1], a, b)
			out.append([at, side])
	return out


static func _mitre(before: Vector2, at: Vector2, after: Vector2) -> Vector2:
	var one: Vector2 = (at - before).normalized().orthogonal()
	var two: Vector2 = (after - at).normalized().orthogonal()
	var middle: Vector2 = (one + two).normalized()
	if middle == Vector2.ZERO:
		return two
	return middle / maxf(middle.dot(two), 1.0 / MITRE_MAX)


## The shown ground's height at `at`: TerrainGround's own triangles over its 1 m points
## (each square split from (x+1, z) to (x, z+1)), so the lift is measured from the
## surface actually drawn. `cache` keeps point heights between calls.
static func ground_m(at: Vector2, dug: Dictionary[Vector2i, int], cache: Dictionary[Vector2i, float]) -> float:
	var inside: Vector2 = at.clampf(-Terrain.HALF_M, Terrain.HALF_M)
	var low := Vector2i(inside.floor()).mini(Terrain.HALF_M - 1)
	var t: Vector2 = inside - Vector2(low)
	var h00: float = _point_m(low, dug, cache)
	var h10: float = _point_m(low + Vector2i(1, 0), dug, cache)
	var h01: float = _point_m(low + Vector2i(0, 1), dug, cache)
	if t.x + t.y <= 1.0:
		return h00 + t.x * (h10 - h00) + t.y * (h01 - h00)
	var h11: float = _point_m(low + Vector2i.ONE, dug, cache)
	return h11 + (1.0 - t.x) * (h01 - h11) + (1.0 - t.y) * (h10 - h11)


static func _point_m(point: Vector2i, dug: Dictionary[Vector2i, int], cache: Dictionary[Vector2i, float]) -> float:
	if not cache.has(point):
		cache[point] = Terrain.height(Vector2(point), dug)
	return cache[point]


## The biome marker pads a road ends on. Their slab tops ride only BiomeMarkers.SLAB_LIFT_M
## over the ground, under the ribbon, so the ribbon stops at their edge.
static func pad_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for id: StringName in BiomeMarkers.spoke_ids():
		out.append(LandmarkDressing.footprint(BiomeData.marker(id), Vector2.ONE * BiomeData.PAD_HALF_M))
	return out


## One road line's ribbon, its quads over `dug` cells or a marker pad left out. Null when
## nothing shows.
static func line_mesh(line: Array, dug: Dictionary[Vector2i, int]) -> ArrayMesh:
	var rows: Array[Array] = samples(line)
	if rows.size() < 2:
		return null
	var cache: Dictionary[Vector2i, float] = {}
	var bounds := Rect2(line[0], Vector2.ZERO)
	for point: Vector2 in line:
		bounds = bounds.expand(point)
	bounds = bounds.grow(reach_m() * MITRE_MAX)
	var pads: Array[Rect2] = []
	for pad: Rect2 in pad_rects():
		if pad.intersects(bounds, true):
			pads.append(pad)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	for band: Array in bands():
		var across: PackedFloat32Array = _columns(band)
		var lift: float = band[2]
		var tint: Color = band[3]
		var previous := PackedVector3Array()
		for row: Array in rows:
			var at: Vector2 = row[0]
			var side: Vector2 = row[1]
			var current := PackedVector3Array()
			for s: float in across:
				var flat: Vector2 = at + side * s
				current.append(Vector3(flat.x, ground_m(flat, dug, cache) + lift, flat.y))
			if not previous.is_empty():
				for k: int in across.size() - 1:
					var made: Array[Vector3] = _quad(previous[k], previous[k + 1], current[k], current[k + 1], dug, pads)
					for m: int in range(0, made.size(), 2):
						points.append(made[m])
						normals.append(made[m + 1])
						tints.append(tint)
			previous = current
	if points.is_empty():
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = tints
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## A quad's two triangles as [point, normal] pairs, wound to face up; none over a dug
## cell or a pad.
static func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		dug: Dictionary[Vector2i, int], pads: Array[Rect2]) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for corner: Vector3 in [a, b, c, d]:
		var flat := Vector2(corner.x, corner.z)
		if not dug.is_empty() and dug.has(Terrain.cell_at(flat)):
			return out
		for pad: Rect2 in pads:
			if pad.has_point(flat):
				return out
	for tri: Array in [[a, b, c], [c, b, d]]:
		var p: Vector3 = tri[0]
		var q: Vector3 = tri[1]
		var r: Vector3 = tri[2]
		var up: Vector3 = (q - p).cross(r - p)
		if up.length_squared() < 1e-10:
			continue
		# Godot's front face winds clockwise seen from outside: the face looks up.
		if up.y > 0.0:
			var swap: Vector3 = q
			q = r
			r = swap
			up = -up
		var normal: Vector3 = -up.normalized()
		for v: Vector3 in [p, q, r]:
			out.append(v)
			out.append(normal)
	return out


func _ready() -> void:
	if material == null:
		var ground := get_parent().get_node_or_null("Ground") as TerrainGround
		if ground != null:
			material = ground.material
	if material == null:
		var plain := StandardMaterial3D.new()
		plain.vertex_color_use_as_albedo = true
		plain.roughness = 1.0
		material = plain
	_lines = BiomeData.road_lines()
	_dug = GameState.dug.duplicate()
	for i: int in _lines.size():
		_build(i)
	GameState.terrain_changed.connect(_on_terrain_changed)


func _build(index: int) -> void:
	var label: String = "Road_%d" % index
	var old: Node = get_node_or_null(label)
	if old != null:
		remove_child(old)
		old.free()
	var mesh: ArrayMesh = line_mesh(_lines[index], _dug)
	if mesh == null:
		return
	var ribbon := MeshInstance3D.new()
	ribbon.name = label
	ribbon.mesh = mesh
	ribbon.material_override = material
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ribbon)


## Rebuilds only the lines that pass near a cell whose digging changed.
func _on_terrain_changed() -> void:
	var now: Dictionary[Vector2i, int] = GameState.dug.duplicate()
	var changed: Array[Vector2i] = []
	for cell: Vector2i in now:
		if _dug.get(cell, 0) != now[cell]:
			changed.append(cell)
	for cell: Vector2i in _dug:
		if not now.has(cell):
			changed.append(cell)
	_dug = now
	if changed.is_empty():
		return
	var reach: float = reach_m() + Terrain.CELL_M * 2.0
	for i: int in _lines.size():
		var line: Array = _lines[i]
		for cell: Vector2i in changed:
			var middle: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
			if BiomeData._gap_to(middle, [line]) <= reach:
				_build(i)
				break
