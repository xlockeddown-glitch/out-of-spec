extends NearlySection

const Quest := BertramBeansQuest
const NAMES: Array[String] = ["small_read", "large_read", "full_read", "empty_read"]


func _row() -> Dictionary:
	return GameState.side_state[Quest.ID]


func _wide() -> float:
	return 242.0


func _picture() -> void:
	var row := _row()
	var first := _paper.size.x * 0.25
	var numbers := Quest.figures()
	# The four windows keep yesterday's readings visible while the next sample is weighed.
	for i: int in NAMES.size():
		var at := Vector2(first if i % 2 == 0 else first * 3.0, 12 if i < 2 else 81)
		_write(at + Vector2(0, 14), Quest.line(NAMES[i], numbers), PaperTheme.INK, 17)
		_bar(at + Vector2(-43, 36), at + Vector2(43, 36), P.TEAL_DARK, 27)
		if row.found & (1 << i):
			_write(at + Vector2(0, 43), Quest.reading(i), P.CREAM, 21)
		else:
			_bar(at + Vector2(-6, 36), at + Vector2(6, 36), P.CREAM, 2)
