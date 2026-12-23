class_name GroundfallProps
extends RefCounted
## What stands in the laundry pod's camp, drawn in code: the pod, its sheets and socks, Gerald at
## three sizes, and the ring's lamp. Fronts look along -Z. Every size here is a [PLACEHOLDER].

const CREAM := Color("#f3e6c8")
const CREAM_SHADE := Color("#d9c7a2")
const GREEN := Color("#7da37b")
const GREEN_DARK := Color("#55795a")
const MUSTARD := Color("#dca63f")
const TERRACOTTA := Color("#c96a47")
const BLUE := Color("#6287ad")
const MAUVE := Color("#a684a8")
const PINK := Color("#e0a0a0")
const STEEL := Color("#a8b0b4")
const STEEL_DARK := Color("#5b646b")
const DARK := Color("#1b2830")
const BROWN := Color("#8a5a3c")
const WOOD := Color("#b07c48")
const WOOD_DARK := Color("#83562f")
const ROPE := Color("#c9ab78")
const SOIL := Color("#4a3226")
const ROCK := Color("#b3664a")
const LEAF := Color("#5fae4b")
const LEAF_LIGHT := Color("#8cc85c")
const TEAL := Color("#63e8d4")
const WARM := Color("#ffd98a")

## The pod is a ball. Its door is a circle on the front, hinged on the viewer's left.
const BALL_R: float = 1.18
const BALL_AT := Vector3(0, 1.5, 0)
const DOOR_R: float = 0.6
const DOOR_AT := Vector3(0, 1.42, -1.17)
const HINGE_X: float = 0.7

## Gerald's three sizes, by how far the farm's own story has come.
const SEEDLING: String = "seedling"
const YOUNG: String = "young"
const FULL: String = "full"
const SIZES: Array[String] = [SEEDLING, YOUNG, FULL]
const BENCH_TOP: float = 0.5


## Which Gerald the farm has. Nothing is kept: a seedling as he came down, a young plant once the
## ring has called (he is on his second leaf by then), and pods once the camp has voted.
static func gerald_size(state: Node = GameState) -> String:
	if str(state.get(&"vote_choice")) != "":
		return FULL
	return YOUNG if str(state.get(&"ring_stage")) != "" else SEEDLING


## Where the shut or swung hatch's middle goes, for a hinge turned by `turn` (radians).
static func hatch_at(turn: float) -> Vector3:
	return DOOR_AT + Vector3(HINGE_X - cos(turn) * HINGE_X, 0, -sin(turn) * HINGE_X)


static func pod(parent: Node3D) -> void:
	RoundKit.node(parent, "PodBody", "pod_body", _pod_body)
	RoundKit.node(parent, "Hatchway", "pod_hatchway", _pod_hatchway, Vector3(DOOR_AT.x, DOOR_AT.y, 0))
	RoundKit.node(parent, "Step", "pod_step", func(kit: RoundKit) -> void:
		kit.box(Vector3(0.95, 0.14, 0.5), WOOD, Vector3(0, 0.12, -1.5), Vector3.ZERO, 0.1)
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.12, 0.1, 0.42), WOOD_DARK, Vector3(side * 0.32, 0.04, -1.5)))


static func hatch(parent: Node3D) -> MeshInstance3D:
	return RoundKit.node(parent, "Hatch", "pod_hatch", _pod_hatch)


