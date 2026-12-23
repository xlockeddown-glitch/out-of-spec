class_name BShiftProps
extends RefCounted
## B Shift's home in the rock, drawn in code: red rock held up by cream ribs, green pipes, lockers in
## everybody's colour, 26 years of cards, the urn, and the round door above it all. Sizes are [PLACEHOLDER]s.

const ROCK := Color("#a95a41")
const ROCK_LIGHT := Color("#bd6d50")
const ROCK_DARK := Color("#8c4836")
const FLOOR := Color("#c9a67c")
const SEAM := Color("#b18d66")
const CREAM := Color("#f3e6c8")
const CREAM_SHADE := Color("#d9c7a2")
const GREEN := Color("#6f9a72")
const GREEN_DARK := Color("#4c6f52")
const TERRACOTTA := Color("#c96a47")
const BLUE := Color("#6287ad")
const MAUVE := Color("#a684a8")
const MUSTARD := Color("#e0ac45")
const STEEL := Color("#a8b0b4")
const STEEL_DARK := Color("#5b646b")
const WOOD := Color("#b07c48")
const WOOD_DARK := Color("#83562f")
const BOOT := Color("#7a4a2e")
const DARK := Color("#2a2226")
const TEAL := Color("#63e8d4")
const WARM := Color("#ffd98a")
const LEAF := Color("#6da35a")

const LOCKER_TALL: float = 1.9
const LOCKER_TINTS: Array[Color] = [GREEN, CREAM_SHADE, TERRACOTTA, BLUE, GREEN, MAUVE, CREAM_SHADE]
const OPEN_LOCKER: int = 4  # The one with its lower door open. The name on the upper one still reads.


## The floor, both walls and the low rims, for a room of `size` whose back wall is at `back_z` and left wall at `left_x`.
static func shell(parent: Node3D, size: Vector2, wall_m: float, left_x: float, back_z: float) -> void:
	RoundKit.node(parent, "Shell", "bshift_shell", func(kit: RoundKit) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 26
		kit.box(Vector3(size.x + 0.4, 0.36, size.y + 0.4), SEAM, Vector3(0, -0.176, 0), Vector3.ZERO, 0.05, 0.02)
		for x: int in int(size.x / 2.0):
			for z: int in int(size.y / 2.0):
				kit.box(Vector3(1.96, 0.04, 1.96), FLOOR.lightened(0.05 * ((x + z) % 2)), Vector3(left_x + 1.0 + x * 2.0, -0.006, back_z + 1.0 + z * 2.0), Vector3.ZERO, 0.08, 0.015)
		kit.box(Vector3(size.x + 0.4, wall_m, 0.2), ROCK, Vector3(0, wall_m * 0.5, back_z - 0.1), Vector3.ZERO, 0.02, 0.02)
		kit.box(Vector3(0.2, wall_m, size.y), ROCK, Vector3(left_x - 0.1, wall_m * 0.5, 0), Vector3.ZERO, 0.02, 0.02)
		# Lumps in the rock, and a rough top edge where the roof has been left off.
		for i: int in 46:
			var along: float = rng.randf_range(0.3, size.x + size.y - 0.3)
			var back: bool = along < size.x
			var lump := Vector3(rng.randf_range(0.7, 1.5), rng.randf_range(0.4, 0.9), 0.14)
			var at := Vector3(left_x + along, rng.randf_range(0.2, wall_m - 0.3), back_z) if back else Vector3(left_x, rng.randf_range(0.2, wall_m - 0.3), back_z + along - size.x)
			kit.ball(lump, [ROCK_LIGHT, ROCK_DARK, ROCK.lightened(0.04)][i % 3], at, Vector3(0, 0 if back else 90, 0), 10)
		for i: int in 28:
			var along: float = (i + 0.5) * (size.x + size.y) / 28.0
			var back: bool = along < size.x
			var lump := Vector3(rng.randf_range(1.1, 1.5), rng.randf_range(0.3, 0.6), 0.44)
			kit.ball(lump, ROCK_DARK if i % 2 == 0 else ROCK, Vector3(left_x + along, wall_m, back_z - 0.1) if back else Vector3(left_x - 0.1, wall_m, back_z + along - size.x), Vector3(0, 0 if back else 90, 0), 10)
		kit.box(Vector3(size.x + 0.4, 0.2, 0.2), GREEN, Vector3(0, 0.1, -back_z + 0.1), Vector3.ZERO, 0.06)
		kit.box(Vector3(0.2, 0.2, size.y), GREEN, Vector3(-left_x + 0.1, 0.1, 0), Vector3.ZERO, 0.06)
		kit.box(Vector3(size.x, 0.16, 0.08), GREEN_DARK, Vector3(0, 0.08, back_z + 0.04))
		kit.box(Vector3(0.08, 0.16, size.y), GREEN_DARK, Vector3(left_x + 0.04, 0.08, 0)))


