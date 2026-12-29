class_name ElevatorLobby
extends RefCounted
## What makes the slowest elevator's lobby a lobby (slice 640): a worn runner from the way out to the gate, panels with a
## skirting board and a rail, and three things on the walls. One flat mesh and one of clay, neither with a body: what
## hangs stays inside the band along the wall where nobody's middle can be.

## How far from its wall anything here may reach, m.
const BAND_M: float = 0.3
## The room's inside, halved, m.
const HALF := Vector2(9.0, 4.0)
## The car's front takes the middle of the far wall, this far to either side, m.
const CAR_HALF_M: float = 3.24
## The runner: half its width, where it starts by the way out, the line it keeps, where it ends at the gate, its top, m.
const RUNNER_HALF_M: float = 0.72
const RUNNER_FROM_X: float = -6.75
const RUNNER_Z: float = 3.0
const RUNNER_TO_Z: float = -3.45
const RUNNER_TOP_M: float = 0.028
## The pattern lies this much over the runner: less would flicker, m.
const PATTERN_M: float = 0.01
const RAIL_M: float = 0.9
const SKIRTING_M: float = 0.24
const END_M: float = 0.006
## Where the three things hang: along the far wall (x), and along the side wall (z), m.
const SEAT_X: float = -5.85
const BUCKETS_X: float = 6.0
const COATS_Z: float = 0.75

const WINE := Color("#8a2f40")
const WINE_DARK := Color("#5e2032")
const WINE_WORN := Color("#bd7a70")
const GOLD := Color("#dba74e")
const CREAM := Color("#f0dcb4")
const PANEL := Color("#9c5a52")
const WOOD := Color("#a9693f")
const DARK_WOOD := Color("#6d432f")
const SAND := Color("#e3c48a")
const SCARF := Color("#d99a3c")

static var _flat: ArrayMesh
static var _clay: ArrayMesh

var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _tints := PackedColorArray()
var _place := Transform3D.IDENTITY
var _wear := FastNoiseLite.new()


static func lay(root: Node3D) -> void:
	if _flat == null:
		var maker := ElevatorLobby.new()
		_flat = maker._joinery()
		_clay = maker._things()
	var flat := MeshInstance3D.new()
	flat.name = "LobbyJoinery"
	flat.mesh = _flat
	flat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(flat)
	var things := MeshInstance3D.new()
	things.name = "LobbyThings"
	things.mesh = _clay
	root.add_child(things)


## Along the side wall: x runs up the room, z away from the wall.
static func side_wall() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-HALF.x, 0.0, 0.0))


static func far_wall() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -HALF.y))


func _joinery() -> ArrayMesh:
	_wear.seed = 640
	_wear.frequency = 0.9
	_place = far_wall()
	_panels(-HALF.x, -CAR_HALF_M)
	_panels(CAR_HALF_M, HALF.x)
	_place = side_wall()
	_panels(-HALF.y, HALF.y)
	_place = Transform3D.IDENTITY
	_runner()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _tints
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.surface_set_material(0, ElevatorProps._finish("cloth"))
	return out


# --- The walls --------------------------------------------------------------------

func _panels(from: float, to: float) -> void:
	var long: float = to - from
	var mid: float = (from + to) / 2.0
	# Boards that lie over each other end one step apart, or their ends would flicker.
	_slab(Vector3(mid, RAIL_M / 2.0, 0.01), Vector3(long - 4.0 * END_M, RAIL_M, 0.02), PANEL)
	_slab(Vector3(mid, SKIRTING_M / 2.0, 0.03), Vector3(long, SKIRTING_M, 0.06), DARK_WOOD)
	_slab(Vector3(mid, SKIRTING_M + 0.02, 0.022), Vector3(long, 0.04, 0.044), WOOD)
	_slab(Vector3(mid, RAIL_M - 0.05, 0.03), Vector3(long, 0.1, 0.06), WOOD)
	_slab(Vector3(mid, RAIL_M + 0.012, 0.04), Vector3(long, 0.024, 0.08), GOLD)
	var fields: int = maxi(1, roundi(long / 0.95))
	for i: int in fields + 1:
		_slab(Vector3(clampf(from + long * i / fields, from + 0.05 + END_M, to - 0.05 - END_M), RAIL_M / 2.0, 0.02), Vector3(0.1, RAIL_M, 0.04), WOOD)


