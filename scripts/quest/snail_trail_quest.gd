class_name SnailTrailQuest
extends FieldDay
## "How Far the Snail Went" (slice 1264): a winding way is longer than the straight line, and a thread pinned to
## the bends measures it. How fast the snail is follows from that, and the trail leads to the lost Field Day box.
## Afterwards the snail leaves a new trail in its garden every night.

const ID := "how_far_the_snail_went"
const PICKS: Array[String] = ["comet", "mabel", "express"]
const LOOK := -21.0
## A thread is this times the pins it needed, and its length in centimeters, below zero.
const PIN := 1000
## A daily result also has the day in it, counted up to DAY_KINDS, so that it can't count for a later trail.
## `pins_all` has to stay below A_DAY / PIN.
const A_DAY := 25 * PIN
const DAY_KINDS := 39
const SLIP_STRAIGHT := 1
const SLIP_OTHER := 2
## Straight pieces to a drawn trail.
const PIECES := 8


func stages() -> Array[String]:
	return ["asked", "speed", "end", "told", "chosen"]


func picks(at_stage: String) -> Array[String]:
	return PICKS if at_stage in ["told", "chosen"] else ([] as Array[String])


func costs(value: float) -> bool:
	return value >= 0.0


static func line(key: String, with: Dictionary = {}) -> String:
	return words_of(ID, key, with)


static func offered(farm: Node) -> bool:
	return is_offered(farm, ID)


static func open_daily(farm: Node) -> bool:
	return is_open_daily(farm, ID)


# --- The trail ------------------------------------------------------------------------

static func _dice(farm: Node, row: Dictionary) -> RandomNumberGenerator:
	return SideCase.seeded(farm, ID, today() if row.stage == "chosen" else 0)


## How long the trail is, in centimeters.
static func long_cm(farm: Node, row: Dictionary) -> int:
	if row.stage != "chosen":
		return int(tune().trail_cm)
	return _dice(farm, row).randi_range(tune().trail_least, tune().trail_most)


## The pins Posy needed today.
static func posys(farm: Node, row: Dictionary) -> int:
	var dice := _dice(farm, row)
	dice.randi()
	return dice.randi_range(tune().pins_least, tune().pins_most)


## The trail in meters, from the left to the right, exactly as long as `long_cm` says.
static func trail(farm: Node, row: Dictionary) -> PackedVector2Array:
	var dice := _dice(farm, row)
	dice.randi()
	dice.randi()
	var knots: Array[Vector2] = []
	var side: float = 1.0 if dice.randf() < 0.5 else -1.0
	var wide: float = tune().straight_cm / 100.0
	var many: int = tune().bends + 1
	for i: int in many + 1:
		var end: bool = i == 0 or i == many
		var x: float = wide * i / many + (0.0 if end else dice.randf_range(-0.05, 0.05))
		knots.append(Vector2(x, 0.0 if end else side * dice.randf_range(0.75, 1.0)))
		side = -side
	var low: float = 0.0
	var high: float = 1.5
	for i: int in 24:
		var middle: float = (low + high) * 0.5
		if length(_bent(knots, middle)) * 100.0 < long_cm(farm, row):
			low = middle
		else:
			high = middle
	return _bent(knots, high)


