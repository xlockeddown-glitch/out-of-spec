class_name TerrainGround
extends StaticBody3D
## Terrain as something to see and drive on. It has a mesh for each square of
## land, so a dig rebuilds only what it touched.

const CHUNK_M: int = 16
## [PLACEHOLDER] How far the ground apron runs on past the land's edge, metres.
const APRON_M: float = 80.0
## Ground this steep, in metres a metre, starts to be a wall in the cute look, and is one. Hills stay under 0.27.
const WALL_FROM: float = 0.28
const WALL_TO: float = 0.42
## The least the ground's form shows, under the lowest sun and the moon [PLACEHOLDER].
const LOW_SUN: float = 0.15
## The biomes in the order the shader has their weights: the detail map's three, then the kind map's.
const SHADER_BIOMES: Array[StringName] = [&"badlands", &"frost_flats", &"farm", &"basalt_ridge", &"landing_field", &"lab_quarter"]
## What the ground's color is times on the highest land and in the lowest, so
## hills read from above. Level ground keeps its color [PLACEHOLDER].
const HIGH_TINT := Color(1.0, 0.82, 0.6)
const LOW_TINT := Color(0.7, 0.8, 0.8)
const HIGH_M: float = 6.0
const LOW_M: float = -1.0
## What the ground shader multiplies every vertex colour by (assets/shaders/ground.gdshader
## `base`): a plain grey that keeps the lit ground from washing out, so each biome's
## ground_tint is its colour as seen (sRGB) at this brightness [PLACEHOLDER].
const GROUND_BASE := Color(0.6, 0.6, 0.6)
## How far the real ground goes toward its biome's ground_tint, 0 (none) to 1 (all)
## [PLACEHOLDER]. It multiplies the height tint, so hills still read.
const BIOME_STRENGTH: float = 1.0
## The biome colour is looked up every BIOME_STEP_M metres and averaged over the
## neighbouring BIOME_BLUR cells each way, then smoothed between, so a biome edge
## fades over about 2 * (BIOME_BLUR + 1) * BIOME_STEP_M metres [PLACEHOLDER].
const BIOME_STEP_M: int = 4
const BIOME_BLUR: int = 1
## A road's paint (BiomeData road lines): the tint leans this far toward ROAD_TINT
## inside the strip, 0 to 1, fading over BiomeData.ROAD_EDGE_M (paint_weight) [PLACEHOLDER]. A
## vertex colour is 8 bits, 0 to 1, so the road is a pale dusty sand (#dcc59a as
## seen), paler than the Badlands' rust and the Basalt, Landing and Lab grounds
## [PLACEHOLDER].
const ROAD_TINT := Color(0.716, 0.559, 0.323, 0.0)
const ROAD_STRENGTH: float = 1.0
## A station plaza's paving (slice 334): paler than the road [PLACEHOLDER].
const PLAZA_TINT := Color(0.8, 0.66, 0.42, 0.0)
const PLAZA_STRENGTH: float = 0.9
## The crisp road ribbon (RoadSurface, slice 317) draws the road's edges, so the paint
## stays this far inside the strip: full only within ROAD_HALF_M - ROAD_PAINT_INSET_M of
## the line, gone by ROAD_EDGE_M past that. With 1 m points between, the blend then ends
## under the ribbon instead of as a fuzzy halo beside it [PLACEHOLDER].
const ROAD_PAINT_INSET_M: float = 1.0
const ROAD_PAINT_FADE_M: float = 0.3

@export var material: Material
var cute: bool = CuteLook.enabled()
## How far the land reaches from its middle. Only LandMeasure sets it, before the
## ground is added, to build a bigger land than play has: 2 * half_m must be a
## multiple of CHUNK_M, and show_dug (digging) is for play's size only.
var half_m: int = Terrain.HALF_M

