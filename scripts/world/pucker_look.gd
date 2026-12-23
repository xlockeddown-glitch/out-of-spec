extends RiverLook
## Still water and shore colors for the pucker bowl. [PLACEHOLDER]

const LIGHT_RED := Color(0.85, 0.30, 0.10, 0.5)
const DARK_RED := Color(0.62, 0.11, 0.05, 0.68)
const RUST := Color(0.55, 0.23, 0.10, 0.6)
const SIDES: int = 64


## Slice 480: the pucker's one still sheet at its water line, in squares for the standard
## look and a smooth ellipse for the cute one, thin enough to see the bed through. With
## it, rust rings on the shore and stones along the north lip.
static func add_to(parent: Node3D, is_soft: bool) -> void:
	if is_soft:
		_tile(parent, Rect2i(), "PuckerWater", _smooth)
	else:
		_tile(parent, Rect2i(), "PuckerSquares", _squares)
	_tile(parent, Rect2i(), "PuckerRings", _rings)
	_stones(parent)


static func _tint(depth: float, shore: bool) -> Color:
	var step: int = clampi(int(depth / PuckerLake.DEPTH_M * VoxelWater.TINT_STEPS), 0, VoxelWater.TINT_STEPS)
	var color: Color = LIGHT_RED.lerp(DARK_RED, float(step) / VoxelWater.TINT_STEPS)
	return color.lightened(VoxelWater.FOAM_LIGHTER) if shore else color


## Four corners in order round the square.
static func _quad(tool: SurfaceTool, at: PackedVector2Array, y: PackedFloat32Array, colors: PackedColorArray) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		tool.set_normal(Vector3.UP)
		tool.set_color(colors[i])
		tool.add_vertex(Vector3(at[i].x, y[i], at[i].y))


static func _finish(tool: SurfaceTool) -> ArrayMesh:
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.roughness = 1.0
	return _with_material(tool.commit(), look)


static func _squares() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var size: float = VoxelWater.COLUMN_M
	var first: Vector2 = PuckerLake.CENTER - PuckerLake.RADII
	var level := PackedFloat32Array()
	level.resize(4)
	level.fill(PuckerLake.WATER_LEVEL_M)
	for z: int in int(PuckerLake.RADII.y * 2.0 / size):
		for x: int in int(PuckerLake.RADII.x * 2.0 / size):
			var low: Vector2 = first + Vector2(x, z) * size
			var middle: Vector2 = low + Vector2.ONE * size * 0.5
			var depth: float = PuckerLake.depth_m(middle)
			var nearest: Vector2 = PuckerLake.CENTER.clamp(low, low + Vector2.ONE * size)
			if PuckerLake.depth_m(nearest) <= 0.0:
				continue
			var shore: bool = false
			for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				shore = shore or PuckerLake.depth_m(middle + way * size) <= 0.0
			var color: Color = _tint(depth, shore)
			var corners := PackedVector2Array([low, low + Vector2(size, 0), low + Vector2(size, size), low + Vector2(0, size)])
			if shore:
				for i: int in corners.size():
					var local: Vector2 = (corners[i] - PuckerLake.CENTER) / PuckerLake.RADII
					corners[i] = PuckerLake.CENTER + local.limit_length() * PuckerLake.RADII
			_quad(tool, corners, level, PackedColorArray([color, color, color, color]))
	return _finish(tool)


## A point of the ellipse `share` of the way out from the middle.
static func _rim(turn: int, share: float) -> Vector2:
	var angle: float = TAU * turn / SIDES
	return PuckerLake.CENTER + Vector2(cos(angle), sin(angle)) * PuckerLake.RADII * share


## The point `out_m` past the shore.
static func _outside(turn: int, out_m: float) -> Vector2:
	var on: Vector2 = _rim(turn, 1.0)
	return on + ((on - PuckerLake.CENTER) / (PuckerLake.RADII * PuckerLake.RADII)).normalized() * out_m


static func _smooth() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var level := PackedFloat32Array()
	level.resize(4)
	level.fill(PuckerLake.WATER_LEVEL_M)
	var shares: Array[float] = [0.0, 0.3, 0.55, 0.75, 0.88, 0.96, 1.0]
	for ring: int in shares.size() - 1:
		for turn: int in SIDES:
			var at := PackedVector2Array([_rim(turn, shares[ring]), _rim(turn, shares[ring + 1]),
				_rim(turn + 1, shares[ring + 1]), _rim(turn + 1, shares[ring])])
			var colors := PackedColorArray()
			for point: Vector2 in at:
				var share: float = ((point - PuckerLake.CENTER) / PuckerLake.RADII).length()
				var color: Color = LIGHT_RED.lerp(DARK_RED, clampf(1.0 - share * share, 0.0, 1.0))
				colors.append(color.lightened(VoxelWater.FOAM_LIGHTER) if share > 0.98 else color)
			_quad(tool, at, level, colors)
	return _finish(tool)


static func _rings() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var colors := PackedColorArray([RUST, RUST, RUST, RUST])
	for out_m: float in [0.3, 1.0]:
		for turn: int in SIDES:
			var at := PackedVector2Array([_outside(turn, out_m), _outside(turn, out_m + 0.25),
				_outside(turn + 1, out_m + 0.25), _outside(turn + 1, out_m)])
			var y := PackedFloat32Array()
			for point: Vector2 in at:
				y.append(_ground(point) + 0.02)
			_quad(tool, at, y, colors)
	return _finish(tool)


static func _stones(parent: Node3D) -> void:
	var mesh: Mesh = mesh_of("river_pebbles")
	if mesh == null:
		return
	var places: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = PLANT_SEED
	for turn: int in SIDES:
		var at: Vector2 = _outside(turn, PuckerLake.LIP_AT_M + rng.randf_range(-0.4, 0.4))
		var size: float = rng.randf_range(0.7, 1.1) * VOXEL_M
		var facing: float = rng.randf() * TAU
		# The north side only, and open where the groove comes through.
		if at.y > PuckerLake.CENTER.y - PuckerLake.RADII.y * 0.6 or PuckerLake.groove_gap_m(at) < 1.6:
			continue
		places.append(Transform3D(Basis(Vector3.UP, facing).scaled(Vector3.ONE * size), Vector3(at.x, _ground(at), at.y)))
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = places.size()
	for i: int in places.size():
		multi.set_instance_transform(i, places[i])
	var drawing := MultiMeshInstance3D.new()
	drawing.name = "PuckerStones"
	drawing.multimesh = multi
	parent.add_child(drawing)
