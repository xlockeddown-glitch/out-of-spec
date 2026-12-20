class_name RoadSurface
extends Node3D
## Cute play bakes one distance field onto the ground. The original look
## and shaderless previews use ribbons.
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

## A quarter-metre field on the ground itself. Expand every stroke by 0.7 m,
## union them, then roll that radius back inside the exposed outline.
const SCALE: int = 4
const SIDE: int = 2 * Terrain.HALF_M * SCALE
const FILLET_M: float = 0.7
const ORIGIN := Vector2.ONE * Terrain.HALF_M
const SWEEP: int = ceili((FILLET_M + 0.5) * SCALE)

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
const RIM_AT_M: float = BiomeData.ROAD_HALF_M * 0.84
const BODY_AT_M: float = BiomeData.ROAD_HALF_M * (1.16 / 1.5)
const CAP_STEPS: int = 6
## The sharpest corner mitre stretch at a waypoint.
const MITRE_MAX: float = 1.4

## The ground's material; left empty, the sibling Ground's is used.
var material: Material
var _ground: TerrainGround
var _cute: bool
var _cuts: Image
var _mask: ImageTexture

var _dug: Dictionary[Vector2i, int] = {}
var _lines: Array[Array] = []


## The bands across a road as [from, to, lift, tint], from one side to the other.
static func bands(cute: bool) -> Array[Array]:
	var half: float = BiomeData.ROAD_HALF_M
	if cute:
		return [[-half, half, BODY_LIFT_M, CuteLook.SAND.srgb_to_linear()]]
	var inner: float = half - EDGE_LINE_M
	return [
		[-half - KERB_M, -half, KERB_LIFT_M, KERB_TINT],
		[-half, -inner, LINE_LIFT_M, LINE_TINT],
		[-inner, inner, BODY_LIFT_M, BODY_TINT],
		[inner, half, LINE_LIFT_M, LINE_TINT],
		[half, half + KERB_M, KERB_LIFT_M, KERB_TINT],
	]


## BiomeData.segment_gap clamps to both endpoints, so the half-width clearance
## around a finite segment already includes both semicircular caps.
static func reach_m(cute: bool) -> float:
	return BiomeData.ROAD_HALF_M if cute else BiomeData.ROAD_HALF_M + KERB_M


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
static func samples(line: Array, cute: bool) -> Array[Array]:
	var out: Array[Array] = []
	if cute:
		return _rounded_samples(line)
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


## Tangent arcs trimmed to leave room for the next bend on short segments.
static func _rounded_samples(points: Array, spans_only: bool = false) -> Array[Array]:
	var rows: Array[Array] = []
	var line: Array[Vector2] = []
	for point: Vector2 in points:
		if line.is_empty() or point.distance_squared_to(line.back()) > 1e-10:
			line.append(point)
	if line.size() < 2:
		return rows
	var start: Vector2 = line[0]
	for i: int in range(1, line.size()):
		var corner: Vector2 = line[i]
		var incoming: Vector2 = corner - line[i - 1]
		var outgoing: Vector2 = line[i + 1] - corner if i + 1 < line.size() else Vector2.ZERO
		var angle: float = incoming.angle_to(outgoing) if outgoing != Vector2.ZERO else 0.0
		var side: Vector2 = incoming.normalized().orthogonal()
		var trim: float = 0.0
		var bend: bool = absf(angle) > 0.001
		if bend and absf(angle) < PI - 0.001:
			var tangent: float = tan(absf(angle) * 0.5)
			var available: float = 0.48 * minf(incoming.length(), outgoing.length())
			if available >= (BiomeData.ROAD_HALF_M + 0.01) * tangent:
				trim = minf(available, 3.0 * tangent)
		var entry: Vector2 = corner - incoming.normalized() * trim
		var steps: int = 1 if spans_only else maxi(1, ceili(start.distance_to(entry) / STEP_M))
		for k: int in steps:
			rows.append([start.lerp(entry, float(k) / steps), side])
		start = corner
		if trim > 0.0:
			var radial: Vector2 = side * trim / tan(angle * 0.5)
			var centre: Vector2 = entry - radial
			var slices: int = maxi(2 if spans_only else 4, ceili(absf(angle) * radial.length() / STEP_M))
			for k: int in slices:
				var turn: float = angle * k / slices
				rows.append([centre + radial.rotated(turn), side.rotated(turn)])
			start = corner + outgoing.normalized() * trim
		# When an arc cannot fit, terminate both spans at the same centre.
		# _capped_rows rounds each independently instead of folding the inside edge.
		elif bend or i == line.size() - 1:
			rows.append([corner, side])
	return rows


