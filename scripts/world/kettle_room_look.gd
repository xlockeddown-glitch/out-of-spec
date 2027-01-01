class_name KettleRoomLook
extends RefCounted
## The shapes of the kettle room at the belt hub (KettleRoom), drawn in code. Its front (+z) looks at the camera.

const PLASTER := Color("f2dcc0")
const CLAY := Color("d98b6a")
const BRASS := Color("ffd98a")
const PIPE := Color("7d8fa3")
const KETTLE := Color("3fa9a5")
const KETTLE_LIGHT := Color("8fdcd2")
const REED: Array[Color] = [Color("e9c987"), Color("dcb36c"), Color("f2d9a3")]
const POST := Color("a9683f")
const CORAL := Color("f08a72")
const CUSHIONS: Array[Color] = [Color("f6a5b5"), Color("ffd27a"), Color("a9e6c4"), Color("c9b6f0"), Color("ff9f80")]
const RUG: Array[Color] = [Color("f08a72"), Color("fff0d6"), Color("7fc9c0"), Color("fff0d6"), Color("ffb9a3")]
const PAVER: Array[Color] = [Color("c9c3d2"), Color("b7b0c4"), Color("dad4df"), Color("a9a2b8")]
const FLAME := Color("ffb347")
const EMBER := Color("ff7a4e")
const COLD := Color("4b4658")
const CREAM := Color("fff6e4")
const GREEN := Color("6fd08c")
const TEA := Color("b5653a")

const STOVE := Vector3(-0.85, 0.06, -0.75)
const KETTLE_AT := Vector3(0.0, 1.0, 0.12)
const BELLOWS := Vector3(0.28, 0.07, -0.1)
const DIAL := Vector3(0.62, 1.72, -1.95)
const TABLE := Vector3(0.45, 0.06, -1.35)
const CUP_Y: float = 0.56
const WALL_M: float = 2.6
const BENCH_M: float = 2.05
const DIAL_M: float = 0.44
const LAMPS: int = 5


static func build(stage: int) -> Node3D:
	var out := Node3D.new()
	out.name = "Stage%d" % stage
	RoundKit.node(out, "Floor", "kettle_room_floor_%s" % (stage > 0), _floor.bind(stage > 0))
	if stage == 0:
		return out
	RoundKit.node(out, "Stove", "kettle_room_stove_%s" % (stage > 2), _stove.bind(stage > 2), STOVE)
	RoundKit.node(out, "Kettle", "kettle_room_kettle", kettle, STOVE + KETTLE_AT, Vector3(0, -25, 0))
	if stage > 1:
		RoundKit.node(out, "Wall", "kettle_room_wall", _wall)
		RoundKit.node(out, "Bench", "kettle_room_bench", _bench)
		RoundKit.node(out, "Table", "kettle_room_table", _table, TABLE)
		RoundKit.node(out, "Bellows", "kettle_room_bellows", _bellows, BELLOWS)
		RoundKit.node(out, "Hose", "kettle_room_hose", _hose)
	return out


## A place on the curve of the wall, `turn` degrees to the right of the middle of the back.
static func on_curve(turn: float, far: float, y: float) -> Vector3:
	return Vector3(sin(deg_to_rad(turn)) * far, y, -cos(deg_to_rad(turn)) * far)


static func wall_top(turn: float) -> float:
	return 1.0 + 0.75 * pow(cos(deg_to_rad(turn * 0.86)), 2.0)