static func _pod_body(kit: RoundKit) -> void:
	# The ball is turned about the door's axis, so the doorway is a clean round hole in it.
	var hole: float = asin((DOOR_R - 0.02) / BALL_R)
	var line: Array[Vector2] = []
	var tints: Array[Color] = []
	const N: int = 15
	for i: int in N + 1:
		var way: float = lerpf(0.0, PI - hole, float(i) / N)
		line.append(Vector2(sin(way) * BALL_R, -cos(way) * BALL_R))
		tints.append(CREAM)
	tints[7] = CREAM_SHADE  # A worn seam round the middle.
	kit.lathe(line, tints, BALL_AT, Vector3(-90, 0, 0), 28)
	for way: float in [0.25, 0.75] as Array[float]:  # Welds, front to back over the top.
		var weld: Array[Vector3] = []
		for i: int in 13:
			var bit: float = lerpf(0.62, PI - 0.2, i / 12.0)
			weld.append(BALL_AT + Vector3(cos(way * PI) * sin(bit), sin(way * PI) * sin(bit), -cos(bit)) * (BALL_R + 0.004))
		kit.tube(weld, 0.018, CREAM_SHADE, 5)
	for i: int in 3:  # Three stubby legs.
		var way: float = TAU * i / 3.0 + PI * 0.5
		var out := Vector3(cos(way), 0, sin(way))
		kit.rod(out * 0.62 + Vector3.UP * 0.62, out * 0.9 + Vector3.UP * 0.16, 0.13, STEEL)
		kit.can(0.15, 0.15, 0.13, GREEN_DARK, out * 0.72 + Vector3.UP * 0.4, Vector3.ZERO, 10)
		kit.can(0.31, 0.2, 0.16, GREEN, out * 0.92, Vector3.ZERO, 14, 0.05)
	# Mended twice, by two different people.
	kit.patch(BALL_R, Vector3(-0.72, 0.62, -0.62), Vector2(0.62, 0.5), BROWN, CREAM, BALL_AT, 12)
	kit.on_ball(BALL_R, Vector3(-0.8, -0.42, -0.62), Vector2(0.52, 0.44), GREEN, BALL_AT, -10, false, 0.025)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)] as Array[Vector2]:
		kit.ball(Vector3.ONE * 0.05, STEEL, RoundKit.ball_point(BALL_R + 0.02, Vector3(-0.8, -0.42, -0.62), corner * Vector2(0.2, 0.16), BALL_AT, -10), Vector3.ZERO, 6)
	kit.patch(BALL_R, Vector3(0.95, 0.3, -0.35), Vector2(0.42, 0.42), MUSTARD, CREAM, BALL_AT, -14)
	kit.patch(BALL_R, Vector3(0.55, 0.2, 0.9), Vector2(0.5, 0.42), BLUE, CREAM, BALL_AT, 8)
	# A round light on the side and a small row of them under the door.
	var side := Vector3(-0.98, 0.12, -0.42).normalized()
	kit.ball(Vector3(0.34, 0.34, 0.34), GREEN_DARK, BALL_AT + side * (BALL_R - 0.06))
	kit.ball(Vector3(0.22, 0.22, 0.22), TEAL, BALL_AT + side * (BALL_R + 0.05), Vector3.ZERO, 10, RoundKit.GLOW)
	for i: int in 3:
		kit.ball(Vector3.ONE * 0.085, TEAL, RoundKit.ball_point(BALL_R + 0.02, Vector3(0, -0.74, -0.72), Vector2(i * 0.17 - 0.17, 0), BALL_AT), Vector3.ZERO, 8, RoundKit.GLOW)
	# The turret on top, its handle, and the aerial.
	var top: Vector3 = BALL_AT + Vector3.UP * (BALL_R - 0.05)
	kit.can(0.44, 0.4, 0.16, GREEN, top, Vector3.ZERO, 18, 0.05)
	kit.can(0.34, 0.3, 0.12, CREAM, top + Vector3.UP * 0.14, Vector3.ZERO, 18, 0.05)
	kit.tube(RoundKit.curve([top + Vector3(-0.15, 0.24, 0), top + Vector3(-0.12, 0.36, 0), top + Vector3(0.12, 0.36, 0), top + Vector3(0.15, 0.24, 0)], 3), 0.03, GREEN_DARK)
	var mast: Vector3 = BALL_AT + Vector3(0.62, 0.9, 0.1)
	kit.can(0.11, 0.08, 0.14, GREEN_DARK, mast, Vector3(0, 0, -20), 10)
	kit.rod(mast, mast + Vector3(0.18, 0.75, 0), 0.025, STEEL_DARK)
	kit.ring(0.1, 0.018, STEEL, mast + Vector3(0.11, 0.46, 0), Vector3(0, 0, -14), 12)
	kit.ball(Vector3.ONE * 0.17, TEAL, mast + Vector3(0.2, 0.83, 0), Vector3.ZERO, 10, RoundKit.GLOW)
	# Knotted ends of rope, and the last of a sheet still tied to the back.
	for knot: Vector3 in [Vector3(-0.42, 1.02, -0.45), Vector3(0.5, 0.98, -0.42), Vector3(-0.5, 0.95, 0.5)] as Array[Vector3]:
		var from: Vector3 = BALL_AT + knot.normalized() * (BALL_R + 0.02)
		kit.ring(0.07, 0.022, STEEL_DARK, from, Vector3(90, 0, 0), 10)
		kit.ball(Vector3.ONE * 0.1, ROPE, from + Vector3(0, -0.06, 0) + knot * 0.05, Vector3.ZERO, 8)
		kit.tube(RoundKit.curve([from, from + Vector3(knot.x * 0.35, -0.14, knot.z * 0.3), from + Vector3(knot.x * 0.42, -0.42, knot.z * 0.4)] as Array[Vector3], 4), 0.022, ROPE, 5)
	var tail: Array[PackedVector3Array] = []
	for i: int in 7:
		var row := PackedVector3Array()
		for j: int in 8:
			var way := Vector3(0.2 + j * 0.13, 1.25 - i * 0.2, 0.55).normalized()
			row.append(BALL_AT + way * (BALL_R + 0.03 + 0.025 * sin(j * 2.1 + i * 0.4)))
		tail.append(row)
	kit.cloth(tail, func(_i: int, j: int) -> Color: return GREEN if j % 2 == 0 else CREAM)