## One cream rib: up the wall behind it and a little way out over the room (+Z), where it is cut off.
static func rib(parent: Node3D, at: Vector3, yaw_deg: float) -> void:
	RoundKit.node(parent, "Rib", "bshift_rib", func(kit: RoundKit) -> void:
		var knots: Array[Vector2] = [Vector2(0.05, 0.0), Vector2(0.05, 1.3), Vector2(0.05, 2.5), Vector2(0.14, 2.95), Vector2(0.38, 3.26), Vector2(0.78, 3.4)]
		for i: int in knots.size() - 1:
			var step: Vector2 = knots[i + 1] - knots[i]
			var middle: Vector2 = (knots[i] + knots[i + 1]) * 0.5
			var lean := Vector3(rad_to_deg(atan2(step.x, step.y)), 0, 0)
			kit.box(Vector3(0.3, step.length() + 0.05, 0.16), CREAM, Vector3(0, middle.y, middle.x), lean, 0.04, 0.03)
			kit.box(Vector3(0.1, step.length() + 0.05, 0.2), CREAM_SHADE, Vector3(0, middle.y, middle.x + 0.01), lean, 0.03, 0.02)
			var out := Vector3(0, -step.x, step.y).normalized() * 0.085
			for side: float in [-0.1, 0.1]:
				for rivet: int in (3 if step.length() > 1.0 else 1):
					var spot: Vector2 = knots[i].lerp(knots[i + 1], (rivet + 0.5) / (3.0 if step.length() > 1.0 else 1.0))
					kit.ball(Vector3.ONE * 0.05, STEEL_DARK, Vector3(side, spot.y, spot.x) + out, Vector3.ZERO, 6)
		kit.box(Vector3(0.4, 0.2, 0.24), GREEN_DARK, Vector3(0, 0.1, 0.08), Vector3.ZERO, 0.04), at, Vector3(0, yaw_deg, 0))


## Green pipes with teal bands. `runs` are paths through the room; the last ones drop to what they feed.
static func pipes(parent: Node3D, runs: Array[Array]) -> void:
	RoundKit.node(parent, "Pipes", "bshift_pipes", func(kit: RoundKit) -> void:
		for run: Array in runs:
			for i: int in run.size() - 1:
				var from: Vector3 = run[i]
				var to: Vector3 = run[i + 1]
				kit.rod(from, to, 0.075, GREEN, 10)
				if i > 0:
					kit.ball(Vector3.ONE * 0.22, GREEN_DARK, from, Vector3.ZERO, 10)
				var way: Vector3 = (to - from).normalized()
				var bands: int = maxi(1, int(from.distance_to(to) / 2.6))
				for band: int in bands:
					var at: Vector3 = from.lerp(to, (band + 0.5) / bands)
					kit.rod(at - way * 0.06, at + way * 0.06, 0.095, TEAL, 10)
					for side: float in [-1.0, 1.0]:
						kit.rod(at + way * (side * 0.1 - 0.025), at + way * (side * 0.1 + 0.025), 0.1, GREEN_DARK, 10))


## A string of warm bulbs through `hooks`, sagging between each two. `key` names this string.
static func bulbs(parent: Node3D, key: String, hooks: Array[Vector3]) -> void:
	RoundKit.node(parent, "Bulbs", "bshift_bulbs_" + key, func(kit: RoundKit) -> void:
		for i: int in hooks.size() - 1:
			var line: Array[Vector3] = []
			for step: int in 9:
				var along: float = step / 8.0
				line.append(hooks[i].lerp(hooks[i + 1], along) + Vector3.DOWN * 0.26 * sin(PI * along))
				if step % 2 == 1:
					kit.can(0.035, 0.03, 0.07, GREEN_DARK, line[step] + Vector3.DOWN * 0.08, Vector3.ZERO, 8, 0.0)
					kit.ball(Vector3(0.13, 0.16, 0.13), WARM, line[step] + Vector3.DOWN * 0.15, Vector3.ZERO, 10, RoundKit.GLOW)
			kit.tube(line, 0.014, DARK, 4))


