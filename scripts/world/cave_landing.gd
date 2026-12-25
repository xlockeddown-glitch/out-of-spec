class_name CaveLanding
extends RefCounted
## The way home in every cave: a low boarded landing with a soft rim, rounded lights and chevrons
## that point out. The same shape everywhere, so a player knows it at once; only the boards' color
## and what the cave has blown against its foot differ. Looks only: no collider and no light, and
## so low that the wheels don't sink in. All sizes are in meters and [PLACEHOLDER].

const NODE := "Landing"
## The deck's half width. The rim's outer foot is on the old card's edge.
const HALF_M: float = 1.95
const CORNER_M: float = 0.55
## The deck's top: the old card's was 0.04.
const DECK_M: float = 0.055
const RIM_M: float = 0.15
## The rim is this much of its height where the rover drives on, at the north side.
const LOW_RIM: float = 0.42
const GATE_HALF_M: float = 1.15
const RAMP_M: float = 0.42
## Nothing reaches farther out than this from the pad's middle, or higher.
const REACH_M: float = 2.6
const TOP_M: float = 0.5
const CYAN := Color("#46f0d6")
const RIM_DARK := Color("#333c4e")
const RIM_LIGHT := Color("#5a6880")
const UNDER := Color("#141822")

## By zone: the boards, what lies round the foot, and what sparkles in it.
const TOUCH: Dictionary[String, Array] = {
	ZoneDepth.ZONE: [Color("#4a4166"), Color("#7a67b0"), Color("#c89bff")],
	MineDepth.ZONE: [Color("#5b4a3f"), Color("#6e5145"), Color("#a97c52")],
	AquiferDepth.ZONE: [Color("#33504f"), Color("#3f6a67"), Color("#a9ece4")],
	IceDepth.ZONE: [Color("#46566c"), Color("#d5e6f4"), Color("#f4fbff")],
	OlympusDepth.ZONE: [Color("#54362f"), Color("#cf6a40"), Color("#ffc46b")],
	PolarDepth.ZONE: [Color("#4b5668"), Color("#eef4fa"), Color("#ffffff")],
	VallesDepth.ZONE: [Color("#584033"), Color("#96694c"), Color("#c4946a")],
}


static func add_to(pad: Node3D, zone: String) -> void:
	var known: String = zone if TOUCH.has(zone) else ZoneDepth.ZONE
	var node: MeshInstance3D = RoundKit.node(pad, NODE, "cave_landing_" + known, _draw.bind(known))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _pick(i: int, salt: int) -> float:
	return fposmod(sin(i * 127.1 + salt * 311.7) * 43758.5453, 1.0)


static func _draw(kit: RoundKit, zone: String) -> void:
	var boards: Color = TOUCH[zone][0]
	_rim(kit)
	_deck(kit, boards, zone == AquiferDepth.ZONE)
	_lights(kit)
	_ramp(kit, boards)
	_foot(kit, zone, TOUCH[zone][1], TOUCH[zone][2])


## A square with round corners, `inset` in from the rim's outer foot.
static func _outline(inset: float, y: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var bend: float = maxf(CORNER_M - inset, 0.08)
	var hub: float = HALF_M - inset - bend
	for quarter: int in 4:
		var way: float = quarter * PI * 0.5
		var middle := Vector2(hub if quarter in [0, 3] else -hub, hub if quarter < 2 else -hub)
		for i: int in 5:
			var bit: float = way + PI * 0.5 * i / 4.0
			out.append(Vector3(middle.x + cos(bit) * bend, y, middle.y + sin(bit) * bend))
		# Points along each side as well, so that the north side can dip.
		var last: Vector3 = out[-1]
		var next_way: float = way + PI * 0.5
		var next := Vector2(hub if quarter in [3, 2] else -hub, hub if quarter in [3, 0] else -hub)
		var to := Vector3(next.x + cos(next_way) * bend, y, next.y + sin(next_way) * bend)
		for i: int in 5:
			out.append(last.lerp(to, [0.12, 0.2, 0.5, 0.8, 0.88][i]))
	return out


## How much of the rim's height stands here: it dips where the rover drives on.
static func rim_share(at: Vector3) -> float:
	if at.z > -1.2:
		return 1.0
	return lerpf(LOW_RIM, 1.0, smoothstep(GATE_HALF_M - 0.3, GATE_HALF_M + 0.1, absf(at.x)))


static func _rim(kit: RoundKit) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0.0, 0.0), Vector2(0.0, 0.6), Vector2(0.03, 0.88), Vector2(0.09, 1.0), Vector2(0.22, 1.0), Vector2(0.29, 0.86), Vector2(0.32, 0.2)] as Array[Vector2]:
		var row: PackedVector3Array = _outline(step.x, 0.0)
		for i: int in row.size():
			row[i].y = step.y * RIM_M * rim_share(row[i])
		rows.append(row)
	# A frame has no middle to face away from: its outer side is drawn first, then the inner one.
	kit.skin(rows.slice(0, 4), [RIM_DARK, RIM_DARK, RIM_LIGHT], true)
	var top: Array[PackedVector3Array] = rows.slice(3, 5)
	kit.skin(top, [RIM_LIGHT.lightened(0.08)], true, RoundKit.MATTE, false, true)
	kit.skin(rows.slice(4), [RIM_LIGHT, RIM_DARK], true, RoundKit.MATTE, true)