static func _capped_rows(rows: Array[Array]) -> Array[Array]:
	var result: Array[Array] = []
	for i: int in rows.size():
		var row: Array = rows[i]
		if i == 0 or rows[i - 1][0] == row[0]:
			if i > 0:
				result.append([]) # Disconnect the two caps.
			for step: int in range(CAP_STEPS, 0, -1):
				result.append([row[0], row[1], -0.5 * PI * step / CAP_STEPS])
		result.append(row)
		if i == rows.size() - 1 or rows[i + 1][0] == row[0]:
			for step: int in range(1, CAP_STEPS + 1):
				result.append([row[0], row[1], 0.5 * PI * step / CAP_STEPS])
	return result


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
static func line_mesh(line: Array, dug: Dictionary[Vector2i, int], ground: TerrainGround, cute: bool) -> ArrayMesh:
	var rows: Array[Array] = samples(line, cute)
	if rows.size() < 2:
		return null
	var cache: Dictionary[Vector2i, float] = {}
	var bounds := Rect2(line[0], Vector2.ZERO)
	for point: Vector2 in line:
		bounds = bounds.expand(point)
	bounds = bounds.grow(reach_m(cute) * MITRE_MAX)
	var pads: Array[Rect2] = []
	for pad: Rect2 in pad_rects():
		if pad.intersects(bounds, true):
			pads.append(pad)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	if cute:
		rows = _capped_rows(rows)
	var rim: Color = CuteLook.RIM.srgb_to_linear()
	var coverage := PackedVector2Array()
	for band: Array in bands(cute):
		var across: PackedFloat32Array = _columns(band)
		if cute:
			var half: float = BiomeData.ROAD_HALF_M
			across = PackedFloat32Array([-half, -RIM_AT_M, -BODY_AT_M, -half * 0.3, 0.0, half * 0.3, BODY_AT_M, RIM_AT_M, half])
		var lift: float = band[2]
		var tint: Color = band[3]
		var previous := PackedVector3Array()
		for row: Array in rows:
			if row.is_empty():
				previous.clear()
				continue
			var at: Vector2 = row[0]
			var side: Vector2 = row[1]
			var current := PackedVector3Array()
			for s: float in across:
				var flat: Vector2 = at + side * s
				if row.size() == 3:
					flat = at + side.rotated(row[2] * signf(s)) * s
				if cute:
					lift = 0.025 + 0.055 * (1.0 - pow(s / BiomeData.ROAD_HALF_M, 2.0))
				current.append(Vector3(flat.x, ground_m(flat, dug, cache) + lift, flat.y))
			if not previous.is_empty():
				for k: int in across.size() - 1:
					var columns: Array[int] = []
					var made: Array[Vector3] = _quad(previous[k], previous[k + 1], current[k], current[k + 1], dug, pads, columns)
					for m: int in range(0, made.size(), 2):
						points.append(made[m])
						normals.append(made[m + 1])
						if cute:
							var vertex: Vector3 = made[m]
							var offset: float = absf(across[k + columns[m >> 1]])
							var colour: Color = tint.lerp(rim, smoothstep(BODY_AT_M, RIM_AT_M, offset))
							var soil: Color = ground.surface_colour(Vector2(vertex.x, vertex.z)) if ground != null else CuteLook.CLAY.srgb_to_linear()
							var edge: bool = offset >= BiomeData.ROAD_HALF_M
							tints.append(soil if edge else Color(colour, soil.a))
							coverage.append(Vector2(0.0 if edge else 1.0, BiomeData.ROAD_HALF_M - offset))
						else:
							tints.append(tint)
			previous = current
	if points.is_empty():
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = tints
	if cute:
		arrays[Mesh.ARRAY_TEX_UV] = coverage
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## A quad's two triangles as [point, normal] pairs, wound to face up; none over a dug
## cell or a pad.
static func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		dug: Dictionary[Vector2i, int], pads: Array[Rect2], columns: Array[int]) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for corner: Vector3 in [a, b, c, d]:
		var flat := Vector2(corner.x, corner.z)
		if not dug.is_empty() and dug.has(Terrain.cell_at(flat)):
			return out
		for pad: Rect2 in pads:
			if pad.has_point(flat):
				return out
	for tri: Array in [[a, b, c, 0], [c, b, d, 1]]:
		var p: Vector3 = tri[0]
		var q: Vector3 = tri[1]
		var r: Vector3 = tri[2]
		var last_column: int = tri[3]
		var up: Vector3 = (q - p).cross(r - p)
		# At cap centres one half of each adjacent quad collapses.
		if up.length_squared() < 1e-10:
			continue
		# Godot's front face winds clockwise seen from outside: the face looks up.
		var flipped: bool = up.y > 0.0
		if flipped:
			var swap: Vector3 = q
			q = r
			r = swap
			up = -up
		columns.append(0)
		columns.append(last_column if flipped else 1)
		columns.append(1 if flipped else last_column)
		var normal: Vector3 = -up.normalized()
		for v: Vector3 in [p, q, r]:
			out.append(v)
			out.append(normal)
	return out