## The green ring round the door, and what is inside it.
static func _pod_hatchway(kit: RoundKit) -> void:
	kit.lathe([Vector2(DOOR_R - 0.03, -0.12), Vector2(DOOR_R + 0.17, -0.12), Vector2(DOOR_R + 0.2, 0.02), Vector2(DOOR_R + 0.16, 0.12), Vector2(DOOR_R + 0.03, 0.14), Vector2(DOOR_R - 0.03, 0.09), Vector2(DOOR_R - 0.03, -0.12)] as Array[Vector2],
		[GREEN], Vector3(0, 0, -1.0), Vector3(-90, 0, 0), 28)
	for i: int in 12:
		var way: float = TAU * (i + 0.5) / 12.0
		kit.ball(Vector3(0.07, 0.07, 0.05), CREAM_SHADE, Vector3(cos(way) * (DOOR_R + 0.1), sin(way) * (DOOR_R + 0.1), -1.125), Vector3.ZERO, 6)
	# A drum somebody lives in: warm at the back, with a cushion.
	kit.lathe([Vector2(0, -0.15), Vector2(DOOR_R - 0.02, -0.15), Vector2(DOOR_R - 0.02, 1.02)] as Array[Vector2], [Color("#c98a4e"), Color("#8f5d38")], Vector3.ZERO, Vector3(-90, 0, 0), 24, RoundKit.GLOW, true)
	for i: int in 8:
		var way: float = TAU * i / 8.0
		kit.ball(Vector3(0.09, 0.09, 0.03), Color("#5d4533"), Vector3(cos(way) * 0.38, sin(way) * 0.38, 0.14), Vector3.ZERO, 8)
	kit.ball(Vector3(0.22, 0.22, 0.22), WARM, Vector3(0, 0.36, -0.2), Vector3.ZERO, 10, RoundKit.GLOW)
	kit.ball(Vector3(0.85, 0.3, 0.55), TERRACOTTA, Vector3(-0.05, -0.42, -0.45))
	kit.ball(Vector3(0.4, 0.26, 0.3), MUSTARD, Vector3(0.22, -0.28, -0.4), Vector3(0, 0, 25))
	# The catch, on the other side from the hinge.
	kit.box(Vector3(0.16, 0.26, 0.12), STEEL, Vector3(-DOOR_R - 0.13, 0, -1.15))
	for y: float in [-0.2, 0.2]:
		kit.box(Vector3(0.16, 0.13, 0.14), STEEL, Vector3(HINGE_X + 0.03, y, -1.13))


## The door itself, about its own middle: a steel rim round a dark glass bowl.
static func _pod_hatch(kit: RoundKit) -> void:
	kit.lathe([Vector2(DOOR_R - 0.17, 0.03), Vector2(DOOR_R - 0.02, 0.05), Vector2(DOOR_R, 0), Vector2(DOOR_R - 0.02, -0.05), Vector2(DOOR_R - 0.17, -0.06), Vector2(DOOR_R - 0.17, 0.03)] as Array[Vector2],
		[CREAM], Vector3.ZERO, Vector3(-90, 0, 0), 28)
	kit.ball(Vector3(0.92, 0.92, 0.3), Color("#24404a"), Vector3(0, 0, 0.02), Vector3.ZERO, 20, RoundKit.GLASS)
	for glint: Vector3 in [Vector3(0.32, 0.35, 1.7), Vector3(0.32, 1.95, 2.2), Vector3(0.2, 0.6, 1.3)] as Array[Vector3]:  # Light caught in the glass.
		for face: float in [-1.0, 1.0]:
			var arc: Array[Vector3] = []
			for i: int in 7:
				var way: float = lerpf(glint.y, glint.z, i / 6.0)
				var out: float = glint.x
				arc.append(Vector3(cos(way) * out, sin(way) * out, 0.02 + face * (0.15 * sqrt(1.0 - pow(out / 0.46, 2.0)) + 0.004)))
			kit.tube(arc, 0.026, TEAL, 5, 1.0, RoundKit.GLOW)
	for y: float in [-0.2, 0.2]:
		kit.box(Vector3(0.24, 0.08, 0.07), STEEL_DARK, Vector3(HINGE_X - 0.13, y, -0.05))
	kit.box(Vector3(0.12, 0.2, 0.1), STEEL_DARK, Vector3(-DOOR_R + 0.04, 0, -0.07))
	kit.box(Vector3(0.05, 0.13, 0.05), TEAL, Vector3(-DOOR_R + 0.04, 0, -0.125), Vector3.ZERO, -1.0, -1.0, RoundKit.GLOW)


## Two parachutes that were bedsheets, over the rocks they came down on.
static func fallen_sheets(parent: Node3D) -> void:
	RoundKit.node(parent, "Rocks", "fallen_rocks", func(kit: RoundKit) -> void:
		for rock: Array in [[Vector3(1.25, 0.05, 0.75), Vector3(1.5, 1.1, 0.9)], [Vector3(2.3, 0.05, 0.75), Vector3(0.8, 0.65, 0.7)], [Vector3(-1.35, 0.05, 0.9), Vector3(1.3, 0.95, 0.8)], [Vector3(-2.45, 0.02, 0.55), Vector3(0.7, 0.45, 0.6)], [Vector3(2.55, 0.0, -0.45), Vector3(0.45, 0.32, 0.4)]] as Array[Array]:
			kit.ball(rock[1], ROCK, rock[0], Vector3(0, 30, 6), 10))
	RoundKit.node(parent, "Bedsheet", "fallen_striped", func(kit: RoundKit) -> void: _draped(kit, true), Vector3(1.25, 0, 0), Vector3(0, 12, 0))
	RoundKit.node(parent, "Bedsheet2", "fallen_spotted", func(kit: RoundKit) -> void: _draped(kit, false), Vector3(-1.2, 0, 0.1), Vector3(0, -16, 0))


static func _drape_y(x: float, z: float) -> float:
	var over: float = 0.66 * exp(-(x * x * 1.9 + z * z * 2.6))
	return maxf(over + 0.05 + 0.045 * sin(x * 7.0 + z * 2.0) * (0.3 + absf(z)) + 0.03 * cos(z * 6.0 - x * 3.0), 0.03)


