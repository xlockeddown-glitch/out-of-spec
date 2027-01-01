extends "res://scripts/world/hairbreadth_art.gd"
## Draws the room at the top of the brick tower: a round floor with a low wall, and arches on the far side.

const WIDE: float = 6.72
## Ways round the room, in degrees from +Z toward +X. The camera looks from 45.
const DOOR_WAY: float = 161.6
const BAY: float = 22.5
const POST_HIGH: float = 1.6
## How far down the outside of the tower is drawn, rows.
const DOWN: int = 13


static func out(way: float, far: float, y: float = 0.0) -> Vector3:
	return Vector3(sin(deg_to_rad(way)) * far, y, cos(deg_to_rad(way)) * far)


func floor_rings() -> void:
	can(WIDE + 0.1, WIDE + 0.1, 0.3, MORTAR, Vector3.DOWN * 0.31, Vector3.ZERO, 48, 0.0)
	for step: int in 11:
		var far: float = 1.27 + step * 0.5
		var count: int = roundi(TAU * far / 1.0)
		for n: int in count:
			var way: float = 360.0 * (n + 0.5 * (step % 2)) / count
			# Twelve rays from the middle, and a blue ring at the edge.
			var tint: Color = Color("#e7a894") if int(way / 30.0) % 2 == 0 else Color("#f0d3a4")
			if step == 10:
				tint = BLUE.lightened(0.15)
			_stamp(_mold("paver", _paver), pose(out(way, far, -0.03 + 0.004 * (hash(n * 31 + step) % 4)), Vector3(0, way, 0)), shade(tint, n, step, 0.08))


func edge() -> void:
	const COUNT: int = 50
	var long: float = snappedf(TAU * WIDE / COUNT, 0.01)
	for n: int in COUNT:
		var way: float = 360.0 * n / COUNT
		brick(out(way, WIDE), shade(CREAM, n, 0, 0.07), way, Vector3(long, 0.36, 0.44), n % 2 == 1)
		if n % 2 == 0:
			brick(out(way, WIDE, 0.35), shade(CORAL, n, 1, 0.07), way, Vector3(long * 0.94, 0.24, 0.44), true)
	# The outside, which gets darker on the way down.
	can(WIDE + 0.12, WIDE + 0.12, DOWN * 0.5, MORTAR.darkened(0.45), Vector3.DOWN * (DOWN * 0.5 + 0.3), Vector3.ZERO, 40, 0.0)
	var count: int = 36
	var each: float = TAU * (WIDE + 0.2) / count
	for row: int in DOWN:
		for n: int in count:
			var way: float = 360.0 * (n + 0.5 * (row % 2)) / count
			if absf(wrapf(way - 45.0, -180.0, 180.0)) > 97.0:
				continue
			var tint: Color = CORAL if row % 5 == 1 else CREAM.darkened(0.04)
			_stamp(_mold("topfront", _front.bind(each - GAP, 0.5 - GAP)),
				pose(out(way, WIDE + 0.2, -0.06 - row * 0.5)) * Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(way), 0)) * Basis.from_euler(Vector3(PI * 0.5, 0, 0)), Vector3.ZERO),
				shade(tint, n, row).lerp(Color("#2f2538"), clampf(row / float(DOWN - 1), 0.0, 1.0) * 0.96))


## Posts and arches over the far half, where the view is.
func arches() -> void:
	for n: int in 10:
		var way: float = DOOR_WAY - BAY * 1.5 + BAY * n
		for i: int in 4:
			brick(out(way, WIDE, 0.34 + i * 0.32), shade(CREAM if i % 2 else BLUE, n, i), way, Vector3(0.42, 0.32, 0.4), false)
		brick(out(way, WIDE, POST_HIGH), PLUM, way, Vector3(0.56, 0.14, 0.5), false)
		if n == 9:
			continue
		var mid: float = way + BAY * 0.5
		var wide: float = 2.0 * WIDE * sin(deg_to_rad(BAY * 0.5)) - 0.5
		var was: Transform3D = frame
		frame = was * pose(out(mid, WIDE * cos(deg_to_rad(BAY * 0.5)), POST_HIGH + 0.14), Vector3(0, mid + 180.0, 0))
		arch(Vector3.ZERO, wide, CORAL, CREAM, 0.34, 7)
		if n % 2 == 0 and n > 1:
			rod(Vector3(0, wide * 0.5, 0), Vector3(0, wide * 0.5 - 0.3, 0), 0.02, INK)
			ball(Vector3(0.32, 0.36, 0.32), LIT, Vector3(0, wide * 0.5 - 0.45, 0), Vector3.ZERO, 10, GLOW)
		frame = was
	for n: int in [3, 7]:
		var from: float = DOOR_WAY + BAY * (n - 1.5)
		flags(out(from, WIDE - 0.3, 1.72), out(from + BAY, WIDE - 0.3, 1.72), 0.3)


## The stairs have a small round tower of their own, with a blue door.
func stairs() -> void:
	tower(out(DOOR_WAY, WIDE + 0.75, -4.0), 1.15, 18, MUSTARD.lightened(0.1), CORAL, -130.0, 210.0)
	var was: Transform3D = frame
	frame = was * pose(out(DOOR_WAY, WIDE - 0.42), Vector3(0, DOOR_WAY + 180.0, 0))
	box(Vector3(1.5, 2.15, 0.3), CREAM.darkened(0.08), Vector3(0, 1.07, -0.16), Vector3.ZERO, 0.03)
	door(Vector3.ZERO, BLUE)
	brick(Vector3(0, 0, 0.3), CREAM, 0.0, Vector3(1.3, 0.12, 0.4), false)
	frame = was


