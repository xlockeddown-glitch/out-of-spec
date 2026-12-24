class_name MaybeYardFloor
extends RefCounted
## What lies on the Test Yard's sand (slice 604): stepping stones from the door to everything, a
## floor of its own at each spot, and the shade of the patched roof with its holes. All of it lies
## as flat as the sand's own ripples, so it has no solids. Numbers are [PLACEHOLDER].

const STONES: Array[Color] = [Color("#d9c7a3"), Color("#c4ae90"), Color("#b9a99a"), Color("#e2d3b4")]
const TILES: Array[Color] = [Color("#8fbcb6"), Color("#cfc3a6")]
const BOARDS: Array[Color] = [Color("#b27a4c"), Color("#a06a42"), Color("#c08a58")]
## How high the top of a stone, a tile or a board lies over the flat ground, m.
const TOP_M: float = 0.03
## The ways through the yard, in meters: from the door, past the heap, and off to each thing.
const WAYS: Array[Array] = [
	[Vector2(-8, -8.6), Vector2(-7.6, -4.4), Vector2(-3, -2.7), Vector2(3, -2.5), Vector2(7, -1), Vector2(9.4, 0.4)],
	[Vector2(-7.6, -4.4), Vector2(-10.4, -0.6)],
	[Vector2(-7.4, -3.2), Vector2(-7.0, 2.4), Vector2(-6.4, 7.8)],
	[Vector2(-7.2, 3.6), Vector2(-11, 5.2), Vector2(-14.4, 6)],
	[Vector2(4.4, -2.6), Vector2(8, -5.2), Vector2(8, -8.4)],
	[Vector2(6.8, 0.2), Vector2(7.4, 4.4), Vector2(10, 9.4)],
]
## The roof's shade: how high it hangs, how far it reaches past the yard, and the depth of a strip.
const SHADE_M: float = 4.4
const SHADE_REACH := Rect2(-27, -20, 50, 38)
const STRIP_M: float = 0.25
## Where the sun falls on the floor: [middle, half size], in meters.
const POOLS: Array[Array] = [
	[Vector2(-7.8, -6.2), Vector2(2.1, 3.1)], [Vector2(-11.8, 0.2), Vector2(2.6, 2.0)],
	[Vector2(-3.0, -2.6), Vector2(3.4, 1.2)], [Vector2(0.8, 0.6), Vector2(2.9, 2.2)],
	[Vector2(6.4, -1.6), Vector2(2.7, 1.8)], [Vector2(12.6, -0.8), Vector2(3.4, 2.6)],
	[Vector2(8, -7.4), Vector2(2.4, 2.7)], [Vector2(-6.4, 8.2), Vector2(2.7, 1.9)],
	[Vector2(-7.0, 2.4), Vector2(1.3, 3.0)], [Vector2(-14.2, 6), Vector2(2.4, 2.6)],
	[Vector2(7.4, 3.4), Vector2(1.4, 2.4)], [Vector2(9.8, 8.8), Vector2(2.7, 2.2)],
	[Vector2(3.4, 5), Vector2(1.6, 1.2)], [Vector2(12.6, 5.4), Vector2(1.6, 0.8)],
]


