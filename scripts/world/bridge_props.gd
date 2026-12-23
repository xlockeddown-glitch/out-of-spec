class_name BridgeProps
extends RefCounted
## The bridge of two sticks, drawn in code: its two halves while they don't fit, the finished deck,
## and the table with a steel stick and a brass one. Sizes are [PLACEHOLDER]s inside SticksBridge's.

const CREAM := Color("#f1e3c4")
const CREAM_SHADE := Color("#e2d0aa")
const GREEN := Color("#6f9a72")
const GREEN_DARK := Color("#4c6f52")
const MUSTARD := Color("#dca63f")
const CARBON := Color("#2b2d33")
const STEEL := Color("#a8b0b4")
const STEEL_DARK := Color("#5b646b")
const BRASS := Color("#d9a944")
const WOOD := Color("#b07c48")
const WOOD_DARK := Color("#83562f")
const TEAL := Color("#63e8d4")

const HALF_M: float = 12.0
const HALF_WIDE: float = 0.8
## Each half ends in a tongue that lies beside the other's. Its bolt holes are this far from the join.
const TONGUE_M: float = 0.65
const HOLES_M: Array[float] = [-0.32, 0.32]
## How far out the holes are drawn for each millimeter the last cut was off: enough to see from the farm's camera.
const SHOW_M_PER_MM: float = 0.0115
const SHOW_LEAST_M: float = 0.22
## The steel stick on the table, and how much longer the brass one is.
const STICK_M: float = 0.92
const HAIR_M: float = 0.04


## One half of the beam, from the join along +Z, edged in `tint`.
static func half(parent: Node3D, node_name: String, tint: Color) -> MeshInstance3D:
	return RoundKit.node(parent, node_name, "bridge_half_" + tint.to_html(), func(kit: RoundKit) -> void:
		const PLATES: int = 8
		var long: float = (HALF_M - TONGUE_M) / PLATES
		for i: int in PLATES:
			var z: float = TONGUE_M + (i + 0.5) * long
			_plate(kit, Vector3(HALF_WIDE - 0.14, 0.09, long - 0.04), Vector3(0, 0.15, z), CREAM if i % 2 == 0 else CREAM_SHADE)
			for side: float in [-1.0, 1.0]:  # Braces, crossing from the rail to the black beam under it.
				var x: float = side * (HALF_WIDE * 0.5 - 0.05)
				kit.rod(Vector3(x, 0.1, z - long * 0.46), Vector3(x * 0.8, -0.17, z), 0.028, GREEN_DARK, 5)
				kit.rod(Vector3(x, 0.1, z + long * 0.46), Vector3(x * 0.8, -0.17, z), 0.028, GREEN_DARK, 5)
				kit.ball(Vector3.ONE * 0.1, STEEL, Vector3(x * 0.8, -0.16, z), Vector3.ZERO, 6)
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.1, 0.17, HALF_M - TONGUE_M), tint, Vector3(side * (HALF_WIDE * 0.5 - 0.05), 0.14, TONGUE_M + (HALF_M - TONGUE_M) * 0.5))
			kit.box(Vector3(0.07, 0.07, HALF_M - TONGUE_M), CARBON, Vector3(side * 0.28, -0.17, TONGUE_M + (HALF_M - TONGUE_M) * 0.5))
		kit.box(Vector3(0.3, 0.2, HALF_M - TONGUE_M), CARBON, Vector3(0, 0.0, TONGUE_M + (HALF_M - TONGUE_M) * 0.5))
		# The tongue, with a hole for each bolt, and one for the pin at the far end.
		kit.box(Vector3(HALF_WIDE * 0.5 - 0.02, 0.17, TONGUE_M * 2.0), tint, Vector3(HALF_WIDE * 0.25, 0.14, 0), Vector3.ZERO, 0.06)
		for z: float in HOLES_M:
			_hole(kit, Vector3(HALF_WIDE * 0.25, 0.225, z), 0.115)
		kit.box(Vector3(HALF_WIDE - 0.12, 0.1, 0.5), tint, Vector3(0, 0.17, HALF_M - 0.27), Vector3.ZERO, 0.08)
		_hole(kit, Vector3(0, 0.22, HALF_M - 0.24), 0.12))