var _dug: Dictionary[Vector2i, int] = {}
## The pads' level points shown (Terrain.level_points).
var _levelled: Dictionary[Vector2i, float] = {}
var _chunks: Dictionary[Vector2i, MeshInstance3D] = {}
var _shape := HeightMapShape3D.new()
## The ground at every point, row by row along z.
var _heights := PackedFloat32Array()
## Natural tint in the same order. Alpha is the fraction free of paint.
var _tints := PackedColorArray()
## One chunk's triangles by index, built on first use and shared.
static var _faces := PackedInt32Array()
## Debug overlay (F8, debug builds): the ground coloured by biome instead of by height
## [PLACEHOLDER: replaces the height tint; multiplying would keep the hills visible
## but muddy the colours]. Off every launch, never saved or sent.
var _biome_view: bool = false
## Each point's biome colour, worked out on the first show and kept.
var _biome_tints := PackedColorArray()
var _biome_note: CanvasLayer


var _season_key: String = ""
## How strong the shader's slopes are now (_follow_sun).
var _sun_height: float = 1.0
## 0 by day and 1 at night, for what lies near the land's edge (cute look only).
var night: float = 0.0


## The lower the light stands, the longer the shade of the same slope: the shader's slopes shrink with it.
func _follow_sun(shader: ShaderMaterial) -> void:
	var sun := get_node_or_null("../Sun") as Node3D
	var high: float = 1.0 if sun == null else clampf(0.75 * tan(clampf(-sun.rotation.x, 0.0, 1.5)), LOW_SUN, 1.0)
	var dark: float = 0.0
	if sun is DayNight:
		var day := sun as DayNight
		dark = 1.0 - smoothstep(0.0, 0.5, inverse_lerp(day.night_energy, day.day_energy, day.light_energy))
	if absf(dark - night) > 0.004 or (dark != night and dark in [0.0, 1.0]):
		night = dark
		shader.set_shader_parameter("night", night)
	if absf(high - _sun_height) > 0.01:
		_sun_height = high
		shader.set_shader_parameter("sun_height", high)


## The season tints the ground (slice 299): from the seed and the synced day only, so every PC agrees.
## Writes season_tint only. An F8 biome_map stays as show_biomes set it.
func _process(_delta: float) -> void:
	if half_m != Terrain.HALF_M:
		return
	var shader := material as ShaderMaterial
	if shader == null:
		return
	if cute:
		_follow_sun(shader)
	var season: StringName = EnvScatter.season_for_day(GameClock.get_day_index())
	if String(season) == _season_key:
		return
	_season_key = String(season)
	shader.set_shader_parameter("season_tint", EnvScatter.ground_season(season))


func _ready() -> void:
	if cute and material is ShaderMaterial:
		material = material.duplicate() as ShaderMaterial
		var shader := material as ShaderMaterial
		shader.set_shader_parameter("cute_amount", 1.0)
		shader.set_shader_parameter("cute_clay", CuteLook.CLAY)
		shader.set_shader_parameter("cute_sand", CuteLook.SAND)
		shader.set_shader_parameter("cute_rim", CuteLook.RIM)
		shader.set_shader_parameter("relief", GroundRelief.picture())
	# The rover looks for the ground under it before the scene shows what was dug.
	assert((2 * half_m) % CHUNK_M == 0, "half_m must make whole chunks")
	_dug = GameState.dug.duplicate()
	_levelled = Terrain.level_points.duplicate()
	_heights.resize((2 * half_m + 1) * (2 * half_m + 1))
	_tints.resize(_heights.size())
	var lean := PackedColorArray()
	if half_m == Terrain.HALF_M:
		lean = _biome_lean()
	for z: int in range(-half_m, half_m + 1):
		for x: int in range(-half_m, half_m + 1):
			if half_m == Terrain.HALF_M:
				_heights[_index(x, z)] = Terrain.point_height(Vector2i(x, z), _dug)
				_tints[_index(x, z)] = _tint(Terrain.natural(Vector2i(x, z))) * lean[_index(x, z)]
			else:
				var natural_m: float = Terrain.natural_on(Vector2i(x, z), half_m)
				_heights[_index(x, z)] = natural_m
				_tints[_index(x, z)] = _tint(natural_m)
	if half_m == Terrain.HALF_M:
		_paint_roads()
	_shape.map_width = 2 * half_m + 1
	_shape.map_depth = 2 * half_m + 1
	_shape.map_data = _heights
	var collision := CollisionShape3D.new()
	collision.shape = _shape
	add_child(collision)
	for x: int in range(-half_m, half_m, CHUNK_M):
		for z: int in range(-half_m, half_m, CHUNK_M):
			var chunk := MeshInstance3D.new()
			chunk.material_override = material
			add_child(chunk)
			_chunks[Vector2i(x, z)] = chunk
			_build(Vector2i(x, z))
	if half_m == Terrain.HALF_M:
		_build_apron()


