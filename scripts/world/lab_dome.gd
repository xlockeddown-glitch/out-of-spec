class_name LabDome
extends RefCounted
## Where the lab dome stands on the farm and how big it is (slice 1239). scenes/main_farm.tscn draws it:
## tests/test_lab_dome.gd checks that the two agree.

## How much bigger it is than the one the farm opened with.
const SCALE: float = 1.3
## The middle of its door, where players go in and come out.
const DOOR := Vector2(25.1, 14.0)
## The middle of the round part. The door looks southeast from it.
const CENTER := Vector2(19.77, 8.67)
## How far its solid part reaches. The glass is drawn a hand inside it.
const R: float = 6.35
const TOP_M: float = 9.9
## The porch in front of the round part: its middle, half size and turn on the ground.
const PORCH_AT := Vector2(24.365, 13.081)
const PORCH_HALF := Vector2(2.21, 1.17)
const PORCH_TURN: float = -PI * 0.25
## A cell this close to a wall can't be built on or dug.
const CLEAR_M: float = 0.3
const KEEP: String = "The dome stands here. Pick a spot a little farther away."
const KEEP_TREE: String = "Keep the jar tree clear."
const CLEARED: String = "COLONY WORKS: The lab dome is bigger now. What you had built where its new wall stands is back in your stock, paid in full, and the holes there are filled in."
const MOVED: String = "COLONY WORKS: The lab dome is bigger now, so we moved what was parked beside it out of the way."

static var _cells: Dictionary[Vector2i, bool] = {}


static func porch(grow: float = 0.0) -> PackedVector2Array:
	var u: Vector2 = Vector2.from_angle(PORCH_TURN) * (PORCH_HALF.x + grow)
	var v: Vector2 = Vector2.from_angle(PORCH_TURN + PI * 0.5) * (PORCH_HALF.y + grow)
	return PackedVector2Array([PORCH_AT - u - v, PORCH_AT + u - v, PORCH_AT + u + v, PORCH_AT - u + v])


static func circle(grow: float = 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in 32:
		out.append(CENTER + Vector2.from_angle(i * TAU / 32.0) * (R + grow))
	return out


## Every cell its walls stand on or nearly touch.
static func cells() -> Dictionary[Vector2i, bool]:
	if _cells.is_empty():
		var low: Vector2i = Terrain.cell_at(CENTER - Vector2.ONE * 8.0)
		var high: Vector2i = Terrain.cell_at(CENTER + Vector2.ONE * 9.0)
		var wall: PackedVector2Array = porch(CLEAR_M)
		for x: int in range(low.x, high.x + 1):
			for z: int in range(low.y, high.y + 1):
				var square := Rect2(Vector2(x, z) * Terrain.CELL_M, Vector2.ONE * Terrain.CELL_M)
				var near: Vector2 = CENTER.clamp(square.position, square.end)
				var box := PackedVector2Array([square.position, Vector2(square.end.x, square.position.y), square.end, Vector2(square.position.x, square.end.y)])
				if near.distance_to(CENTER) < R + CLEAR_M or not Geometry2D.intersect_polygons(box, wall).is_empty():
					_cells[Vector2i(x, z)] = true
	return _cells


static func on_footprint(cell: Vector2i) -> bool:
	return cells().has(cell)
