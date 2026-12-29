class_name TankCareArt
extends RefCounted
## The scoop and bowls share a pale rolled lip.

const CREAM := Color("#fae7c6")
const SAGE := Color("#829867")
const PLUM := Color("#603f50")
const BRASS := Color("#ce945b")


## The cup hangs by its ear, just clear of the wooden rest.
static func scoop(k: RoundKit) -> void:
	k.lathe([Vector2(0, -0.042), Vector2(0.037, -0.042), Vector2(0.061, 0.044),
		Vector2(0.058, 0.064), Vector2(0.045, 0.06), Vector2(0.03, -0.021), Vector2(0, -0.021)],
		[PLUM, SAGE, CREAM, CREAM, SAGE.darkened(0.22), PLUM], Vector3.ZERO, Vector3.ZERO, 8, RoundKit.GLASS)
	k.tube([Vector3(0.047, 0.018, 0), Vector3(0.076, -0.018, 0), Vector3(0.075, -0.037, 0),
		Vector3(0.036, -0.026, 0)], 0.009, CREAM, 4)


## The tub, bran and egg carton come with the stand. Pin a folded lid to the far rim.
static func fittings(k: RoundKit) -> void:
	k.tube([Vector3(0.222, 0.791, 0.096), Vector3(0.21, 0.822, 0.084),
		Vector3(0.21, 0.82, 0.045), Vector3(0.21, 0.823, 0.034)], 0.0085, BRASS, 3)
	k.rod(Vector3(-0.19, 0.807, -0.155), Vector3(0.19, 0.807, -0.155), 0.016, PLUM, 4)
	var rows: Array[PackedVector3Array] = []
	for edge: Vector2 in [Vector2(0, 0.797), Vector2(1, 0.804), Vector2(1, 0.821), Vector2(0, 0.83)]:
		var row := PackedVector3Array()
		for corner: Vector2 in [Vector2(-0.21, -0.154), Vector2(0.21, -0.154), Vector2(0.21, -0.19),
				Vector2(0.17, -0.212), Vector2(-0.17, -0.218), Vector2(-0.21, -0.195)]:
			var p := Vector2(0, -0.183).lerp(corner, edge.x)
			row.append(Vector3(p.x, edge.y, p.y))
		rows.append(row)
	k.skin(rows, [PLUM, BRASS, Color("#a65c40")])
	for side: int in [-1, 1]:
		k.lathe([Vector2(0, -0.022), Vector2(0.013, 0), Vector2(0, 0.022)], [BRASS, CREAM],
			Vector3(-0.067 + side * 0.017, 0.68, 0.089), Vector3(87, side * 23, 0), 4)


## In the tanks' own units. The inside slope meets the pool at every level.
static func bowl(k: RoundKit, glaze: Color) -> void:
	var foot := glaze.darkened(0.28)
	var lip := glaze.lerp(CREAM, 0.65)
	k.lathe([Vector2.ZERO, Vector2(0.91, 0), Vector2(1, 0.035), Vector2(1.02, 0.12),
		Vector2(1.28, 0.49), Vector2(1.37, 0.56), Vector2(SpiderDish.DISH_R, 0.63),
		Vector2(1.37, 0.71), Vector2(1.29, SpiderDish.DISH_H), Vector2(1.2, 0.72),
		Vector2(1.15, 0.65), Vector2(0.92, 0.24), Vector2(0.8, 0.14), Vector2(0, 0.14)],
		[foot, foot, foot, glaze, glaze, lip, CREAM, CREAM, lip, lip, glaze, glaze, foot],
		Vector3.ZERO, Vector3.ZERO, 16, RoundKit.GLASS)


static func pool(k: RoundKit, water: Color) -> void:
	k.lathe([Vector2(0, -0.01), Vector2(1, -0.01), Vector2(1, 0.015), Vector2(0.93, 0.01), Vector2(0, 0.01)],
		[water, water, water.lightened(0.32), water], Vector3.ZERO, Vector3.ZERO, 16, RoundKit.GLASS)