## Boards laid across the way out, each with its own tone, a little askew, with worn wheel tracks.
static func _deck(kit: RoundKit, tint: Color, wet: bool) -> void:
	kit.box(Vector3(3.36, 0.03, 3.36), UNDER, Vector3(0, 0.012, 0), Vector3.ZERO, 0.24, 0.005)
	const MANY: int = 8
	var wide: float = 3.26 / MANY
	for i: int in MANY:
		var z: float = -1.63 + wide * (i + 0.5)
		var pick: float = _pick(i, 3)
		var tone: Color = tint.lightened(0.13 * pick) if i % 2 == 0 else tint.darkened(0.16 * pick)
		var short: float = 0.22 if i in [0, MANY - 1] else 0.0
		var turn := Vector3(0, (pick - 0.5) * 1.6, 0)
		kit.box(Vector3(3.24 - short, 0.04, wide - 0.045), tone, Vector3(0, DECK_M - 0.02, z), turn, 0.05, 0.012)
		for side: float in [-1.0, 1.0]:
			# Wear where the wheels run, and a peg at each end.
			var long: float = 0.34 + 0.3 * _pick(i, 7)
			kit.ball(Vector3(long, 0.018, wide * 0.5), tone.lightened(0.17), Vector3(side * 0.62 + (pick - 0.5) * 0.16, DECK_M, z), turn, 8)
			kit.ball(Vector3(0.09, 0.03, 0.09), RIM_LIGHT, Vector3(side * (1.47 - short * 0.5), DECK_M, z), Vector3.ZERO, 6)
	if wet:
		for at: Vector3 in [Vector3(-1.05, 0.7, -0.75), Vector3(1.1, 0.55, 0.3), Vector3(-0.95, 0.5, 1.15)] as Array[Vector3]:
			kit.ball(Vector3(at.y, 0.026, at.y * 0.55), Color("#5fa39c"), Vector3(at.x, DECK_M, at.z), Vector3(0, at.x * 20.0, 0), 12, RoundKit.GLASS)


## Three rounded lights in each side of the rim, one lamp on each corner, and the chevrons.
static func _lights(kit: RoundKit) -> void:
	for side: int in 4:
		kit.frame = Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3.ZERO)
		for along: float in [-0.92, 0.0, 0.92] as Array[float]:
			var at: Vector3 = kit.frame * Vector3(along, 0.0, HALF_M - 0.155)
			var y: float = RIM_M * rim_share(at)
			kit.box(Vector3(0.74, 0.05, 0.13), CYAN, Vector3(along, y + 0.006, HALF_M - 0.155), Vector3.ZERO, 0.062, 0.022, RoundKit.GLOW)
	kit.frame = Transform3D.IDENTITY
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var at := Vector3(x, 0, z) * (HALF_M - 0.30)
			kit.can(0.2, 0.17, 0.2, RIM_DARK, at, Vector3.ZERO, 12, 0.04)
			kit.ball(Vector3(0.24, 0.2, 0.24), CYAN.lightened(0.15), at + Vector3.UP * 0.2, Vector3.ZERO, 10, RoundKit.GLOW)
	for i: int in 3:
		var tint: Color = CYAN.darkened([0.45, 0.22, 0.0][i])
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.92, 0.03, 0.2), tint, Vector3(side * 0.31, DECK_M + 0.018, -0.62 + i * 0.52), Vector3(0, side * 38.0, 0), 0.095, 0.012, RoundKit.GLOW)


