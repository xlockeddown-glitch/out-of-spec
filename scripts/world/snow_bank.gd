class_name SnowBank
extends Node3D

const CENTER := Vector2(28, -106)
const HALF := Vector2(4, 4)
const MOUTH := CENTER + Vector2(0, 1.2)
const FRONT := MOUTH + Vector2.DOWN * 1.6
## The kept ground. Tests move it away to see what the seeds put out without it.
static var _foot := Rect2(CENTER - HALF, HALF * 2)
static var _cells: Dictionary[Vector2i, bool] = {}


static func footprint() -> Rect2:
	return _foot


static func landmark_footprints() -> Dictionary[String, Rect2]:
	return {"SnowBank": footprint()}


static func covers(at: Vector2, radius: float) -> bool:
	return at.distance_to(at.clamp(_foot.position, _foot.end)) <= radius


static func cells() -> Dictionary[Vector2i, bool]:
	if _cells.is_empty():
		SurfaceScatter._mark_box(_cells, _foot.get_center(), _foot.size * 0.5 - Vector2.ONE * 0.001)
	return _cells


static func on_footprint(cell: Vector2i) -> bool:
	return cells().has(cell)
