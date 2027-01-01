class_name PicnicSpotLook
extends RefCounted
## The shapes of the picnic spot on the canyon floor (PicnicSpot), drawn in code. Its front (+z) looks at the camera.

const SAND: Array[Color] = [Color("e9b98a"), Color("dfa777"), Color("f2caa0")]
const SEAT: Array[Color] = [Color("a9e6c4"), Color("f6a5b5"), Color("ffd27a"), Color("c9b6f0")]
const CLOTH := Color("ef7f6b")
const CREAM := Color("fff3dc")
const POLE := Color("7c4a30")
const ROPE := Color("fff0d0")
const TOP := Color("dc9a62")
const WEAVE: Array[Color] = [Color("e0b066"), Color("cf9850")]
const CRUST := Color("d9924f")
const FILLING := Color("ff9f3d")
const PLATE := Color("fdfaf2")
const BRASS := Color("ffd98a")

const TABLE := Vector3(0.0, 0.0, 0.75)
const TOP_Y: float = 0.66
const SEATS: Array[Vector3] = [Vector3(-1.3, 0, 0.55), Vector3(1.3, 0, 0.55), Vector3(-0.78, 0, 1.8), Vector3(0.78, 0, 1.8)]
## The awning's corners, in the order of the pegs (front left, front right, back right, back left).
const CORNERS: Array[Vector3] = [Vector3(-1.75, 2.0, 0.1), Vector3(1.75, 2.0, 0.1), Vector3(1.75, 2.6, -1.85), Vector3(-1.75, 2.6, -1.85)]
const DROOP_M: float = 0.95
const PEG_UP_M: float = 0.42


static func build(stage: int) -> Node3D:
	var out := Node3D.new()
	out.name = "Stage%d" % stage
	RoundKit.node(out, "Ground", "picnic_ground_%s" % (stage > 0), _ground.bind(stage > 0))
	if stage > 0:
		RoundKit.node(out, "Table", "picnic_table", _table, TABLE)
		for i: int in SEATS.size():
			RoundKit.node(out, "Seat%d" % i, "picnic_seat_%d" % i, _seat.bind(SEAT[i]), SEATS[i], Vector3(0, i * 50, 0))
	if stage > 2:
		RoundKit.node(out, "Basket", "picnic_basket", basket, TABLE + Vector3(-0.42, TOP_Y + 0.03, -0.2), Vector3(0, 24, 0))
		RoundKit.node(out, "Flags", "picnic_flags", _flags)
		RoundKit.node(out, "Jar", "picnic_jar", _jar, TABLE + Vector3(0.12, TOP_Y + 0.03, -0.48))
	return out


## A swept patch inside a ring of stones. Before the work it has a flat stone in the middle and sand blown over it.
static func _ground(k: RoundKit, swept: bool) -> void:
	k.can(2.5, 2.35, 0.05, SAND[2], Vector3(0, -0.02, 0.45), Vector3.ZERO, 36, 0.02)
	for i: int in 22:
		if not swept and i % 5 == 1:
			continue
		var way: float = TAU * i / 22.0
		var big: float = 0.24 + 0.1 * ((i * 7) % 3)
		k.ball(Vector3(big * 1.25, big * 0.8, big), FootbridgeLook.STONE[(i * 3) % 5], Vector3(sin(way) * 2.48, big * 0.2, 0.45 + cos(way) * 2.48), Vector3(0, rad_to_deg(way) + i * 9.0, 0), 11)
	if swept:
		return
	k.can(0.85, 0.72, 0.24, FootbridgeLook.STONE[1], TABLE - Vector3(0, 0.03, 0), Vector3(3, 20, -4), 15, 0.08)
	k.can(0.6, 0.5, 0.16, FootbridgeLook.STONE[3], TABLE + Vector3(0.1, 0.19, -0.05), Vector3(2, 60, 3), 13, 0.06)
	for heap: Array in [[-1.3, 1.3, 1.3, 0], [1.5, -0.6, 1.5, 1], [-1.0, -1.2, 1.0, 1]]:
		k.ball(Vector3(heap[2], heap[2] * 0.3, heap[2] * 0.75), SAND[heap[3]], Vector3(heap[0], 0.02, heap[1]), Vector3(0, heap[2] * 70.0, 0), 16)
	# A broken pole with a scrap of old cloth on it.
	k.can(0.07, 0.06, 1.15, POLE, Vector3(-1.35, 0.0, -0.75), Vector3(6, 0, -12), 12, 0.02)
	var rows: Array[PackedVector3Array] = []
	for i: int in 4:
		var row := PackedVector3Array()
		for j: int in 6:
			row.append(Vector3(-1.16 + j * 0.13, 1.05 - i * 0.15 - j * 0.035 - (0.1 if i == 3 and j % 2 == 0 else 0.0), -0.72 + sin(j * 1.3) * 0.05))
		rows.append(row)
	k.cloth(rows, func(_row: int, col: int) -> Color: return CREAM.darkened(0.12) if col % 2 == 0 else CLOTH.lightened(0.25))