## A short worn lip on the north side, from the floor to the rim.
static func _ramp(kit: RoundKit, tint: Color) -> void:
	var rows: Array[PackedVector3Array] = []
	const HIGH: Array[float] = [0.0, 0.026, 0.052, 0.058, 0.0]
	const OUT: Array[float] = [1.0, 0.93, 0.35, 0.0, 0.0]
	for step: int in 5:
		var row := PackedVector3Array()
		for i: int in 9:
			var x: float = (i / 4.0 - 1.0)
			# The free end is chipped and its corners are round.
			var chip: float = (_pick(i, 11) * 0.10 + pow(absf(x), 6.0) * 0.16) * OUT[step]
			var shut: float = 0.0 if i in [0, 8] else 1.0
			row.append(Vector3(x * (GATE_HALF_M + 0.06 * OUT[step]), HIGH[step] * shut, -HALF_M + 0.03 - RAMP_M * OUT[step] + chip))
		rows.append(row)
	kit.skin(rows, [RIM_LIGHT.lightened(0.05), tint.lightened(0.16), tint.lightened(0.05), RIM_DARK], false, RoundKit.MATTE, false, true)
	for side: float in [-1.0, 1.0]:
		kit.ball(Vector3(0.34, 0.024, 0.2), RIM_LIGHT.lightened(0.22), Vector3(side * 0.6, 0.052, -HALF_M - 0.13), Vector3(7, 0, 0), 8)


## What the cave has blown or dripped against the foot: soft low heaps in loose groups, and a sparkle.
static func _foot(kit: RoundKit, zone: String, dust: Color, bright: Color) -> void:
	# Long flat drifts tucked half under the rim, a smaller one lying against every second drift.
	for i: int in 12:
		var side: int = [0, 0, 1, 1, 1, 2, 2, 3, 3, 3, 0, 1][i]
		var along: float = [-1.25, 1.1, -1.35, 0.35, 1.5, 1.6, -1.65, -1.3, 0.2, 1.45, 0.1, -0.5][i]
		var turn: float = side * 90.0 + (_pick(i, 25) - 0.5) * 16.0
		var at: Vector3 = Basis(Vector3.UP, side * PI * 0.5) * Vector3(along, 0, HALF_M - 0.02 + 0.06 * _pick(i, 5))
		var long: float = 0.75 + 0.65 * _pick(i, 9)
		var tone: Color = dust.darkened(0.08 * _pick(i, 13)).lightened(0.05 * _pick(i, 17))
		kit.ball(Vector3(long, 0.11 + 0.06 * _pick(i, 21), 0.5 + 0.2 * _pick(i, 23)), tone, at, Vector3(0, turn, 0), 12)
		if i % 2 == 0:
			var by: Vector3 = Basis(Vector3.UP, deg_to_rad(turn)) * Vector3(long * 0.42, 0, 0.12)
			kit.ball(Vector3(long * 0.5, 0.09, 0.32), tone.lightened(0.05), at + by, Vector3(0, turn + 14.0, 0), 10)
	# The south corners, which the camera sees best, carry the cave's own detail.
	var corners: Array[Vector3] = [Vector3(HALF_M - 0.02, 0, HALF_M - 0.28), Vector3(-HALF_M + 0.02, 0, HALF_M - 0.5), Vector3(HALF_M - 0.1, 0, -HALF_M + 0.25)]
	for c: int in 3:
		for i: int in 4:
			var out := Vector3(_pick(i, 31 + c) - 0.5, 0, _pick(i, 41 + c) - 0.5) * 0.55
			var at: Vector3 = corners[c] + out
			var size: float = 0.07 + 0.09 * _pick(i, 51 + c)
			match zone:
				ZoneDepth.ZONE, IceDepth.ZONE:
					# Short stubby crystals: violet in the tubes, rime in the ice.
					var lean := Vector3(out.z * 60.0, i * 40.0, -out.x * 60.0)
					kit.lathe([Vector2(0, 0), Vector2(size * 0.62, 0.02), Vector2(size * 0.7, size * 1.9), Vector2(0, size * 2.8)] as Array[Vector2], [bright.darkened(0.25), bright.darkened(0.08), bright], at, lean, 6, RoundKit.GLASS)
				OlympusDepth.ZONE:
					kit.ball(Vector3.ONE * size * 0.62, bright, at + Vector3.UP * 0.06, Vector3.ZERO, 6, RoundKit.GLOW)
				PolarDepth.ZONE:
					kit.ball(Vector3(size * 3.6, size * 2.2, size * 3.0), bright, at, Vector3(0, i * 50.0, 0), 10)
				AquiferDepth.ZONE:
					kit.ball(Vector3(size * 1.7, size * 1.1, size * 1.5), Color("#6fae7c").darkened(0.12 * i), at, Vector3(0, i * 50.0, 0), 8)
				_:
					kit.ball(Vector3(size * 2.0, size * 1.4, size * 1.6), bright.darkened(0.3 * _pick(i, 61)), at + Vector3.UP * 0.02, Vector3(i * 9.0, i * 50.0, 0), 8)
