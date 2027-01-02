class_name LakeOverflowQuest
extends LakeJobs

const ID := "the_lamp_that_sank"
const TUB_AT := Vector2(94.2, -79.48)
const BUOY_AT := Vector2(92.8, -86.3)
const FLOATS: Array[String] = ["blue", "yellow", "green"]
const TESTED := 7
const BRIM := 1 << 3
const HELD := 1 << 6
const FILL := 10.0
const JUG := 11.0
const ROPE := 12.0
const SELECT := 20
const THROW := 30
const HOLD_READ := 6


func stages() -> Array[String]:
	return ["measure", "cast", "lit"]


func mended(row: Dictionary) -> void:
	if row.stage == "lit" and (row.value < 0 or row.value >= FLOATS.size()):
		row.value = 0.0
	if row.stage == "cast" and row.found & HINT and row.value not in [31.0, 32.0]:
		row.found = TESTED
	if row.stage == "measure" and selected(row.found) < 0:
		row.found &= ~HELD


static func line(key: String, values: Dictionary = {}) -> String:
	return words(ID, key, values)


static func capacity(index: int) -> float:
	var float_data: Dictionary = tune(ID, "floats")[index]
	return float_data.liters * float(tune(ID, "kg_per_liter")) - float_data.kg


static func selected(found: int) -> int:
	return ((found >> 4) & 3) - 1


static func jug(index: int, full: bool) -> float:
	var volume: float = tune(ID, "floats")[index].liters
	return maxf(volume - (0.0 if full else float(tune(ID, "short_liters"))), 0.0)


static func sink_line(index: int) -> String:
	var result := line("sink", {"float": line(FLOATS[index])})
	return result + " " + line("waterlogged") if index == FLOATS.size() - 1 else result


func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm, ID) or farm.is_camping(who) or farm._in_transit.has(who):
		return no
	var reach: String = farm.pucker_reach_problem(who)
	if reach != "":
		return reach
	var found: int = farm.side_state[ID].found
	match stage:
		"":
			if act == "step" and arg == "talk":
				return ""
		"measure":
			var index: int = selected(found)
			if act == "read" and arg == HOLD_READ and index >= 0:
				return ""
			if act == "answer":
				if index < 0 and (arg == FILL or (arg in [20.0, 21.0, 22.0] and not found & (1 << (int(arg) - SELECT)))):
					return ""
				if arg == JUG and found & HELD:
					return ""
		"cast":
			if act == "answer" and (arg == ROPE if found & HINT else arg in [30.0, 31.0, 32.0]):
				return ""
	return no


func step(_farm: Node, row: Dictionary, _task: String) -> Dictionary:
	row.stage = "measure"
	return {"row": row, "line": line("measure")}


func read(_farm: Node, row: Dictionary, _thing: int) -> Dictionary:
	return {"row": row, "line": line("stopped")}


func costs(value: float) -> bool:
	return value >= THROW


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var found: int = row.found
	if row.stage == "cast":
		if value == ROPE:
			return reply("cast", TESTED, line("back"))
		var choice: int = int(value) - THROW
		if capacity(choice) > float(tune(ID, "load_kg")):
			return reply("lit", TESTED, line("done"), choice)
		return wrong(sink_line(choice))
	if value == FILL:
		return reply("measure", found | BRIM, line("filled"))
	if value >= SELECT:
		return reply("measure", found | ((int(value) - SELECT + 1) << 4), line("push"))
	var index: int = selected(found)
	var full: bool = (found & BRIM) != 0
	found &= TESTED
	if full:
		found |= 1 << index
	var reading := line("jug", {"liters": SP811.number(jug(index, full), 1)})
	if not full:
		return reply("measure", found, reading + " " + line("short"), -jug(index, false))
	return reply("cast" if found == TESTED else "measure", found, reading)


static func card(row: Dictionary) -> Dictionary:
	var load := {"kg": SP811.number(float(tune(ID, "load_kg")), 1),
		"per": SP811.number(float(tune(ID, "kg_per_liter")), 0)}
	match str(row.stage):
		"":
			return page(ID, "", [line("intro"), line("load", load)], {"talk": line("start")})
		"lit":
			return page(ID, row.stage, [line("done")], {})
		"cast":
			var readings: Array = []
			for index: int in FLOATS.size():
				var f: Dictionary = tune(ID, "floats")[index]
				readings.append(line("reading", {"float": line(FLOATS[index]).capitalize(), "liters": SP811.number(f.liters, 1),
					"mass": SP811.number(f.kg, 1)}))
			readings.append(line("rule", load))
			if row.found & HINT:
				return page(ID, row.stage, [sink_line(int(row.value) - THROW)], {ROPE: line("rope")})
			var choices := {}
			for index: int in FLOATS.size():
				choices[float(THROW + index)] = line("throw", {"float": line(FLOATS[index])})
			return page(ID, row.stage, readings, choices, true)
	var index: int = selected(row.found)
	if row.found & HELD:
		return page(ID, row.stage, [line("stopped")], {JUG: line("read")})
	if index >= 0:
		var work := page(ID, row.stage, [line("hold")], {})
		work.bench = {"id": "lake_overflow_hold", "kind": "keep", "key": line("press"), "off_key": line("dip"),
			"art": func(_canvas: Control, _value: float) -> void: pass, "tall": 0.0,
			"from": 0.80, "to": 1.20, "top": 1.0, "rate": 2.0, "seconds": float(tune(ID, "hold_seconds")),
			"high": "", "read": HOLD_READ}
		return work
	var choices := {}
	if not row.found & BRIM:
		choices[FILL] = line("fill")
	for i: int in FLOATS.size():
		if not row.found & (1 << i):
			choices[float(SELECT + i)] = line("pick", {"float": line(FLOATS[i])})
	var lines: Array = [line("measure")]
	if row.value < 0.0:
		lines = [line("jug", {"liters": SP811.number(-row.value, 1)}), line("short")]
	if row.found & BRIM:
		lines = [line("filled")]
	for i: int in FLOATS.size():
		if row.found & (1 << i):
			lines.append(line("measured", {"float": line(FLOATS[i]), "liters": SP811.number(jug(i, true), 1)}))
	return page(ID, row.stage, lines, choices).merged({"columns": 2})