## A column of cards for every year and a row for everyone, in a green rack. The oldest have gone the colour of tea.
static func card_wall(parent: Node3D, board: Vector2, years: int, crew: int, at: Vector3) -> void:
	RoundKit.node(parent, "Cards", "bshift_cards_%d_%d_%.3f_%.3f" % [years, crew, board.x, board.y], func(kit: RoundKit) -> void:
		var wide: float = board.x / years
		var tall: float = board.y / crew
		kit.box(Vector3(board.x + 0.24, 0.14, board.y + 0.24), GREEN, Vector3.ZERO, Vector3(90, 0, 0), 0.1, 0.03)
		kit.box(Vector3(board.x + 0.02, 0.03, board.y + 0.02), GREEN_DARK, Vector3(0, 0, 0.065), Vector3(90, 0, 0), 0.03, 0.0)
		for row: int in crew:
			var y: float = board.y * 0.5 - tall * (row + 0.5)
			for i: int in years:
				var old: float = float(i) / maxi(years - 1, 1)
				var lift: float = 0.012 * ((i * 7 + row * 5) % 3 - 1)
				_plain_box(kit, Vector3(wide * 0.76, tall * 0.74, 0.016), Color("#cda671").lerp(Color("#fff6e2"), old), Vector3(-board.x * 0.5 + wide * (i + 0.5), y + 0.015 + lift, 0.092))
			_plain_box(kit, Vector3(board.x, tall * 0.22, 0.035), GREEN, Vector3(0, y - tall * 0.4, 0.098))
		for x: float in [-1.0, 1.0]:
			for y: float in [-1.0, 1.0]:
				kit.ball(Vector3.ONE * 0.07, STEEL, Vector3(x * (board.x * 0.5 + 0.055), y * (board.y * 0.5 + 0.055), 0.07), Vector3.ZERO, 8), at)


## For what there is a lot of, or what is too small to see an edge on: square in both looks.
static func _plain_box(kit: RoundKit, size: Vector3, tint: Color, at: Vector3) -> void:
	var was: bool = kit.plain
	kit.plain = true
	kit.box(size, tint, at)
	kit.plain = was


## The way on: ribs, smaller and darker the further in, with a lamp at the last one.
static func tunnel(parent: Node3D, at: Vector3) -> void:
	RoundKit.node(parent, "Tunnel", "bshift_tunnel", func(kit: RoundKit) -> void:
		var tints: Array[Color] = [Color("#6d3b2e"), Color("#542c26"), Color("#38201f")]
		for i: int in 3:
			var wide: float = 1.04 - i * 0.25
			var up: float = 0.96 - i * 0.12
			var z: float = 0.03 + i * 0.012
			kit.box(Vector3(wide * 2.0, up, 0.02), tints[i], Vector3(0, up * 0.5, z), Vector3.ZERO, 0.0, 0.0)
			kit.can(wide, wide, 0.02, tints[i], Vector3(0, up, z - 0.01), Vector3(90, 0, 0), 24, 0.0)
			kit.tube(_arch(wide, up, z + 0.02), 0.1 if i == 0 else 0.035, CREAM if i == 0 else Color("#a08c6c").darkened(0.18 * i), 8 if i == 0 else 5)
		for side: float in [-1.0, 1.0]:  # Rails, running off to the lamp.
			kit.rod(Vector3(side * 0.42, 0.02, 0.1), Vector3(side * 0.12, 0.5, 0.075), 0.018, STEEL, 5)
		kit.ball(Vector3(0.16, 0.16, 0.05), WARM, Vector3(0, 1.1, 0.07), Vector3.ZERO, 10, RoundKit.GLOW)
		for i: int in 7:
			var way: float = PI * i / 6.0
			kit.ball(Vector3.ONE * 0.08, STEEL_DARK, Vector3(cos(way) * 1.04, 0.96 + sin(way) * 1.04, 0.15), Vector3.ZERO, 6)
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.32, 0.26, 0.26), GREEN_DARK, Vector3(side * 1.04, 0.13, 0.1), Vector3.ZERO, 0.05), at)


static func _arch(wide: float, up: float, z: float) -> Array[Vector3]:
	var path: Array[Vector3] = [Vector3(-wide, 0, z)]
	for i: int in 13:
		var way: float = PI - PI * i / 12.0
		path.append(Vector3(cos(way) * wide, up + sin(way) * wide, z))
	path.append(Vector3(wide, 0, z))
	return path