## A board with its front edges taken off, so they catch the light. Its back is against the wall and left out.
func _slab(at: Vector3, size: Vector3, tint: Color) -> void:
	var half: Vector3 = size / 2.0
	var cut: float = minf(0.012, minf(half.z, half.y) * 0.6)
	var back: Array[Vector3] = []
	var rim: Array[Vector3] = []
	var front: Array[Vector3] = []
	for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]:
		back.append(at + Vector3(corner.x * half.x, corner.y * half.y, -half.z))
		rim.append(at + Vector3(corner.x * half.x, corner.y * half.y, half.z - cut))
		front.append(at + Vector3(corner.x * (half.x - cut), corner.y * (half.y - cut), half.z))
	_quad(front[0], front[1], front[2], front[3], tint)
	for i: int in 4:
		var next: int = (i + 1) % 4
		_quad(rim[i], back[i], back[next], rim[next], tint)
		_quad(front[i], rim[i], rim[next], front[next], tint.lightened(0.1))


## Four corners, clockwise as seen from outside.
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_quad_of(a, b, c, d, [tint, tint, tint, tint])


## `up`: cloth is lit as one flat thing, or each of its squares would show.
func _quad_of(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tints: Array[Color], up: bool = false) -> void:
	var points: Array[Vector3] = [_place * a, _place * b, _place * c, _place * d]
	var normal: Vector3 = Vector3.UP if up else (points[2] - points[0]).cross(points[1] - points[0]).normalized()
	for i: int in [0, 1, 2, 0, 2, 3]:
		_verts.append(points[i])
		_normals.append(normal)
		_tints.append(tints[i])


# --- The runner -------------------------------------------------------------------

## A point of the runner. `side` runs across it, out from the inside of its bend; `along` from 0 at the way out over 1
## at the bend to 2 at the gate.
static func runner_at(along: float, side: float) -> Vector2:
	if along <= 1.0:
		return Vector2(lerpf(RUNNER_FROM_X, side, along), RUNNER_Z + side)
	return Vector2(side, lerpf(RUNNER_Z + side, RUNNER_TO_Z, along - 1.0))


## Feet kept to the middle, cut the bend, and stood waiting at the gate: 0 as new, 1 down to the threads.
func _worn(at: Vector2, side: float) -> float:
	var lane: float = exp(-pow(side / 0.34, 2.0)) * 0.7
	var bend: float = exp(-(at - Vector2(-0.25, RUNNER_Z - 0.25)).length_squared() / 0.5) * 0.35
	var wait: float = exp(-(at - Vector2(0.0, RUNNER_TO_Z + 0.55)).length_squared() / 0.35) * 0.35
	return clampf((lane + bend + wait) * (0.75 + 0.8 * _wear.get_noise_2d(at.x * 1.7, at.y * 1.7)), 0.0, 0.85)


func _runner() -> void:
	# Its bands from the inside of the bend to the outside: where each ends, and its color.
	var bands: Array[Array] = [[-0.64, WINE_DARK], [-0.57, GOLD], [-0.5, WINE_DARK], [-0.3, WINE], [-0.1, WINE],
		[0.1, WINE], [0.3, WINE], [0.5, WINE], [0.57, WINE_DARK], [0.64, GOLD], [RUNNER_HALF_M, WINE_DARK]]
	var rows: Array[float] = []
	for i: int in 28:
		rows.append(i / 28.0)
	for i: int in 27:
		rows.append(1.0 + i / 26.0)
	for row: int in rows.size() - 1:
		var from: float = -RUNNER_HALF_M
		for band: Array in bands:
			var to: float = band[0]
			var corners: Array[Vector3] = []
			var tints: Array[Color] = []
			for corner: Vector2 in [Vector2(rows[row], from), Vector2(rows[row], to), Vector2(rows[row + 1], to), Vector2(rows[row + 1], from)]:
				corners.append(_on_runner(corner.x, corner.y, 0.0))
				tints.append((band[1] as Color).lerp(WINE_WORN if band[1] != GOLD else CREAM, _worn(runner_at(corner.x, corner.y), corner.y)))
			_quad_of(corners[0], corners[3], corners[2], corners[1], [tints[0], tints[3], tints[2], tints[1]], true)
			from = to
		for side: float in [-RUNNER_HALF_M, RUNNER_HALF_M]:
			var a: Vector3 = _on_runner(rows[row], side, 0.0)
			var b: Vector3 = _on_runner(rows[row + 1], side, 0.0)
			if side > 0.0:
				_quad(a, b, Vector3(b.x, 0.0, b.z), Vector3(a.x, 0.0, a.z), WINE_DARK)
			else:
				_quad(b, a, Vector3(a.x, 0.0, a.z), Vector3(b.x, 0.0, b.z), WINE_DARK)
	for along: float in [0.1, 0.27, 0.44, 0.61, 0.78, 1.18, 1.34, 1.5, 1.66, 1.82]:
		_diamond(along, 0.3, 0.2, GOLD)
		_diamond(along, 0.17, 0.1, WINE_DARK, 2.0)
	_patch(1.42, 0.36)
	_fringe(0.0, -1.0)
	_fringe(2.0, 1.0)


