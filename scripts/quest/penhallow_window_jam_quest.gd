class_name PenhallowWindowJam
extends UpshawJob
## Three bits for the original drops and the next three for the same jars after warming.
const ID := "penhallow_window_jam"
const JARS: Array[String] = ["window", "shelf", "stove"]


func _init() -> void:
	id = ID


func stages() -> Array[String]:
	return ["cold", "bath", "warm", "recipe", "pouring"]


static func duration(jar: int, warm: bool) -> float:
	var jam: Dictionary = tune().jam
	return jam.warm[jar] if warm else jam.cold[jar]


static func minutes_left(row: Dictionary) -> int:
	return maxi(0, ceili((row.wait_until - GameClock.elapsed_days) * GameClock.HOURS_PER_DAY * 60.0 - 0.00001))


func problem(row: Dictionary, act: String, arg: Variant) -> String:
	match row.stage:
		"":
			if act == "step" and arg == "talk":
				return ""
		"cold", "warm":
			var first := 0 if row.stage == "cold" else 3
			if act == "read" and arg >= first and arg < first + 3:
				if first == 3 and minutes_left(row) > 0:
					return left(row)
				return ""
		"bath":
			if act == "step" and arg == "open":
				return ""
		"recipe":
			if act == "answer" and arg in [0.0, 1.0]:
				return ""
	return SideCase.words("refused")


func step(_farm: Node, row: Dictionary, _step: String) -> Dictionary:
	if row.stage == "":
		return advance(row, "cold")
	row.wait_until = GameClock.elapsed_days + tune().jam.hours / GameClock.HOURS_PER_DAY
	return advance(row, "warm")


func read(_farm: Node, row: Dictionary, _thing: int) -> Dictionary:
	if row.stage == "cold":
		return advance(row, "bath" if row.found == 7 else "cold")
	return advance(row, "recipe" if row.found == 63 else "warm")


func judge(_farm: Node, _row: Dictionary, value: float) -> Dictionary:
	return answer(duration(int(value), true) < duration(1 - int(value), true), "pouring")


func left(row: Dictionary) -> String:
	return line("left", {"n": SP811.integer(minutes_left(row))})


func card(row: Dictionary) -> Dictionary:
	match row.stage:
		"":
			return page(row, [line("intro"), line("jars")], &"side_step", {"talk": line("start")})
		"cold", "warm":
			var warm: bool = row.stage == "warm"
			if warm and minutes_left(row) > 0:
				var wait := page(row, [line("waiting", {"hours": SP811.integer(tune().jam.hours)})])
				wait.notice = left(row)
				return wait
			var out := page(row, [line("again" if warm else "time"), line("share")])
			out.extra = {}
			for i: int in 3:
				var jar := i + (3 if warm else 0)
				if not (row.found & (1 << jar)):
					out.extra[line("drop", {"jar": line(JARS[i]).to_lower()})] = _drop.bind(jar)
			return out
		"bath":
			return page(row, [line("bath")], &"side_step", {"open": line("soak")})
		"recipe":
			return page(row, [line("recipe")], &"side_answer", {0.0: line("keep_a"), 1.0: line("keep_p")})
	return page(row, [line("done")])


static func _drop(ui: SideCardUI, jar: int) -> void:
	ui._drawn.drop(jar)