static func _bent(knots: Array[Vector2], high: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in knots.size() - 1:
		for part: int in PIECES:
			var at: Vector2 = knots[i].cubic_interpolate(knots[i + 1], knots[maxi(i - 1, 0)], knots[mini(i + 2, knots.size() - 1)], part / float(PIECES))
			out.append(Vector2(at.x, at.y * high))
	out.append(knots[-1])
	return out


static func length(path: PackedVector2Array) -> float:
	var out: float = 0.0
	for i: int in path.size() - 1:
		out += path[i].distance_to(path[i + 1])
	return out


## Where the trail is after `far` meters of it.
static func point_at(path: PackedVector2Array, far: float) -> Vector2:
	for i: int in path.size() - 1:
		var piece: float = path[i].distance_to(path[i + 1])
		if far <= piece:
			return path[i].lerp(path[i + 1], far / maxf(piece, 0.0001))
		far -= piece
	return path[-1]


## A thread this long follows the trail closely enough, in centimeters.
static func enough_cm(farm: Node, row: Dictionary) -> int:
	return ceili(long_cm(farm, row) * float(tune().near_enough))


static func _day_kind(at_stage: String) -> int:
	return today() % DAY_KINDS if at_stage == "chosen" else 0


## What the page sends for a thread over `pins` pins that is `cm` long.
static func result(at_stage: String, pins: int, cm: int) -> float:
	return -float(_day_kind(at_stage) * A_DAY + pins * PIN + cm)


static func race_h() -> float:
	return tune().track_cm * tune().out_h / tune().trail_cm


static func meters(cm: float) -> String:
	return SP811.number(cm / 100.0, 1)


# --- The rules ------------------------------------------------------------------------

func place_problem(farm: Node, who: String, at_stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not can_act(farm, who, ID):
		return no
	var row: Dictionary = farm.side_state[ID]
	match at_stage:
		"": return "" if act == "step" and arg == "talk" else no
		"told": return "" if act == "choose" and arg in PICKS else no
	if act != "answer":
		return no
	match at_stage:
		"speed":
			if arg < 0.0 and arg <= -PIN or arg == LOOK:
				return no
			if arg <= 0.0:
				return line("negative")
			var slip := _slip(arg)
			return _hint(slip) if row.found & slip and slip == SLIP_STRAIGHT else ""
		"end": return "" if arg == LOOK else no
		"asked", "chosen":
			if arg != roundf(arg) or arg > -PIN:
				return no
			if int(-arg) / A_DAY != _day_kind(at_stage):
				return line("yesterday") if at_stage == "chosen" else no
			var pins: int = int(-arg) % A_DAY / PIN
			var cm: int = int(-arg) % PIN
			if pins < tune().pins_fewest or pins > tune().pins_all or cm < enough_cm(farm, row) or cm > long_cm(farm, row) + 1:
				return no
			if at_stage == "chosen" and pins >= best_of(row, PIN):
				return line("more", {"pins": n(pins), "best": n(best_of(row, 0))})
			return ""
	return no


func step(farm: Node, row: Dictionary, _action: String) -> Dictionary:
	row.stage = "asked"
	return {"row": row, "line": card_of(farm, row).lines[0]}


static func _near(value: float, right: float) -> bool:
	return absf(value - right) <= right * 0.1 + 0.001


static func _slip(value: float) -> int:
	return 0 if _near(value, race_h()) else SLIP_STRAIGHT if _near(value, tune().track_cm * tune().out_h / tune().straight_cm) else SLIP_OTHER


static func _hint(slip: int) -> String:
	return line("wrong_straight" if slip == SLIP_STRAIGHT else "wrong_speed")


func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	var next: Dictionary = row.duplicate()
	next.found = 0
	next.value = 0.0
	match row.stage:
		"chosen":
			var pins: int = int(-value) % A_DAY / PIN
			var out := {"right": true, "stage": "chosen", "value": kept(pins),
				"line": line("measured", {"long": meters(long_cm(farm, row)), "pins": n(pins)})}
			if pins <= posys(farm, row) and best_of(row, PIN) > posys(farm, row):
				out.lab_xp = int(tune().win_xp)
			return out
		"asked": next.stage = "speed"
		"speed":
			var slip := _slip(value)
			if slip:
				return {"right": false, "line": "", "hint": _hint(slip), "hint_bit": slip}
			next.stage = "end"
		"end": next.stage = "told"
	return {"right": true, "stage": next.stage, "found": 0, "value": 0.0, "line": card_of(farm, next).lines[0]}


func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "chosen"
	row.found = 0
	row.value = 0.0
	return {"row": row, "line": line("end_" + pick)}


# --- The page ---------------------------------------------------------------------------

static func card(row: Dictionary) -> Dictionary:
	return card_of(GameState, row)


static func card_of(farm: Node, row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_answer", "cost": false}
	var with := {"long": meters(tune().trail_cm), "straight": meters(tune().straight_cm), "hours": n(tune().out_h),
		"track": meters(tune().track_cm), "race": n(race_h())}
	match row.stage:
		"":
			page.action = &"side_step"
			page.lines = [line("intro"), line("list")]
			page.choices = {"talk": line("start")}
		"asked":
			page.lines = [line("thread"), line("corners")]
		"speed":
			page.cost = true
			page.unit = "h"
			page.lines = [line("is_long", with), line("how_fast", with)]
			if row.found:
				page.explanation = _hint(_slip(row.value))
				page.lines = [page.lines[0], page.lines[1], page.explanation]
		"end":
			page.lines = [line("five_minutes", with), line("goes_on")]
			page.choices = {LOOK: line("look")}
		"told":
			page.action = &"side_choose"
			page.lines = [line("asleep"), line("results"), line("name_it")]
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"chosen":
			var best: int = best_of(row, 0)
			page.lines = [line("today", {"name": line(row.pick), "pins": n(posys(farm, row))})]
			if row.value == 0.0:
				page.lines.push_front(line("end_" + row.pick))
			elif best > 0:
				page.lines.append(line("won" if best <= posys(farm, row) else "best", {"best": n(best)}))
	return page
