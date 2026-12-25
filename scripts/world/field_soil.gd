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

const _TILLED_X: Array[float] = [-1.0, -0.72, -0.3, 0.3, 0.72, 1.0]
const _PACKED_XZ: Array[float] = [-1.0, -0.86, -0.62, -0.2, 0.2, 0.62, 0.86, 1.0]
const _STEPS_A_ROW: int = 8

## Red is 1 where a cell is tilled, one pixel a cell of GameState.PLOT.
var texture: ImageTexture
var _picture: Image


func _init() -> void:
	_picture = Image.create_empty(GameState.PLOT.size.x, GameState.PLOT.size.y, false, Image.FORMAT_R8)
	texture = ImageTexture.create_from_image(_picture)


## Shows the cell as tilled or not. Call show_cells() after the last one.
func mark(cell: Vector3i, tilled: bool) -> void:
	var at: Vector2i = Vector2i(cell.x, cell.z) - GameState.PLOT.position
	if cell.y == 0 and Rect2i(Vector2i.ZERO, _picture.get_size()).has_point(at):
		_picture.set_pixelv(at, Color(1.0 if tilled else 0.0, 0.0, 0.0))


func is_marked(cell: Vector3i) -> bool:
	return _picture.get_pixelv(Vector2i(cell.x, cell.z) - GameState.PLOT.position).r > 0.5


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
			points.append(Vector3(x * half.x, half.y + height_at(tilled, x, z), z * half.z))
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
