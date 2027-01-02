extends NearlySection
## Osric's trail (slice 1265): a tape is pulled from the first spot of flour to any of the others, and a magnifier
## shows its end. Later the wheel, the three wheels of the village, the little door, and Tuppence.

const TRAIL_Y: float = 30.0
const LENS := Vector2(0, 92)
## Pixels for one cm under the magnifier.
const BIG: float = 2.2


func _row() -> Dictionary:
	return NightVisitorQuest.row_of(GameState, NightVisitorQuest.ID)


func _range() -> Dictionary:
	return {"low": 0.0, "high": float(NightVisitorQuest.gaps()), "step": 1.0, "start": 0.0} if _row().stage == "tape" else {}


func _caption() -> String:
	return NightVisitorQuest.line("spot", {"n": SP811.integer(int(level) + 1)})


func _wide() -> float:
	return NARROW if _row().stage in ["tape", "width"] else ROOM.x


func _picture() -> void:
	match str(_row().stage):
		"", "tape":
			_draw_trail()
		"width":
			_draw_wheel()
		"find":
			_draw_wheels()
		"door":
			_draw_door()
		_:
			_draw_tuppence(Vector2(_paper.size.x / 2, 134))


func _draw_trail() -> void:
	var step: float = (_paper.size.x - 40) / NightVisitorQuest.gaps()
	for nth: int in NightVisitorQuest.gaps() + 1:
		var at := Vector2(20 + nth * step, TRAIL_Y)
		_paper.draw_circle(at, 8, P.WOOD, true, -1, true)
		_paper.draw_circle(at, 6.5, Color.WHITE, true, -1, true)
		_paper.draw_circle(at, 2, P.CORAL, true, -1, true)
	if _range().is_empty():
		return
	var end := Vector2(20 + level * step, TRAIL_Y + 15)
	_bar(Vector2(20, TRAIL_Y + 15), end, P.GOLD, 7)
	# The magnifier: the spot and the lines of the tape around it.
	var lens := Vector2(clampf(end.x, 70, _paper.size.x - 70), LENS.y)
	_bar(end, lens, P.WOOD_DARK, 2)
	var box := StyleBoxFlat.new()
	box.bg_color = P.CREAM
	box.set_corner_radius_all(12)
	box.border_color = P.WOOD_DARK
	box.set_border_width_all(3)
	_paper.draw_style_box(box, Rect2(lens - Vector2(64, 34), Vector2(128, 84)))
	var at_cm: float = level * NightVisitorQuest.turn()
	_paper.draw_circle(lens + Vector2(0, -16), 9, P.WOOD, true, -1, true)
	_paper.draw_circle(lens + Vector2(0, -16), 7.5, Color.WHITE, true, -1, true)
	_paper.draw_rect(Rect2(lens + Vector2(-60, 2), Vector2(120, 42)), P.GOLD)
	_paper.draw_line(lens + Vector2(0, -6), lens + Vector2(0, 10), P.CORAL.darkened(0.2), 3, true)
	var line: int = NightVisitorQuest.tune("trail/line")
	for mark: int in range(int(at_cm / line) * line - 3 * line, int(at_cm) + 4 * line, line):
		var x: float = (mark - at_cm) * BIG
		if mark < 0 or absf(x) > 56:
			continue
		_paper.draw_line(lens + Vector2(x, 3), lens + Vector2(x, 18), P.INK, 2.5, true)
		var words := str(mark)
		var font: Font = get_theme_default_font()
		var wide: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		if absf(x) + wide / 2 < 60:
			_paper.draw_string(font, lens + Vector2(x - wide / 2, 35), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, P.INK)


func _draw_wheel() -> void:
	var at := Vector2(_paper.size.x / 2, 64)
	_wheel(at, 42, P.WOOD_DARK)
	_paper.draw_arc(at, 46, 0, TAU, 50, P.GOLD, 6, true)
	_bar(at + Vector2(-42, 0), at + Vector2(42, 0), P.CORAL, 4)
	_write(at + Vector2(0, -8), "?", P.CORAL.darkened(0.2), 20)
	_bar(Vector2(20, 126), Vector2(_paper.size.x - 20, 126), P.GOLD, 7)
	_write(Vector2(_paper.size.x / 2, 145), SP811.integer(int(NightVisitorQuest.turn())) + " cm", PaperTheme.INK, 15)


func _draw_wheels() -> void:
	for nth: int in NightVisitorQuest.SPOTS.size():
		var seen: bool = _row().found & (1 << nth)
		var radius: float = NightVisitorQuest.wheel(nth) * 1.1
		var at := Vector2(66 + nth * 99, 114 - radius)
		_wheel(at, radius, P.TEAL_DARK if seen else P.WOOD)
		_write(Vector2(at.x, 138), SP811.integer(int(NightVisitorQuest.wheel(nth))) + " cm" if seen else "?", PaperTheme.INK, 17)


func _draw_door() -> void:
	var at := Vector2(165, 78)
	_paper.draw_line(Vector2(20, 128), Vector2(310, 128), P.WOOD_DARK, 3, true)
	_paper.draw_circle(at, 52, P.WOOD_DARK, true, -1, true)
	_paper.draw_circle(at, 44, P.TEAL, true, -1, true)
	_paper.draw_circle(at + Vector2(0, -12), 13, P.GOLD, true, -1, true)
	_paper.draw_circle(at + Vector2(28, 8), 5, P.WOOD_DARK, true, -1, true)
	_wheel(Vector2(246, 104), 24, P.CORAL)


func _draw_tuppence(at: Vector2) -> void:
	_bar(at + Vector2(38, -54), at + Vector2(74, -92), P.WOOD_DARK, 5)
	for nth: int in 5:
		_paper.draw_circle(at + Vector2(78, -100) + Vector2.from_angle(nth * TAU / 5) * 10, 11, P.CORAL.lightened(0.2), true, -1, true)
	_paper.draw_circle(at + Vector2(0, -52), 40, P.TEAL, true, -1, true)
	_paper.draw_circle(at + Vector2(0, -98), 24, P.CREAM, true, -1, true)
	_paper.draw_arc(at + Vector2(0, -98), 24, 0, TAU, 40, P.WOOD, 3, true)
	for side: float in [-9.0, 9.0]:
		_paper.draw_circle(at + Vector2(side, -100), 5.5, P.INK, true, -1, true)
		_paper.draw_circle(at + Vector2(side + 1.5, -102), 1.8, Color.WHITE, true, -1, true)
	_paper.draw_arc(at + Vector2(0, -95), 7, 0.5, PI - 0.5, 10, P.INK, 2.5, true)
	_paper.draw_circle(at + Vector2(0, -50), 15, P.GOLD, true, -1, true)
	_write(at + Vector2(0, -44), "2", P.WOOD_DARK, 18)
	_wheel(at + Vector2(0, -15), 16, P.WOOD_DARK)
