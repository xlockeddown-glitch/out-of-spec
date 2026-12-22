class_name VoxelShapes
extends RefCounted
## Small shapes built from cubes in code, for the classic look's stand-ins that would otherwise be
## smooth polygons beside voxel models. Meshes only: no material, collision or state.

## The classic models' usual voxel, in metres.
const VOXEL_M: float = 0.1
const _CORNERS: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]


## A ball `across_m` wide, centred like SphereMesh.
static func ball(across_m: float, cells: int) -> ArrayMesh:
	return solid(Vector3.ONE * across_m, Vector3i.ONE * cells, func(at: Vector3) -> bool: return at.length() <= 1.0)


## A stub inside a box `size` metres big, centred: `top_share` as wide at its top as at its foot.
static func stub(size: Vector3, top_share: float) -> ArrayMesh:
	return solid(size, _voxels(size), func(at: Vector3) -> bool:
		return Vector2(at.x, at.z).length() <= lerpf(1.0, top_share, at.y * 0.5 + 0.5) + 0.05)


## A ridge along z inside a box `size` metres big, centred, stepping down to each side.
static func ridge(size: Vector3) -> ArrayMesh:
	return solid(size, _voxels(size), func(at: Vector3) -> bool: return absf(at.x) <= 0.5 - at.y * 0.5 + 0.05)


static func _voxels(size: Vector3) -> Vector3i:
	return Vector3i((size / VOXEL_M).round()).maxi(1)


## A box `size` metres big, centred, cut into `cells` cubes. `inside` gets a cube's middle as -1 to 1
## on each axis and says whether that cube is there. Only outside faces are drawn, joined along rows.
static func solid(size: Vector3, cells: Vector3i, inside: Callable) -> ArrayMesh:
	var filled: Dictionary[Vector3i, bool] = {}
	for x: int in cells.x:
		for y: int in cells.y:
			for z: int in cells.z:
				var cell := Vector3i(x, y, z)
				if inside.call((Vector3(cell) + Vector3.ONE * 0.5) * 2.0 / Vector3(cells) - Vector3.ONE):
					filled[cell] = true
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cube: Vector3 = size / Vector3(cells)
	for axis: int in 3:
		# Rows run along x, or along z on the faces that look along x.
		var row: int = Vector3i.AXIS_Z if axis == Vector3i.AXIS_X else Vector3i.AXIS_X
		var step := Vector3i.ZERO
		step[row] = 1
		for side: int in [-1, 1]:
			var out := Vector3i.ZERO
			out[axis] = side
			for cell: Vector3i in filled:
				if filled.has(cell + out) or (filled.has(cell - step) and not filled.has(cell - step + out)):
					continue
				var last: Vector3i = cell
				while filled.has(last + step) and not filled.has(last + step + out):
					last += step
				_box_face(surface, Vector3(cell) * cube - size * 0.5, Vector3(last + Vector3i.ONE) * cube - size * 0.5, axis, side)
	return surface.commit()


## Square columns over the ground: `tops` is each column's top in metres, keyed by its cell, and
## `tints` its colour. Column (0, 0) starts at x 0, z 0. Sides reach the next column, or `skirt_m`
## down at the edge.
static func columns(tops: Dictionary[Vector2i, float], tints: Dictionary[Vector2i, Color], cell_m: float, skirt_m: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cell: Vector2i in tops:
		var top: float = tops[cell]
		var low := Vector3(cell.x * cell_m, top, cell.y * cell_m)
		var high: Vector3 = low + Vector3(cell_m, 0.0, cell_m)
		surface.set_color(tints[cell])
		_box_face(surface, low, high, Vector3.AXIS_Y, 1)
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var foot: float = tops.get(cell + way, top - skirt_m)
			if foot < top:
				_box_face(surface, Vector3(low.x, foot, low.z), high, Vector3.AXIS_X if way.x != 0 else Vector3.AXIS_Z, way.x + way.y)
	return surface.commit()


## One face of the box from `low` to `high`: the one that looks along `axis`, to `side`.
static func _box_face(surface: SurfaceTool, low: Vector3, high: Vector3, axis: int, side: int) -> void:
	var normal := Vector3.ZERO
	normal[axis] = side
	surface.set_normal(normal)
	var u: int = (axis + 1) % 3
	var v: int = (axis + 2) % 3
	# Front faces wind clockwise from outside.
	for index: int in ([0, 2, 1, 0, 3, 2] if side > 0 else [0, 1, 2, 0, 2, 3]):
		var point := Vector3.ZERO
		point[axis] = high[axis] if side > 0 else low[axis]
		point[u] = lerpf(low[u], high[u], _CORNERS[index].x)
		point[v] = lerpf(low[v], high[v], _CORNERS[index].y)
		surface.add_vertex(point)