## The land's edge points in a closed loop (west to east along the north side, then round).
static func apron_ring(half: int) -> Array[Vector2i]:
	var ring: Array[Vector2i] = []
	for x: int in range(-half, half):
		ring.append(Vector2i(x, -half))
	for z: int in range(-half, half):
		ring.append(Vector2i(half, z))
	for x: int in range(half, -half, -1):
		ring.append(Vector2i(x, half))
	for z: int in range(half, -half, -1):
		ring.append(Vector2i(-half, z))
	return ring


## Which way an edge point's apron runs out (a corner runs out both ways).
static func apron_out(point: Vector2i, half: int) -> Vector2i:
	return Vector2i(int(point.x == half) - int(point.x == -half), int(point.y == half) - int(point.y == -half))


## How far past the land's edge the ground goes on, seen but never driven on.
static func apron_reach_m() -> float:
	return APRON_M


## The ground past the land's edge, so the view from the edge shows land and not the empty background. It
## starts at the edge's own height, lean and colour and rolls away from there in low dunes (GroundRelief).
## Sight only: no collision, and the land and its heights are unchanged [PLACEHOLDER].
func _build_apron() -> void:
	var edge := PackedVector3Array()
	var leans := PackedVector3Array()
	for p: Vector2i in apron_ring(half_m):
		edge.append(_point(p.x, p.y))
		leans.append(_normal(p.x, p.y))
	var apron := get_node_or_null("Apron") as MeshInstance3D
	if apron == null:
		apron = MeshInstance3D.new()
		apron.name = "Apron"
		apron.material_override = material
		apron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(apron)
	apron.mesh = GroundRelief.apron(edge, leans, half_m, _edge_m, _apron_colour)


## The height of the land's edge nearest `at`, between its two points.
func _edge_m(at: Vector2) -> float:
	var p: Vector2 = at.clampf(-half_m, half_m)
	var low := Vector2i(p.floor())
	var high := Vector2i(p.ceil())
	var along: float = p.x - low.x if low.x != high.x else p.y - low.y
	return lerpf(_heights[_index(low.x, low.y)], _heights[_index(high.x, high.y)], along)


func _apron_colour(at: Vector2) -> Color:
	var point := Vector2i(at.clampf(-half_m, half_m).round())
	var index: int = _index(point.x, point.y)
	return _biome_tints[index] * 0.5 if _biome_view else _tints[index]


## How far a ground point `gap` metres from a road line leans to the road colour.
static func paint_weight(gap: float) -> float:
	var full: float = BiomeData.ROAD_HALF_M - ROAD_PAINT_INSET_M
	if gap <= full:
		return 1.0
	if gap >= full + ROAD_PAINT_FADE_M:
		return 0.0
	return smoothstep(1.0, 0.0, (gap - full) / ROAD_PAINT_FADE_M)


