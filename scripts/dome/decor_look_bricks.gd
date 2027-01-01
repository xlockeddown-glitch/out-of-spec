class_name DecorLookBricks
extends RefCounted
## House pieces made of the brick town's bricks (slice 1019). The same rules as in DecorLookFurniture hold.

const Art := preload("res://scripts/world/hairbreadth_art.gd")
## Height of each piece in metres, for the ghost.
const HEIGHTS: Dictionary = {"decor_brick_lamp": 1.2, "decor_brick_planter": 0.8, "decor_brick_bench": 0.62, "decor_brick_tower": 1.15}


static func build(piece_id: String, root: Node3D) -> void:
	RoundKit.node(root, "Bricks", piece_id, func(kit: RoundKit) -> void:
		var art := Art.new()
		match piece_id:
			"decor_brick_lamp": _lamp(art)
			"decor_brick_planter": _planter(art)
			"decor_brick_bench": _bench(art)
			"decor_brick_tower": _tower(art)
		art.give_to(kit))


static func _lamp(art: Art) -> void:
	art.brick(Vector3.ZERO, Art.PLUM, 0.0, Vector3(0.44, 0.14, 0.44), false)
	for i: int in 3:
		art.brick(Vector3.UP * (0.135 + i * 0.17), Art.CREAM if i % 2 else Art.CORAL, i * 18.0, Vector3(0.24, 0.17, 0.22), false)
	art.ball(Vector3(0.36, 0.38, 0.36), Art.LIT, Vector3.UP * 0.8, Vector3.ZERO, 14, Art.GLOW)
	art.brick(Vector3.UP * 0.95, Art.PLUM, 0.0, Vector3(0.4, 0.13, 0.36), true)
	art.ball(Vector3.ONE * 0.1, Art.MUSTARD, Vector3.UP * 1.14)


static func _planter(art: Art) -> void:
	art.box(Vector3(1.14, 0.3, 0.36), Art.MORTAR.darkened(0.25), Vector3.UP * 0.16)
	for row: int in 2:
		var tint: Color = Art.BLUE if row == 0 else Art.CREAM
		for n: int in 3:
			for side: float in [-0.23, 0.23]:
				art.brick(Vector3((n - 1) * 0.42, row * 0.19, side), Art.shade(tint, n, row), 0.0, Vector3(0.42, 0.19, 0.16), row == 1)
		for side: float in [-0.57, 0.57]:
			art.brick(Vector3(side, row * 0.19, 0), Art.shade(tint, 5, row), 90.0, Vector3(0.32, 0.19, 0.14), row == 1)
	for n: int in 5:
		var at := Vector3((n - 2) * 0.24, 0.46 + 0.05 * (n % 2), 0.03 * (1 - n % 3))
		art.lump(at, Vector3(0.28, 0.24, 0.27), Art.shade(Art.LEAF, n, 4))
		art.lump(at + Vector3(0.02, 0.18, 0.05), Vector3.ONE * 0.13, [Art.CORAL, Art.MUSTARD, Art.CREAM][n % 3])


static func _bench(art: Art) -> void:
	for x: float in [-0.45, 0.45]:
		art.brick(Vector3(x, 0, 0), Art.PLUM, 90.0, Vector3(0.42, 0.24, 0.22), false)
	for n: int in 3:
		art.brick(Vector3((n - 1) * 0.43, 0.235, 0.03), Art.shade(Art.SAGE, n, 1), 0.0, Vector3(0.43, 0.13, 0.5), false)
		art.brick(Vector3((n - 1) * 0.43, 0.36, -0.18), Art.shade(Art.CREAM if n == 1 else Art.SAGE, n, 2), 0.0, Vector3(0.43, 0.22, 0.14), true)


static func _tower(art: Art) -> void:
	const WIDE: float = 0.2
	const ROW: float = 0.115
	art.can(0.31, 0.3, 0.05, Art.SAGE)
	art.can(WIDE, WIDE, ROW * 6.0, Art.MORTAR, Vector3.UP * 0.05)
	for row: int in 6:
		for n: int in 8:
			var way: float = 45.0 * (n + 0.5 * (row % 2))
			var out := Vector3(sin(deg_to_rad(way)), 0, cos(deg_to_rad(way))) * WIDE
			art.brick(out + Vector3.UP * (0.05 + row * ROW), Art.shade(Art.CORAL if row in [2, 5] else Art.CREAM, n, row), way, Vector3(0.17, ROW, 0.1), false, Vector3.ZERO, true)
	for step: int in 3:
		var wide: float = 0.31 - step * 0.09
		art.can(wide, wide - 0.05, 0.1, Art.shade(Art.CORAL, step, 1), Vector3.UP * (0.74 + step * 0.095))
	art.ball(Vector3.ONE * 0.1, Art.MUSTARD, Vector3.UP * 1.06)
	art.box(Vector3(0.15, 0.24, 0.05), Art.BLUE, Vector3(0, 0.17, WIDE + 0.05), Vector3.ZERO, 0.03)
	art.ball(Vector3.ONE * 0.03, Art.MUSTARD, Vector3(0.045, 0.17, WIDE + 0.08))
	art.box(Vector3(0.13, 0.13, 0.04), Art.BLUE, Vector3(0, 0.48, WIDE + 0.045), Vector3.ZERO, 0.03)
	art.box(Vector3(0.09, 0.09, 0.03), Art.LIT, Vector3(0, 0.48, WIDE + 0.065), Vector3.ZERO, 0.02, -1.0, Art.GLOW)