## Only visit the bounding box of each short span. Record the narrow band
## once so the closing pass skips open terrain. The width runs evenly to
## `end_radius` at b when one is given.
static func _stroke(field: PackedFloat32Array, active: PackedInt32Array, a: Vector2, b: Vector2, radius: float, end_radius: float = -1.0) -> void:
	var taper: float = end_radius - radius if end_radius >= 0.0 else 0.0
	var reach: float = maxf(radius, radius + taper) + FILLET_M + 0.5
	var low := Vector2i(((a.min(b) + ORIGIN - Vector2.ONE * reach) * SCALE).floor()).maxi(0)
	var high := Vector2i(((a.max(b) + ORIGIN + Vector2.ONE * reach) * SCALE).ceil()).mini(SIDE)
	var span: Vector2 = b - a
	var axis: Vector2 = span / maxf(span.length_squared(), 0.000001)
	for z: int in range(low.y, high.y):
		for x: int in range(low.x, high.x):
			var p := (Vector2(x, z) + Vector2.ONE * 0.5) / SCALE - ORIGIN - a
			var t: float = clampf(p.dot(axis), 0.0, 1.0)
			var inset: float = radius + taper * t - (p - span * t).length()
			var i: int = z * SIDE + x
			if inset > field[i]:
				if field[i] < -FILLET_M - 1.0 / SCALE and inset >= -FILLET_M - 1.0 / SCALE:
					active.append(i)
				field[i] = inset


