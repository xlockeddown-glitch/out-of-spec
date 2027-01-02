extends NearlySection
## Same scale for the hoop and every tape reading, including a failed fit.

const Q := preload("res://scripts/quest/polar_balloon_quest.gd")


func _row() -> Dictionary:
	return GameState.side_state[Q.ID]


func _can() -> Dictionary:
	return {}


func _picture() -> void:
	var row := _row()
	var d := Q.tune()
	var porch: bool = row.stage in ["wait", "cold", "photo"] or (row.stage == "size" and row.found & Q.HINT)
	var at := Vector2(165, 72)
	var cm: float = d.trial_cm
	if row.stage in ["", "pump"]:
		cm = 0
	elif row.stage == "cold":
		cm = Q.cooled(cm)
	elif row.stage == "photo" or (row.stage == "size" and row.found & Q.HINT):
		cm = 0 if row.value > d.door_cm else Q.cooled(row.value)
	var scale_px: float = 51.0 / d.hoop_cm
	var hoop := at if porch else Vector2(257, 72)
	if not porch:
		at.x = 85
	_rooms(0.0 if porch else 180.0)
	_paper.draw_arc(hoop, 54, 0, TAU, 64, P.TEAL_DARK, 6, true)
	if cm == 0:
		_limp(at)
		return
	_bar(at, at + Vector2(0, 65), P.WOOD_DARK, 2)
	var radius: float = cm * scale_px
	_paper.draw_circle(at, radius, P.CORAL, true, -1, true)
	_paper.draw_arc(at, radius * 0.78, 3.7, 4.35, 16, P.CREAM, 5, true)
	_bar(at + Vector2(-4, radius + 3), at + Vector2(4, radius + 3), P.CORAL, 5)
	if row.stage in ["carry", "cold", "size", "photo"]:
		_bar(at - Vector2(radius, 0), at + Vector2(radius, 0), P.CREAM, 22)
		_write(at + Vector2(0, 6), SP811.integer(roundi(cm)) + " cm", P.INK, 16)


## The warm room up to `wall`, then the cold porch with frost in its window panes.
func _rooms(wall: float) -> void:
	_paper.draw_rect(Rect2(wall + 4, 4, 322 - wall, 142), P.STEEL.lightened(0.62))
	for at: Vector2 in [Vector2(14, 20), Vector2(128, 30), Vector2(20, 92), Vector2(134, 104), Vector2(70, 12)]:
		for x: float in [wall, wall + 180]:
			if x + at.x < 318:
				_paper.draw_circle(Vector2(x, 0) + at, 3.5, Color.WHITE, true, -1, true)
	_paper.draw_rect(Rect2(4, 137, 322, 9), P.WOOD_LIT)
	if wall > 0:
		_bar(Vector2(wall, 8), Vector2(wall, 142), P.WOOD_DARK, 7)


## An empty balloon, flopped over its own neck.
func _limp(at: Vector2) -> void:
	var line := PackedVector2Array()
	for i: int in 25:
		var turn := TAU * i / 24
		var thick := 15.0 + 9.0 * sin(turn * 0.5)
		line.append(at + Vector2(0, 48) + Vector2(cos(turn) * 34, sin(turn) * thick * (0.55 if sin(turn) > 0 else 0.9)))
	line.resize(24)
	_paper.draw_colored_polygon(line, P.CORAL)
	_paper.draw_arc(at + Vector2(-8, 46), 14, 3.5, 4.6, 10, P.CREAM, 4, true)
	_bar(at + Vector2(33, 50), at + Vector2(41, 54), P.CORAL, 7)