## Mixes the road colour into the tint of every point well inside a road's strip, with a
## short fade. Only the points near each road line are visited. Paint only: no height.
func _paint_roads() -> void:
	if cute:
		# RoadSurface bakes roads and plazas together on the private material.
		return
	var weights: Dictionary[int, float] = {}
	var reach: float = BiomeData.ROAD_HALF_M - ROAD_PAINT_INSET_M + ROAD_PAINT_FADE_M
	for line: Array in BiomeData.road_lines():
		for i: int in range(line.size() - 1):
			var low: Vector2 = line[i].min(line[i + 1]) - Vector2(reach, reach)
			var high: Vector2 = line[i].max(line[i + 1]) + Vector2(reach, reach)
			for z: int in range(maxi(floori(low.y), -half_m), mini(ceili(high.y), half_m) + 1):
				for x: int in range(maxi(floori(low.x), -half_m), mini(ceili(high.x), half_m) + 1):
					var weight: float = paint_weight(BiomeData.segment_gap(Vector2(x, z), line[i], line[i + 1]))
					var index: int = _index(x, z)
					if weight > weights.get(index, 0.0):
						weights[index] = weight
	for index: int in weights:
		_tints[index] = _tints[index].lerp(ROAD_TINT, ROAD_STRENGTH * weights[index])
	# Slice 334: each station plaza is paved a little paler than the road, with a short soft edge.
	for plaza: Dictionary in StationLayout.plazas():
		var middle: Vector2 = StationLayout.point(plaza.get("at"))
		var radius: float = StationLayout.plaza_radius(plaza)
		for z: int in range(maxi(floori(middle.y - radius - 1.0), -half_m), mini(ceili(middle.y + radius + 1.0), half_m) + 1):
			for x: int in range(maxi(floori(middle.x - radius - 1.0), -half_m), mini(ceili(middle.x + radius + 1.0), half_m) + 1):
				var gap: float = Vector2(x, z).distance_to(middle) - radius
				if gap < 1.0:
					var index: int = _index(x, z)
					# Even the slightly translucent paving covers all the detail.
					var cover: float = clampf(1.0 - gap, 0.0, 1.0)
					var tint: Color = _tints[index]
					_tints[index] = Color(tint.lerp(PLAZA_TINT, PLAZA_STRENGTH * cover), tint.a * (1.0 - cover))


## Paints the ground by biome (true) or restores its own tints (false), a debug view.
## Heights, collision and digging are untouched. Only play's size has biomes.
func show_biomes(on: bool) -> void:
	if not OS.is_debug_build() or on == _biome_view or half_m != Terrain.HALF_M:
		return
	_biome_view = on
	if on and _biome_tints.is_empty():
		_biome_tints.resize(_tints.size())
		var by_id: Dictionary[StringName, Color] = {}
		for z: int in range(-half_m, half_m + 1):
			for x: int in range(-half_m, half_m + 1):
				var id: StringName = BiomeData.biome_at(Vector2(x, z))
				if not by_id.has(id):
					by_id[id] = BiomeData.tint(id)
				_biome_tints[_index(x, z)] = by_id[id]
	for chunk: Vector2i in _chunks:
		_build(chunk)
	_build_apron()
	_set_biome_map(on)
	if _biome_note == null:
		_build_legend()
	_biome_note.visible = on


## F8 skips the season tint and the surface detail. Off restores the play look.
## The apron is included when it has its own material. The season poll does not write this.
func _set_biome_map(on: bool) -> void:
	var seen: Array[ShaderMaterial] = []
	_mark_biome_map(material, on, seen)
	for at: Vector2i in _chunks:
		_mark_biome_map(_chunks[at].material_override, on, seen)
	var apron := get_node_or_null("Apron") as MeshInstance3D
	if apron != null:
		_mark_biome_map(apron.material_override, on, seen)


func _mark_biome_map(mat: Material, on: bool, seen: Array[ShaderMaterial]) -> void:
	var shader := mat as ShaderMaterial
	if shader == null or seen.has(shader):
		return
	seen.append(shader)
	shader.set_shader_parameter("biome_map", on)


func _build_legend() -> void:
	_biome_note = CanvasLayer.new()
	var panel := PanelContainer.new()
	panel.position = Vector2(8, 8)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.03, 0.04, 0.78)
	style.set_content_margin_all(8.0)
	panel.add_theme_stylebox_override("panel", style)
	_biome_note.add_child(panel)
	var rows := VBoxContainer.new()
	panel.add_child(rows)
	var title := Label.new()
	title.text = "Biome map (F8)"
	rows.add_child(title)
	for id: StringName in BiomeData.ids():
		var row := HBoxContainer.new()
		rows.add_child(row)
		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(18, 16)
		# ColorRect draws unconverted (hdr_2d is off), so encode the linear albedo tint * GROUND_BASE once here.
		swatch.color = Color((BiomeData.tint(id) * GROUND_BASE).linear_to_srgb(), 1.0)
		row.add_child(swatch)
		var label := Label.new()
		label.text = BiomeData.display_name(id)
		row.add_child(label)
	var edge := Label.new()
	edge.text = "Darker: past the land's edge"
	rows.add_child(edge)
	for control: Control in _biome_note.find_children("*", "Control", true, false):
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_biome_note)


