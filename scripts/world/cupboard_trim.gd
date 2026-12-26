extends RefCounted
## Small fittings inside the existing silhouettes. Sizes in meters [PLACEHOLDER].

const P := preload("res://scripts/world/airing_cupboard_props.gd")


static func finish(k: RoundKit, area: WalkArea) -> void:
	k.frame = RoundKit.pose(area.cell_to_world(AiringCupboard.CELLS.sunbeam_bench) + Vector3(0, 0, -0.98))
	# The worn lip rolls down over the two supports.
	k.box(Vector3(2.57, 0.21, 1.08), P.CORD, Vector3(0, 0.4, 0), Vector3.ZERO, 0.31, 0.103)
	k.tube([Vector3(-1.24, 0.44, 0.24), Vector3(-1.18, 0.45, 0.4), Vector3(-0.94, 0.45, 0.5),
			Vector3(0, 0.43, 0.5), Vector3(0.97, 0.45, 0.5), Vector3(1.18, 0.45, 0.4),
			Vector3(1.23, 0.44, 0.23)], 0.073, P.PALE, 8)
	for side: int in [-1, 1]:
		k.ball(Vector3(0.14, 0.14, 0.09), P.SAND, Vector3(side * 0.94, 0.426, 0.526), Vector3.ZERO, 8)
	k.frame = RoundKit.pose(area.cell_to_world(AiringCupboard.CELLS.pea_wall) + Vector3(0, 0, -0.78))
	for side: int in [-1, 1]:
		k.tube([Vector3(-1.56, 0.478, 0), Vector3(-1.5, 0.5, side * 0.15), Vector3(-1.31, 0.53, side * 0.245),
				Vector3(1.31, 0.53, side * 0.245), Vector3(1.5, 0.5, side * 0.15), Vector3(1.56, 0.478, 0)],
				0.074, P.SAND, 8)
		k.box(Vector3(0.18, 0.43, 0.61), P.SAND, Vector3(side * 1.22, 0.299, 0), Vector3.ZERO, 0.074)
		k.ball(Vector3(0.108, 0.108, 0.064), P.CORD, Vector3(side * 1.22, 0.37, 0.296), Vector3.ZERO, 8)
	k.frame = Transform3D.IDENTITY
	for i: int in 3:
		_knot(k, Vector3(-15.82, 2.87, -5.8 + i * 1.25))
		_knot(k, Vector3(-3.61 + i * 1.08, 2.73, -8.83))
	for i: int in 5:
		var at: Vector3 = area.cell_to_world(AiringCupboard.CELLS.breathing_gap) + Vector3((i - 2) * 0.92, 1.24, -0.855)
		k.can(0.102, 0.088, 0.058, P.RUST, at, Vector3(90, 0, 0), 8)
		k.ring(0.063, 0.018, P.CORD, at + Vector3.BACK * 0.056, Vector3(90, 0, 0), 8)


static func _knot(k: RoundKit, at: Vector3) -> void:
	k.ring(0.095, 0.037, P.PALE, at, Vector3(0, 0, 12), 9)
	k.ring(0.095, 0.033, P.CORD, at + Vector3.DOWN * 0.069, Vector3(0, 0, -10), 9)
	k.tube([at + Vector3(0, 0, 0.103), at + Vector3(0.088, -0.05, 0.102),
			at + Vector3(0.122, -0.17, 0.102), at + Vector3(0.092, -0.27, 0.085)], 0.036, P.PALE)


static func plate(k: RoundKit) -> void:
	for side: int in [-1, 1]:
		k.rod(Vector3(-0.61, 0.15 * side, 0.036), Vector3(0.61, 0.15 * side, 0.036), 0.023, P.SAND, 6)
		k.ball(Vector3(0.078, 0.078, 0.042), P.CORD, Vector3(side * 0.66, 0, 0.055), Vector3.ZERO, 8)