static func _table(k: RoundKit) -> void:
	for i: int in 9:
		var way: float = TAU * i / 9.0
		k.ball(Vector3(0.34, 0.26, 0.28), FootbridgeLook.STONE[i % 5], Vector3(sin(way) * 0.36, 0.12, cos(way) * 0.36), Vector3(0, rad_to_deg(way), 0), 11)
	k.can(0.33, 0.25, 0.5, FootbridgeLook.STONE[2], Vector3(0, 0.1, 0), Vector3.ZERO, 18, 0.06)
	table_top(k, Vector3(0, TOP_Y, 0))


## A round top with a lighter inlay in the middle.
static func table_top(k: RoundKit, mid: Vector3) -> void:
	k.can(0.9, 0.9, 0.09, TOP, mid - Vector3(0, 0.07, 0), Vector3.ZERO, 34, 0.035)
	k.can(0.76, 0.76, 0.02, TOP.lightened(0.22), mid + Vector3(0, 0.012, 0), Vector3.ZERO, 32, 0.006)
	for i: int in 8:
		var way: float = TAU * i / 8.0
		k.rod(mid + Vector3(sin(way) * 0.2, 0.03, cos(way) * 0.2), mid + Vector3(sin(way) * 0.72, 0.03, cos(way) * 0.72), 0.008, TOP.darkened(0.12), 5)


## A bubble pod for a seat: fat and round, with soft ribs and a button on top.
static func _seat(k: RoundKit, tint: Color) -> void:
	k.ball(Vector3(0.72, 0.44, 0.72), tint, Vector3(0, 0.23, 0), Vector3.ZERO, 22)
	for i: int in 7:
		var way: float = TAU * i / 7.0
		k.ball(Vector3(0.36, 0.4, 0.36), tint.lightened(0.1) if i % 2 == 0 else tint, Vector3(sin(way) * 0.2, 0.24, cos(way) * 0.2), Vector3.ZERO, 14)
	k.ball(Vector3(0.12, 0.07, 0.12), CREAM, Vector3(0, 0.44, 0), Vector3.ZERO, 12)


## Where a corner of the cloth is after that many knocks on its peg. A loose one hangs low.
static func corner(i: int, knocks: int) -> Vector3:
	var loose: float = 1.0 - knocks / StationProjects.number(StationProjects.PEGS, "knocks")
	return CORNERS[i] + Vector3(-signf(CORNERS[i].x) * 0.3, -DROOP_M, 0) * loose


## The poles and the striped cloth. `knocks` is how many each peg has had.
static func awning(parent: Node3D, knocks: Array) -> Node3D:
	return RoundKit.node(parent, "Awning", "picnic_awning_%s" % "_".join(knocks.map(func(n: Variant) -> String: return str(int(n)))), _awning.bind(knocks))


static func _awning(k: RoundKit, knocks: Array) -> void:
	var at: Array[Vector3] = []
	for i: int in CORNERS.size():
		at.append(corner(i, int(knocks[i])))
		var foot := Vector3(CORNERS[i].x, 0.0, CORNERS[i].z)
		k.rod(foot, at[i] + Vector3(0, 0.08, 0), 0.06, POLE, 12)
		k.ball(Vector3(0.3, 0.14, 0.3), FootbridgeLook.STONE[i], foot + Vector3(0, 0.03, 0), Vector3.ZERO, 12)
		k.ball(Vector3.ONE * 0.19, BRASS, at[i] + Vector3(0, 0.15, 0), Vector3.ZERO, 14)
	const WIDE: int = 18
	const DEEP: int = 10
	var rows: Array[PackedVector3Array] = []
	var slack: float = 1.0 - knocks.reduce(func(sum: int, n: Variant) -> int: return sum + int(n), 0) / (4.0 * StationProjects.number(StationProjects.PEGS, "knocks"))
	for i: int in DEEP + 1:
		var back: float = i / float(DEEP)
		var row := PackedVector3Array()
		for j: int in WIDE + 1:
			var over: float = j / float(WIDE)
			var flat: Vector3 = at[0].lerp(at[1], over).lerp(at[3].lerp(at[2], over), back)
			flat.y -= sin(PI * over) * (0.1 + 0.22 * slack) + sin(PI * back) * (0.06 + 0.16 * slack)
			flat.y += sin(over * 21.0 + back * 4.0) * 0.045 * slack
			row.append(flat)
		rows.append(row)
	var stripe := func(_row: int, col: int) -> Color: return CLOTH if (col / 2) % 2 == 0 else CREAM
	k.cloth(rows, stripe)
	# The front edge hangs down in round scallops.
	var edge: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for j: int in WIDE * 2 + 1:
		var over: float = j / float(WIDE * 2)
		var top: Vector3 = rows[0][j / 2].lerp(rows[0][mini(j / 2 + 1, WIDE)], 0.5 * (j % 2))
		var deep: float = 0.13 + 0.14 * sqrt(absf(sin(PI * over * WIDE / 2.0)))
		edge[0].append(top)
		edge[1].append(top + Vector3(0, -deep * 0.5, 0.035))
		edge[2].append(top + Vector3(0, -deep, 0.045))
	k.cloth(edge, func(_row: int, col: int) -> Color: return CLOTH if (col / 4) % 2 == 0 else CREAM)
	k.tube([at[0], rows[0][WIDE / 2], at[1]], 0.03, ROPE, 8)


