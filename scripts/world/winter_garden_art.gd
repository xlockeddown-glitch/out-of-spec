class_name WinterGardenArt
extends RefCounted
## Cozy garden props, wall dressing, rubble details, and sun-beam builders for Slice 870.
## Never uses GardenForm.LEAF (#68aa63) or GardenForm.STEM (#368572) outside the beds.

const P := preload("res://scripts/world/maybe_yard_props.gd")
const ICE := Color("#d3edf4")
const IRON := Color("#395563")
const WOOD_DARK := Color("#6b4933")
const WOOD_LIGHT := Color("#ba8d62")
const TERRA := Color("#b86145")
const TERRA_DARK := Color("#8e4531")
const OAT := Color("#dac59d")
const STRAW := Color("#d8b770")
const SAGE := Color("#788f64")      # Distinct from LEAF (#68aa63) and STEM (#368572)
const MOSS := Color("#5f754d")      # Distinct from LEAF/STEM for rubble heaps
const PLUM := Color("#7b536b")
const DOOR_WARM := Color("#9e5d4b")
const DOOR_TRIM := Color("#6e4437")
const STONE_A := Color("#9c8d82")
const STONE_B := Color("#b09b87")
const STONE_C := Color("#8b837e")
const STONE_D := Color("#c0a98e")


## Low-poly beveled stepping stone (flat bottom, 6-sided irregular slab, ~18 visible tris).
static func draw_stone(k: RoundKit, at: Vector2, size: Vector2, i: int) -> void:
	var tints: Array[Color] = [STONE_A, STONE_B, STONE_C, STONE_D]
	var tint: Color = tints[posmod(i * 3 + 1, 4)]
	var hx: float = size.x * 0.5
	var hz: float = size.y * 0.5
	var y_top: float = 0.016 + 0.004 * sin(i * 3.7)
	var y_bot: float = -0.10
	var yaw: float = 0.07 * sin(i * 2.9)
	var pts2: Array[Vector2] = [
		Vector2(-hx * 0.88, -hz * 0.94),
		Vector2(hx * 0.92, -hz * 0.88),
		Vector2(hx * 1.0, 0.04 * hz * sin(i * 1.7)),
		Vector2(hx * 0.86, hz * 0.95),
		Vector2(-hx * 0.93, hz * 0.86),
		Vector2(-hx * 1.0, -0.05 * hz * cos(i * 2.1)),
	]
	var rows: Array[PackedVector3Array] = []
	var c_bot := PackedVector3Array()
	var r_bot := PackedVector3Array()
	var r_top := PackedVector3Array()
	var c_top := PackedVector3Array()
	var turn := Basis(Vector3.UP, yaw)
	var base := Vector3(at.x, 0.0, at.y)
	for pt: Vector2 in pts2:
		c_bot.append(base + Vector3(0, y_bot, 0))
		r_bot.append(base + turn * Vector3(pt.x, y_bot, pt.y))
		r_top.append(base + turn * Vector3(pt.x * 0.92, y_top, pt.y * 0.92))
		c_top.append(base + Vector3(0, y_top + 0.004, 0))
	rows.append(c_bot)
	rows.append(r_bot)
	rows.append(r_top)
	rows.append(c_top)
	k._put(rows, Transform3D.IDENTITY)
	k.skin(rows, [tint.darkened(0.22), tint.darkened(0.08), tint.lightened(0.04)])


