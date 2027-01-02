class_name UmbraBlanketQuest
extends LakeJobs

const ID := "a_nap_at_noon"
const DOOR_AT := Vector2(-4.87, 1)
const COUNT := 7
const GAP := 1 << 3
const OPEN := 1 << 4
const LOOK := 102.0
const PEG := 103.0
const OPEN_DOOR := 104.0
const CLOSE_DOOR := 105.0
const HANG := 110.0  # Plus how many already hang, so a second press for the same blanket is refused.


func stages() -> Array[String]:
	return ["hang", "predict", "count", "test", "leak", "done"]


static func line(key: String, values: Dictionary = {}) -> String:
	return words(ID, key, values)


static func through(layers: int) -> float:
	return float(tune(ID, "bare")) * pow(0.5, layers)


## The meter records the brightest part of the opening as it is swept across.
static func reading(layers: int, sealed := false) -> float:
	return through(layers) if sealed else maxf(through(layers), float(tune(ID, "gap")))


static func layers_needed() -> int:
	var layers := 0
	while through(layers) >= float(tune(ID, "target")):
		layers += 1
	return layers


static func door_spot() -> Vector2:
	return UmbraCamp.CENTER + DOOR_AT


static func choices_for(stage: String) -> Array[float]:
	if stage == "predict":
		var next := reading(4)
		return [next * 0.5, next, next * 2.0]
	var needed := float(layers_needed())
	return [needed - 1.0, needed, needed + 1.0]


static func problem_line(stage: String) -> String:
	if stage == "predict":
		return line("prediction_miss")
	return line("count_miss", {"light": SP811.number(through(3), 0)})


func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if stage == "done":
		var turn: float = CLOSE_DOOR if farm.side_state[ID].found & OPEN else OPEN_DOOR
		return camp_problem(farm, who, door_spot()) if act == "answer" and arg == turn else no
	if not offered(farm, ID):
		return no
	var reach := camp_problem(farm, who, UmbraQuests.spot(UmbraQuests.HESTER))
	if reach != "":
		return reach
	if stage == "":
		return "" if act == "step" and arg == "talk" else no
	if act != "answer":
		return no
	var row: Dictionary = farm.side_state[ID]
	if row.found & HINT and arg == row.value:
		return problem_line(stage)
	if stage in ["predict", "count"]:
		return "" if arg in choices_for(stage) else no
	if stage == "leak":
		return "" if arg == (PEG if row.found & GAP else LOOK) else no
	var count: int = row.found & COUNT
	if arg == HANG + count:
		return ""
	return meter(count) if count > 0 and arg == HANG + count - 1 else no


func step(_farm: Node, row: Dictionary, _task: String) -> Dictionary:
	row.stage = "hang"
	return {"row": row, "line": line("hang")}


func costs(value: float) -> bool:
	return value < LOOK


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var count: int = row.found & COUNT
	match str(row.stage):
		"hang", "test":
			count += 1
			var next: String = row.stage
			if count == 3:
				next = "predict"
			if count >= layers_needed():
				next = "leak"
			return reply(next, count, meter(count))
		"predict":
			if is_equal_approx(value, reading(count + 1)):
				return reply("count", count, line("half"))
			return wrong(line("prediction_miss"))
		"count":
			if value == layers_needed():
				return reply("test", count, line("try_count"))
			return wrong(problem_line(row.stage))
		"leak":
			if value == LOOK:
				return reply("leak", count | GAP, line("found"))
			return reply("done", count | GAP, line("done", {"light": SP811.number(reading(count, true), 1)}))
		"done":
			var found: int = row.found ^ OPEN
			return reply("done", found, line("opened" if found & OPEN else "closed"))
	return {}


static func target_text() -> String:
	return SP811.number(float(tune(ID, "target")), 0)


static func meter(count: int) -> String:
	return line("meter", {"count": SP811.number(count, 0), "light": SP811.number(reading(count), 0)})


static func card(row: Dictionary) -> Dictionary:
	var count: int = row.found & COUNT
	match str(row.stage):
		"":
			return page(ID, "", [line("intro"), line("goal", {"target": target_text()})], {"talk": line("start")})
		"hang", "test":
			return page(ID, row.stage, [line("hang") if count == 0 else meter(count)], {HANG + count: line("hang_key")})
		"predict", "count":
			var predicting: bool = row.stage == "predict"
			var choices := {}
			for value: float in choices_for(row.stage):
				choices[value] = line("light_key" if predicting else "count_key", {"n": SP811.number(value, 0)})
			var lines: Array = [meter(count), line("predict" if predicting else "count", {"target": target_text()})]
			if row.found & HINT:
				lines.append(problem_line(row.stage))
			return page(ID, row.stage, lines, choices, true)
		"leak":
			return page(ID, row.stage, [meter(count), line("found" if row.found & GAP else "leak")],
				{PEG: line("peg")} if row.found & GAP else {LOOK: line("look")})
		"done":
			return page(ID, row.stage, [line("opened" if row.found & OPEN else "closed")],
				{CLOSE_DOOR: line("close_key")} if row.found & OPEN else {OPEN_DOOR: line("open_key")})
	return {}