func is_showing_biomes() -> bool:
	return _biome_view


## Shows this digging (cell -> steps deep) and the pads' level ground (Terrain)
## instead of what was shown.
func show_dug(dug: Dictionary[Vector2i, int]) -> void:
	var changed: Array[Vector2i] = []
	# A pad's cell has all its points changed; its edge's are in the cell too.
	for point: Vector2i in _levelled:
		if Terrain.level_points.get(point, INF) != _levelled[point]:
			changed.append(_cell_of_point(point))
	for point: Vector2i in Terrain.level_points:
		if not _levelled.has(point):
			changed.append(_cell_of_point(point))
	_levelled = Terrain.level_points.duplicate()
	for cell: Vector2i in dug:
		if _dug.get(cell, 0) != dug[cell]:
			changed.append(cell)
	for cell: Vector2i in _dug:
		if not dug.has(cell):
			changed.append(cell)
	if changed.is_empty():
		return
	_dug = dug.duplicate()
	var rebuild: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in changed:
		var corner: Vector2i = cell * Terrain.CELL_M
		for x: int in range(corner.x, corner.x + Terrain.CELL_M + 1):
			for z: int in range(corner.y, corner.y + Terrain.CELL_M + 1):
				if absi(x) > half_m or absi(z) > half_m:
					continue
				_heights[_index(x, z)] = Terrain.point_height(Vector2i(x, z), _dug)
				# A point's height also sets its neighbors' normals, and a point on a
				# square's edge is in the squares on both sides.
				for dx: int in range(-2, 2):
					for dz: int in range(-2, 2):
						rebuild[_chunk_of(Vector2i(x + dx, z + dz))] = true
	_shape.map_data = _heights
	for chunk: Vector2i in rebuild:
		if _chunks.has(chunk):
			_build(chunk)


## A cell whose corners include `point`, for rebuilding around it.
func _cell_of_point(point: Vector2i) -> Vector2i:
	return Terrain.cell_at(Vector2(point) + Vector2(0.5, 0.5))


func height_at(at: Vector3) -> float:
	return Terrain.height(Vector2(at.x, at.z), _dug)


## The highest ground under a body at `at`.
func highest_under(at: Transform3D, half_length_m: float, half_width_m: float) -> float:
	return Terrain.highest_under(at, _dug, half_length_m, half_width_m)


## How a body at `at` facing `forward` lies on the ground under its wheels.
func lie_at(at: Vector3, forward: Vector3, half_length_m: float, half_width_m: float) -> Basis:
	var ahead := Vector3(forward.x, 0.0, forward.z).normalized()
	var right: Vector3 = ahead.cross(Vector3.UP)
	var along: Vector3 = ahead * half_length_m * 2.0
	along.y = height_at(at + ahead * half_length_m) - height_at(at - ahead * half_length_m)
	var across: Vector3 = right * half_width_m * 2.0
	across.y = height_at(at + right * half_width_m) - height_at(at - right * half_width_m)
	var up: Vector3 = across.cross(along).normalized()
	var back: Vector3 = -along.normalized()
	return Basis(up.cross(back), up, back)


func _build(chunk: Vector2i) -> void:
	# One vertex for each point, shared by the faces around it: a point's slope and
	# tint do not depend on the face, so it looks as before with a sixth of the vertices.
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	var walls := PackedVector2Array()
	var side: int = CHUNK_M + 1
	var shown: PackedColorArray = _biome_tints if _biome_view else _tints
	for x: int in range(chunk.x, chunk.x + side):
		for z: int in range(chunk.y, chunk.y + side):
			points.append(_point(x, z))
			normals.append(_normal(x, z))
			tints.append(shown[_index(x, z)])
			if cute:
				walls.append(Vector2(_wall(x, z), 0.0))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = tints
	if cute:
		arrays[Mesh.ARRAY_TEX_UV2] = walls
	arrays[Mesh.ARRAY_INDEX] = _chunk_indices()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_chunks[chunk].mesh = mesh