## A wooden peg at `i` with its rope. Each knock drives it further in, and a loose rope lies slack.
static func peg(parent: Node3D, i: int, knocks: int, to: Vector2) -> Node3D:
	return RoundKit.node(parent, "Peg%d" % i, "picnic_peg_%d_%d" % [i, knocks], _peg.bind(i, knocks, to))


static func _peg(k: RoundKit, i: int, knocks: int, to: Vector2) -> void:
	var all: int = int(StationProjects.number(StationProjects.PEGS, "knocks"))
	var up: float = 0.14 + PEG_UP_M * (1.0 - float(knocks) / all)
	var out: Vector3 = (Vector3(to.x, 0, to.y) - Vector3(CORNERS[i].x, 0, CORNERS[i].z)).normalized()
	var foot := Vector3(to.x, 0.0, to.y)
	var head: Vector3 = foot + Vector3.UP * up + out * up * 0.35
	k.ball(Vector3(0.42, 0.12, 0.42), SAND[1], foot, Vector3.ZERO, 14)
	k.rod(foot - Vector3(0, 0.05, 0), head, 0.065, TOP, 12)
	k.ball(Vector3(0.23, 0.14, 0.23), CLOTH if knocks < all else SEAT[0], head + Vector3.UP * 0.02, Vector3.ZERO, 14)
	var hook: Vector3 = foot.lerp(head, 0.6)
	var from: Vector3 = corner(i, knocks) + Vector3(0, 0.06, 0)
	var sag: float = 0.5 * (1.0 - float(knocks) / all)
	k.tube(RoundKit.curve([from, from.lerp(hook, 0.5) - Vector3(0, sag, 0), hook]), 0.024, ROPE, 8)
	k.ring(0.075, 0.022, ROPE, hook, Vector3.ZERO, 12)


## The mallet that hits peg `i`; its head is at the node's own place.
static func mallet(k: RoundKit) -> void:
	k.can(0.13, 0.13, 0.34, TOP, Vector3(0, 0, -0.17), Vector3(90, 0, 0), 16, 0.04)
	for z: float in [-0.13, 0.13]:
		k.ring(0.13, 0.025, BRASS, Vector3(0, 0, z), Vector3(90, 0, 0), 16)
	k.rod(Vector3.ZERO, Vector3(0.62, 0.0, 0), 0.04, POLE, 10)


## A fat woven basket with a handle, and a checked cloth that looks out of it.
static func basket(k: RoundKit) -> void:
	for band: int in 6:
		var line: Array[Vector3] = []
		for s: int in 49:
			var way: float = TAU * s / 48.0
			var wave: float = cos(way * 12.0) * (0.018 if band % 2 == 0 else -0.018)
			var far: float = 0.27 + band * 0.012 + wave
			line.append(Vector3(sin(way) * far * 1.25, 0.05 + band * 0.058, cos(way) * far))
		k.tube(line, 0.036, WEAVE[band % 2], 7)
	k.can(0.28, 0.3, 0.05, WEAVE[1], Vector3(0, 0.01, 0), Vector3.ZERO, 20, 0.01)
	k.ball(Vector3(0.7, 0.18, 0.56), CREAM, Vector3(0, 0.34, 0), Vector3.ZERO, 20)
	for i: int in 5:
		k.ball(Vector3(0.15, 0.05, 0.13), CLOTH, Vector3(-0.22 + i * 0.11, 0.415 - absf(i - 2) * 0.017, 0.08 - (i % 2) * 0.15), Vector3.ZERO, 9)
	k.tube(RoundKit.curve([Vector3(-0.37, 0.34, 0), Vector3(-0.33, 0.62, 0), Vector3(0, 0.76, 0), Vector3(0.33, 0.62, 0), Vector3(0.37, 0.34, 0)]), 0.035, WEAVE[1], 10)
	k.ball(Vector3(0.2, 0.12, 0.1), CLOTH, Vector3(0.0, 0.77, 0.03), Vector3.ZERO, 12)