## `many` lockers `wide` apart along +X from `at`, faces to +Z. The last is the relief's; the one before
## has a name in chalk, so it gets no plate.
static func lockers(parent: Node3D, many: int, wide: float, at: Vector3) -> void:
	RoundKit.node(parent, "Lockers", "bshift_lockers_%d_%.3f" % [many, wide], func(kit: RoundKit) -> void:
		const LYING := Vector3(90, 0, 0)
		var broad: float = wide - 0.03
		for i: int in many:
			var x: float = wide * (i + 0.5)
			var tint: Color = MUSTARD if i == many - 1 else GREEN_DARK if i == many - 2 else LOCKER_TINTS[i % LOCKER_TINTS.size()]
			var low: float = 0.74 if i == OPEN_LOCKER else 0.05
			kit.box(Vector3(broad, 0.5, LOCKER_TALL - low), tint, Vector3(x, (LOCKER_TALL + low) * 0.5, 0), LYING, 0.12 if low < 0.1 else 0.08, 0.035)
			_plain_box(kit, Vector3(broad - 0.06, 0.08, 0.42), DARK, Vector3(x, 0.03, 0))
			kit.box(Vector3(broad - 0.08, 0.03, LOCKER_TALL - low - 0.1), tint.lightened(0.1), Vector3(x, (LOCKER_TALL + low) * 0.5, 0.246), LYING, 0.09, 0.01)
			if i != many - 2:
				kit.box(Vector3(0.23, 0.02, 1.0), tint.darkened(0.3), Vector3(x - 0.02, 1.32, 0.256), LYING, 0.05, 0.005)
				kit.box(Vector3(0.19, 0.02, 0.96), CREAM, Vector3(x - 0.02, 1.32, 0.262), LYING, 0.04, 0.005)
			kit.box(Vector3(0.045, 0.16, 0.05), STEEL, Vector3(x + 0.16, 0.92, 0.275), Vector3.ZERO, 0.02)
			if i == OPEN_LOCKER:
				_open_half(kit, Vector3(x, 0, 0), broad, low, tint)
				continue
			for slot: int in 3:
				_plain_box(kit, Vector3(0.24, 0.03, 0.02), tint.darkened(0.35), Vector3(x - 0.02, 0.3 + slot * 0.1, 0.262)), at)


## The bottom of the open locker: a cupboard with a pair of boots in it, side by side, toes out.
static func _open_half(kit: RoundKit, at: Vector3, broad: float, tall: float, tint: Color) -> void:
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.035, tall, 0.5), tint, at + Vector3(side * (broad * 0.5 - 0.018), tall * 0.5 + 0.04, 0))
	kit.box(Vector3(broad - 0.04, tall, 0.04), DARK.lightened(0.1), at + Vector3(0, tall * 0.5, -0.2))
	kit.box(Vector3(broad, 0.06, 0.5), tint, at + Vector3(0, 0.08, 0))
	for side: float in [-1.0, 1.0]:
		var boot: Vector3 = at + Vector3(side * 0.1, 0.11, 0.06)
		kit.can(0.07, 0.085, 0.3, BOOT, boot + Vector3(0, 0.04, 0), Vector3.ZERO, 10)
		kit.ball(Vector3(0.17, 0.17, 0.3), BOOT.lightened(0.06), boot + Vector3(0, 0.08, 0.09), Vector3.ZERO, 10)
		kit.box(Vector3(0.16, 0.04, 0.3), DARK, boot + Vector3(0, 0.02, 0.08), Vector3.ZERO, 0.07, 0.01)
		kit.ring(0.083, 0.02, CREAM_SHADE, boot + Vector3(0, 0.33, 0), Vector3.ZERO, 10)
	# The door, swung out past the next one along.
	kit.box(Vector3(0.03, tall - 0.08, 0.42), tint.lightened(0.1), at + Vector3(-broad * 0.5 - 0.06, tall * 0.5 + 0.04, 0.44), Vector3(0, -18, 0), 0.01, 0.01)


static func desk(parent: Node3D, at: Vector3) -> void:
	RoundKit.node(parent, "Desk", "bshift_desk", func(kit: RoundKit) -> void:
		kit.box(Vector3(1.7, 0.08, 0.7), WOOD, Vector3(0, 0.72, 0), Vector3.ZERO, 0.08)
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.36, 0.66, 0.58), GREEN, Vector3(side * 0.6, 0.35, 0), Vector3.ZERO, 0.06)
			for drawer: int in 2:
				kit.box(Vector3(0.28, 0.24, 0.02), CREAM, Vector3(side * 0.6, 0.2 + drawer * 0.29, 0.29), Vector3.ZERO, 0.01, 0.01)
				kit.ball(Vector3.ONE * 0.05, STEEL_DARK, Vector3(side * 0.6, 0.2 + drawer * 0.29, 0.31), Vector3.ZERO, 6)
		# The log, open, squared up with the edge. A ruler lies beside it.
		kit.box(Vector3(0.8, 0.03, 0.5), BLUE, Vector3(0, 0.775, 0.05), Vector3.ZERO, 0.03, 0.01)
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.36, 0.05, 0.44), CREAM, Vector3(side * 0.185, 0.81, 0.05), Vector3(0, 0, side * -3), 0.02, 0.015)
			for line: int in 5:
				kit.box(Vector3(0.26, 0.004, 0.012), STEEL, Vector3(side * 0.185, 0.836, -0.09 + line * 0.07), Vector3(0, 0, side * -3), 0.0, 0.0)
		kit.box(Vector3(0.06, 0.02, 0.5), MUSTARD, Vector3(0.6, 0.77, 0.05), Vector3.ZERO, 0.01, 0.005)
		mug(kit, Vector3(-0.62, 0.76, -0.1), TERRACOTTA), at)


