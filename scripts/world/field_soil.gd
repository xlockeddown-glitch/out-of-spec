class_name FieldSoil
extends RefCounted
## The shape of the farm plot's soil: one mesh for a cell not worked yet and one for a tilled cell.
## The meshes hold the ridges and furrows. ground.gdshader (farm_tile) lets the rows run out where the soil
## beside them isn't tilled: it reads which cells are tilled from the small picture kept here, so tilling
## writes one pixel and builds no mesh.
## Every height is in meters from the top of the tile, so nothing here is above 0.

## Three rows a cell. A ridge runs through the middle, under the crop, and the cell's border lies in a furrow. [PLACEHOLDER]
const ROWS: int = 3
const FURROW_M: float = 0.075
## The ends of a cell's ridges dip a little, so the cells can still be counted along a row. [PLACEHOLDER]
const RIDGE_DIP_M: float = 0.016
## Packed soil lies this far under the ridges, and its worn border a little lower. [PLACEHOLDER]
const PACKED_M: float = 0.022
const WORN_M: float = 0.012
## How far the drawn land under the plot is let down, so that it doesn't show in the furrows. Its collider stays. [PLACEHOLDER]
const LAND_DOWN_M: float = 0.17

## Clods and pebbles in each cell: crumbs down in the furrows of a tilled one, pressed into a packed one. [PLACEHOLDER]
const CLODS_A_CELL: int = 3
const _CLOD_COLORS: Array[Color] = [Color("#C98358"), Color("#B56A45"), Color("#D79A70"), Color("#A67468")]

## Open ways through the fence, in meters from the center of the field.
const GATES: Array[Vector2] = [Vector2(-9, -2.5), Vector2(5, 9), Vector2(9, -5), Vector2(5, -9)]


## The heap under an old crop outside the fence: its height, and how far it reaches before the grass takes over, m. [PLACEHOLDER]
const MOUND_M: float = 0.12
## A crop has a clump of soil of its own under it, which stands this far down in the mound.
const CROP_IN_MOUND_M: float = 0.07
const MOUND_OUT_M: float = 0.98

## The lip of earth round the plot: its highest point and how far it reaches out over the grass, m. [PLACEHOLDER]
const LIP_M: float = 0.07
const LIP_OUT_M: float = 0.55
## The lip rises over this stretch beside a road's strip. [PLACEHOLDER]
const LIP_CLEAR_M: float = 1.0

const _TILLED_X: Array[float] = [-1.0, -0.72, -0.3, 0.3, 0.72, 1.0]
const _PACKED_XZ: Array[float] = [-1.0, -0.86, -0.62, -0.2, 0.2, 0.62, 0.86, 1.0]
const _STEPS_A_ROW: int = 8

## Red is 1 where a cell is tilled, one pixel a cell of GameState.FIELD.
var texture: ImageTexture
var _picture: Image
## One batch for the whole plot, or null outside play. A tilled cell's own few are moved, no other's.
var clods: MultiMeshInstance3D
var _grid: GridMap
var _top: float = 0.0


func _init() -> void:
	_picture = Image.create_empty(GameState.FIELD.size.x, GameState.FIELD.size.y, false, Image.FORMAT_R8)
	texture = ImageTexture.create_from_image(_picture)


## Shows the cell as tilled or not. Call show_cells() after the last one.
func mark(cell: Vector3i, tilled: bool) -> void:
	var at: Vector2i = Vector2i(cell.x, cell.z) - GameState.FIELD.position
	if cell.y == 0 and Rect2i(Vector2i.ZERO, _picture.get_size()).has_point(at):
		_picture.set_pixelv(at, Color(1.0 if tilled else 0.0, 0.0, 0.0))


func is_marked(cell: Vector3i) -> bool:
	return _picture.get_pixelv(Vector2i(cell.x, cell.z) - GameState.FIELD.position).r > 0.5


func show_cells() -> void:
	texture.update(_picture)


## The soil's height at a place in its cell. `x` and `z` go from -1 to 1. Rows run along x.
static func height_at(tilled: bool, x: float, z: float) -> float:
	if tilled:
		var ridge: float = 0.5 + 0.5 * cos(PI * ROWS * z)
		# Broad round ridges with narrower furrows between them.
		return -FURROW_M * pow(1.0 - ridge, 1.35) - RIDGE_DIP_M * ridge * smoothstep(0.72, 1.0, absf(x))
	return -PACKED_M - WORN_M * smoothstep(0.80, 1.0, maxf(absf(x), absf(z)))