static func _draped(kit: RoundKit, striped: bool) -> void:
	const COLS: int = 18
	const ROWS: int = 12
	var rows: Array[PackedVector3Array] = []
	for i: int in ROWS + 1:
		var row := PackedVector3Array()
		for j: int in COLS + 1:
			var x: float = (float(j) / COLS - 0.5) * 2.3
			var z: float = (float(i) / ROWS - 0.5) * (1.8 + 0.12 * sin(j * 0.9))
			row.append(Vector3(x, _drape_y(x, z), z))
		rows.append(row)
	kit.cloth(rows, func(_i: int, j: int) -> Color: return (GREEN if (j / 2) % 2 == 0 else CREAM) if striped else CREAM)
	if striped:
		_sewn(kit, Vector2(0.42, -0.5), 0.34, BLUE)
		_sewn(kit, Vector2(-0.5, -0.25), 0.3, MUSTARD)
	else:
		for spot: Vector2 in [Vector2(-0.8, -0.55), Vector2(-0.3, -0.7), Vector2(0.25, -0.35), Vector2(0.85, -0.6), Vector2(-0.6, -0.05), Vector2(0.05, 0.1), Vector2(0.6, 0.05), Vector2(-0.95, 0.4), Vector2(-0.3, 0.5), Vector2(0.35, 0.55), Vector2(0.95, 0.45)] as Array[Vector2]:
			_on_drape(kit, spot, 0.1, TERRACOTTA, true)
		_sewn(kit, Vector2(-0.2, -0.32), 0.3, GREEN)
		_sewn(kit, Vector2(0.65, -0.28), 0.26, MAUVE)
	for end: Vector2 in [Vector2(-1.12, -0.86), Vector2(1.12, -0.86)] as Array[Vector2]:  # The cords it hung by.
		var from := Vector3(end.x, _drape_y(end.x, end.y) + 0.02, end.y)
		kit.ball(Vector3.ONE * 0.12, ROPE, from, Vector3.ZERO, 8)
		kit.tube(RoundKit.curve([from, from + Vector3(end.x * 0.2, -0.02, -0.25), from + Vector3(end.x * 0.05, -0.02, -0.5), from + Vector3(end.x * 0.3, -0.02, -0.62)] as Array[Vector3], 4), 0.022, ROPE, 5)


static func _on_drape(kit: RoundKit, at: Vector2, half: float, tint: Color, round_it: bool) -> void:
	var rows: Array[PackedVector3Array] = []
	for i: int in 5:
		var row := PackedVector3Array()
		for j: int in 5:
			var off: Vector2 = RoundKit._pinch(Vector2(j, i) * 0.5 - Vector2.ONE, round_it) * half
			var x: float = at.x + off.x
			var z: float = at.y + off.y
			row.append(Vector3(x, _drape_y(x, z) + 0.022, z))
		rows.append(row)
	kit.skin_from(rows, [tint], Vector3(at.x, -5, at.y))


static func _sewn(kit: RoundKit, at: Vector2, wide: float, tint: Color) -> void:
	_on_drape(kit, at, wide * 0.5, tint, false)
	if kit.plain:
		return
	var half: float = wide * 0.5 - 0.035
	for side: int in 4:
		for i: int in 3:
			var along: float = (i - 1) * wide * 0.28
			var a := Vector2(along - 0.03, half)
			var b := Vector2(along + 0.03, half)
			a = a.rotated(side * PI * 0.5) + at
			b = b.rotated(side * PI * 0.5) + at
			kit.rod(Vector3(a.x, _drape_y(a.x, a.y) + 0.034, a.y), Vector3(b.x, _drape_y(b.x, b.y) + 0.034, b.y), 0.01, CREAM, 4)


## A line of odd socks and one mended sheet, between two striped poles.
static func washing_line(parent: Node3D, half_m: float, high_m: float) -> void:
	RoundKit.node(parent, "Poles", "line_poles_%.2f_%.2f" % [half_m, high_m], func(kit: RoundKit) -> void:
		for side: float in [-1.0, 1.0]:
			_striped_pole(kit, Vector3(side * half_m, 0, 0), high_m + 0.12)
		var rope: Array[Vector3] = []
		for i: int in 13:
			rope.append(Vector3(lerpf(-half_m, half_m, i / 12.0), _line_y(lerpf(-1.0, 1.0, i / 12.0), high_m), 0))
		kit.tube(rope, 0.02, ROPE, 5))
	RoundKit.node(parent, "Bedsheet", "line_sheet", func(kit: RoundKit) -> void: _hung_sheet(kit), Vector3(1.4, _line_y(1.4 / half_m, high_m), 0))
	const SOCKS: Array[Array] = [[CREAM, MUSTARD, 3], [GREEN, CREAM, 2], [PINK, TERRACOTTA, 0], [MAUVE, CREAM, 3], [MUSTARD, BROWN, 2], [BLUE, CREAM, 0]]
	for i: int in SOCKS.size():
		var x: float = 0.36 - i * 0.5
		var sock: Array = SOCKS[i]
		RoundKit.node(parent, "Sock%d" % (i + 1), "sock_%d" % i, func(kit: RoundKit) -> void: _sock(kit, sock[0], sock[1], sock[2]),
			Vector3(x, _line_y(x / half_m, high_m), 0), Vector3(0, 0, [4, -5, 2, 7, -3, 5][i]))