static func mug(kit: RoundKit, at: Vector3, tint: Color) -> void:
	kit.can(0.062, 0.07, 0.13, tint, at, Vector3.ZERO, 12, 0.015)
	kit.can(0.055, 0.055, 0.006, Color("#5a3522"), at + Vector3(0, 0.127, 0), Vector3.ZERO, 10, 0.0)
	kit.ring(0.04, 0.012, tint, at + Vector3(0.075, 0.065, 0), Vector3(90, 0, 0), 8)


## The urn on its cupboard, its tap toward +X.
static func urn(parent: Node3D, at: Vector3) -> void:
	RoundKit.node(parent, "Urn", "bshift_urn", func(kit: RoundKit) -> void:
		kit.box(Vector3(0.68, 0.74, 1.28), GREEN, Vector3(0, 0.39, 0), Vector3.ZERO, 0.08)
		kit.box(Vector3(0.76, 0.07, 1.36), WOOD, Vector3(0, 0.78, 0), Vector3.ZERO, 0.08)
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.03, 0.56, 0.54), CREAM, Vector3(0.34, 0.4, side * 0.3), Vector3.ZERO, 0.01, 0.01)
			kit.ball(Vector3.ONE * 0.07, STEEL_DARK, Vector3(0.37, 0.44, side * 0.08), Vector3.ZERO, 8)
		kit.can(0.27, 0.25, 0.1, GREEN_DARK, Vector3(0, 0.81, 0), Vector3.ZERO, 16)
		kit.can(0.24, 0.25, 0.5, CREAM, Vector3(0, 0.9, 0), Vector3.ZERO, 18, 0.04)
		kit.ring(0.25, 0.022, TEAL, Vector3(0, 1.02, 0), Vector3.ZERO, 18)
		kit.can(0.27, 0.2, 0.1, GREEN, Vector3(0, 1.38, 0), Vector3.ZERO, 16)
		kit.ball(Vector3.ONE * 0.11, WOOD_DARK, Vector3(0, 1.52, 0), Vector3.ZERO, 8)
		kit.rod(Vector3(0.22, 1.0, 0), Vector3(0.36, 1.0, 0), 0.03, STEEL, 8)
		kit.rod(Vector3(0.34, 1.0, 0), Vector3(0.34, 0.92, 0), 0.025, STEEL, 8)
		kit.box(Vector3(0.04, 0.1, 0.03), TERRACOTTA, Vector3(0.32, 1.07, 0), Vector3.ZERO, 0.01)
		kit.can(0.09, 0.09, 0.012, CREAM, Vector3(0.18, 1.2, 0), Vector3(0, 0, -90), 12, 0.0)
		var tints: Array[Color] = [CREAM, TERRACOTTA, BLUE, MUSTARD]
		for i: int in 4:
			mug(kit, Vector3(0.12 - 0.16 * (i % 2), 0.815, [-0.52, -0.38, 0.4, 0.54][i]), tints[i]), at)


## A little shelf on the left wall with a plant that has had 26 years to come down from it.
static func plant(parent: Node3D, at: Vector3) -> void:
	RoundKit.node(parent, "Plant", "bshift_plant", func(kit: RoundKit) -> void:
		kit.box(Vector3(0.36, 0.05, 0.8), WOOD, Vector3(0.18, 0, 0), Vector3.ZERO, 0.04)
		for side: float in [-0.26, 0.26]:
			kit.rod(Vector3(0.02, -0.2, side), Vector3(0.28, -0.03, side), 0.02, GREEN_DARK, 6)
		kit.can(0.11, 0.15, 0.2, TERRACOTTA, Vector3(0.19, 0.025, -0.14), Vector3.ZERO, 12)
		mug(kit, Vector3(0.2, 0.025, 0.24), BLUE)
		for i: int in 9:
			kit.leaf(0.26, 0.12, LEAF if i % 2 == 0 else LEAF.lightened(0.15), Vector3(0.19, 0.2, -0.14), Vector3(-25 - 14 * (i % 3), i * 40, 0))
		for vine: int in 3:
			var down: float = 0.45 + vine * 0.18
			var z: float = -0.3 + vine * 0.15
			kit.tube([Vector3(0.19, 0.22, -0.14), Vector3(0.37, 0.16, z), Vector3(0.38, -down * 0.5, z), Vector3(0.36, -down, z)], 0.012, GREEN_DARK, 4)
			for i: int in 4:
				kit.ball(Vector3(0.05, 0.1, 0.11), LEAF.lightened(0.08 * (i % 2)), Vector3(0.38, 0.08 - i * down * 0.29, z + 0.04 * (1 if i % 2 == 0 else -1)), Vector3.ZERO, 7), at)


