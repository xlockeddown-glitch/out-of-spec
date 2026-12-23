class_name QuietProps
extends RefCounted
## Two things in the Quiet House, drawn in code: Hush, a lamp with something like a face in its
## glow, and the round meter that counts what is really there. Sizes are [PLACEHOLDER]s.

const CREAM := Color("#f3e6c8")
const CREAM_SHADE := Color("#d9c7a2")
const GREEN := Color("#6f9a72")
const GREEN_DARK := Color("#4c6f52")
const BRASS := Color("#d8a540")
const STEEL := Color("#a8b0b4")
const STEEL_DARK := Color("#5b646b")
const WOOD := Color("#b07c48")
const WOOD_DARK := Color("#83562f")
const MUSTARD := Color("#e0ac45")
const DARK := Color("#3a2a33")
const TEAL := Color("#63e8d4")
const GLASS_OUT := Color("#e6d6c4")
const LYING := Vector3(90, 0, 0)


## The ring Hush sits in, on the wall behind it. It stays when the lamp is out.
static func hush_frame(parent: Node3D, at: Vector3) -> void:
	RoundKit.node(parent, "HushFrame", "quiet_hush_frame", func(kit: RoundKit) -> void:
		kit.can(0.68, 0.64, 0.08, WOOD_DARK, Vector3.ZERO, LYING, 32)
		kit.ring(0.57, 0.065, BRASS, Vector3(0, 0, 0.09), LYING, 32)
		for i: int in 8:
			var way: float = TAU * (i + 0.5) / 8.0
			kit.ball(Vector3.ONE * 0.05, CREAM, Vector3(cos(way) * 0.57, sin(way) * 0.57, 0.15), Vector3.ZERO, 6), at)


## The glass with no light in it.
static func hush_out(parent: Node3D, at: Vector3) -> void:
	RoundKit.node(parent, "HushOut", "quiet_hush_out", func(kit: RoundKit) -> void:
		kit.ball(Vector3(1.04, 1.04, 0.2), GLASS_OUT, Vector3(0, 0, 0.02), Vector3.ZERO, 24, RoundKit.GLASS)
		kit.ball(Vector3(0.3, 0.16, 0.03), CREAM, Vector3(-0.2, 0.26, 0.1), Vector3(0, 0, 32), 10, RoundKit.GLASS), at)


## Hush awake: layers of warm light, with two soft eyes and the start of a smile where they thin out.
static func hush(parent: Node3D, at: Vector3) -> MeshInstance3D:
	return RoundKit.node(parent, "Hush", "quiet_hush", func(kit: RoundKit) -> void:
		var layers: Array[Color] = [Color("#e8954a"), Color("#eda856"), Color("#f2bb68"), Color("#f4c97c")]
		for i: int in layers.size():
			var wide: float = 0.52 - i * 0.075
			kit.can(wide, wide - 0.015, 0.02, layers[i], Vector3(0, -0.012 * i, 0.03 + i * 0.012), LYING, 32, 0.0, RoundKit.GLOW)
		const INK := Color("#8a4a24")
		for side: float in [-1.0, 1.0]:
			kit.ball(Vector3(0.085, 0.13, 0.02), INK, Vector3(side * 0.15, 0.05, 0.09), Vector3.ZERO, 12, RoundKit.GLOW)
			kit.ball(Vector3(0.028, 0.036, 0.01), Color("#f4c97c"), Vector3(side * 0.15 + 0.015, 0.082, 0.101), Vector3.ZERO, 8, RoundKit.GLOW)
			kit.ball(Vector3(0.12, 0.07, 0.012), Color("#ea8f5c"), Vector3(side * 0.25, -0.06, 0.087), Vector3.ZERO, 12, RoundKit.GLOW)
		var smile: Array[Vector3] = []
		for i: int in 7:
			var way: float = deg_to_rad(215.0 + i * 110.0 / 6.0)
			smile.append(Vector3(cos(way) * 0.1, -0.02 + sin(way) * 0.09, 0.09))
		kit.tube(smile, 0.013, INK, 5, 1.0, RoundKit.GLOW), at)


## The slots its voice comes out of.
static func speaker(parent: Node3D, at: Vector3) -> void:
	RoundKit.node(parent, "Speaker", "quiet_speaker", func(kit: RoundKit) -> void:
		kit.box(Vector3(0.78, 0.05, 0.32), CREAM, Vector3.ZERO, LYING, 0.13, 0.02)
		for i: int in 5:
			kit.box(Vector3(0.05, 0.02, 0.2), WOOD_DARK, Vector3(-0.24 + i * 0.12, 0, 0.022), LYING, 0.024, 0.005), at)


