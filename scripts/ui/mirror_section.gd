extends NearlySection
## Mabs's mirror from above (slice 1265): the light comes in from the window on the left, and a scale shows how
## far the patch of sun has moved. With the shutter shut, only the mirror is seen to turn.

const AT := Vector2(165, 118)
const FAR: float = 84.0
## Where on the half circle the window and the pudding are, degrees from the right.
const WINDOW: float = 172.0
const START: float = 152.0
const LAST: int = 120


func _row() -> Dictionary:
	return SunshineQuest.row_of(GameState, SunshineQuest.ID)


func _range() -> Dictionary:
	match str(_row().stage):
		"ten":
			return {"low": 0.0, "high": 30.0, "step": 5.0, "start": 0.0}
		"turn":
			return {"low": 0.0, "high": float(SunshineQuest.tune("mirror/most")), "step": 1.0, "start": 0.0}
	return {}


func _caption() -> String:
	return SunshineQuest.line("mirror_at", {"n": SunshineQuest.n(level)})


func _way(degrees: float) -> Vector2:
	var angle: float = deg_to_rad(degrees)
	return Vector2(cos(angle), -sin(angle))


func _spot(light: float, far: float = FAR) -> Vector2:
	return AT + _way(START - light) * far


func _picture() -> void:
	var stage: String = _row().stage
	var turn: float = level if stage in ["ten", "turn"] else SunshineQuest.turned(_row())
	var open: bool = stage != "turn"
	_paper.draw_arc(AT, FAR, -deg_to_rad(START), -deg_to_rad(START - LAST), 40, P.WOOD, 3, true)
	for mark: int in range(0, LAST + 1, 10):
		var big: bool = mark % 20 == 0
		_paper.draw_line(_spot(mark), _spot(mark, FAR + (9 if big else 5)), P.WOOD_DARK, 2, true)
		if big and stage == "ten" and mark <= 80:
			_write(_spot(mark, FAR + 19) + Vector2(0, 6), str(mark), PaperTheme.INK, 16)
	# The window is a round pane with the sun behind it.
	var window: Vector2 = AT + _way(WINDOW) * (FAR + 34)
	_paper.draw_circle(window, 15, P.WOOD_DARK, true, -1, true)
	_paper.draw_circle(window, 11, P.GOLD if open else P.WOOD, true, -1, true)
	if open:
		_bar(window, AT, Color(P.GOLD, 0.7), 7)
		_bar(AT, _spot(SunshineQuest.light(turn)), Color(P.GOLD, 0.7), 7)
		_paper.draw_circle(_spot(SunshineQuest.light(turn)), 9, P.GOLD, true, -1, true)
	else:
		_write(window + Vector2(10, 36), SunshineQuest.line("shut"), PaperTheme.RUST_INK, 15)
		if _row().found & SunshineQuest.HINT:
			_paper.draw_arc(_spot(SunshineQuest.light(_row().value)), 8, 0, TAU, 20, P.CORAL, 3, true)
	if stage != "ten":
		_named(0, "pudding", P.CORAL)
		_named(SunshineQuest.far(), "table", P.TEAL_DARK)
		_named(float(SunshineQuest.tune("mirror/cabbages")) + 15, "cabbages", NearlyArt.MOSS.darkened(0.3))
	# The glass stands halfway between the light that comes in and the light that goes out.
	var normal: Vector2 = _way((WINDOW + START) / 2 - turn)
	var along := Vector2(-normal.y, normal.x)
	_bar(AT - along * 26 - normal * 4, AT + along * 26 - normal * 4, P.WOOD_DARK, 8)
	_bar(AT - along * 24, AT + along * 24, NearlyArt.SKY, 5)


func _named(light: float, key: String, color: Color) -> void:
	_paper.draw_circle(_spot(light), 6, color, true, -1, true)
	_write(_spot(light, FAR + 16) + Vector2(signf(light - SunshineQuest.far()) * 22, 4), SunshineQuest.line(key), color.darkened(0.2), 15)