static func _line_y(along: float, high_m: float) -> float:
	return high_m - 0.16 * (1.0 - along * along)


static func _striped_pole(kit: RoundKit, at: Vector3, high_m: float) -> void:
	kit.can(0.2, 0.15, 0.16, GREEN_DARK, at, Vector3.ZERO, 12, 0.05)
	var line: Array[Vector2] = []
	var tints: Array[Color] = []
	const BANDS: int = 9
	for i: int in BANDS + 1:
		line.append(Vector2(0.075, high_m * i / BANDS))
		tints.append(CREAM if i % 2 == 0 else GREEN)
	kit.lathe(line, tints, at, Vector3.ZERO, 10)
	kit.can(0.11, 0.11, 0.08, GREEN_DARK, at + Vector3.UP * high_m, Vector3.ZERO, 10)
	kit.ball(Vector3.ONE * 0.17, TEAL, at + Vector3.UP * (high_m + 0.13), Vector3.ZERO, 10, RoundKit.GLOW)


static func _peg(kit: RoundKit, at: Vector3) -> void:
	kit.box(Vector3(0.05, 0.16, 0.07), WOOD, at + Vector3(0, 0.01, 0))


static func _hung_sheet(kit: RoundKit) -> void:
	var rows: Array[PackedVector3Array] = []
	for i: int in 7:
		var row := PackedVector3Array()
		for j: int in 13:
			var down: float = i / 6.0
			row.append(Vector3((j / 12.0 - 0.5) * 1.6, -down * 1.25 - 0.05 * absf(sin(j * 0.52)) * (1.0 - down), sin(j * 1.05) * 0.055 * (0.35 + down)))
		rows.append(row)
	kit.cloth(rows, func(_i: int, j: int) -> Color: return GREEN if (j / 2) % 2 == 0 else CREAM)
	for face: float in [-1.0, 1.0]:
		kit.box(Vector3(0.36, 0.34, 0.02), BLUE, Vector3(-0.32, -0.8, face * 0.07), Vector3(0, 0, 8), 0.005)
		kit.box(Vector3(0.28, 0.3, 0.02), MUSTARD, Vector3(0.38, -0.42, face * 0.06), Vector3(0, 0, -7), 0.005)
	for i: int in 3:
		_peg(kit, Vector3(i * 0.76 - 0.76, 0, 0))


## One sock hung by its cuff. `style` 0 is ribbed, 2 is spotted, 3 is striped.
static func _sock(kit: RoundKit, main: Color, other: Color, style: int) -> void:
	var path: Array[Vector3] = RoundKit.curve([Vector3(0, -0.04, 0), Vector3(0, -0.26, 0), Vector3(0.015, -0.42, 0), Vector3(0.1, -0.53, 0), Vector3(0.26, -0.56, 0)] as Array[Vector3], 3)
	var rows: Array[PackedVector3Array] = []
	var tints: Array[Color] = []
	for i: int in path.size():
		var way: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var side := Vector3(-way.y, way.x, 0)
		var half := Vector2(0.105 + (0.015 if i < 2 else 0.0), 0.07)
		if i >= path.size() - 2:
			half *= 0.8 if i == path.size() - 2 else 0.45
		var row := PackedVector3Array()
		for j: int in 10:
			var bit: float = TAU * (j + 0.5) / 10.0
			row.append(path[i] + side * cos(bit) * half.x + Vector3.BACK * sin(bit) * half.y)
		rows.append(row)
		var edge: bool = i < 2 or i >= path.size() - 4
		tints.append(other if edge or (style == 3 and i % 3 == 0) else (main.darkened(0.08) if style == 0 and i % 2 == 0 else main))
	for end: int in [0, -1]:
		var shut := PackedVector3Array()
		shut.resize(10)
		shut.fill(path[end])
		if end == 0:
			rows.insert(0, shut)
			tints.insert(0, other.darkened(0.3))
		else:
			rows.append(shut)
	kit.skin(rows, tints)
	if style == 2:
		for spot: Vector2 in [Vector2(-0.04, -0.2), Vector2(0.045, -0.27), Vector2(-0.03, -0.36)] as Array[Vector2]:
			for face: float in [-1.0, 1.0]:
				kit.ball(Vector3(0.05, 0.05, 0.02), other, Vector3(spot.x, spot.y, face * 0.066), Vector3.ZERO, 8)
	_peg(kit, Vector3.ZERO)


