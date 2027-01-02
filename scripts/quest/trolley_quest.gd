class_name TrolleyQuest
extends NearlyQuest
## Slice 1265, Tobin: a plate hung from two holes shows its balance point where the two plumb lines cross. Then
## the kettles have to sit where the whole trolley balances over its two wheels.

const ID := "tea_trolley_falls_over"
const PICKS: Array[String] = ["bell", "flag", "tin"]
const BOTH: int = 3
## A point on the plate is sent as one number: cm from the back times this, plus cm up.
const WIDE: int = 1000


func _init() -> void:
	id = ID
	plan = {
		"": {"at": ["tobin"], "act": "step"},
		"plate": {"at": ["trolley"], "act": "read"},
		"load": {"at": ["trolley"], "act": "answer"},
		"sign": {"at": ["tobin"], "act": "choose"},
		"rolling": {},
	}


func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["sign", "rolling"] else ([] as Array[String])


static func line(key: String, more: Dictionary = {}) -> String:
	return words_of(ID, key, more)


static func corners() -> PackedVector2Array:
	var out := PackedVector2Array()
	for at: Array in tune("trolley/plate"):
		out.append(Vector2(at[0], at[1]))
	return out


static func hole(nth: int) -> Vector2:
	var at: Array = tune("trolley/holes")[nth]
	return Vector2(at[0], at[1])


static func balance() -> Vector2:
	return Vector2(tune("trolley/own"), tune("trolley/up"))


static func value_of(at: Vector2i) -> float:
	return at.x * WIDE + at.y


static func point_of(value: float) -> Vector2i:
	return Vector2i(int(value) / WIDE, int(value) % WIDE)


## Where the trolley and the kettles balance together, cm from the back.
static func together(kettles: float) -> float:
	return (tune("trolley/trolley") * tune("trolley/own") + tune("trolley/kettles") * kettles) / (tune("trolley/trolley") + tune("trolley/kettles"))


## -1 backward, 0 it stands, 1 forward.
static func falls(kettles: float) -> int:
	var off: float = together(kettles) - tune("trolley/wheels")
	return 0 if absf(off) <= tune("trolley/balance_off") else int(signf(off))


## Where the kettles stand on the trolley in the village, cm from the back.
static func kettles_at(row: Dictionary) -> float:
	match str(row.stage):
		"", "plate":
			return tune("trolley/start")
		"load":
			return clampf(row.value, 0, 100) if row.found & HINT else float(tune("trolley/start"))
	return clampf(row.value, 0, 100) if falls(row.value) == 0 else 70.0


static func rolls(farm: Node) -> bool:
	return row_of(farm, ID).stage in ["sign", "rolling"]


static func pick_of(farm: Node) -> int:
	var row: Dictionary = row_of(farm, ID)
	return maxi(PICKS.find(row.pick), 0) if row.stage == "rolling" else -1


func costs(_value: float) -> bool:
	return false


func step(_farm: Node, row: Dictionary, _task: String) -> Dictionary:
	row.stage = "plate"
	return {"row": row, "line": line("thanks")}


## The plate is read twice, and then the cross is an answer.
func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	if stage == "plate":
		var drawn: bool = farm.side_state[ID].found & BOTH == BOTH
		if (act == "answer") != drawn or (act == "read" and arg > 1):
			return SideCase.words("refused")
		if drawn:
			act = "read"
			arg = 0
	return super(farm, who, stage, act, arg)


func read(_farm: Node, row: Dictionary, _thing: int) -> Dictionary:
	return {"row": row, "line": line("hung")}


static func said_of(kettles: float) -> String:
	return line({-1: "back", 0: "load_right", 1: "front"}[falls(kettles)], {"at": n(snappedf(together(kettles), 0.1))})


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	if row.stage == "plate":
		if Vector2(point_of(value)).distance_to(balance()) <= tune("trolley/off"):
			return solved(row, 0, line("plate_right", {"own": n(balance().x)}))
		return tried(row, value, line("tips"))
	var at: float = clampf(roundf(value), 0, 100)
	return solved(row, at, said_of(at)) if falls(at) == 0 else tried(row, at, said_of(at))


func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "rolling"
	return {"row": row, "line": line("end_" + pick)}


static func says(farm: Node) -> String:
	match str(row_of(farm, ID).stage):
		"plate", "load":
			return line("way")
		"rolling":
			return line("after")
	return ""


static func card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_read"}
	var numbers := {"own": n(balance().x), "trolley": n(tune("trolley/trolley")), "kettles": n(tune("trolley/kettles")), "wheels": n(tune("trolley/wheels"))}
	match str(row.stage):
		"":
			page.lines = [line("intro"), line("spilled"), line("ask")]
			page.action = &"side_step"
			page.choices["talk"] = line("start")
		"plate":
			if row.found & BOTH != BOTH:
				page.lines = [line("plate")]
				for nth: int in 2:
					if not row.found & (1 << nth):
						page.choices[nth] = line("hang_%d" % nth)
			else:
				page.lines = [line("cross")]
				page.extra = {line("mark"): func(ui: SideCardUI) -> void: ui._send(&"side_answer", ui._drawn.value())}
				if row.found & HINT:
					page.notice = line("tips")
		"load":
			page.lines = [line("lines"), line("empty", numbers), line("slide", numbers)]
			page.extra = {line("go"): func(ui: SideCardUI) -> void: ui._send(&"side_answer", ui._drawn.value())}
			if row.found & HINT:
				page.notice = said_of(row.value)
		"sign":
			page.lines = [line("sign")]
			page.action = &"side_choose"
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"rolling":
			page.lines = [line("end")]
	return page