## A round table on one leg, its three stools at `stools`, and the braided rug under them all.
static func table(parent: Node3D, at: Vector3, stools: Array[Vector3]) -> void:
	RoundKit.node(parent, "Rug", "bshift_rug", func(kit: RoundKit) -> void:
		var tints: Array[Color] = [Color("#d8b98c"), Color("#c49d6c"), GREEN, Color("#d8b98c"), Color("#c49d6c"), Color("#e4cda6"), GREEN, Color("#c49d6c"), Color("#d8b98c")]
		kit.can(1.4, 1.4, 0.02, tints[1], Vector3.ZERO, Vector3.ZERO, 32, 0.0)
		for i: int in tints.size():
			kit.ring(1.4 - i * 0.15, 0.08, tints[i], Vector3(0, 0.012, 0), Vector3.ZERO, 32, RoundKit.MATTE, 0.35), at)
	RoundKit.node(parent, "Table", "bshift_table", func(kit: RoundKit) -> void:
		kit.can(0.3, 0.24, 0.06, GREEN_DARK, Vector3(0, 0.02, 0), Vector3.ZERO, 16)
		kit.can(0.1, 0.08, 0.44, GREEN, Vector3(0, 0.06, 0), Vector3.ZERO, 12)
		kit.can(0.5, 0.5, 0.07, CREAM, Vector3(0, 0.495, 0), Vector3.ZERO, 26, 0.025)
		kit.ring(0.49, 0.022, WOOD, Vector3(0, 0.53, 0), Vector3.ZERO, 26)
		mug(kit, Vector3(-0.25, 0.565, -0.15), TERRACOTTA)
		mug(kit, Vector3(0.28, 0.565, -0.2), GREEN), at)
	for spot: Vector3 in stools:
		RoundKit.node(parent, "Stool", "bshift_stool", func(kit: RoundKit) -> void:
			for i: int in 3:
				var way: float = TAU * i / 3.0
				kit.rod(Vector3(cos(way) * 0.17, 0.02, sin(way) * 0.17), Vector3(cos(way) * 0.1, 0.32, sin(way) * 0.1), 0.028, CREAM_SHADE, 6)
			kit.can(0.19, 0.19, 0.06, CREAM, Vector3(0, 0.29, 0), Vector3.ZERO, 16)
			kit.can(0.18, 0.16, 0.08, GREEN, Vector3(0, 0.34, 0), Vector3.ZERO, 16, 0.035), at + spot)


static func ladder(parent: Node3D, tall: float, at: Vector3) -> void:
	RoundKit.node(parent, "Ladder", "bshift_ladder", func(kit: RoundKit) -> void:
		for side: float in [-0.3, 0.3]:
			kit.rod(Vector3(0, 0, side), Vector3(0, tall, side), 0.05, MUSTARD, 8)
			kit.ball(Vector3.ONE * 0.13, TEAL, Vector3(0, tall, side), Vector3.ZERO, 8)
		for rung: int in 9:
			kit.rod(Vector3(0, 0.3 + rung * 0.34, -0.3), Vector3(0, 0.3 + rung * 0.34, 0.3), 0.035, CREAM, 8), at)


## Aggie's doormat: a green one with a cream edge, and a post for its two signs.
static func mat(parent: Node3D, at: Vector3, sign_y: float) -> void:
	RoundKit.node(parent, "Mat", "bshift_mat", func(kit: RoundKit) -> void:
		kit.box(Vector3(1.3, 0.05, 0.8), CREAM_SHADE, Vector3(0, 0.03, 0), Vector3.ZERO, 0.12, 0.02)
		kit.box(Vector3(1.12, 0.05, 0.62), GREEN, Vector3(0, 0.042, 0), Vector3.ZERO, 0.08, 0.01)
		for i: int in 5:
			kit.box(Vector3(0.05, 0.02, 0.5), GREEN_DARK, Vector3(-0.44 + i * 0.22, 0.066, 0), Vector3.ZERO, 0.02, 0.01)
		kit.can(0.16, 0.12, 0.06, STEEL_DARK, Vector3(0, 0, -0.75), Vector3.ZERO, 12)
		kit.can(0.04, 0.04, 1.36, STEEL, Vector3(0, 0, -0.75), Vector3.ZERO, 8)
		for row: int in 2:
			kit.box(Vector3(0.92, 0.05, 0.31), MUSTARD, Vector3(0, sign_y - row * 0.36, -0.7), Vector3(90, 0, 0), 0.07, 0.01), at)