## Gerald's bench with everything on it but Gerald: two gas bottles and the round dial.
static func gerald_bench(parent: Node3D, size: Vector3) -> void:
	RoundKit.node(parent, "Bench", "gerald_bench", func(kit: RoundKit) -> void:
		var top: float = BENCH_TOP
		kit.box(Vector3(size.x, 0.09, size.z * 0.86), WOOD, Vector3(0, top - 0.045, 0), Vector3.ZERO, 0.05)
		kit.box(Vector3(size.x * 0.9, 0.05, size.z * 0.6), WOOD_DARK, Vector3(0, 0.14, 0.02), Vector3.ZERO, 0.03)
		kit.box(Vector3(0.72, 0.24, 0.04), WOOD_DARK, Vector3(0, top - 0.2, -size.z * 0.43), Vector3.ZERO, 0.01)
		for side: float in [-1.0, 1.0]:
			for front: float in [-1.0, 1.0]:
				kit.box(Vector3(0.1, top - 0.06, 0.1), GREEN, Vector3(side * (size.x * 0.5 - 0.1), (top - 0.06) * 0.5, front * (size.z * 0.43 - 0.09)))
			kit.rod(Vector3(side * (size.x * 0.5 - 0.12), 0.24, -size.z * 0.36), Vector3(side * (size.x * 0.5 - 0.36), top - 0.08, -size.z * 0.36), 0.03, GREEN_DARK, 6))
	RoundKit.node(parent, "GasBottles", "gerald_bottles", func(kit: RoundKit) -> void:
		_bottle(kit, Vector3(0.0, 0, 0.0), CREAM, GREEN, 0.95)
		_bottle(kit, Vector3(-0.3, 0, 0.12), GREEN, CREAM, 0.8)
		kit.tube(RoundKit.curve([Vector3(0, 1.06, 0), Vector3(0.12, 1.14, 0), Vector3(0.24, 0.95, 0.02), Vector3(0.3, 0.6, 0.05)] as Array[Vector3], 4), 0.02, STEEL_DARK, 5), Vector3(-0.72, 0, 0.72), Vector3.ZERO)
	RoundKit.node(parent, "AirDial", "gerald_dial", _dial, Vector3(-0.71, BENCH_TOP, -0.16), Vector3(0, 10, 0))


static func _bottle(kit: RoundKit, at: Vector3, main: Color, band: Color, high: float) -> void:
	kit.lathe([Vector2(0, 0), Vector2(0.12, 0), Vector2(0.15, 0.04), Vector2(0.15, high * 0.42), Vector2(0.153, high * 0.43), Vector2(0.153, high * 0.6), Vector2(0.15, high * 0.61), Vector2(0.15, high * 0.76), Vector2(0.12, high * 0.88), Vector2(0.055, high * 0.95), Vector2(0.05, high), Vector2(0, high)] as Array[Vector2],
		[main, main, main, main, band, main, main, main, main, STEEL, STEEL], at, Vector3.ZERO, 14)
	kit.can(0.03, 0.03, 0.12, STEEL_DARK, at + Vector3.UP * (high - 0.02), Vector3.ZERO, 8)
	kit.ring(0.065, 0.02, STEEL, at + Vector3.UP * (high + 0.1), Vector3.ZERO, 12)


## Green, then yellow, then red, and a needle well inside the green.
static func _dial(kit: RoundKit) -> void:
	const R: float = 0.2
	kit.can(0.13, 0.09, 0.07, GREEN_DARK, Vector3.ZERO, Vector3.ZERO, 12)
	kit.can(0.035, 0.035, 0.1, STEEL, Vector3(0, 0.05, 0), Vector3.ZERO, 8)
	var face: Transform3D = kit.frame
	kit.frame = face * RoundKit.pose(Vector3(0, 0.31, 0), Vector3(-90, 0, 0))
	kit.can(R, R, 0.1, GREEN, Vector3(0, -0.04, 0), Vector3.ZERO, 20, 0.03)
	kit.can(R - 0.035, R - 0.035, 0.012, CREAM, Vector3(0, 0.055, 0), Vector3.ZERO, 20, 0.0)
	kit.frame = face * RoundKit.pose(Vector3(0, 0.31, -0.072), Vector3.ZERO)
	for i: int in 9:
		var way: float = lerpf(-0.45, PI + 0.45, i / 8.0)  # From the viewer's left, over the top.
		var tint: Color = GREEN_DARK if i < 5 else (MUSTARD if i < 7 else TERRACOTTA)
		kit.box(Vector3(0.05, 0.035, 0.012), tint, Vector3(cos(way), sin(way), 0) * 0.125, Vector3(0, 0, rad_to_deg(way) + 90), 0.002)
	kit.rod(Vector3(0, 0, -0.01), Vector3(cos(0.9), sin(0.9), 0) * 0.105 + Vector3(0, 0, -0.01), 0.011, DARK, 5)
	kit.ball(Vector3.ONE * 0.045, STEEL_DARK, Vector3(0, 0, -0.01), Vector3.ZERO, 8)
	kit.frame = face


## One Gerald of the three, standing on the bench's top.
static func gerald(parent: Node3D, size: String) -> MeshInstance3D:
	return RoundKit.node(parent, size.capitalize(), "gerald_" + size, { SEEDLING: _seedling, YOUNG: _young, FULL: _full }[size])


