extends NearlySection

const Quest := DesmondTokensQuest


func _row() -> Dictionary:
	return GameState.side_state[Quest.ID]


func _wide() -> float:
	return 242.0


func _picture() -> void:
	var row := _row()
	var tilt := Quest.shown_tilt(row)
	var center := Vector2(_paper.size.x * 0.5, 64)
	var left := center + Vector2(-65, -tilt * 12)
	var right := center + Vector2(65, tilt * 12)
	_bar(center + Vector2(0, -25), center + Vector2(0, 40), P.WOOD_DARK, 8)
	_bar(center + Vector2(-31, 40), center + Vector2(31, 40), P.WOOD, 10)
	_bar(left, right, P.WOOD_DARK, 6)
	_paper.draw_circle(center, 7, P.GOLD, true, -1, true)
	_pan(left, 1, Quest.layout(row))
	_pan(right, 2, Quest.layout(row))
	if Quest.result_of(row, false) >= -1:
		_history(center.x, 124, row, false)
	if Quest.result_of(row, true) >= -1:
		_history(center.x, 143, row, true)


func _pan(hook: Vector2, side: int, positions: int) -> void:
	var bowl := hook + Vector2(0, 30)
	_paper.draw_line(hook, bowl - Vector2(30, 0), P.WOOD, 2, true)
	_paper.draw_line(hook, bowl + Vector2(30, 0), P.WOOD, 2, true)
	_bar(bowl - Vector2(30, 0), bowl + Vector2(30, 0), P.WOOD_DARK, 5)
	var chips: int = 0
	for token: int in range(1, Quest.TOKENS + 1):
		if Quest.pan(positions, token) != side:
			continue
		var at := bowl + Vector2((chips % 5 - 2) * 15, -7.0 - floorf(chips / 5.0) * 16.0)
		_paper.draw_circle(at, 8, P.GOLD, true, -1, true)
		var font: Font = get_theme_default_font()
		_paper.draw_string(font, at - Vector2(8, -4), SP811.integer(token), HORIZONTAL_ALIGNMENT_CENTER, 16, PhoneZoom.drawn(_paper, 13), PaperTheme.INK)
		chips += 1


func _history(x: float, y: float, row: Dictionary, second: bool) -> void:
	var text := Quest.report(Quest.result_of(row, second))
	_write(Vector2(x, y), Quest.line("second_read" if second else "first_read", {"reading": text}), PaperTheme.INK, 17)
