class_name CrawlWater
extends RefCounted
## The water of the crawlspaces: deep channels between worn banks, shallow pools on the floor, and the flood behind a
## shut gate. All of it is one kind of sheet with one material, so a walker learns once what is deep.

## Deep water lies this far below the floor, a pool this far over it, and a flood stands this high, m.
const CHANNEL_M: float = -0.15
const POOL_M: float = 0.05
const FLOOD_M: float = 0.11
## Points along a cell's side.
const SIDES: int = 10
const STEP: float = WalkArea.CELL_M / SIDES
## How round the corners of a pool are, m.
const ROUND_M: float = 1.0
## How far a flood goes on under the foot of a wall, m.
const UNDER_M: float = 0.4
## A flood is as wide as its barrier, so it can be seen right up to its rim: foam there (the shader draws all of a sheet
## over 0.32), and the water comes down to this height, m.
const FOAM: float = 0.36
const RIM_M: float = 0.07
const BANK := Color("#8fa3a8")

static var _mat: ShaderMaterial
static var _wear: FastNoiseLite


static func mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://assets/shaders/crawl_water.gdshader") as Shader
		_mat.render_priority = -1  # Under every other see-through thing: its middle says nothing about what lies in front.
	return _mat


## True for a deep cell with liquid in it.
static func is_channel(area: WalkArea, cell: Vector2i) -> bool:
	return area.char_at(cell) == WalkArea.LEDGE and not area.theme.is_empty()


## How far the bank has worn into the channel at a place, m: never the same for long, so no edge is a ruled line.
static func worn(x: float, z: float) -> float:
	if _wear == null:
		_wear = MoonGround._noise(640, 0.42)
		_wear.fractal_octaves = 2
	return clampf(0.18 + 0.55 * _wear.get_noise_2d(x, z), 0.0, 0.42)


## Adds one cell's sheet to the arrays. `at` is the cell's middle on the floor.
static func sheet(area: WalkArea, cell: Vector2i, at: Vector3, verts: PackedVector3Array, normals: PackedVector3Array, tints: PackedColorArray, index: PackedInt32Array) -> void:
	var kind: String = area.char_at(cell)
	var channel: bool = is_channel(area, cell)
	var high: float = CHANNEL_M if channel else FLOOD_M if kind == "F" else POOL_M
	var dry: Array[Vector2i] = []
	for side: Vector2i in CrawlGround.AROUND:
		var other: String = area.char_at(cell + side)
		if other != kind and (channel or other != WalkArea.WALL):
			dry.append(side)
	var first: int = verts.size()
	for j: int in SIDES + 1:
		for i: int in SIDES + 1:
			var x: float = i * STEP
			var z: float = j * STEP
			var world: Vector3 = area.cell_to_world(cell) + Vector3(x - 1.0, 0.0, z - 1.0)
			var shore: float = 2.0
			var near := Vector2(2.0, 2.0)
			for side: Vector2i in dry:
				var off := Vector2(x if side.x < 0 else 2.0 - x if side.x > 0 else 0.0, z if side.y < 0 else 2.0 - z if side.y > 0 else 0.0)
				shore = minf(shore, off.length())
				near = Vector2(minf(near.x, off.x) if side.y == 0 else near.x, minf(near.y, off.y) if side.x == 0 else near.y)
			if not channel:
				# Water that lies on a floor has round corners.
				shore = minf(shore, ROUND_M - Vector2(maxf(0.0, ROUND_M - near.x), maxf(0.0, ROUND_M - near.y)).length())
			var wear: float = worn(world.x, world.z)
			var cover: float = 1.0
			var depth: float
			if channel:
				depth = smoothstep(0.1, 0.85, shore - wear)
			else:
				# A pool thins out on a ragged line inside its cell. On that line a flood only turns to foam,
				# now a thin line and now a broad one, so its straight rim does not look cut.
				cover = clampf((shore - wear) / 0.5, 0.0, 1.0)
				if kind == "F":
					var wide: float = clampf(1.0 + 3.0 * _wear.get_noise_2d(world.x * 1.8, world.z * 1.8 + 40.0), 0.4, 1.8)
					cover = lerpf(FOAM, 1.0, clampf(shore / wide, 0.0, 1.0))
				depth = smoothstep(0.0, 1.5, shore - wear) * (0.34 if kind == "~" else 0.62) + (0.0 if kind == "~" else 0.12)
			var out := Vector3(x - 1.0, high, z - 1.0)
			if kind == "F":
				out.y = lerpf(RIM_M, high, smoothstep(0.0, 0.35, shore))
				out += _under(area, cell, Vector2(out.x, out.z))
			verts.append(at + out)
			normals.append(Vector3.UP)
			tints.append(Color(depth, 0.0, 0.0, cover))
	MoonGround._weave(index, SIDES + 1, SIDES + 1, first)


## How far the flood's edge goes on under the rock at `out`, a place in the cell from its middle. A flood stands against
## the rock, whose foot slopes. Beside an open side of that rock it stops at its cell: the rock is still too low there to
## cover it, and it would hang out over the slope.
static func _under(area: WalkArea, cell: Vector2i, out: Vector2) -> Vector3:
	var push := Vector2.ZERO
	for side: Vector2i in CrawlGround.AROUND.slice(0, 4):
		if area.char_at(cell + side) != WalkArea.WALL or out.dot(side) < 0.99:
			continue
		var far: float = UNDER_M
		for next: Vector2i in [Vector2i(side.y, side.x), -Vector2i(side.y, side.x)]:
			if area.char_at(cell + side + next) != WalkArea.WALL:
				far = minf(far, UNDER_M * smoothstep(0.2, 0.4, 1.0 - out.dot(next)))
		push += Vector2(side) * far
	push = push.limit_length(UNDER_M)
	return Vector3(push.x, 0.0, push.y)


## The flood over one cell, round the cell's middle.
static func flood(area: WalkArea, cell: Vector2i) -> MeshInstance3D:
	var parts: Array = []
	parts.resize(Mesh.ARRAY_MAX)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	var index := PackedInt32Array()
	sheet(area, cell, Vector3.ZERO, verts, normals, tints, index)
	parts[Mesh.ARRAY_VERTEX] = verts
	parts[Mesh.ARRAY_NORMAL] = normals
	parts[Mesh.ARRAY_COLOR] = tints
	parts[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	var out := MeshInstance3D.new()
	out.name = "FloodWater"
	out.mesh = mesh
	out.material_override = mat()
	return out