static func pie(k: RoundKit, left: int) -> void:
	k.can(0.24, 0.3, 0.07, PLATE, Vector3.ZERO, Vector3.ZERO, 24, 0.02)
	for i: int in left:
		var mid: float = TAU * (i + 0.5) / 8.0
		k.ball(Vector3(0.2, 0.1, 0.24), CRUST, Vector3(sin(mid) * 0.16, 0.08, cos(mid) * 0.16), Vector3(0, rad_to_deg(mid), 0), 12)
		k.ball(Vector3(0.13, 0.06, 0.18), FILLING, Vector3(sin(mid) * 0.13, 0.125, cos(mid) * 0.13), Vector3(0, rad_to_deg(mid), 0), 10)
	if left == 8:
		k.ball(Vector3(0.1, 0.07, 0.1), CREAM, Vector3(0, 0.16, 0), Vector3.ZERO, 10)


## A plate with a slice of pie for somebody who has been today.
static func slice(parent: Node3D, i: int) -> Node3D:
	var way: float = -0.75 + i * 0.8
	return RoundKit.node(parent, "Slice%d" % i, "picnic_slice_%d" % (i % SEAT.size()), func(k: RoundKit) -> void:
		k.can(0.13, 0.18, 0.03, SEAT[i % SEAT.size()], Vector3.ZERO, Vector3.ZERO, 20, 0.01)
		k.ball(Vector3(0.17, 0.1, 0.22), CRUST, Vector3(0, 0.07, 0), Vector3(0, 30, 0), 12)
		k.ball(Vector3(0.12, 0.06, 0.17), FILLING, Vector3(0, 0.11, 0), Vector3(0, 30, 0), 10)
		k.rod(Vector3(0.1, 0.04, 0.08), Vector3(0.19, 0.045, -0.06), 0.012, BRASS, 6),
		TABLE + Vector3(sin(way) * 0.62, TOP_Y + 0.03, cos(way) * 0.62))


static func _jar(k: RoundKit) -> void:
	k.can(0.09, 0.08, 0.2, Color("d8f2fb"), Vector3.ZERO, Vector3.ZERO, 14, 0.03, RoundKit.GLASS)
	for i: int in 3:
		var tip := Vector3((i - 1) * 0.13, 0.46 - absf(i - 1) * 0.07, 0.02 * i)
		k.tube([Vector3(0, 0.05, 0), Vector3((i - 1) * 0.05, 0.25, 0), tip], 0.014, FootbridgeLook.LEAF, 6)
		for petal: int in 5:
			var way: float = TAU * petal / 5.0
			k.ball(Vector3(0.085, 0.05, 0.085), [SEAT[1], CREAM, SEAT[3]][i], tip + Vector3(sin(way) * 0.06, 0.0, cos(way) * 0.06), Vector3.ZERO, 8)
		k.ball(Vector3.ONE * 0.06, BRASS, tip + Vector3(0, 0.02, 0), Vector3.ZERO, 8)


## Small flags on a string from pole to pole, under the front edge.
static func _flags(k: RoundKit) -> void:
	var line: Array[Vector3] = []
	for i: int in 17:
		var over: float = i / 16.0
		line.append(CORNERS[0].lerp(CORNERS[1], over) + Vector3(0, -0.32 - sin(PI * over) * 0.16, 0.12))
	k.tube(line, 0.018, ROPE, 6)
	for i: int in 7:
		var at: Vector3 = line[2 + i * 2]
		k.skin([PackedVector3Array([at + Vector3(-0.1, 0, 0), at + Vector3(0.1, 0, 0)]), PackedVector3Array([at + Vector3(-0.06, -0.11, 0.02), at + Vector3(0.06, -0.11, 0.02)]),
			PackedVector3Array([at + Vector3(0, -0.22, 0), at + Vector3(0, -0.22, 0)])] as Array[PackedVector3Array], [SEAT[i % SEAT.size()]], false, RoundKit.MATTE, false, true)