## Two leaves and a curl, in a jar.
static func _seedling(kit: RoundKit) -> void:
	kit.frame = Transform3D(Basis.from_scale(Vector3.ONE * 1.25), Vector3.ZERO)
	kit.lathe([Vector2(0, 0), Vector2(0.15, 0), Vector2(0.18, 0.03), Vector2(0.18, 0.2), Vector2(0, 0.2)] as Array[Vector2], [SOIL], Vector3.ZERO, Vector3.ZERO, 14)
	kit.can(0.184, 0.184, 0.03, Color("#a9c9c4"), Vector3.ZERO, Vector3.ZERO, 14, 0.01, RoundKit.GLASS)
	for y: float in [0.24, 0.32]:  # Glass, by its rims: nothing here needs to be seen through.
		kit.ring(0.18, 0.014, Color("#cfe6e0"), Vector3(0, y, 0), Vector3.ZERO, 16, RoundKit.GLASS)
	for i: int in 4:
		var way: float = TAU * (i + 0.5) / 4.0
		kit.rod(Vector3(cos(way) * 0.18, 0.2, sin(way) * 0.18), Vector3(cos(way) * 0.18, 0.32, sin(way) * 0.18), 0.009, Color("#cfe6e0"), 4, RoundKit.GLASS)
	kit.tube(RoundKit.curve([Vector3(0, 0.17, 0), Vector3(0.015, 0.3, 0), Vector3(-0.01, 0.42, 0), Vector3(0, 0.5, 0)] as Array[Vector3], 3), 0.022, LEAF, 6, 0.7)
	kit.leaf(0.27, 0.19, LEAF_LIGHT, Vector3(0.01, 0.47, 0), Vector3(0, 10, 28))
	kit.leaf(0.25, 0.18, LEAF, Vector3(-0.01, 0.46, 0), Vector3(0, 190, 24))
	_curl(kit, Vector3(0, 0.5, 0), 0.06, 1.0)


static func _curl(kit: RoundKit, at: Vector3, wide: float, way: float) -> void:
	var path: Array[Vector3] = [at]
	for i: int in 11:
		var bit: float = i / 10.0
		var turn: float = bit * TAU * 1.15
		var out: float = wide * (1.0 - bit * 0.65)
		path.append(at + Vector3(way * (wide - cos(turn) * out), wide * 1.2 + sin(turn) * out, 0.0))
	kit.tube(path, 0.013, LEAF_LIGHT, 5, 0.6)


## Pairs of leaves up a stalk, in a can somebody sat on.
static func _young(kit: RoundKit) -> void:
	var line: Array[Vector2] = [Vector2(0, 0), Vector2(0.2, 0)]
	var tints: Array[Color] = [STEEL]
	for i: int in 9:
		line.append(Vector2(0.215 if i % 2 == 0 else 0.2, 0.03 + i * 0.045))
		tints.append(STEEL)
	line.append_array([Vector2(0.225, 0.42), Vector2(0.225, 0.45), Vector2(0.195, 0.45), Vector2(0.19, 0.4), Vector2(0, 0.41)])
	tints.append_array([STEEL, STEEL, STEEL, STEEL_DARK, SOIL, SOIL])
	kit.lathe(line, tints, Vector3.ZERO, Vector3(0, 0, 1.5), 16)
	kit.ball(Vector3(0.18, 0.15, 0.05), STEEL_DARK, Vector3(0.09, 0.2, -0.19), Vector3(0, -24, 20), 10)
	kit.box(Vector3(0.17, 0.13, 0.02), CREAM, Vector3(-0.08, 0.23, -0.205), Vector3(0, 20, -6), 0.004)
	var stalk: Array[Vector3] = RoundKit.curve([Vector3(0, 0.38, 0), Vector3(0.03, 0.6, 0), Vector3(-0.03, 0.85, 0), Vector3(0.02, 1.08, 0)] as Array[Vector3], 4)
	kit.tube(stalk, 0.03, LEAF, 6, 0.55)
	for i: int in 4:
		var at: Vector3 = stalk[2 + i * 3 - (1 if i == 3 else 0)]
		for side: int in 2:
			var tint: Color = LEAF_LIGHT if (i + side) % 2 == 0 else LEAF
			kit.leaf(0.34 - i * 0.045, 0.22 - i * 0.025, tint, at, Vector3(0, side * 180 + i * 34 - 24, 22 + i * 5))
	_curl(kit, stalk[-1], 0.07, 1.0)
	_curl(kit, stalk[7], 0.05, -1.0)


