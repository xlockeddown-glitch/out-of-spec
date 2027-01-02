extends NearlySection

const Quest := RickLevelQuest


func _ready() -> void:
	super()
	_paper.custom_minimum_size.y = 198


func _row() -> Dictionary:
	return GameState.side_state[Quest.ID]


func _wide() -> float:
	return 242.0


func _picture() -> void:
	var row := _row()
	var adjustment: float = row.value if row.stage in ["screw", "tape", "done"] else 0.0
	var middle := _paper.size.x * 0.5
	_vial(middle, 0, Quest.reading(adjustment, false), bool(row.found & 1))
	_vial(middle, 72, Quest.reading(adjustment, true), bool(row.found & 2))
	if row.stage in ["screw", "tape", "done"]:
		var slope := Quest.offset(adjustment)
		var center := Vector2(middle, 175)
		var shelf := Vector2(82, -slope * 4.0)
		_bar(center - shelf, center + shelf, P.WOOD_DARK, 9)
		var mug := center
		if row.found & Quest.HINT and slope != 0:
			mug -= shelf * signf(slope) * 0.85
		_cup(mug - Vector2(0, 5), P.TEAL, 1.1)


func _vial(x: float, top: float, marks: float, measured: bool) -> void:
	var center := Vector2(x, top + 36)
	_write(Vector2(x, top + 19), Quest.line("first_read" if top == 0 else "reverse_read"), PaperTheme.INK, 17)
	_bar(center - Vector2(88, 0), center + Vector2(88, 0), P.WOOD_DARK, 24)
	_bar(center - Vector2(85, 0), center + Vector2(85, 0), P.TEAL.lightened(0.48), 18)
	if measured:
		var bubble := center + Vector2(marks * 13.0, 0)
		_bar(bubble - Vector2(4, 0), bubble + Vector2(4, 0), P.CREAM, 13)
		_write(Vector2(x, top + 66), Quest.caption(marks), PaperTheme.TEAL_INK, 18)
	for tick: int in range(-6, 7):
		var at := center + Vector2(tick * 13.0, 0)
		var depth: float = 10 if tick == 0 else 4
		_paper.draw_line(at - Vector2(0, 9), at + Vector2(0, depth - 9), P.TEAL_DARK, 2, true)