static func _plate(kit: RoundKit, size: Vector3, at: Vector3, tint: Color) -> void:
	kit.box(size, tint, at, Vector3.ZERO, 0.05, 0.02)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			kit.can(0.04, 0.03, 0.025, STEEL_DARK, at + Vector3(x * (size.x * 0.5 - 0.09), size.y * 0.5 - 0.005, z * (size.z * 0.5 - 0.09)), Vector3.ZERO, 6, 0.0)


static func _hole(kit: RoundKit, at: Vector3, wide: float) -> void:
	kit.ring(wide, 0.026, STEEL, at, Vector3.ZERO, 14)
	kit.can(wide - 0.01, wide - 0.01, 0.012, Color("#15181c"), at, Vector3.ZERO, 12, 0.0)


## Slides the halves, each along its own way to the join, to where the last cut puts them. Too long and they shove past each other; too
## short and they stop before they meet. Either way the holes miss by `off_mm`, drawn larger.
static func show_miss(north: Node3D, south: Node3D, off_mm: float) -> void:
	var miss: float = signf(off_mm) * maxf(absf(off_mm) * SHOW_M_PER_MM, SHOW_LEAST_M if off_mm != 0.0 else 0.0)
	north.position = Vector3(0, 0.05 if miss > 0.0 else 0.0, -miss * 0.5)
	south.position = Vector3(0, -0.05 if miss > 0.0 else 0.0, -miss * 0.5)


## What one end of the beam should sit on, with its pin.
static func pin_rest(parent: Node3D, rest_m: float, at: Vector3) -> void:
	RoundKit.node(parent, "PinRest", "bridge_rest", func(kit: RoundKit) -> void:
		kit.box(Vector3(1.0, 0.7, 0.8), CREAM_SHADE, Vector3(0, 0.05, 0), Vector3.ZERO, 0.12, 0.08)
		kit.box(Vector3(0.76, rest_m - 0.44, 0.56), CREAM, Vector3(0, rest_m * 0.5 + 0.1, 0), Vector3.ZERO, 0.1, 0.05)
		kit.box(Vector3(0.84, 0.12, 0.62), GREEN, Vector3(0, rest_m - 0.08, 0), Vector3.ZERO, 0.1, 0.04), at)
	RoundKit.node(parent, "Pin", "bridge_pin", func(kit: RoundKit) -> void:
		kit.can(0.07, 0.055, 0.72, MUSTARD, Vector3.ZERO, Vector3.ZERO, 10)
		kit.ball(Vector3.ONE * 0.15, TEAL, Vector3(0, 0.76, 0), Vector3.ZERO, 8, RoundKit.GLOW), at + Vector3(0.5, rest_m - 0.12, 0))