## The triangles of one chunk by its shared points, the same for every chunk, built
## once. Corners run clockwise from above.
func _chunk_indices() -> PackedInt32Array:
	if _faces.is_empty():
		var side: int = CHUNK_M + 1
		for x: int in CHUNK_M:
			for z: int in CHUNK_M:
				var here: int = x * side + z
				_faces.append_array([here, here + side, here + 1, here + side, here + side + 1, here + 1])
	return _faces


func _normal(x: int, z: int) -> Vector3:
	var limit: int = half_m
	var west: float = _heights[_index(maxi(x - 1, -limit), z)]
	var east: float = _heights[_index(mini(x + 1, limit), z)]
	var north: float = _heights[_index(x, maxi(z - 1, -limit))]
	var south: float = _heights[_index(x, mini(z + 1, limit))]
	var run_x: float = float(mini(x + 1, limit) - maxi(x - 1, -limit))
	var run_z: float = float(mini(z + 1, limit) - maxi(z - 1, -limit))
	return Vector3((west - east) / run_x, 1.0, (north - south) / run_z).normalized()


## How much a point stands on a dug side or a bank, 0 to 1, from the steepest ground that meets it. The soft
## normals hide a wall one metre wide, so the shader is told where the walls are.
func _wall(x: int, z: int) -> float:
	var at: int = _index(x, z)
	var row: int = 2 * half_m + 1
	var here: float = _heights[at]
	var steep_x: float = maxf(absf(_heights[at - 1] - here) if x > -half_m else 0.0, absf(_heights[at + 1] - here) if x < half_m else 0.0)
	var steep_z: float = maxf(absf(_heights[at - row] - here) if z > -half_m else 0.0, absf(_heights[at + row] - here) if z < half_m else 0.0)
	return smoothstep(WALL_FROM, WALL_TO, sqrt(steep_x * steep_x + steep_z * steep_z))