## The mesh of one cell. `size` is the tile's outer size, its middle at the origin.
static func tile_mesh(tilled: bool, size: Vector3) -> ArrayMesh:
	var across: Array[float] = _TILLED_X if tilled else _PACKED_XZ
	var along: Array[float] = _PACKED_XZ
	if tilled:
		along = []
		for i: int in ROWS * _STEPS_A_ROW + 1:
			along.append(-1.0 + 2.0 * i / (ROWS * _STEPS_A_ROW))
	var half: Vector3 = size * 0.5
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var faces := PackedInt32Array()
	const STEP: float = 0.01
	for x: float in across:
		for z: float in along:
			# Packed soil swells up to the tile's old top inside its border. The shader wears it down again, unevenly,
			# to about height_at(), so the mesh keeps the tile's outer size and the drawn soil never leaves it.
			var swell: float = 0.0 if tilled else PACKED_M * smoothstep(0.0, 0.5, 1.0 - maxf(absf(x), absf(z)))
			points.append(Vector3(x * half.x, half.y + height_at(tilled, x, z) + swell, z * half.z))
			# The next cell's height is this cell's again from its other side, so normals meet at the border.
			var rise := Vector2(
					height_at(tilled, wrapf(x + STEP, -1.0, 1.0), z) - height_at(tilled, wrapf(x - STEP, -1.0, 1.0), z),
					height_at(tilled, x, wrapf(z + STEP, -1.0, 1.0)) - height_at(tilled, x, wrapf(z - STEP, -1.0, 1.0)))
			normals.append(Vector3(-rise.x / (2.0 * STEP * half.x), 1.0, -rise.y / (2.0 * STEP * half.z)).normalized())
	var side: int = along.size()
	for x: int in across.size() - 1:
		for z: int in side - 1:
			var here: int = x * side + z
			faces.append_array([here, here + side, here + 1, here + side, here + side + 1, here + 1])
	# A floor under it: it keeps the tile's outer size, and shows soil should a hairline open.
	var floor_at: int = points.size()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		points.append(Vector3(corner.x * half.x, -half.y, corner.y * half.z))
		normals.append(Vector3.UP)
	faces.append_array([floor_at, floor_at + 1, floor_at + 2, floor_at + 1, floor_at + 3, floor_at + 2])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Adds the clods to `grid`. `top` is the height of the tiles' top in it. They lie nowhere until lay_clods().
func build_clods(grid: GridMap, top: float) -> void:
	var shape := SphereMesh.new()
	shape.radius = 0.5
	shape.height = 1.0
	shape.radial_segments = 6
	shape.rings = 2
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	shape.material = material
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = shape
	batch.instance_count = GameState.FIELD.get_area() * CLODS_A_CELL
	clods = MultiMeshInstance3D.new()
	clods.name = "FieldClods"
	clods.multimesh = batch
	clods.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grid = grid
	_top = top
	grid.add_child(clods)


## Lays the clods of one cell as its soil is now.
func lay_clods(cell: Vector3i) -> void:
	var at: Vector2i = Vector2i(cell.x, cell.z) - GameState.FIELD.position
	if clods == null or cell.y != 0 or not Rect2i(Vector2i.ZERO, GameState.FIELD.size).has_point(at):
		return
	var tilled: bool = is_marked(cell)
	var first: int = (at.y * GameState.FIELD.size.x + at.x) * CLODS_A_CELL
	var middle: Vector3 = _grid.map_to_local(cell)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(cell) + (1 if tilled else 0)
	# They lie in a loose group, a big one and what broke off it, not strewn evenly.
	var group := Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6))
	var row: float = (rng.randi_range(0, ROWS - 1) * 2 - 1.0) / ROWS
	for i: int in CLODS_A_CELL:
		var x: float = clampf(group.x + rng.randf_range(-0.3, 0.3), -0.85, 0.85)
		# In a furrow, against the foot of a ridge.
		var z: float = clampf(row + rng.randf_range(-0.10, 0.10) if tilled else group.y + rng.randf_range(-0.3, 0.3), -0.85, 0.85)
		var wide: float = rng.randf_range(0.20, 0.34) if i == 0 else rng.randf_range(0.09, 0.17)
		var under: float = height_at(tilled, x, z)
		# Pressed in: its top is never over the tile's.
		var high: float = minf(under + wide * (0.42 if tilled else 0.16), -0.002)
		var thick: float = wide * (0.8 if tilled else 0.3)
		var form := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(wide, thick, wide * rng.randf_range(0.65, 0.95)))
		clods.multimesh.set_instance_transform(first + i, Transform3D(form, Vector3(
				middle.x + x * _grid.cell_size.x * 0.5, _top + high - thick * 0.5, middle.z + z * _grid.cell_size.z * 0.5)))
		var color: Color = _CLOD_COLORS[rng.randi_range(0, 2 if tilled else 3)].darkened(0.30 if tilled else 0.10)
		clods.multimesh.set_instance_color(first + i, color.darkened(rng.randf_range(0.0, 0.15)).srgb_to_linear())