# --- The way in, up on the farm (front to -Z) ---

## Old black columns, worn round, with two caged lamps to find the door by.
static func outcrop(parent: Node3D, dark: Color, light: Color) -> void:
	RoundKit.node(parent, "Rock", "bshift_outcrop", func(kit: RoundKit) -> void:
		const TALL: Array[float] = [0.7, 1.2, 1.7, 1.45, 1.0, 0.55]
		for i: int in TALL.size():
			var x: float = -1.35 + i * 0.54
			kit.can(0.36, 0.31, TALL[i] + 0.4, dark if i % 2 == 0 else light, Vector3(x, -0.4, 0.35), Vector3(0, i * 17, 0), 6, 0.08)
			kit.can(0.33, 0.29, TALL[i] * 0.55 + 0.4, light if i % 2 == 0 else dark, Vector3(x + 0.12, -0.4, -0.35), Vector3(0, 12 - i * 16, 0), 6, 0.08)
			if i % 2 == 0:  # Red dust, where the wind leaves it.
				kit.ball(Vector3(0.4, 0.1, 0.4), ROCK_LIGHT, Vector3(x, TALL[i], 0.35), Vector3.ZERO, 8)
		for side: float in [-1.05, 0.95]:
			var at := Vector3(side, 0.92, -0.62)
			kit.rod(at + Vector3(0, 0.2, 0.3), at + Vector3(0, 0.2, 0), 0.03, GREEN_DARK, 6)
			kit.can(0.11, 0.07, 0.07, GREEN, at + Vector3(0, 0.12, 0), Vector3.ZERO, 10)
			kit.ball(Vector3(0.17, 0.24, 0.17), WARM, at + Vector3(0, 0.02, 0), Vector3.ZERO, 10, RoundKit.GLOW)
			for i: int in 4:
				var way: float = TAU * (i + 0.5) / 4.0
				kit.rod(at + Vector3(cos(way) * 0.1, 0.13, sin(way) * 0.1), at + Vector3(cos(way) * 0.07, -0.13, sin(way) * 0.07), 0.012, GREEN_DARK, 4)
			kit.ring(0.07, 0.014, GREEN_DARK, at + Vector3(0, -0.13, 0), Vector3.ZERO, 8))


## An upright pipe with a bent top and a bright band where it has been knocked on.
static func knocking_pipe(parent: Node3D) -> void:
	RoundKit.node(parent, "PipeBody", "bshift_knock", func(kit: RoundKit) -> void:
		kit.can(0.3, 0.26, 0.2, GREEN_DARK, Vector3(0, -0.05, 0), Vector3.ZERO, 14)
		for i: int in 6:
			kit.ball(Vector3.ONE * 0.08, STEEL, Vector3(cos(TAU * i / 6.0) * 0.23, 0.15, sin(TAU * i / 6.0) * 0.23), Vector3.ZERO, 6)
		kit.tube(RoundKit.curve([Vector3(0, 0, 0), Vector3(0, 0.7, 0), Vector3(0, 1.05, 0), Vector3(0, 1.22, -0.14), Vector3(0, 1.22, -0.36)], 4), 0.16, GREEN, 12)
		kit.can(0.19, 0.19, 0.14, MUSTARD, Vector3(0, 0.62, 0), Vector3.ZERO, 14)
		kit.can(0.185, 0.185, 0.06, TEAL, Vector3(0, 0.36, 0), Vector3.ZERO, 14)
		kit.can(0.2, 0.2, 0.08, CREAM, Vector3(0, 1.22, -0.33), Vector3(-90, 0, 0), 14)
		kit.can(0.14, 0.14, 0.02, DARK, Vector3(0, 1.22, -0.405), Vector3(-90, 0, 0), 12, 0.0))