## Each point's biome multiplier for the normal look: the biome ground colours on a
## coarse grid, blurred, then bilinear between. Same data on every machine.
func _biome_lean() -> PackedColorArray:
	var n: int = (2 * half_m) / BIOME_STEP_M + 1
	var by_id: Dictionary[StringName, Color] = {}
	var coarse := PackedColorArray()
	coarse.resize(n * n)
	var weights := PackedColorArray()
	weights.resize(n * n)
	var detail := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var kinds := PackedColorArray()
	kinds.resize(n * n)
	var kind := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for j: int in n:
		for i: int in n:
			var id: StringName = BiomeData.biome_at(Vector2(i * BIOME_STEP_M - half_m, j * BIOME_STEP_M - half_m))
			if not by_id.has(id):
				by_id[id] = ground_colour(id, cute)
			coarse[j * n + i] = by_id[id]
			match id:
				&"badlands": weights[j * n + i] = Color(1, 0, 0, 0)
				&"frost_flats": weights[j * n + i] = Color(0, 1, 0, 0)
				&"farm": weights[j * n + i] = Color(0, 0, 1, 0)
				_: weights[j * n + i] = Color(0, 0, 0, 1)
			match id:
				&"basalt_ridge": kinds[j * n + i] = Color(1, 0, 0, 0)
				&"landing_field": kinds[j * n + i] = Color(0, 1, 0, 0)
				&"lab_quarter": kinds[j * n + i] = Color(0, 0, 1, 0)
				_: kinds[j * n + i] = Color(0, 0, 0, 0)
	var soft := PackedColorArray()
	soft.resize(n * n)
	for j: int in n:
		for i: int in n:
			var sum := Color(0, 0, 0, 0)
			var blend := Color(0, 0, 0, 0)
			var others := Color(0, 0, 0, 0)
			var count: int = 0
			for dj: int in range(maxi(j - BIOME_BLUR, 0), mini(j + BIOME_BLUR, n - 1) + 1):
				for di: int in range(maxi(i - BIOME_BLUR, 0), mini(i + BIOME_BLUR, n - 1) + 1):
					sum += coarse[dj * n + di]
					blend += weights[dj * n + di]
					others += kinds[dj * n + di]
					count += 1
			soft[j * n + i] = sum / float(count)
			detail.set_pixel(i, j, blend / float(count))
			kind.set_pixel(i, j, others / float(count))
	if material is ShaderMaterial:
		var shader := material as ShaderMaterial
		shader.set_shader_parameter("detail_map", ImageTexture.create_from_image(detail))
		shader.set_shader_parameter("half_m", float(half_m))
		if cute:
			var swatches := PackedVector3Array()
			for id: StringName in SHADER_BIOMES:
				var swatch: Color = ground_colour(id, true)
				swatches.append(Vector3(swatch.r, swatch.g, swatch.b))
			shader.set_shader_parameter("kind_map", ImageTexture.create_from_image(kind))
			shader.set_shader_parameter("biome_colours", swatches)
	var lean := PackedColorArray()
	lean.resize(_heights.size())
	for z: int in range(-half_m, half_m + 1):
		var fz: float = float(z + half_m) / BIOME_STEP_M
		var j0: int = mini(int(fz), n - 2)
		var tz: float = fz - j0
		for x: int in range(-half_m, half_m + 1):
			var fx: float = float(x + half_m) / BIOME_STEP_M
			var i0: int = mini(int(fx), n - 2)
			var tx: float = fx - i0
			var top: Color = soft[j0 * n + i0].lerp(soft[j0 * n + i0 + 1], tx)
			var bottom: Color = soft[(j0 + 1) * n + i0].lerp(soft[(j0 + 1) * n + i0 + 1], tx)
			lean[_index(x, z)] = top.lerp(bottom, tz)
	return lean


## The colour the vertex carries on level ground in biome `id`: its ground_tint (an
## sRGB colour as seen) in the shader's linear terms, led by BIOME_STRENGTH from white.
static func ground_colour(id: StringName, use_cute: bool) -> Color:
	if use_cute:
		var swatch: Color = CuteLook.BIOMES.get(id, CuteLook.CLAY)
		return swatch.srgb_to_linear()
	return Color.WHITE.lerp(BiomeData.ground_tint(id).srgb_to_linear(), BIOME_STRENGTH)


func _tint(natural_m: float) -> Color:
	if natural_m >= 0.0:
		return Color.WHITE.lerp(HIGH_TINT, minf(natural_m / HIGH_M, 1.0))
	return Color.WHITE.lerp(LOW_TINT, minf(natural_m / LOW_M, 1.0))


## The ribbon's outside vertices meet the same biome and plaza as the ground.
func surface_colour(at: Vector2) -> Color:
	var p: Vector2 = at.clampf(-half_m, half_m)
	var low := Vector2i(p.floor()).mini(half_m - 1)
	var t: Vector2 = p - Vector2(low)
	var a: Color = _tints[_index(low.x, low.y)]
	var b: Color = _tints[_index(low.x + 1, low.y)]
	var c: Color = _tints[_index(low.x, low.y + 1)]
	var d: Color = _tints[_index(low.x + 1, low.y + 1)]
	return a.lerp(b, t.x).lerp(c.lerp(d, t.x), t.y)


func _point(x: int, z: int) -> Vector3:
	return Vector3(x, _heights[_index(x, z)], z)


func _index(x: int, z: int) -> int:
	return (z + half_m) * (2 * half_m + 1) + x + half_m


func _chunk_of(point: Vector2i) -> Vector2i:
	# Chunks start at the land's corner, which is not a multiple of CHUNK_M for every size.
	var origin := Vector2i(-half_m, -half_m)
	return Vector2i((Vector2(point - origin) / CHUNK_M).floor()) * CHUNK_M + origin