## Small friendly garden props tucked strictly against the north (z <= -8.8) and west (x <= -10.8) walls,
## plus low moss/pot dressing strictly inside the two rubble heap cells (6, 0, -6) and (-8, 0, 4).
static func draw_wall_props(k: RoundKit) -> void:
	# 1. Stacked terracotta clay pots + chunky sage watering can against north wall at x = -4.15, z = -9.18.
	k.frame = RoundKit.pose(Vector3(-4.15, 0.0, -9.18))
	# Bottom big pot + nested second pot with lip + tiny tilted pot beside them (bases sunk -0.02).
	k.can(0.20, 0.27, 0.36, TERRA, Vector3(0, -0.02, 0), Vector3.ZERO, 6, 0)
	k.can(0.285, 0.285, 0.07, TERRA_DARK, Vector3(0, 0.28, 0), Vector3.ZERO, 6, 0)
	k.can(0.16, 0.22, 0.26, TERRA.lightened(0.08), Vector3(0.02, 0.30, 0.01), Vector3(0, 0, 6), 5, 0)
	k.can(0.23, 0.23, 0.055, TERRA_DARK, Vector3(-0.005, 0.52, 0.01), Vector3(0, 0, 6), 5, 0)
	k.can(0.12, 0.16, 0.20, TERRA, Vector3(-0.34, 0.10, 0.06), Vector3(0, 18, 76), 5, 0)
	# Chunky sage-green watering can with spout, rose, and curved handle at x = -3.45, z = -9.15.
	k.frame = RoundKit.pose(Vector3(-3.45, 0.0, -9.15), Vector3(0, -24, 0))
	k.can(0.22, 0.20, 0.40, SAGE, Vector3(0, -0.02, 0), Vector3.ZERO, 6, 0)
	k.can(0.21, 0.21, 0.05, P.BRASS, Vector3(0, 0.35, 0), Vector3.ZERO, 6, 0)
	k.tube([Vector3(0.18, 0.08, 0), Vector3(0.46, 0.34, 0)], 0.042, SAGE.darkened(0.08), 4, 0.72)
	k.can(0.035, 0.085, 0.08, P.BRASS, Vector3(0.45, 0.33, 0), Vector3(0, 0, -48), 5, 0)
	k.tube([Vector3(-0.18, 0.34, 0), Vector3(-0.34, 0.30, 0), Vector3(-0.32, 0.12, 0), Vector3(-0.18, 0.10, 0)], 0.032, SAGE.darkened(0.15), 4)

	# 2. Tied burlap seed sack + hand trowel leaning against north wall at x = -0.15, z = -9.18.
	k.frame = RoundKit.pose(Vector3(-0.15, 0.0, -9.18))
	k.ball(Vector3(0.56, 0.62, 0.44), OAT, Vector3(0, 0.29, 0), Vector3(0, 12, 0), 6)
	k.can(0.13, 0.13, 0.07, WOOD_DARK, Vector3(0, 0.56, 0), Vector3.ZERO, 5, 0)
	k.can(0.11, 0.21, 0.15, OAT.lightened(0.06), Vector3(0, 0.61, 0), Vector3(0, 0, 8), 5, 0)
	# Hand trowel leaning beside sack.
	k.rod(Vector3(0.36, 0.0, 0.05), Vector3(0.28, 0.42, -0.02), 0.032, WOOD_DARK, 4)
	k.can(0.02, 0.09, 0.20, P.STEEL, Vector3(0.36, 0.0, 0.05), Vector3(0, 0, 12), 4, 0)

	# 3. Small wooden potting shelf with 3 seed/preserve jars mounted on north wall at (-0.15, 1.72, -9.14).
	k.frame = RoundKit.pose(Vector3(-0.15, 1.72, -9.14))
	k.box(Vector3(1.18, 0.09, 0.34), WOOD_LIGHT, Vector3.ZERO, Vector3.ZERO, 0.03)
	for bx: float in [-0.42, 0.42]:
		k.rod(Vector3(bx, -0.24, -0.12), Vector3(bx, -0.03, 0.08), 0.036, WOOD_DARK, 4)
	var jars: Array = [[-0.36, 0.11, 0.24, PLUM], [-0.02, 0.13, 0.29, STRAW], [0.34, 0.10, 0.21, TERRA]]
	for j: Array in jars:
		k.can(j[1], j[1] * 0.92, j[2], j[3], Vector3(j[0], 0.04, 0.02), Vector3.ZERO, 5, 0)
		k.can(j[1] * 0.85, j[1] * 0.85, 0.05, P.CREAM, Vector3(j[0], 0.04 + j[2], 0.02), Vector3.ZERO, 5, 0)

	# 3b. Wooden tool peg rail on north wall at (2.45, 1.66, -9.16) with hanging hand rake & garden shears.
	k.frame = RoundKit.pose(Vector3(2.45, 1.66, -9.16))
	k.rod(Vector3(-0.52, 0, 0), Vector3(0.52, 0, 0), 0.052, WOOD_LIGHT, 4)
	for px: float in [-0.34, 0.0, 0.34]:
		k.rod(Vector3(px, 0, 0.02), Vector3(px, 0, 0.14), 0.024, WOOD_DARK, 4)
	# Hanging hand rake at x = -0.34.
	k.rod(Vector3(-0.34, -0.02, 0.11), Vector3(-0.34, -0.38, 0.11), 0.024, WOOD_DARK, 4)
	k.rod(Vector3(-0.43, -0.39, 0.11), Vector3(-0.25, -0.39, 0.11), 0.022, IRON, 4)
	for tx: float in [-0.41, -0.34, -0.27]:
		k.rod(Vector3(tx, -0.40, 0.11), Vector3(tx, -0.52, 0.11), 0.014, P.STEEL, 4)
	# Hanging garden shears at x = 0.34.
	k.rod(Vector3(0.30, -0.02, 0.11), Vector3(0.39, -0.38, 0.11), 0.018, P.STEEL, 4)
	k.rod(Vector3(0.38, -0.02, 0.11), Vector3(0.29, -0.38, 0.11), 0.018, P.STEEL, 4)
	k.rod(Vector3(0.30, -0.02, 0.11), Vector3(0.27, -0.16, 0.11), 0.028, TERRA, 4)
	k.rod(Vector3(0.38, -0.02, 0.11), Vector3(0.41, -0.16, 0.11), 0.028, TERRA, 4)

	# 4. West wall: coiled garden hose on a peg, straw sun hat, and wooden wall thermometer (strictly x <= -10.8).
	k.frame = RoundKit.pose(Vector3(-11.12, 1.62, 0.25))
	k.rod(Vector3(-0.10, 0, 0), Vector3(0.24, 0, 0), 0.04, WOOD_DARK, 4)
	k.ring(0.26, 0.045, SAGE.darkened(0.1), Vector3(0.12, -0.24, 0), Vector3(0, 0, 90), 8)
	k.ring(0.20, 0.042, SAGE, Vector3(0.18, -0.24, 0), Vector3(0, 0, 90), 8)
	# Woven straw sun hat hung on a peg at (-11.12, 1.82, 1.55).
	k.frame = RoundKit.pose(Vector3(-11.12, 1.82, 1.55))
	k.rod(Vector3(-0.10, 0, 0), Vector3(0.20, 0, 0), 0.036, WOOD_DARK, 4)
	k.can(0.38, 0.36, 0.05, STRAW, Vector3(0.10, 0, 0), Vector3(0, 0, -90), 8, 0)
	k.can(0.20, 0.17, 0.14, STRAW.lightened(0.05), Vector3(0.14, 0, 0), Vector3(0, 0, -90), 6, 0)
	k.can(0.21, 0.21, 0.045, PLUM, Vector3(0.15, 0, 0), Vector3(0, 0, -90), 6, 0)
	# Warm greenhouse wall thermometer plaque at (-11.12, 1.72, -2.15).
	k.frame = RoundKit.pose(Vector3(-11.12, 1.72, -2.15))
	k.rod(Vector3(0.06, -0.29, 0), Vector3(0.06, 0.31, 0), 0.10, WOOD_LIGHT, 4)
	k.rod(Vector3(0.10, -0.21, 0), Vector3(0.10, 0.25, 0), 0.062, P.CREAM, 4)
	k.rod(Vector3(0.14, -0.18, 0), Vector3(0.14, 0.08, 0), 0.018, P.RED, 4)
	k.ball(Vector3(0.075, 0.075, 0.075), P.RED, Vector3(0.14, -0.20, 0), Vector3.ZERO, 4)

	# 5. Low rubble-heap dressing (strictly inside each 2x2 rubble cell: (6, 0, -6) and (-8, 0, 4), y < 1.1 m).
	# North-east rubble heap at (6, 0, -6): olive moss cushions + snow cap.
	k.frame = RoundKit.pose(Vector3(6.0, 0.0, -6.0))
	k.ball(Vector3(0.68, 0.28, 0.56), MOSS, Vector3(-0.24, 0.48, 0.22), Vector3(0, 18, 0), 5)
	k.ball(Vector3(0.46, 0.22, 0.44), SAGE.darkened(0.12), Vector3(0.28, 0.38, -0.18), Vector3.ZERO, 5)
	k.ball(Vector3(0.54, 0.20, 0.48), ICE, Vector3(0.04, 0.72, -0.06), Vector3.ZERO, 5)
	# South-west rubble heap at (-8, 0, 4): upturned terracotta pot + moss tuft + snow cap.
	k.frame = RoundKit.pose(Vector3(-8.0, 0.0, 4.0))
	k.ball(Vector3(0.64, 0.26, 0.54), MOSS, Vector3(0.24, 0.42, 0.24), Vector3(0, -22, 0), 5)
	k.ball(Vector3(0.48, 0.20, 0.44), ICE, Vector3(-0.18, 0.66, -0.12), Vector3.ZERO, 5)
	k.can(0.16, 0.23, 0.28, TERRA, Vector3(0.22, 0.50, -0.16), Vector3(24, 15, -36), 6, 0)
	k.can(0.24, 0.24, 0.06, TERRA_DARK, Vector3(0.15, 0.38, -0.10), Vector3(24, 15, -36), 6, 0)
	k.frame = Transform3D.IDENTITY