## The ring the round door sits in, and the dark under it.
static func rim(parent: Node3D) -> void:
	RoundKit.node(parent, "Rim", "bshift_rim", func(kit: RoundKit) -> void:
		kit.can(1.06, 0.96, 0.3, CREAM_SHADE, Vector3(0, -0.12, 0), Vector3.ZERO, 32)
		kit.ring(0.93, 0.07, CREAM, Vector3(0, 0.16, 0), Vector3.ZERO, 32)
		for i: int in 10:
			var way: float = TAU * (i + 0.5) / 10.0
			kit.ball(Vector3.ONE * 0.08, STEEL_DARK, Vector3(cos(way) * 0.93, 0.225, sin(way) * 0.93), Vector3.ZERO, 6)
		kit.can(0.86, 0.86, 0.02, DARK, Vector3(0, 0.185, 0), Vector3.ZERO, 28, 0.0))


## The round door itself, about its hinge: it lies toward -Z.
static func lid(parent: Node3D) -> void:
	RoundKit.node(parent, "Door", "bshift_lid", func(kit: RoundKit) -> void:
		var middle := Vector3(0, 0, -0.85)
		kit.can(0.85, 0.82, 0.1, GREEN, middle + Vector3(0, -0.05, 0), Vector3.ZERO, 32, 0.03)
		kit.ring(0.76, 0.045, CREAM, middle + Vector3(0, 0.045, 0), Vector3.ZERO, 32, RoundKit.MATTE, 0.7)
		kit.ring(0.62, 0.035, TEAL, middle + Vector3(0, 0.045, 0), Vector3.ZERO, 32, RoundKit.GLOW, 0.8)
		kit.can(0.8, 0.8, 0.02, CREAM_SHADE, middle + Vector3(0, -0.07, 0), Vector3.ZERO, 28, 0.0)
		# Its underside, which is what shows once it stands open.
		kit.can(0.64, 0.64, 0.02, GREEN, middle + Vector3(0, -0.085, 0), Vector3.ZERO, 28, 0.0)
		kit.ring(0.64, 0.035, TEAL, middle + Vector3(0, -0.08, 0), Vector3.ZERO, 32, RoundKit.GLOW, 0.8)
		kit.ring(0.24, 0.035, CREAM, middle + Vector3(0, -0.14, 0), Vector3.ZERO, 20)
		for i: int in 3:
			var way: float = TAU * (i + 0.25) / 3.0
			kit.rod(middle + Vector3(0, -0.14, 0), middle + Vector3(cos(way) * 0.24, -0.14, sin(way) * 0.24), 0.028, CREAM, 6)
		kit.ball(Vector3(0.14, 0.12, 0.14), STEEL_DARK, middle + Vector3(0, -0.13, 0), Vector3.ZERO, 10)
		for i: int in 8:
			var way: float = TAU * i / 8.0
			kit.ball(Vector3.ONE * 0.06, STEEL_DARK, middle + Vector3(cos(way) * 0.73, -0.085, sin(way) * 0.73), Vector3.ZERO, 6)
			kit.ball(Vector3.ONE * 0.07, STEEL_DARK, middle + Vector3(cos(way) * 0.76, 0.08, sin(way) * 0.76), Vector3.ZERO, 6)
		for side: float in [-0.35, 0.35]:
			kit.box(Vector3(0.16, 0.12, 0.3), STEEL, Vector3(side, 0.03, -0.06))
		kit.rod(Vector3(-0.3, 0.09, -1.37), Vector3(0.3, 0.09, -1.37), 0.045, STEEL, 8)
		for side: float in [-0.3, 0.3]:
			kit.rod(Vector3(side, 0.03, -1.37), Vector3(side, 0.09, -1.37), 0.045, STEEL, 8))


## Warm light in the hole, and the top of the ladder.
static func shaft(parent: Node3D) -> void:
	RoundKit.node(parent, "Glow", "bshift_shaft", func(kit: RoundKit) -> void:
		kit.can(0.78, 0.78, 0.02, Color("#e2a04e"), Vector3(0, 0.2, 0), Vector3.ZERO, 28, 0.0, RoundKit.GLOW)
		kit.can(0.52, 0.52, 0.02, WARM.darkened(0.08), Vector3(0, 0.206, -0.06), Vector3.ZERO, 24, 0.0, RoundKit.GLOW)
		for side: float in [-0.24, 0.24]:
			kit.rod(Vector3(side, 0.1, 0.5), Vector3(side, 1.0, 0.5), 0.045, MUSTARD, 8)
			kit.ball(Vector3.ONE * 0.12, TEAL, Vector3(side, 1.0, 0.5), Vector3.ZERO, 8)
		for rung: int in 3:
			kit.rod(Vector3(-0.24, 0.35 + rung * 0.24, 0.5), Vector3(0.24, 0.35 + rung * 0.24, 0.5), 0.032, CREAM, 8))