## The finished deck about its middle, its top at 0: a mustard half and a green one, bolted together.
static func deck(parent: Node3D, half_x: float, span: float, deep: float) -> void:
	RoundKit.node(parent, "Plates", "bridge_deck", func(kit: RoundKit) -> void:
		const ROWS: int = 14
		var long: float = (span - 1.2) / ROWS
		for i: int in ROWS:
			var z: float = (i + 0.5) * long + (0.0 if i < ROWS / 2 else 1.2) - span * 0.5
			for side: int in 2:
				var wide: float = half_x - 0.14
				_plate(kit, Vector3(wide - 0.03, 0.12, long - 0.05), Vector3((side - 0.5) * wide, -0.06, z), CREAM if (i + side) % 2 == 0 else CREAM_SHADE)
		# The join: one plate over both halves, and every hole has its bolt.
		kit.box(Vector3(half_x * 2.0 - 0.32, 0.12, 1.16), STEEL, Vector3(0, -0.06, 0), Vector3.ZERO, 0.08, 0.02)
		for x: int in 6:
			for z: float in [-0.3, 0.3]:
				kit.can(0.1, 0.085, 0.04, MUSTARD if z > 0.0 else GREEN, Vector3((x - 2.5) * 0.58, -0.005, z), Vector3.ZERO, 6, 0.0)
		for end: float in [-1.0, 1.0]:
			var tint: Color = MUSTARD if end > 0.0 else GREEN
			for side: float in [-1.0, 1.0]:
				kit.box(Vector3(0.16, 0.28, span * 0.5 - 0.02), tint, Vector3(side * (half_x - 0.08), -0.04, end * span * 0.25), Vector3.ZERO, 0.04)
				for i: int in 6:  # Braces down the side.
					var from: float = end * (0.4 + i * 1.92)
					var x: float = side * (half_x - 0.07)
					kit.rod(Vector3(x, -0.18, from), Vector3(x, -deep, from + end * 0.96), 0.055, GREEN_DARK, 6)
					kit.rod(Vector3(x, -0.18, from + end * 1.92), Vector3(x, -deep, from + end * 0.96), 0.055, GREEN_DARK, 6)
					kit.ball(Vector3(0.12, 0.2, 0.2), STEEL, Vector3(x, -0.18, from), Vector3.ZERO, 6)
				kit.box(Vector3(0.17, 0.32, 0.9), STEEL, Vector3(side * (half_x - 0.08), -0.04, 0), Vector3.ZERO, 0.03)
		kit.box(Vector3(half_x * 2.0 - 0.3, deep + 0.1, span), CARBON, Vector3(0, -deep * 0.5 - 0.17, 0), Vector3.ZERO, 0.01, 0.01))


## A ramp's skin over its solid box of `size`, edged in `tint`.
static func ramp(parent: Node3D, size: Vector3, tint: Color, at: Vector3, turn: Vector3) -> void:
	RoundKit.node(parent, "Ramp", "bridge_ramp_%.2f_%s" % [size.z, tint.to_html()], func(kit: RoundKit) -> void:
		kit.box(Vector3(size.x - 0.2, size.y - 0.1, size.z), CARBON, Vector3(0, -0.05, 0), Vector3.ZERO, 0.01, 0.01)
		for i: int in 3:
			var long: float = size.z / 3.0
			var z: float = (i - 1) * long
			_plate(kit, Vector3(size.x - 0.34, 0.12, long - 0.05), Vector3(0, size.y * 0.5 - 0.06, z), CREAM if i % 2 == 0 else CREAM_SHADE)
			for strip: float in [-0.25, 0.25]:  # Something for a wheel to hold.
				kit.box(Vector3(size.x - 1.0, 0.03, 0.1), STEEL_DARK, Vector3(0, size.y * 0.5 + 0.005, z + strip * long), Vector3.ZERO, 0.02, 0.01)
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.16, 0.24, size.z), tint, Vector3(side * (size.x * 0.5 - 0.08), size.y * 0.5 - 0.04, 0), Vector3.ZERO, 0.04), at, turn)


static func post(parent: Node3D, size: Vector3) -> void:
	RoundKit.node(parent, "PostBody", "bridge_post", func(kit: RoundKit) -> void:
		kit.box(Vector3(size.x + 0.06, 0.14, size.z + 0.06), GREEN_DARK, Vector3(0, 0.05, 0), Vector3.ZERO, 0.06)
		kit.can(size.x * 0.5, size.x * 0.42, size.y - 0.12, GREEN, Vector3.ZERO, Vector3.ZERO, 12, 0.02)
		kit.can(size.x * 0.56, size.x * 0.56, 0.09, CREAM, Vector3(0, size.y * 0.55, 0), Vector3.ZERO, 12)
		kit.can(size.x * 0.56, size.x * 0.56, 0.07, GREEN_DARK, Vector3(0, size.y - 0.16, 0), Vector3.ZERO, 12)
		kit.ball(Vector3(size.x, size.x * 1.15, size.x), TEAL, Vector3(0, size.y - 0.07, 0), Vector3.ZERO, 12, RoundKit.GLOW))


