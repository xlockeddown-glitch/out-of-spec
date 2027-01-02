extends NearlySection
## Two pencil marks on a straight tube and a wind-up bell.

const Q := preload("res://scripts/quest/deimos_egg_quest.gd")


func _row() -> Dictionary:
	return GameState.side_state[Q.ID]


func _can() -> Dictionary:
	return {}


func _picture() -> void:
	var row := _row()
	var d := Q.tune()
	var elapsed: float = d.watch_minutes if row.stage in ["whole", "timer"] else 0.0
	if row.stage == "shelf":
		elapsed = row.value if row.value != Q.WIND else d.home_minutes
	var level_mm := Q.height(elapsed)
	var drop: float = 54.0 * (1.0 - float(level_mm) / d.height_mm)
	_bar(Vector2(23, 134), Vector2(301, 134), P.WOOD_DARK, 8)
	for x: float in [39.0, 103.0]:
		_bar(Vector2(x, 13), Vector2(x, 128), P.TEAL_DARK, 6)
	for y: float in [12.0, 128.0]:
		_bar(Vector2(34, y), Vector2(108, y), P.WOOD, 10)
	_bar(Vector2(71, 36), Vector2(71, 105), P.STEEL.lightened(0.4), 44)
	_paper.draw_rect(Rect2(50, 17 + drop, 42, 54 - drop), P.GOLD)
	_paper.draw_rect(Rect2(50, 123 - drop, 42, drop), P.GOLD)
	_bar(Vector2(50, 71), Vector2(66, 71), P.TEAL_DARK, 4)
	_bar(Vector2(76, 71), Vector2(92, 71), P.TEAL_DARK, 4)
	if elapsed > 0 and level_mm > 0:
		_bar(Vector2(71, 70), Vector2(71, 122 - drop), P.GOLD, 2)
	if row.stage not in ["", "sand"]:
		_bar(Vector2(97, 17), Vector2(124, 17), P.INK, 2)
		_write(Vector2(158, 23), SP811.integer(d.height_mm) + " mm", P.INK)
		if elapsed > 0:
			_bar(Vector2(93, 17 + drop), Vector2(116, 17 + drop), P.CORAL, 2)
			_write(Vector2(153, maxf(47, 25 + drop)), SP811.integer(level_mm) + " mm", PaperTheme.RUST_INK)
	_egg_cup(Vector2(165, 130))
	var at := Vector2(253, 82)
	_bar(at + Vector2(0, -50), at, P.WOOD_DARK, 7)
	_bar(at + Vector2(-12, -52), at + Vector2(12, -52), P.GOLD, 10)
	_paper.draw_circle(at, 46, P.CORAL, true, -1, true)
	_paper.draw_circle(at, 38, P.CREAM, true, -1, true)
	for i: int in 12:
		var ray := Vector2.from_angle(TAU * i / 12)
		_bar(at + ray * 29, at + ray * 33, P.INK, 3)
	_bar(at, at + Vector2.UP.rotated(TAU * maxf(0, d.home_minutes - elapsed) / 60.0) * 26, P.INK, 4)
	_paper.draw_circle(at, 6, P.GOLD)


func _egg_cup(foot: Vector2) -> void:
	_bar(foot + Vector2(-12, -2), foot + Vector2(12, -2), P.TEAL, 6)
	_bar(foot, foot + Vector2(0, -12), P.TEAL, 7)
	_paper.draw_set_transform(foot + Vector2(0, -32), 0, Vector2(1, 1.3))
	_paper.draw_circle(Vector2.ZERO, 15, P.WOOD_DARK, true, -1, true)
	_paper.draw_circle(Vector2.ZERO, 13.5, P.SAND.lightened(0.25), true, -1, true)
	_paper.draw_set_transform(Vector2.ZERO)
	var cup := PackedVector2Array()
	for i: int in 17:
		cup.append(foot + Vector2(0, -27) + Vector2.from_angle(PI * i / 16) * Vector2(19, 17))
	_paper.draw_colored_polygon(cup, P.TEAL)
	_bar(cup[0], cup[16], P.TEAL_DARK, 4)
