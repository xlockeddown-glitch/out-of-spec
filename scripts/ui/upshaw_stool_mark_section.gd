extends NearlySection
## The eye belongs to this player, the two written readings belong to everyone.
var job := UpshawStoolMark.new()


func _row() -> Dictionary:
	return GameState.side_state[job.id]


func _range() -> Dictionary:
	if _row().stage in ["views", "lean", "stool"]:
		return {"low": -1.0, "high": 0.0 if _row().stage == "views" else 1.0, "step": 1.0, "start": -1.0}
	return {}


func _can() -> Dictionary:
	return _range()


func _add_keys() -> void:
	_key("", move.bind(-1))
	_key("", move.bind(1))


## What was said about the last place to sit may not be true from the next one.
func set_level(to: float) -> void:
	var was := level
	super.set_level(to)
	if level != was:
		page._shell.note.text = ""


func _caption() -> String:
	var views: bool = _row().stage == "views"
	_buttons[0].text = job.line("sit" if views else "left")
	_buttons[1].text = job.line("stand" if views else "right")
	return ""


func _picture() -> void:
	var row := _row()
	var eye := -1 if row.stage == "" else int(level)
	var center := Vector2(_paper.size.x / 2, 76)
	_bar(Vector2(center.x - 114, 60), Vector2(center.x + 114, 60), P.WOOD_DARK, 76)
	_bar(Vector2(center.x - 114, 60), Vector2(center.x + 114, 60), P.CREAM, 68)
	for i: int in range(-3, 4):
		var x := center.x + i * 40
		_write(Vector2(x, 47), SP811.integer(UpshawStoolMark.mark() + i), PaperTheme.INK, 17)
		_bar(Vector2(x, 54), Vector2(x, 64), PaperTheme.INK, 3)
	if row.stage in ["lean", "aligned", "stool", "straight"]:
		_bar(Vector2(center.x - 116, 78), Vector2(center.x + 116, 78), PaperTheme.BLUE, 21)
		_needle(center.x + eye * 40, P.TEAL_DARK)
	_needle(center.x - eye * 40, PaperTheme.RUST_INK)
	if row.stage == "views":
		for i: int in 2:
			var label := job.line("seated" if i == 0 else "front")
			if row.found & (1 << i):
				label += "  " + SP811.integer(UpshawStoolMark.reading(i - 1))
			_write(Vector2(center.x - 80 + 160 * i, 132), label, PaperTheme.TEAL_INK if eye == i - 1 else PaperTheme.INK, 18)
	else:
		var seat := Vector2(center.x + (eye if row.stage in ["stool", "straight"] else -1) * 65, 114)
		for leg: int in [-1, 1]:
			_bar(seat + Vector2(leg * 14, 0), seat + Vector2(leg * 20, 24), P.WOOD_DARK, 6)
		_bar(seat - Vector2(23, 0), seat + Vector2(23, 0), P.CORAL, 13)


func _needle(x: float, ink: Color) -> void:
	_bar(Vector2(x, 57), Vector2(x, 88), ink, 6)
	_paper.draw_circle(Vector2(x, 86), 7, ink)
