class_name UpshawStoolMark
extends UpshawJob
## The needle stands one division ahead of the scale. Its virtual image is the
## same distance behind it. At the stool the line of sight slopes one for one.
const ID := "upshaw_stool_mark"
const POSITION := 20.0


func _init() -> void:
	id = ID
	person = "merritt"


func stages() -> Array[String]:
	return ["views", "strip", "lean", "aligned", "stool", "straight"]


static func mark() -> int:
	return int(tune().log_mark)


static func reading(eye: int) -> int:
	return mark() - eye


func numbers() -> Dictionary:
	return {"side": SP811.integer(reading(-1)), "mark": SP811.integer(mark())}


func problem(row: Dictionary, act: String, arg: Variant) -> String:
	match row.stage:
		"":
			if act == "step" and arg == "talk":
				return ""
		"views":
			if act == "read" and arg in [0, 1]:
				return ""
		"strip":
			if act == "step" and arg == "open":
				return ""
		"lean", "stool":
			if act == "answer" and arg in [POSITION - 1, POSITION, POSITION + 1]:
				return ""
		"aligned":
			if act == "answer" and arg in [float(mark() - 1), float(mark()), float(mark() + 1)]:
				return ""
	return SideCase.words("refused")


func read(_farm: Node, row: Dictionary, _thing: int) -> Dictionary:
	return advance(row, "strip" if row.found == 3 else "views")


func step(_farm: Node, row: Dictionary, _step: String) -> Dictionary:
	return advance(row, "views" if row.stage == "" else "lean")


func costs(value: float) -> bool:
	return value < POSITION - 1


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	if row.stage == "aligned":
		return answer(value == mark(), "stool")
	if value != POSITION:
		return {"right": true, "stage": row.stage, "line": line("apart")}
	return answer(true, "aligned" if row.stage == "lean" else "straight")


static func _position(ui: SideCardUI) -> void:
	ui._send(&"side_answer", POSITION + ui._drawn.value())


func card(row: Dictionary) -> Dictionary:
	var n := numbers()
	match row.stage:
		"":
			return page(row, [line("intro", n)], &"side_step", {"talk": line("start")})
		"views":
			var out := page(row, [line("views")])
			out.extra = {line("read"): func(ui: SideCardUI) -> void: ui._send(&"side_read", int(ui._drawn.value()) + 1)}
			return out
		"strip":
			return page(row, [line("pair", n)], &"side_step", {"open": line("strip")})
		"lean", "stool":
			var out := page(row, [line("lean" if row.stage == "lean" else "stool")])
			out.extra = {line("test" if row.stage == "lean" else "move"): _position}
			return out
		"aligned":
			var choices := {}
			for at: int in range(mark() - 1, mark() + 2):
				choices[float(at)] = SP811.integer(at)
			return page(row, [line("aligned")], &"side_answer", choices)
	return page(row, [line("done")])