static func build(sun: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "YardFloor"
	_stones(root)
	_oven_ring(root)
	_tiles(root)
	_boards(root, Rect2(5.2, -10.3, 5.6, 1.9), false)
	_boards(root, Rect2(-16.9, 3.1, 1.7, 5.8), true)
	_target(root, Vector2(3.4, 5))
	JoinedParts.solid(root)
	root.add_child(_shade(sun))
	return root


## The same yard every time: the small differences come from where a thing lies.
static func _chance(at: Vector2, salt: int) -> float:
	return float(posmod(hash([roundi(at.x * 20.0), roundi(at.y * 20.0), salt]), 1000)) / 1000.0


static func _stones(into: Node3D) -> void:
	for way: Array in WAYS:
		for at: int in way.size() - 1:
			var from: Vector2 = way[at]
			var leg: Vector2 = way[at + 1] - from
			var count: int = maxi(1, roundi(leg.length() / 1.02))
			for step: int in count:
				var spot: Vector2 = from + leg * (step + 0.5) / count
				var side: Vector2 = leg.normalized().orthogonal()
				_stone(into, spot + side * (_chance(spot, 1) - 0.5) * 0.3, 0.4 + 0.1 * _chance(spot, 2))
				if step % 2 == 0:
					_stone(into, spot + side * (0.72 if step % 4 == 0 else -0.72) + leg.normalized() * 0.4, 0.17 + 0.08 * _chance(spot, 3))


static func _stone(into: Node3D, at: Vector2, wide: float) -> void:
	var tint: Color = STONES[int(_chance(at, 4) * STONES.size())]
	var stone := MaybeYardProps.drum(into, Vector3(at.x, TOP_M - 0.05, at.y), snappedf(wide, 0.05), 0.1, tint, Vector3(0, _chance(at, 5) * 90.0, 0), snappedf(wide, 0.05) * 0.86)
	stone.scale = Vector3(1.0, 1.0, 0.78 + 0.2 * _chance(at, 6))


## Bricks laid in a ring round the oven, as deep as a baker stands.
static func _oven_ring(into: Node3D) -> void:
	for ring: int in 2:
		var count: int = 16 + ring * 6
		for brick: int in count:
			var turn: float = TAU * (brick + ring * 0.5) / count
			var far: float = 1.52 + ring * 0.52
			var tint: Color = MaybeYardProps.BRICK.lerp(MaybeYardProps.CREAM, 0.12 + 0.3 * _chance(Vector2(brick, ring), 7))
			MaybeYardProps.box(into, Vector3(-13.0 + cos(turn) * far, TOP_M - 0.05, -3.0 + sin(turn) * far), Vector3(0.46, 0.1, 0.52), tint, Vector3(0, -rad_to_deg(turn), 0))


## Bath tiles under the tubs; a few at the edge never got laid.
static func _tiles(into: Node3D) -> void:
	for y: int in 5:
		for x: int in 8:
			var edge: bool = x == 0 or y == 4
			if edge and _chance(Vector2(x, y), 8) < 0.45:
				continue
			MaybeYardProps.box(into, Vector3(10.4 + x * 0.88, TOP_M - 0.05, -3.4 + y * 0.88), Vector3(0.82, 0.1, 0.82), TILES[(x + y) % 2], Vector3(0, _chance(Vector2(x, y), 9) * 5.0 - 2.5, 0))


static func _boards(into: Node3D, over: Rect2, along_z: bool) -> void:
	var across: float = over.size.x if along_z else over.size.y
	var length: float = over.size.y if along_z else over.size.x
	var count: int = roundi(across / 0.36)
	for board: int in count:
		var cut: float = 0.35 * _chance(Vector2(board, length), 10)
		var side: float = (board + 0.5) * across / count
		var at := Vector2(over.position.x + side, over.get_center().y + cut * 0.5) if along_z else Vector2(over.get_center().x + cut * 0.5, over.position.y + side)
		var size := Vector3(across / count - 0.04, 0.1, length - cut)
		MaybeYardProps.box(into, Vector3(at.x, TOP_M - 0.05, at.y), size, BOARDS[board % 3], Vector3(0, 0 if along_z else 90, 0))


## Where the seed cannon was aimed: two dashed rings and the hole it hit instead.
static func _target(into: Node3D, at: Vector2) -> void:
	for ring: int in 2:
		var far: float = 0.55 + ring * 0.6
		var count: int = 7 + ring * 7
		for dash: int in count:
			var turn: float = TAU * dash / count
			MaybeYardProps.box(into, Vector3(at.x + cos(turn) * far, 0.0, at.y + sin(turn) * far), Vector3(0.12, 0.05, 0.36), MaybeYardProps.RED if ring == 0 else MaybeYardProps.CREAM, Vector3(0, -rad_to_deg(turn), 0))
	MaybeYardProps.drum(into, Vector3(at.x + 1.6, 0.0, at.y - 0.9), 0.3, 0.05, MaybeYardProps.INK, Vector3.ZERO, 0.24)


# --- The roof's shade -------------------------------------------------------------

## The roof is drawn only over the far walls, or it would hide the players. Its shade falls on the
## whole yard: a sheet nobody sees, with a hole above every pool of sun.
static func _shade(sun: Vector3) -> MeshInstance3D:
	var lean: Vector3 = sun * (SHADE_M / sun.y)
	var corners := PackedVector3Array()
	var z: float = SHADE_REACH.position.y
	while z < SHADE_REACH.end.y:
		var from: float = SHADE_REACH.position.x
		for hole: Vector2 in _holes(z + STRIP_M * 0.5 - lean.z):
			_strip(corners, from, hole.x + lean.x, z)
			from = maxf(from, hole.y + lean.x)
		_strip(corners, from, SHADE_REACH.end.x, z)
		z += STRIP_M
	var made: Array = []
	made.resize(Mesh.ARRAY_MAX)
	made[Mesh.ARRAY_VERTEX] = corners
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made)
	var look := StandardMaterial3D.new()
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	var shade := TunnelLook.part(mesh, Vector3.ZERO, look)
	shade.name = "RoofShade"
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return shade


## The sunny stretches of the floor along `z`, from left to right.
static func _holes(z: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for pool: Array in POOLS:
		var middle: Vector2 = pool[0]
		var reach: Vector2 = pool[1]
		var off: float = absf(z - middle.y) / reach.y
		if off < 1.0:
			# Torn cloth: rounder than a square, squarer than a circle, with a rag here and there.
			var half: float = reach.x * pow(1.0 - pow(off, 3.0), 1.0 / 3.0)
			out.append(Vector2(middle.x - half + 0.12 * sin(z * 5.0), middle.x + half + 0.12 * sin(z * 4.0 + 1.0)))
	out.sort()
	return out


static func _strip(corners: PackedVector3Array, from: float, to: float, z: float) -> void:
	if to - from < 0.01:
		return
	var a := Vector3(from, SHADE_M, z)
	var b := Vector3(to, SHADE_M, z)
	var c := Vector3(to, SHADE_M, z + STRIP_M)
	var d := Vector3(from, SHADE_M, z + STRIP_M)
	corners.append_array([a, b, c, a, c, d])