## Cozy sun patch (3 stacked 12-sided soft flat ovals in ONE mesh -> 36 tris, 1 surface).
static func draw_sun_patch(k: RoundKit) -> void:
	for i: int in 3:
		var rx: float = 0.87 - i * 0.22
		var rz: float = rx * 0.62
		var y: float = 0.048 + i * 0.004
		var ring := PackedVector3Array()
		var center := PackedVector3Array()
		for s: int in 12:
			var a: float = TAU * s / 12.0
			ring.append(Vector3(cos(a) * rx, y, sin(a) * rz))
			center.append(Vector3(0.0, y, 0.0))
		k.skin([ring, center], [ICE], true, RoundKit.MATTE)


## Soft sun shaft (2 nested 10-sided open tapered cones in ONE mesh -> 40 tris, 1 surface).
static func draw_sun_shaft(k: RoundKit) -> void:
	for i: int in 2:
		var r_bot: float = 0.70 - i * 0.24
		var r_top: float = 0.20 - i * 0.06
		var bot := PackedVector3Array()
		var top := PackedVector3Array()
		for s: int in 10:
			var a: float = TAU * s / 10.0
			bot.append(Vector3(cos(a) * r_bot, 0.05, sin(a) * r_bot))
			top.append(Vector3(cos(a) * r_top, 4.55, sin(a) * r_top))
		k.skin([bot, top], [ICE], true, RoundKit.MATTE)