func _on_runner(along: float, side: float, over: float) -> Vector3:
	var at: Vector2 = runner_at(along, side)
	# It has been trodden into low waves.
	return Vector3(at.x, RUNNER_TOP_M + over + 0.006 * _wear.get_noise_2d(at.x * 2.0 + 40.0, at.y * 2.0), at.y)


func _diamond(along: float, long: float, wide: float, tint: Color, layers: float = 1.0) -> void:
	var mid: Vector3 = _on_runner(along, 0.0, PATTERN_M * layers)
	var way: Vector3 = Vector3.RIGHT if along < 1.0 else Vector3.FORWARD
	var across: Vector3 = Vector3.BACK if along < 1.0 else Vector3.RIGHT
	var faded: Color = tint.lerp(WINE_WORN, _worn(Vector2(mid.x, mid.z), 0.0) * 0.6)
	_quad(mid - way * long, mid - across * wide, mid + way * long, mid + across * wide, faded)


## Somebody mended it once, with what there was.
func _patch(along: float, side: float) -> void:
	var mid: Vector3 = _on_runner(along, side, PATTERN_M)
	var turn := Basis(Vector3.UP, 0.22)
	var was: Transform3D = _place
	_place = Transform3D(turn, mid)
	_quad(Vector3(-0.2, 0, -0.17), Vector3(0.2, 0, -0.17), Vector3(0.2, 0, 0.17), Vector3(-0.2, 0, 0.17), Color("#b5654f"))
	for i: int in 5:
		for edge: float in [-0.17, 0.17]:
			var x: float = -0.16 + 0.08 * i
			_quad(Vector3(x - 0.01, PATTERN_M, edge - 0.035), Vector3(x + 0.01, PATTERN_M, edge - 0.035),
				Vector3(x + 0.01, PATTERN_M, edge + 0.035), Vector3(x - 0.01, PATTERN_M, edge + 0.035), CREAM)
	_place = was