## Four pots of paint on a round table, and a pair of boots to show what the paint is for.
func paint_table(tints: Array[Color], pots: Array[Vector3]) -> void:
	can(0.66, 0.66, 0.6, MORTAR, Vector3.ZERO, Vector3.ZERO, 16, 0.0)
	for row: int in 2:
		for n: int in 9:
			var way: float = 40.0 * (n + 0.5 * row)
			brick(out(way, 0.62, row * 0.3), shade(BLUE if row == 0 else CREAM, n, row), way, Vector3(0.44, 0.3, 0.26), false)
	can(0.9, 0.86, 0.1, CORAL.lightened(0.1), Vector3.UP * 0.6, Vector3.ZERO, 24)
	for n: int in 4:
		var at: Vector3 = pots[n]
		can(0.16, 0.19, 0.28, CREAM, at, Vector3.ZERO, 14)
		ring(0.185, 0.028, tints[n], at + Vector3.UP * 0.27, Vector3.ZERO, 14)
		can(0.17, 0.17, 0.02, tints[n].lightened(0.08), at + Vector3.UP * 0.265, Vector3.ZERO, 14)
		for drip: float in [20.0, 70.0]:
			ball(Vector3(0.07, 0.16 - drip * 0.001, 0.05), tints[n], at + out(drip, 0.18, 0.2), Vector3(0, drip, 0), 8)
		rod(at + Vector3(0.05, 0.2, -0.02), at + Vector3(0.14, 0.58, -0.1), 0.02, Color("#b98352"), 6)
	for x: float in [-0.13, 0.13]:
		boot(Vector3(0, 0.7, 0) + Vector3(x, 0, -x), CORAL)
	# Each color has left its own footprints.
	for n: int in 4:
		for i: int in 6:
			var way: float = [200.0, 290.0, 110.0, 20.0][n] + i * 7.0
			footprint(out(way, 2.0 + i * 0.52, 0.03), way + 12.0, 0.11 if i % 2 else -0.11, tints[n].lerp(Color("#efcfa8"), i * 0.12))


func boot(at: Vector3, tint: Color) -> void:
	var was: Transform3D = frame
	frame = was * pose(at, Vector3(0, 45, 0))
	can(0.115, 0.12, 0.3, tint, Vector3(0, 0.05, -0.03), Vector3.ZERO, 12)
	ball(Vector3(0.24, 0.2, 0.32), tint, Vector3(0, 0.11, 0.07), Vector3.ZERO, 12)
	box(Vector3(0.24, 0.05, 0.36), PLUM, Vector3(0, 0.025, 0.05), Vector3.ZERO, 0.09)
	ring(0.118, 0.03, CREAM, Vector3.UP * 0.34, Vector3.ZERO, 12)
	frame = was


func footprint(at: Vector3, way: float, side: float, tint: Color) -> void:
	_stamp(_mold("footprint", _sole), pose(at, Vector3(0, way, 0)) * pose(Vector3.RIGHT * side), tint)


static func _sole(kit: RoundKit) -> void:
	kit.box(Vector3(0.17, 0.02, 0.22), Color.WHITE, Vector3(0, 0, 0.09), Vector3.ZERO, 0.07)
	kit.box(Vector3(0.14, 0.02, 0.12), Color.WHITE, Vector3(0, 0, -0.12), Vector3.ZERO, 0.05)


## A short telescope on a brick stand. It points at the town.
func telescope(at: Vector3) -> void:
	for i: int in 3:
		brick(at + Vector3.UP * i * 0.24, SAGE if i % 2 else CREAM, i * 24.0, Vector3(0.38, 0.24, 0.34), false)
	var was: Transform3D = frame
	frame = was * pose(at + Vector3.UP * 0.92, Vector3(0, -80, 0))
	rod(Vector3(0, 0.08, -0.4), Vector3(0, 0, 0.05), 0.1, MUSTARD, 12)
	rod(Vector3(0, 0, 0.05), Vector3(0, -0.1, 0.55), 0.14, BLUE, 12)
	ring(0.14, 0.035, CREAM, Vector3(0, -0.1, 0.55), Vector3(100, 0, 0), 12)
	ring(0.1, 0.03, CREAM, Vector3(0, 0.08, -0.4), Vector3(100, 0, 0), 12)
	frame = was


func plaque_stand(at: Vector3) -> void:
	brick(at, PLUM, 45.0, Vector3(1.1, 0.24, 0.5), false)
	brick(at + Vector3.UP * 0.23, BLUE, 45.0, Vector3(0.9, 0.3, 0.4), false)
	brick(at + Vector3.UP * 0.5, CREAM, 45.0, Vector3(1.5, 0.66, 0.2), true)


func plants() -> void:
	var tub := Vector3(-4.1, 0, -4.1)
	brick(tub, CORAL, 45.0, Vector3(0.95, 0.5, 0.95), true)
	tree(tub + Vector3.UP * 0.45, 0.85, LEAF)
	for spot: Array in [[Vector3(4.2, 0, 4.2), 45.0, 5], [Vector3(-4.3, 0, 4.1), 135.0, 4]]:
		for n: int in 3:
			var side: Vector3 = out(spot[1] + 90.0, (n - 1) * 0.62)
			brick(spot[0] + side, shade(SAGE, n, 1), spot[1], Vector3(0.62, 0.3, 0.6), false)
			lump(spot[0] + side + Vector3.UP * 0.38, Vector3(0.52, 0.34, 0.5), shade(LEAF, n, spot[2]))
			for dot: int in 2:
				lump(spot[0] + side + Vector3(0.13 - dot * 0.24, 0.53, 0.14 - dot * 0.12), Vector3.ONE * 0.15, [CORAL, MUSTARD, CREAM][(n + dot) % 3])
	stack(Vector3(4.5, 0, -4.1), CREAM, -45.0)