## Up a pipe trellis in a patched tub, with pods.
static func _full(kit: RoundKit) -> void:
	var line: Array[Vector2] = [Vector2(0, 0), Vector2(0.36, 0)]
	var tints: Array[Color] = [STEEL]
	for i: int in 7:
		line.append(Vector2(0.4 + i * 0.008 + (0.012 if i % 2 == 0 else 0.0), 0.03 + i * 0.055))
		tints.append(STEEL)
	line.append_array([Vector2(0.48, 0.39), Vector2(0.48, 0.43), Vector2(0.44, 0.43), Vector2(0.43, 0.37), Vector2(0, 0.39)])
	tints.append_array([STEEL, STEEL, STEEL, STEEL_DARK, SOIL, SOIL])
	kit.frame = RoundKit.pose(Vector3.ZERO) * Transform3D(Basis.from_scale(Vector3(1.2, 1, 0.84)), Vector3.ZERO)
	kit.lathe(line, tints, Vector3.ZERO, Vector3.ZERO, 20)
	kit.box(Vector3(0.26, 0.22, 0.03), CREAM, Vector3(0.16, 0.2, -0.405), Vector3(0, -22, 5), 0.005)
	kit.box(Vector3(0.22, 0.2, 0.03), GREEN, Vector3(-0.2, 0.2, -0.395), Vector3(0, 27, -6), 0.005)
	kit.frame = Transform3D.IDENTITY
	const HIGH: float = 1.72
	for x: float in [-0.44, 0.0, 0.44]:
		kit.rod(Vector3(x, 0.34, 0.12), Vector3(x, HIGH, 0.12), 0.026, STEEL)
		kit.ball(Vector3.ONE * 0.075, CREAM, Vector3(x, HIGH, 0.12), Vector3.ZERO, 8)
	for y: float in [0.74, 1.14, 1.54]:
		kit.rod(Vector3(-0.52, y, 0.12), Vector3(0.52, y, 0.12), 0.022, STEEL)
		for x: float in [-0.44, 0.0, 0.44]:
			kit.box(Vector3(0.08, 0.08, 0.08), CREAM, Vector3(x, y, 0.12))
	for vine: float in [-1.0, 0.0, 1.0]:
		var knots: Array[Vector3] = [Vector3(vine * 0.16, 0.36, 0)]
		for i: int in 6:
			knots.append(Vector3(vine * 0.36 + (0.11 if i % 2 == 0 else -0.11), 0.6 + i * 0.23, 0.02 if i % 2 == 0 else 0.1))
		var path: Array[Vector3] = RoundKit.curve(knots, 3)
		kit.tube(path, 0.026, LEAF.darkened(0.12), 5, 0.5)
		for i: int in 6:
			var at: Vector3 = path[2 + i * 3]
			var tint: Color = LEAF_LIGHT if i % 2 == 0 else LEAF
			kit.leaf(0.29 - i * 0.012, 0.23, tint, at, Vector3(-32, (18 if i % 2 == 0 else 162) + vine * 14, 14 - i * 3))
			if i % 2 == (0 if vine != 0.0 else 1) and i < 5:
				_pod_of_peas(kit, at + Vector3(0.09 if i % 4 == 0 else -0.09, -0.06, -0.09), 14.0 * (1 if i % 4 == 0 else -1))
		_curl(kit, path[-1], 0.05, vine if vine != 0.0 else 1.0)


## A fat pod hanging by its cap, with the peas showing through its side.
static func _pod_of_peas(kit: RoundKit, at: Vector3, lean: float) -> void:
	var was: Transform3D = kit.frame
	kit.frame = was * RoundKit.pose(at, Vector3(0, 0, lean))
	kit.ball(Vector3(0.115, 0.36, 0.1), LEAF_LIGHT, Vector3(0, -0.2, 0), Vector3.ZERO, 8)
	for i: int in 3:
		kit.ball(Vector3.ONE * 0.082, Color("#a9dc74"), Vector3(0, -0.11 - i * 0.088, -0.026), Vector3.ZERO, 6)
	kit.ball(Vector3(0.08, 0.05, 0.08), LEAF.darkened(0.2), Vector3(0, -0.02, 0), Vector3.ZERO, 6)
	kit.frame = was


## The lamp from over the ring's front door, still lit, on a post of its own.
static func ring_lamp(parent: Node3D) -> void:
	RoundKit.node(parent, "Post", "ring_lamp_post", func(kit: RoundKit) -> void:
		kit.can(0.34, 0.24, 0.16, GREEN, Vector3.ZERO, Vector3.ZERO, 16, 0.05)
		kit.can(0.085, 0.07, 2.2, CREAM, Vector3(0, 0.1, 0), Vector3.ZERO, 12)
		for y: float in [0.5, 2.05]:
			kit.can(0.115, 0.115, 0.12, MUSTARD, Vector3(0, y, 0), Vector3.ZERO, 12)
		kit.can(0.16, 0.27, 0.12, GREEN, Vector3(0, 2.26, 0), Vector3.ZERO, 16, 0.03)
		for i: int in 4:  # The cage it had against the ring's corners.
			var way: float = TAU * (i + 0.5) / 4.0
			var out := Vector3(cos(way), 0, sin(way))
			kit.tube(RoundKit.curve([out * 0.23 + Vector3.UP * 2.36, out * 0.27 + Vector3.UP * 2.58, out * 0.22 + Vector3.UP * 2.8] as Array[Vector3], 3), 0.018, STEEL_DARK, 5)
		kit.lathe([Vector2(0, 2.8), Vector2(0.3, 2.78), Vector2(0.31, 2.83), Vector2(0.2, 2.94), Vector2(0.07, 3.0), Vector2(0, 3.0)] as Array[Vector2], [GREEN], Vector3.ZERO, Vector3.ZERO, 16)
		kit.ring(0.06, 0.016, STEEL, Vector3(0, 3.04, 0), Vector3(90, 0, 0), 10)
		kit.box(Vector3(0.98, 0.34, 0.05), GREEN_DARK, Vector3(0, 1.5, -0.085), Vector3.ZERO, 0.02)
		kit.box(Vector3(0.9, 0.26, 0.04), DARK, Vector3(0, 1.5, -0.105), Vector3.ZERO, 0.015))
	RoundKit.node(parent, "Light", "ring_lamp_light", func(kit: RoundKit) -> void:
		kit.ball(Vector3(0.4, 0.44, 0.4), WARM, Vector3.ZERO, Vector3.ZERO, 14, RoundKit.GLOW), Vector3(0, 2.58, 0))
