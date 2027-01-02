class_name PenhallowDoubleNine
extends UpshawJob
## One tick at each center crossing. The hall ticks once per second. The first shared
## crossing is time zero, so the count includes the ending crossing only.

const ID := "penhallow_double_nine"


func _init() -> void:
	id = ID


func stages() -> Array[String]:
	return ["watch", "counts", "gain", "nut", "check", "together"]


static func gain() -> int:
	var p: Dictionary = tune().pendulums
	return roundi(GameClock.HOURS_PER_DAY * 60.0 * (p.dining - p.hall) / p.hall)


func numbers() -> Dictionary:
	return {"hall": SP811.integer(tune().pendulums.hall), "gain": SP811.integer(gain()),
		"day": SP811.integer(roundi(GameClock.HOURS_PER_DAY * 3600.0))}


## The saved start follows the host clock on both screens, even across a save or a late join.
static func seconds(row: Dictionary) -> float:
	return maxf(0.0, (GameClock.elapsed_days - row.wait_until) * GameClock.DEFAULT_SECONDS_PER_DAY + 0.00001)


static func ticks(seconds_in: float, dining: bool, fixed: bool) -> float:
	var p: Dictionary = tune().pendulums
	return seconds_in * (float(p.dining) / p.hall if dining and not fixed else 1.0)


## The lights look together for a few seconds on both sides of a match, and a guest's clock can
## be a little off, so a press counts on both sides. The first match is never the start itself.
static func near_match(elapsed: float) -> bool:
	var p: Dictionary = tune().pendulums
	return elapsed >= p.hall - p.tap_seconds and absf(elapsed - roundf(elapsed / p.hall) * p.hall) <= p.tap_seconds


## Minutes that the dining room clock is ahead of the hall clock on the wall.
static func ahead(fixed: bool) -> float:
	return 0.0 if fixed else float(gain())


## A simple pendulum's period is proportional to the square root of its length.
static func bob_length(dining: bool, fixed: bool) -> float:
	return pow(1.0 / ticks(1.0, dining, fixed), 2)


func problem(row: Dictionary, act: String, arg: Variant) -> String:
	match row.stage:
		"":
			if act == "step" and arg == "talk":
				return ""
		"watch", "check":
			if act == "step" and arg == "play":
				var p: Dictionary = tune().pendulums
				var elapsed := seconds(row)
				if row.stage == "check":
					return "" if elapsed >= p.hall else line("wait", numbers())
				return "" if near_match(elapsed) else line("early")
		"counts":
			if act == "read" and arg in [0, 1]:
				return ""
		"gain":
			if act == "answer" and arg in [float(gain()) / 2, float(gain()), float(gain()) * 2]:
				return ""
		"nut":
			if act == "step" and arg == "open":
				return ""
	return SideCase.words("refused")


func step(_farm: Node, row: Dictionary, _step: String) -> Dictionary:
	match row.stage:
		"watch":
			return advance(row, "counts")
		"check":
			return advance(row, "together")
	row.wait_until = GameClock.elapsed_days
	return advance(row, "watch" if row.stage == "" else "check")


func read(_farm: Node, row: Dictionary, _thing: int) -> Dictionary:
	return advance(row, "gain" if row.found == 3 else "counts")


func mistake(value: float) -> String:
	var interval := GameClock.HOURS_PER_DAY * 60.0 / value
	return line("wrong", {"gap": SP811.integer(roundi(interval)), "hall": SP811.integer(tune().pendulums.hall)})


func judge(_farm: Node, _row: Dictionary, value: float) -> Dictionary:
	return answer(value == gain(), "nut", value)


func card(row: Dictionary) -> Dictionary:
	var n := numbers()
	match row.stage:
		"":
			return page(row, [line("intro"), line("toast")], &"side_step", {"talk": line("start")})
		"watch":
			return page(row, [line("watch"), line("split")], &"side_step", {"play": line("tap")})
		"counts":
			var choices := {}
			for i: int in 2:
				if not (row.found & (1 << i)):
					choices[i] = line("note", {"name": line("hall" if i == 0 else "dining").to_lower()})
			return page(row, [line("met", n), line("record")], &"side_read", choices)
		"gain":
			var choices := {}
			for minutes: float in [gain() / 2.0, float(gain()), gain() * 2.0]:
				choices[minutes] = line("minutes", {"n": SP811.integer(roundi(minutes))})
			return page(row, [line("gain", n)], &"side_answer", choices)
		"nut":
			return page(row, [line("nut", n)], &"side_step", {"open": line("lower")})
		"check":
			return page(row, [line("check", n)], &"side_step", {"play": line("verify")})
	return page(row, [line("done", n)])