func _fringe(along: float, out: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 640 + int(along)
	var way: Vector3 = Vector3.RIGHT if along < 1.0 else Vector3.FORWARD
	for i: int in 22:
		var side: float = lerpf(-RUNNER_HALF_M + 0.03, RUNNER_HALF_M - 0.03, i / 21.0)
		var root: Vector3 = _on_runner(along, side, 0.0)
		var across: Vector3 = (Vector3.BACK if along < 1.0 else Vector3.RIGHT) * 0.018
		var tip: Vector3 = root + way * out * rng.randf_range(0.07, 0.13) + across * rng.randf_range(-1.0, 1.0)
		tip.y = 0.012
		if out < 0.0:
			_quad(tip - across, root - across, root + across, tip + across, CREAM)
		else:
			_quad(root - across, tip - across, tip + across, root + across, CREAM)


# --- What hangs on the walls ------------------------------------------------------

func _things() -> ArrayMesh:
	var clay := StoryClay.new()
	var units := Basis.from_scale(Vector3.ONE / StoryClay.UNIT_M)
	for spot: Array in [[far_wall(), Vector3(SEAT_X, 0, 0), _seat], [far_wall(), Vector3(BUCKETS_X, 0, 0), _buckets], [side_wall(), Vector3(-COATS_Z, 0, 0), _coats]]:
		var at: Transform3D = (spot[0] as Transform3D).translated_local(spot[1])
		clay.place = Transform3D(at.basis, units * at.origin)
		(spot[2] as Callable).call(clay)
	return clay.mesh()


## Sizes from here on are in tenths of a meter, as StoryClay's are.
static func _brass(clay: StoryClay, shape: Callable) -> void:
	clay.shine = true
	shape.call()
	clay.shine = false


## A hotel lobby bench on turned legs, with a buttoned piped cushion and a folded newspaper.
func _seat(clay: StoryClay) -> void:
	# Four chunky turned walnut legs resting solidly on the floor (y = 0..4.1), inside z <= 2.9.
	for x: float in [-6.8, 6.8]:
		for z: float in [0.55, 2.35]:
			clay.tube([Vector3(x, 0.0, z), Vector3(x, 1.8, z), Vector3(x, 4.1, z)],
				[0.32, 0.42, 0.34], DARK_WOOD, 5)
		clay.tube([Vector3(x, 1.3, 0.6), Vector3(x, 1.3, 2.3)], [0.16, 0.16], DARK_WOOD, 4)
	# Seat frame, plump wine cushion with rounded front roll & cream piping, and buttoned backrest.
	clay.block(Vector3(0, 4.35, 1.45), Vector3(15.6, 0.55, 2.7), WOOD, Vector3.ZERO, 0.0)
	clay.block(Vector3(0, 5.10, 1.42), Vector3(14.6, 1.12, 2.35), WINE, Vector3.ZERO, 0.0)
	clay.tube([Vector3(-7.3, 5.10, 2.55), Vector3(7.3, 5.10, 2.55)], [0.56, 0.56], WINE, 6)
	clay.tube([Vector3(-7.2, 5.62, 2.66), Vector3(7.2, 5.62, 2.66)], [0.11, 0.11], CREAM, 4)
	clay.block(Vector3(0, 7.65, 0.68), Vector3(14.6, 3.30, 0.90), WINE, Vector3.ZERO, 0.0)
	clay.tube([Vector3(-7.2, 9.25, 1.08), Vector3(7.2, 9.25, 1.08)], [0.10, 0.10], CREAM, 4)
	clay.block(Vector3(0, 9.55, 0.62), Vector3(15.8, 0.52, 1.18), WOOD, Vector3.ZERO, 0.0)
	# Turned wooden armrests at both ends.
	for side: float in [-1.0, 1.0]:
		var ax: float = side * 7.55
		clay.tube([Vector3(ax, 4.5, 2.45), Vector3(ax, 6.4, 2.45)], [0.22, 0.26], DARK_WOOD, 4)
		clay.tube([Vector3(ax, 6.5, 0.7), Vector3(ax, 6.5, 2.55)], [0.26, 0.28], WOOD, 4)
	# Brass tufting buttons on the backrest (3 crisp diamond-turned studs).
	_brass(clay, func() -> void:
		for i: int in 3:
			clay.block(Vector3(-4.4 + 4.4 * i, 7.7, 1.16), Vector3(0.46, 0.46, 0.22), GOLD, Vector3(0.0, 0.0, 0.785), 0.0))
	# Small neatly folded cream hotel newspaper resting on the left end of the cushion.
	clay.block(Vector3(-4.6, 5.76, 1.55), Vector3(3.3, 0.22, 2.0), CREAM, Vector3(0.0, 0.14, 0.0), 0.0)
	clay.block(Vector3(-4.5, 5.96, 1.52), Vector3(3.1, 0.18, 1.8), CREAM, Vector3(0.0, 0.08, 0.0), 0.0)
	clay.block(Vector3(-4.5, 6.08, 1.52), Vector3(2.3, 0.08, 0.30), DARK_WOOD, Vector3(0.0, 0.08, 0.0), 0.0)


## Sand for a fire, which is all the fire plan there ever was.
func _buckets(clay: StoryClay) -> void:
	clay.block(Vector3(0, 12.6, 0.25), Vector3(10.4, 1.5, 0.5), DARK_WOOD, Vector3.ZERO, 0.12)
	for x: float in [-2.6, 2.6]:
		var mid := Vector3(x, 8.4, 1.55)
		clay.ball(mid + Vector3(0, 1.45, 0), Vector3(2.5, 1.0, 2.5), SAND, Vector3.ZERO, 14)
		_brass(clay, func() -> void:
			clay.tube([Vector3(x, 12.6, 0.4), Vector3(x, 12.4, 1.3), Vector3(x, 12.9, 1.6)], [0.16, 0.16, 0.18], GOLD, 8)
			var loops: Array[PackedVector3Array] = []
			# Down the outside and up again inside, so it is open at the top.
			for ring: Array in [[0.95, -1.7], [1.05, -1.6], [1.38, 1.5], [1.46, 1.55], [1.46, 1.75], [1.3, 1.75], [1.25, 1.2]]:
				var loop := PackedVector3Array()
				for i: int in 18:
					loop.append(mid + Vector3(cos(TAU * i / 18) * ring[0], ring[1], sin(TAU * i / 18) * ring[0]))
				loops.append(loop)
			clay.skin(loops, GOLD)
			clay.tube([mid + Vector3(-1.4, 1.6, 0), mid + Vector3(-1.1, 3.3, 0), mid + Vector3(0, 4.1, 0), mid + Vector3(1.1, 3.3, 0), mid + Vector3(1.4, 1.6, 0)],
				[0.1, 0.1, 0.12, 0.1, 0.1], ElevatorProps.BRASS_DARK, 6))
		clay.tube([mid + Vector3(0, -0.4, 1.28), mid + Vector3(0, 0.6, 1.36)], [0.42, 0.42], WINE, 8, Vector2(1.0, 0.3))


## A board with four hooks: a coat, a scarf, a cap, and one free.
func _coats(clay: StoryClay) -> void:
	clay.block(Vector3(0, 16.6, 0.25), Vector3(13.4, 1.5, 0.5), DARK_WOOD, Vector3.ZERO, 0.12)
	clay.block(Vector3(0, 17.6, 0.75), Vector3(13.8, 0.35, 1.5), WOOD, Vector3.ZERO, 0.12)
	_brass(clay, func() -> void:
		for i: int in 4:
			var x: float = -4.8 + 3.2 * i
			clay.tube([Vector3(x, 16.6, 0.4), Vector3(x, 16.1, 1.0), Vector3(x, 16.5, 1.5)], [0.17, 0.17, 0.2], GOLD, 8)
			clay.ball(Vector3(x, 16.65, 1.52), Vector3(0.5, 0.5, 0.5), GOLD, Vector3.ZERO, 8))
	# The coat, on the second hook, and a little open.
	var at := Vector3(-1.6, 0, 1.3)
	clay.tube([at + Vector3(0, 15.9, 0), at + Vector3(0, 14.6, 0.05), at + Vector3(0, 11.5, 0.1), at + Vector3(0, 8.0, 0.1)],
		[0.7, 1.5, 1.45, 1.95], WINE, 14, Vector2(1.0, 0.5))
	for side: float in [-1.0, 1.0]:
		clay.tube([at + Vector3(side * 1.1, 15.1, 0.0), at + Vector3(side * 1.8, 13.0, 0.1), at + Vector3(side * 1.95, 10.4, 0.25)], [0.55, 0.52, 0.5], WINE.darkened(0.12), 10)
		clay.tube([at + Vector3(side * 1.95, 10.5, 0.25), at + Vector3(side * 1.96, 9.9, 0.27)], [0.62, 0.62], CREAM, 10)
		clay.ball(at + Vector3(side * 0.55, 15.1, 0.62), Vector3(0.9, 1.6, 0.4), CREAM, Vector3(0, 0, side * 0.4), 10)
	clay.tube([at + Vector3(0, 14.0, 0.82), at + Vector3(0, 11.0, 0.86), at + Vector3(0, 7.9, 1.05)], [0.07, 0.07, 0.07], WINE_DARK, 6)
	_brass(clay, func() -> void:
		for i: int in 3:
			clay.ball(at + Vector3(0.42, 13.4 - 1.5 * i, 0.86), Vector3(0.36, 0.36, 0.2), GOLD, Vector3.ZERO, 8))
	# The scarf hangs in two lengths over the third.
	for end: Array in [[1.3, 9.4, SCARF], [1.95, 11.0, SCARF.darkened(0.08)]]:
		clay.tube([Vector3(1.6, 16.5, 1.2), Vector3(end[0], 14.5, 1.3), Vector3(end[0], end[1], 1.25)], [0.4, 0.5, 0.55], end[2], 10, Vector2(1.0, 0.45))
		clay.tube([Vector3(end[0], float(end[1]) + 1.1, 1.27), Vector3(end[0], float(end[1]) + 0.6, 1.27)], [0.57, 0.57], CREAM, 10, Vector2(1.0, 0.5))
	# The cap, on the first.
	clay.ball(Vector3(-4.8, 16.0, 1.35), Vector3(2.7, 1.9, 1.5), DARK_WOOD, Vector3.ZERO, 14)
	clay.ball(Vector3(-4.8, 15.1, 1.6), Vector3(2.5, 0.5, 2.0), DARK_WOOD.darkened(0.2), Vector3(0.5, 0, 0), 12)
	_brass(clay, func() -> void:
		clay.ball(Vector3(-4.8, 15.9, 2.1), Vector3(0.6, 0.6, 0.2), GOLD, Vector3.ZERO, 8))