## Round paving stones in rings. Before the work some are missing or tilted, and dust lies on them.
static func _floor(k: RoundKit, whole: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("kettle floor")
	k.can(2.95, 2.85, 0.03, Color("8d87a0"), Vector3(0, -0.01, 0), Vector3.ZERO, 40, 0.01)
	var rings: Array[int] = [1, 6, 12, 18, 24]
	for r: int in rings.size():
		for i: int in rings[r]:
			var way: float = TAU * (i + 0.5 * (r % 2)) / rings[r]
			var at := Vector3(sin(way) * r * 0.64, 0.0, cos(way) * r * 0.64)
			var gone: bool = not whole and (r * 7 + i * 5) % 6 == 0 and r > 1
			if gone:
				continue
			var tips: bool = not whole and (r * 3 + i) % 5 == 0
			k.can(0.335, 0.3, 0.075, PAVER[rng.randi() % 4], at - Vector3(0, 0.01, 0), Vector3(7, i * 40, 5) if tips else Vector3(0, i * 23, 0), 11, 0.025)
	if whole:
		return
	# Where the stove should go: a ring of set stones with nothing in it, and what was left lying about.
	for i: int in 10:
		if i in [2, 3]:
			continue
		var way: float = TAU * i / 10.0
		k.ball(Vector3(0.34, 0.24, 0.26), FootbridgeLook.STONE[i % 5], STOVE + Vector3(sin(way) * 0.6, 0.08, cos(way) * 0.6), Vector3(0, rad_to_deg(way), 0), 10)
	k.can(0.16, 0.16, 0.7, PIPE, Vector3(1.0, 0.2, -0.9), Vector3(0, 35, 90), 14, 0.03)
	k.ring(0.17, 0.035, BRASS, Vector3(0.99, 0.2, -0.9), Vector3(0, 35, 90), 14)
	for heap: Array in [[1.7, -1.5, 1.1], [-2.1, 0.7, 0.9], [0.6, 2.1, 0.7]]:
		k.ball(Vector3(heap[2], heap[2] * 0.34, heap[2] * 0.8), PAVER[3].darkened(0.08), Vector3(heap[0], 0.02, heap[1]), Vector3(0, heap[2] * 90.0, 0), 14)
	for i: int in 3:
		k.can(0.335, 0.3, 0.09, PAVER[i], Vector3(1.75, 0.04 + i * 0.09, 0.5), Vector3(0, i * 50, 2), 11, 0.025)


## A round clay stove on a foot of stones, with a brass door, a wide hot plate and a pipe with a hat.
static func _stove(k: RoundKit, burns: bool) -> void:
	for i: int in 11:
		var way: float = TAU * i / 11.0
		k.ball(Vector3(0.36, 0.28, 0.3), FootbridgeLook.STONE[(i * 2) % 5], Vector3(sin(way) * 0.56, 0.1, cos(way) * 0.56), Vector3(0, rad_to_deg(way), 0), 11)
	k.lathe([Vector2(0.0, 0.05), Vector2(0.56, 0.05), Vector2(0.66, 0.25), Vector2(0.67, 0.5), Vector2(0.58, 0.76), Vector2(0.46, 0.9), Vector2(0.0, 0.92)],
		[PLASTER], Vector3.ZERO, Vector3.ZERO, 28)
	k.ring(0.665, 0.035, CLAY, Vector3(0, 0.66, 0), Vector3.ZERO, 28)
	k.can(0.52, 0.5, 0.07, COLD, Vector3(0, 0.89, 0), Vector3.ZERO, 26, 0.025)
	# The door looks at the camera: a round window in a brass frame.
	k.ball(Vector3(0.5, 0.5, 0.12), EMBER if burns else COLD, Vector3(0, 0.42, 0.63), Vector3.ZERO, 20, RoundKit.GLOW if burns else RoundKit.MATTE)
	if burns:
		for flame: Array in [[-0.09, 0.37, 0.2], [0.09, 0.36, 0.17], [0.0, 0.42, 0.3]]:
			k.ball(Vector3(0.15, flame[2], 0.05), FLAME if flame[0] != 0.0 else Color("ffe08a"), Vector3(flame[0], flame[1], 0.69), Vector3.ZERO, 12, RoundKit.GLOW)
	else:
		for log: float in [-0.08, 0.08]:
			k.rod(Vector3(-0.16, 0.32 + absf(log), 0.69), Vector3(0.16, 0.34 - log, 0.69), 0.035, POST)
	k.ring(0.25, 0.05, BRASS, Vector3(0, 0.42, 0.665), Vector3(90, 0, 0), 24)
	k.ball(Vector3.ONE * 0.09, BRASS, Vector3(0.31, 0.42, 0.68), Vector3.ZERO, 10)
	k.can(0.15, 0.13, 1.35, PIPE, Vector3(-0.2, 0.9, -0.28), Vector3.ZERO, 16, 0.02)
	for y: float in [1.0, 1.55, 2.1]:
		k.ring(0.15, 0.032, BRASS, Vector3(-0.2, y, -0.28), Vector3.ZERO, 16)
	k.can(0.3, 0.05, 0.2, CORAL, Vector3(-0.2, 2.32, -0.28), Vector3.ZERO, 18, 0.03)
	k.ball(Vector3.ONE * 0.12, BRASS, Vector3(-0.2, 2.54, -0.28), Vector3.ZERO, 10)


## The kettle without its lid, standing on its own foot at 0.
static func kettle(k: RoundKit) -> void:
	k.lathe([Vector2(0.0, 0.0), Vector2(0.25, 0.0), Vector2(0.34, 0.1), Vector2(0.34, 0.22), Vector2(0.25, 0.38), Vector2(0.14, 0.43), Vector2(0.0, 0.43)],
		[KETTLE], Vector3.ZERO, Vector3.ZERO, 24)
	k.ring(0.335, 0.025, KETTLE_LIGHT, Vector3(0, 0.17, 0), Vector3.ZERO, 24)
	k.tube(RoundKit.curve([Vector3(0.26, 0.14, 0), Vector3(0.44, 0.2, 0), Vector3(0.5, 0.36, 0), Vector3(0.6, 0.42, 0)]), 0.075, KETTLE, 12, 0.65)
	k.tube(RoundKit.curve([Vector3(-0.22, 0.34, 0), Vector3(-0.27, 0.58, 0), Vector3(0, 0.74, 0), Vector3(0.27, 0.58, 0), Vector3(0.22, 0.34, 0)]), 0.032, POST, 10)
	for i: int in 3:
		k.ball(Vector3(0.09, 0.09, 0.03), CREAM, Vector3(-0.13 + i * 0.13, 0.27 - absf(i - 1) * 0.03, 0.315 - absf(i - 1) * 0.03), Vector3(-20, (i - 1) * 22, 0), 10)


static func lid(k: RoundKit) -> void:
	k.ball(Vector3(0.32, 0.13, 0.32), KETTLE_LIGHT, Vector3.ZERO, Vector3.ZERO, 18)
	k.ball(Vector3.ONE * 0.1, CORAL, Vector3(0, 0.09, 0), Vector3.ZERO, 12)


## Woven like a basket: thick reeds that go in and out between the posts, and a plaited rim.
static func _wall(k: RoundKit) -> void:
	const SPAN: float = 104.0
	const POSTS: int = 17
	for i: int in POSTS:
		var turn: float = lerpf(-SPAN, SPAN, i / float(POSTS - 1))
		k.rod(on_curve(turn, WALL_M, 0.0), on_curve(turn, WALL_M, wall_top(turn) + 0.02), 0.055, POST)
	const BANDS: int = 9
	for band: int in BANDS:
		var line: Array[Vector3] = []
		for s: int in (POSTS - 1) * 3 + 1:
			var turn: float = lerpf(-SPAN, SPAN, s / float((POSTS - 1) * 3))
			var out: float = cos(PI * s / 3.0) * (0.075 if band % 2 == 0 else -0.075)
			line.append(on_curve(turn, WALL_M + out, wall_top(turn) * (band + 0.55) / BANDS))
		k.tube(line, 0.098, REED[band % 3], 8)
	for twist: int in 2:
		var rim: Array[Vector3] = []
		for s: int in 71:
			var turn: float = lerpf(-SPAN, SPAN, s / 70.0)
			var roll: float = s * 0.75 + twist * PI
			rim.append(on_curve(turn, WALL_M + sin(roll) * 0.055, wall_top(turn) + 0.05 + cos(roll) * 0.05))
		k.tube(rim, 0.075, CORAL if twist == 0 else CREAM, 8)
	for turn: float in [-SPAN, SPAN]:
		k.can(0.13, 0.11, wall_top(turn) + 0.16, POST, on_curve(turn, WALL_M, 0.0), Vector3.ZERO, 14, 0.03)
		k.ball(Vector3.ONE * 0.26, BRASS, on_curve(turn, WALL_M, wall_top(turn) + 0.24), Vector3.ZERO, 14)
	# Where the gauge hangs, and the cord for the five small lamps.
	k.rod(DIAL - Vector3(0, 0.1, 0.5), DIAL, 0.06, POST)
	var cord: Array[Vector3] = []
	for i: int in LAMPS * 4 + 5:
		cord.append(_cord(i / 4.0 - 1.0))
	k.tube(cord, 0.022, POST, 6)


## The cord hangs in small curves between its hooks; lamp `i` of the five is at `i`.
static func _cord(i: float) -> Vector3:
	var turn: float = -62.0 + i * 15.0
	return on_curve(turn, WALL_M - 0.16, wall_top(turn) - 0.1 + absf(cos(i * PI)) * -0.07)


static func lamp(parent: Node3D, i: int, lit: bool) -> Node3D:
	return RoundKit.node(parent, "Lamp%d" % i, "kettle_room_lamp_%s" % lit, func(k: RoundKit) -> void:
		k.can(0.045, 0.035, 0.06, BRASS, Vector3(0, -0.06, 0), Vector3.ZERO, 10, 0.01)
		k.ball(Vector3(0.19, 0.22, 0.19), LampLineLook.WARM if lit else Color("8fa6b5"), Vector3(0, -0.15, 0), Vector3.ZERO, 14, RoundKit.GLOW if lit else RoundKit.GLASS),
		_cord(i))


static func _bench(k: RoundKit) -> void:
	const FROM: float = 34.0
	const TO: float = 102.0
	_arc(k, FROM, TO, BENCH_M, 0.4, 0.33, 0.06, FootbridgeLook.BOARD[1])
	_arc(k, FROM + 1.5, TO - 1.5, BENCH_M - 0.02, 0.5, 0.29, 0.07, CREAM)
	for i: int in 4:
		var turn: float = lerpf(FROM + 5.0, TO - 5.0, i / 3.0)
		for far: float in [-0.22, 0.22]:
			k.can(0.07, 0.085, 0.36, POST, on_curve(turn, BENCH_M + far, 0.04), Vector3.ZERO, 12, 0.02)
	for i: int in 5:
		var turn: float = lerpf(FROM + 7.0, TO - 7.0, i / 4.0)
		k.ball(Vector3(0.46, 0.44, 0.2), CUSHIONS[i], on_curve(turn, BENCH_M + 0.27, 0.8), Vector3(-16, -turn, 0), 16)
		k.ball(Vector3(0.07, 0.07, 0.05), CREAM, on_curve(turn, BENCH_M + 0.165, 0.79), Vector3(-16, -turn, 0), 8)
	# A round rug with a fringe.
	var rug := Vector3(0.75, 0.065, 0.75)
	for i: int in RUG.size():
		k.can(1.0 - i * 0.2, 0.98 - i * 0.2, 0.022, RUG[i], rug + Vector3(0, i * 0.008, 0), Vector3.ZERO, 30, 0.006)
	for i: int in 28:
		var way: float = TAU * i / 28.0
		k.ball(Vector3(0.07, 0.03, 0.13), CREAM, rug + Vector3(sin(way) * 1.04, 0.01, cos(way) * 1.04), Vector3(0, rad_to_deg(way), 0), 7)


## A soft-edged strip along the curve, `half` wide to each side and `thick` above and below `y`.
static func _arc(k: RoundKit, from: float, to: float, far: float, y: float, half: float, thick: float, tint: Color) -> void:
	var rows: Array[PackedVector3Array] = []
	const STEPS: int = 16
	for i: int in STEPS + 3:
		var turn: float = lerpf(from, to, clampf((i - 1) / float(STEPS), 0.0, 1.0))
		var row := PackedVector3Array()
		for j: int in 12:
			var way: float = TAU * j / 12.0
			var side := Vector2(signf(cos(way)) * pow(absf(cos(way)), 0.5), signf(sin(way)) * pow(absf(sin(way)), 0.7))
			row.append(on_curve(turn, far, y) if i in [0, STEPS + 2] else on_curve(turn, far + side.x * half, y + side.y * thick))
		rows.append(row)
	k.skin(rows, [tint])


## A small round table with a jar of berries and a tea tin; the cups stand on it.
static func _table(k: RoundKit) -> void:
	k.can(0.24, 0.1, 0.1, POST, Vector3.ZERO, Vector3.ZERO, 16, 0.03)
	k.can(0.08, 0.1, 0.4, POST, Vector3(0, 0.06, 0), Vector3.ZERO, 12, 0.02)
	k.can(0.44, 0.44, 0.075, FootbridgeLook.BOARD[0], Vector3(0, 0.45, 0), Vector3.ZERO, 26, 0.03)
	k.can(0.1, 0.1, 0.2, Color("d8f2fb"), Vector3(-0.2, 0.52, -0.22), Vector3.ZERO, 14, 0.03, RoundKit.GLASS)
	for i: int in 5:
		k.ball(Vector3.ONE * 0.085, Color("7d6bd6"), Vector3(-0.2 + sin(i * 2.5) * 0.045, 0.57 + i * 0.025, -0.22 + cos(i * 2.5) * 0.045), Vector3.ZERO, 9)
	k.can(0.11, 0.11, 0.04, CORAL, Vector3(-0.2, 0.71, -0.22), Vector3.ZERO, 14, 0.012)


## A cup of tea. `i` is its place on the table.
static func cup(parent: Node3D, i: int) -> Node3D:
	var way: float = -0.5 + i * 0.95
	return RoundKit.node(parent, "Cup%d" % i, "kettle_room_cup_%d" % (i % CUSHIONS.size()), func(k: RoundKit) -> void:
		var tint: Color = CUSHIONS[i % CUSHIONS.size()]
		k.can(0.075, 0.1, 0.13, tint, Vector3.ZERO, Vector3.ZERO, 16, 0.02)
		k.ring(0.095, 0.014, CREAM, Vector3(0, 0.13, 0), Vector3.ZERO, 16)
		k.can(0.085, 0.085, 0.01, TEA, Vector3(0, 0.125, 0), Vector3.ZERO, 14, 0.0)
		k.ring(0.05, 0.018, tint, Vector3(0.12, 0.07, 0), Vector3(90, 0, 0), 12),
		TABLE + Vector3(sin(way) * 0.27, CUP_Y - 0.06, cos(way) * 0.27))


## Standing bellows, 0.7 m high when they are open. The node is squeezed from above.
static func _bellows(k: RoundKit) -> void:
	k.can(0.33, 0.33, 0.07, POST, Vector3.ZERO, Vector3.ZERO, 22, 0.03)
	for i: int in 5:
		k.ball(Vector3(0.62 - i * 0.02, 0.15, 0.62 - i * 0.02), CORAL if i % 2 == 0 else CREAM, Vector3(0, 0.12 + i * 0.095, 0), Vector3.ZERO, 20)
	k.can(0.3, 0.3, 0.07, POST, Vector3(0, 0.55, 0), Vector3.ZERO, 22, 0.03)
	k.can(0.05, 0.05, 0.3, BRASS, Vector3(0, 0.6, 0), Vector3.ZERO, 12, 0.01)
	k.tube([Vector3(-0.24, 0.9, 0), Vector3(0.24, 0.9, 0)], 0.06, POST, 12)
	for x: float in [-0.25, 0.25]:
		k.ball(Vector3.ONE * 0.15, BRASS, Vector3(x, 0.9, 0), Vector3.ZERO, 12)


static func _hose(k: RoundKit) -> void:
	k.tube(RoundKit.curve([BELLOWS + Vector3(-0.28, 0.06, 0.05), BELLOWS + Vector3(-0.45, 0.05, 0.1), STOVE + Vector3(0.68, 0.06, 0.25), STOVE + Vector3(0.5, 0.16, 0.2)]), 0.065, PIPE, 10)
	k.ring(0.075, 0.03, BRASS, BELLOWS + Vector3(-0.32, 0.06, 0.05), Vector3(0, 0, 90), 12)


## The gauge: a cream face with a green part where the needle should stay. Looks along +z.
static func dial(k: RoundKit) -> void:
	k.can(DIAL_M * 1.14, DIAL_M * 1.08, 0.12, BRASS, Vector3.ZERO, Vector3(90, 0, 0), 32, 0.04)
	k.can(DIAL_M * 0.97, DIAL_M * 0.97, 0.02, CREAM, Vector3(0, 0, 0.115), Vector3(90, 0, 0), 32, 0.004)
	_mark(k, 0.0, StationProjects.number(StationProjects.PUMP, "low"), Color("a9cfe8"))
	_mark(k, StationProjects.number(StationProjects.PUMP, "low"), StationProjects.number(StationProjects.PUMP, "high"), GREEN)
	_mark(k, StationProjects.number(StationProjects.PUMP, "high"), 100.0, EMBER)


static func _mark(k: RoundKit, from: float, to: float, tint: Color) -> void:
	var line: Array[Vector3] = []
	for i: int in 13:
		var way: float = deg_to_rad(needle_turn(lerpf(from, to, i / 12.0)))
		line.append(Vector3(-sin(way), cos(way), 0) * DIAL_M * 0.74 + Vector3(0, 0, 0.14))
	k.tube(line, DIAL_M * 0.17, tint, 8, 1.0, RoundKit.GLOW if tint == GREEN else RoundKit.MATTE)


## How far the needle is turned at `heat`, 0 to 100: it goes round to the right as the fire gets hotter.
static func needle_turn(heat: float) -> float:
	return lerpf(125.0, -125.0, heat / 100.0)


static func needle(k: RoundKit) -> void:
	k.tube([Vector3(0, -0.06, 0), Vector3(0, DIAL_M * 0.86, 0)], 0.045, COLD, 8, 0.4)
	k.ball(Vector3(0.15, 0.15, 0.09), CORAL, Vector3.ZERO, Vector3.ZERO, 14)


## The damper on the pipe: a brass arm with a round grip.
static func damper(k: RoundKit) -> void:
	k.rod(Vector3.ZERO, Vector3(-0.4, 0, 0), 0.032, BRASS)
	k.ball(Vector3.ONE * 0.16, CORAL, Vector3(-0.44, 0, 0), Vector3.ZERO, 12)