## A wooden trestle with the two sticks on it. They start level at the left, and don't end level.
static func table(parent: Node3D, size: Vector3) -> void:
	RoundKit.node(parent, "TableTop", "bridge_table", func(kit: RoundKit) -> void:
		for i: int in 4:
			kit.box(Vector3(size.x, 0.07, size.z / 4.0 - 0.012), WOOD if i % 2 == 0 else WOOD.lightened(0.07), Vector3(0, size.y - 0.035, (i - 1.5) * size.z / 4.0), Vector3.ZERO, 0.02)
		for side: float in [-1.0, 1.0]:
			var x: float = side * (size.x * 0.5 - 0.22)
			for front: float in [-1.0, 1.0]:
				kit.rod(Vector3(x, size.y - 0.08, front * 0.12), Vector3(x, 0.03, front * (size.z * 0.5 - 0.08)), 0.045, GREEN, 8)
				kit.can(0.07, 0.06, 0.05, GREEN_DARK, Vector3(x, 0, front * (size.z * 0.5 - 0.08)), Vector3.ZERO, 8)
			kit.rod(Vector3(x, 0.3, -0.24), Vector3(x, 0.3, 0.24), 0.03, GREEN_DARK, 6)
		kit.rod(Vector3(-size.x * 0.5 + 0.22, 0.3, 0), Vector3(size.x * 0.5 - 0.22, 0.3, 0), 0.035, WOOD_DARK, 6)
		# A tape measure, and a tin of bolts that fit nothing yet.
		kit.can(0.1, 0.1, 0.07, MUSTARD, Vector3(-0.55, size.y, -0.26), Vector3.ZERO, 14)
		kit.can(0.05, 0.05, 0.01, CREAM, Vector3(-0.55, size.y + 0.07, -0.26), Vector3.ZERO, 12, 0.0)
		kit.box(Vector3(0.2, 0.008, 0.045), CREAM, Vector3(-0.38, size.y + 0.012, -0.2), Vector3(0, -8, 0), 0.0, 0.0)
		kit.can(0.11, 0.12, 0.1, GREEN, Vector3(0.02, size.y, -0.27), Vector3.ZERO, 12, 0.02)
		for i: int in 5:
			var way: float = i * 1.3
			kit.can(0.035, 0.035, 0.05, STEEL, Vector3(0.02 + cos(way) * 0.05, size.y + 0.075, -0.27 + sin(way) * 0.05), Vector3(24 * cos(way), 0, 24 * sin(way)), 6, 0.0))
	for i: int in 2:
		var long: float = STICK_M + i * HAIR_M
		RoundKit.node(parent, "Stick%d" % i, "bridge_stick_%d" % i, _stick.bind(long, STEEL if i == 0 else BRASS), Vector3(0.05 - size.x * 0.5, size.y + 0.018, 0.1 + i * 0.13), Vector3.ZERO)


## One measuring stick from its zero along +X, with a tick for every tenth.
static func _stick(kit: RoundKit, long: float, tint: Color) -> void:
	kit.box(Vector3(long, 0.03, 0.09), tint, Vector3(long * 0.5, 0, 0), Vector3.ZERO, 0.025, 0.008)
	for i: int in range(1, 20):
		var tall: float = 0.05 if i % 5 == 0 else 0.028
		kit.box(Vector3(0.009, 0.004, tall), Color("#2f343a"), Vector3(0.04 + i * (long - 0.08) / 20.0, 0.016, -0.043 + tall * 0.5), Vector3.ZERO, 0.0, 0.0)
	kit.can(0.018, 0.018, 0.004, Color("#2f343a"), Vector3(long - 0.03, 0.014, 0.018), Vector3.ZERO, 8, 0.0)