## Find sub-texel crossings on the outside of the expanded union. A circle
## swept along this boundary cuts a constant-radius web into every inside
## corner, even at acute forks. Work only in a narrow strip near the rim.
static func close_field(field: PackedFloat32Array, active: PackedInt32Array) -> Image:
	var squared := PackedFloat32Array()
	squared.resize(field.size())
	squared.fill(float(SWEEP * SWEEP))
	for i: int in active:
		var depth: float = field[i] + FILLET_M
		if absf(depth) > 1.0 / SCALE:
			continue
		# Keep the sweep inside the image even for future map-edge paths.
		if i < SWEEP * SIDE or i >= field.size() - SWEEP * SIDE or i % SIDE < SWEEP or i % SIDE >= SIDE - SWEEP:
			continue
		for step: int in [1, SIDE]:
			var other: float = field[i + step] + FILLET_M
			if (depth < 0.0) == (other < 0.0):
				continue
			var t: float = depth / (depth - other)
			var dx: float = t if step == 1 else 0.0
			var dz: float = t if step == SIDE else 0.0
			for z: int in range(1 - SWEEP, SWEEP + 1):
				var row: int = i + SIDE * z
				var zz: float = (z - dz) * (z - dz)
				for x: int in range(1 - SWEEP, SWEEP + 1):
					var d: float = zz + (x - dx) * (x - dx)
					if d < squared[row + x]:
						squared[row + x] = d
	var result := PackedByteArray()
	result.resize(field.size())
	for i: int in active:
		if field[i] > -FILLET_M:
			var inset: float = sqrt(squared[i]) / SCALE - FILLET_M
			result[i] = clampi(roundi((inset + 1.0) * 127.5), 0, 255)
	return Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_R8, result)


func _build_field(shader: ShaderMaterial) -> void:
	_cuts = DrawnPaths.cut_image()
	shader.set_shader_parameter("path_plazas", ImageTexture.create_from_image(DrawnPaths.stone_image()))
	shader.set_shader_parameter("path_field", ImageTexture.create_from_image(DrawnPaths.field_image()))
	_update_mask()
	shader.set_shader_parameter("path_cuts", _mask)


func _coverage_mask() -> Image:
	var image: Image = _cuts.duplicate()
	for cell: Vector2i in _dug:
		var corner := Vector2i((Vector2(cell * Terrain.CELL_M) + ORIGIN) * SCALE)
		image.fill_rect(Rect2i(corner, Vector2i.ONE * Terrain.CELL_M * SCALE), Color.WHITE)
	return image


func _update_mask() -> void:
	var image: Image = _coverage_mask()
	if _mask == null:
		_mask = ImageTexture.create_from_image(image)
	else:
		_mask.update(image)


func _ready() -> void:
	_ground = get_parent().get_node_or_null("Ground") as TerrainGround
	if _ground != null:
		# Ground fixes `cute` when it is built; only the cute look waits for its material.
		_cute = _ground.cute
		if _cute and not _ground.is_node_ready():
			await _ground.ready
		if material == null or _cute:
			material = _ground.material
	else:
		_cute = CuteLook.enabled()
	if material == null:
		var plain := StandardMaterial3D.new()
		plain.vertex_color_use_as_albedo = true
		plain.roughness = 1.0
		material = plain
	_lines = BiomeData.road_lines()
	_dug = GameState.dug.duplicate()
	if _cute and material is ShaderMaterial:
		_build_field(material)
	else:
		for i: int in _lines.size():
			_build(i)
	GameState.terrain_changed.connect(_on_terrain_changed)


func _build(index: int) -> void:
	var label: String = "Road_%d" % index
	var old: Node = get_node_or_null(label)
	if old != null:
		remove_child(old)
		old.free()
	var mesh: ArrayMesh = line_mesh(_lines[index], _dug, _ground, _cute)
	if mesh == null:
		return
	var ribbon := MeshInstance3D.new()
	ribbon.name = label
	ribbon.mesh = mesh
	ribbon.material_override = material
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ribbon)


## Cute ground chunks already follow the new heights. Refresh their cutouts.
## Original ribbons rebuild only the lines near changed cells.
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
	if _cuts != null:
		_update_mask()
		return
	var reach: float = reach_m(_cute) + Terrain.CELL_M * 2.0
	for i: int in _lines.size():
		var line: Array = _lines[i]
		for cell: Vector2i in changed:
			var middle: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
			if BiomeData._gap_to(middle, [line]) <= reach:
				_build(i)
				break