## The meter: a round case with its dial toward the room, on a cupboard with round shoulders.
static func meter(parent: Node3D) -> void:
	RoundKit.node(parent, "Body", "quiet_meter", func(kit: RoundKit) -> void:
		kit.box(Vector3(0.62, 0.94, 0.68), WOOD, Vector3(0, 0.5, 0), Vector3.ZERO, 0.1)
		kit.box(Vector3(0.7, 0.08, 0.76), WOOD_DARK, Vector3(0, 0.04, 0), Vector3.ZERO, 0.1)
		kit.box(Vector3(0.8, 0.07, 0.78), CREAM, Vector3(0, 0.98, 0), Vector3.ZERO, 0.12)
		for side: float in [-0.26, 0.26]:  # The cradle.
			kit.box(Vector3(0.16, 0.2, 0.5), GREEN_DARK, Vector3(side, 1.08, 0), Vector3(0, 0, side * 120.0), 0.04)
		var middle := Vector3(0, 1.46, 0)
		kit.can(0.45, 0.47, 0.76, GREEN, middle + Vector3(0, 0, -0.36), LYING, 32, 0.07)
		for z: float in [-0.22, 0.2]:
			kit.ring(0.465, 0.022, CREAM, middle + Vector3(0, 0, z), LYING, 32)
		kit.ring(0.4, 0.045, BRASS, middle + Vector3(0, 0, 0.41), LYING, 32)
		kit.can(0.38, 0.38, 0.03, CREAM, middle + Vector3(0, 0, 0.4), LYING, 32, 0.0)
		for i: int in 19:  # Ticks right round, but for the bottom.
			var way: float = deg_to_rad(-45.0 + i * 15.0)
			var long: float = 0.07 if i % 3 == 0 else 0.04
			kit.box(Vector3(0.016, long, 0.006), DARK, middle + Vector3(cos(way), sin(way), 0) * (0.345 - long * 0.5) + Vector3(0, 0, 0.432), Vector3(0, 0, rad_to_deg(way) - 90.0), 0.0, 0.0)
		kit.can(0.05, 0.0, 0.1, Color("#c96a47"), middle + Vector3(-0.16, 0.17, 0.435), Vector3(0, 0, 43), 3, 0.0)
		for side: float in [-1.0, 1.0]:
			kit.can(0.07, 0.06, 0.07, STEEL, middle + Vector3(side * 0.44, 0, 0.05), Vector3(0, 0, side * -90.0), 12)
			kit.ball(Vector3.ONE * 0.07, TEAL, middle + Vector3(side * 0.52, 0, 0.05), Vector3.ZERO, 8)
		kit.can(0.08, 0.05, 0.1, GREEN_DARK, middle + Vector3(0, 0.44, 0), Vector3.ZERO, 12)
		kit.box(Vector3(0.54, 0.03, 0.22), CREAM, Vector3(0, 0.82, 0.365), LYING, 0.05, 0.01)
		# The source's small steel case, with its tongs beside it.
		kit.box(Vector3(0.42, 0.22, 0.34), STEEL, Vector3(-0.15, 0.13, 0.75), Vector3.ZERO, 0.06)
		kit.box(Vector3(0.46, 0.05, 0.38), MUSTARD, Vector3(-0.15, 0.25, 0.75), Vector3.ZERO, 0.07)
		kit.ring(0.06, 0.014, STEEL_DARK, Vector3(-0.15, 0.29, 0.75), LYING, 10)
		for side: float in [-1.0, 1.0]:
			kit.rod(Vector3(-0.44, 0.04, 0.75), Vector3(-1.0, 0.04, 0.75 + side * 0.07), 0.018, STEEL_DARK, 6)
		kit.ball(Vector3.ONE * 0.06, STEEL, Vector3(-0.44, 0.045, 0.75), Vector3.ZERO, 8))


## A brass bell for the top of the meter, about its middle.
static func bell(parent: Node3D, at: Vector3) -> MeshInstance3D:
	return RoundKit.node(parent, "Bell", "quiet_bell", func(kit: RoundKit) -> void:
		var line: Array[Vector2] = [Vector2(0, -0.06), Vector2(0.23, -0.06), Vector2(0.23, -0.02), Vector2(0.2, 0.02), Vector2(0.17, 0.12), Vector2(0.09, 0.19), Vector2(0, 0.2)]
		kit.lathe(line, [BRASS], Vector3.ZERO, Vector3.ZERO, 18, RoundKit.GLASS)
		kit.ball(Vector3.ONE * 0.08, WOOD_DARK, Vector3(0, 0.21, 0), Vector3.ZERO, 8), at)