static func gate_gap(at: Vector2) -> float:
	var gap: float = INF
	for gate: Vector2 in GATES:
		gap = minf(gap, at.distance_to(gate.clampf(-8.0, 8.0)))
	return gap


## The lip round a plot whose first corner lies at `corner` in the world and which is `span` large. Its origin is that corner.
## It sinks into the ground where a road meets the field.
static func lip_mesh(corner: Vector2, span: Vector2) -> ArrayMesh:
	const STEPS: int = 72
	# How far out each point lies, as a part of the lip's width, and how high, as a part of its height.
	const ACROSS: Array[Vector2] = [Vector2(-0.32, -0.6), Vector2(-0.04, 0.65), Vector2(0.24, 1.0), Vector2(0.62, 0.55), Vector2(1.0, -0.35)]
	var noise := FastNoiseLite.new()
	noise.seed = 631
	noise.frequency = 0.5
	var middle: Vector2 = span * 0.5
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners: Array[Vector2] = [Vector2.ZERO, Vector2(span.x, 0.0), span, Vector2(0.0, span.y)]
	var ring: int = STEPS * 4
	for i: int in ring:
		var from: Vector2 = corners[i / STEPS]
		var edge: Vector2 = from.lerp(corners[(i / STEPS + 1) % 4], float(i % STEPS) / STEPS)
		var out: Vector2 = (edge - middle) / middle
		out = Vector2(signf(out.x) if absf(out.x) > 0.999 else 0.0, signf(out.y) if absf(out.y) > 0.999 else 0.0).normalized()
		var rough: float = noise.get_noise_2dv(edge)
		var wide: float = LIP_OUT_M * clampf(0.62 + 1.5 * rough, 0.22, 1.0)
		var free: float = smoothstep(0.0, LIP_CLEAR_M, gate_gap(corner + edge) - BiomeData.ROAD_HALF_M)
		var high: float = LIP_M * clampf(0.55 + 1.4 * noise.get_noise_2dv(edge * 1.3 + Vector2(90.0, 0.0)), -0.1, 1.0)
		for part: Vector2 in ACROSS:
			var at: Vector2 = edge + out * wide * part.x
			tool.set_color(Color("#8E5038").lerp(Color("#B87048"), clampf(0.5 + 0.9 * rough + 0.3 * part.y, 0.0, 1.0)).srgb_to_linear())
			tool.add_vertex(Vector3(at.x, high * part.y * free - 0.05 * (1.0 - free), at.y))
	var side: int = ACROSS.size()
	for i: int in ring:
		for part: int in side - 1:
			var here: int = i * side + part
			var next: int = ((i + 1) % ring) * side + part
			for point: int in [here, here + 1, next, here + 1, next + 1, next]:
				tool.add_index(point)
	tool.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	tool.set_material(material)
	return tool.commit()


## A low round heap of the field's soil. Its rim is uneven and thins out over the grass, so no edge shows.
static func mound_mesh() -> ArrayMesh:
	const STEPS: int = 36
	# How far out each ring lies, as a part of the reach, and how thick the soil is there.
	const RINGS: Array[Vector2] = [Vector2(0.0, 1.0), Vector2(0.3, 1.0), Vector2(0.5, 1.0), Vector2(0.66, 1.0), Vector2(0.8, 0.85), Vector2(0.9, 0.45), Vector2(1.0, 0.0)]
	var noise := FastNoiseLite.new()
	noise.seed = 774
	noise.frequency = 0.9
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: Vector2 in RINGS:
		for i: int in STEPS:
			var way := Vector2.from_angle(TAU * i / STEPS)
			var at: Vector2 = way * ring.x * MOUND_OUT_M * (0.86 + 0.28 * noise.get_noise_2dv(way * 1.4))
			var rough: float = noise.get_noise_2dv(at * 2.5 + Vector2(40.0, 0.0))
			var color: Color = Color("#8E5038").lerp(Color("#B87048"), clampf(0.35 + 0.9 * rough + 0.25 * ring.x, 0.0, 1.0)).srgb_to_linear()
			color.a = ring.y
			tool.set_color(color)
			tool.add_vertex(Vector3(at.x, MOUND_M * smoothstep(1.0, 0.25, ring.x) + 0.012, at.y))
	for ring: int in RINGS.size() - 1:
		for i: int in STEPS:
			var here: int = ring * STEPS + i
			var next: int = ring * STEPS + (i + 1) % STEPS
			for point: int in [here, here + STEPS, next, next, here + STEPS, next + STEPS]:
				tool.add_index(point)
	tool.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 1.0
	tool.set_material(material)
	return tool.commit()
