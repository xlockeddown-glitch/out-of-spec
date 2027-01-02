class_name UmbraCrescentQuest
extends LakeJobs

const ID := "how_much_moon_to_paint"
const IMOGEN_AT := Vector2(2.15, 7.0)
const TRACED := 1
const CRESCENT := 1 << 1
const SQUARE := 1 << 2
const THICK := 1 << 3
const TRACE := 101.0
const CUT := 102.0
const THIN_SQUARE := 103.0
const THICK_SQUARE := 104.0


func stages() -> Array[String]:
	return ["cut", "weigh", "done"]


static func line(key: String, values: Dictionary = {}) -> String:
	return words(ID, key, values)


static func spot() -> Vector2:
	return UmbraCamp.CENTER + IMOGEN_AT


static func square_mass(thick: bool) -> float:
	return float(tune(ID, "thick_g" if thick else "thin_g"))


static func square_area() -> float:
	return pow(float(tune(ID, "square_cm")), 2)


static func estimate(thick: bool) -> float:
	return float(tune(ID, "crescent_g")) / square_mass(thick) * square_area()


static func paint_problem(area: float, thick: bool) -> String:
	if area < estimate(false):
		return "short"
	if area > estimate(false):
		return "too_much"
	return "different" if thick else ""


func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm, ID):
		return no
	var reach := camp_problem(farm, who, spot())
	if reach != "":
		return reach
	if stage == "":
		return "" if act == "step" and arg == "talk" else no
	if act != "answer":
		return no
	var row: Dictionary = farm.side_state[ID]
	var found: int = row.found
	if arg in [THIN_SQUARE, THICK_SQUARE] or (arg == TRACE and not found & TRACED) \
			or (arg == CUT and found & TRACED and not found & CRESCENT):
		return ""
	if stage == "weigh" and arg in tune(ID, "pots_cm2"):
		return line(paint_problem(arg, bool(found & THICK))) if found & HINT and row.value == arg else ""
	return no


func step(_farm: Node, row: Dictionary, _task: String) -> Dictionary:
	row.stage = "cut"
	return {"row": row, "line": line("cut")}


func costs(value: float) -> bool:
	return value > THICK_SQUARE


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var found: int = row.found
	match value:
		TRACE:
			return reply("cut", found | TRACED, line("traced"))
		CUT:
			found |= CRESCENT
		THIN_SQUARE, THICK_SQUARE:
			found = (found | SQUARE) & ~(HINT | THICK)
			if value == THICK_SQUARE:
				found |= THICK
		_:
			var problem := paint_problem(value, bool(found & THICK))
			if problem != "":
				return wrong(line(problem))
			return reply("done", found & ~HINT, line("done"))
	var complete: bool = (found & (CRESCENT | SQUARE)) == (CRESCENT | SQUARE)
	return reply("weigh" if complete else "cut", found, line("weighed" if complete else "next_cut"))


static func card(row: Dictionary) -> Dictionary:
	var found: int = row.found
	match str(row.stage):
		"":
			return page(ID, "", [line("intro"), line("bathroom")], {"talk": line("start")})
		"cut":
			var choices := {}
			if not found & TRACED:
				choices[TRACE] = line("trace_key")
			elif not found & CRESCENT:
				choices[CUT] = line("cut_key")
			if not found & SQUARE:
				var side := {"cm": SP811.number(float(tune(ID, "square_cm")), 0)}
				choices[THIN_SQUARE] = line("thin_key", side)
				choices[THICK_SQUARE] = line("thick_key", side)
			return page(ID, row.stage, [line("cut"), line("square", {"cm": SP811.number(float(tune(ID, "square_cm")), 0)})], choices)
		"weigh":
			var lines: Array = [line("scale", {"g": SP811.number(float(tune(ID, "crescent_g")), 1),
				"s": SP811.number(square_mass(bool(found & THICK)), 1), "area": SP811.number(square_area(), 0)}),
				line("ratio")]
			if found & HINT:
				var hint := paint_problem(row.value, bool(found & THICK))
				if hint != "":
					lines.append(line(hint))
			var choices := {}
			for area: float in tune(ID, "pots_cm2"):
				choices[area] = line("pot", {"area": SP811.number(area, 0)})
			if found & THICK and found & HINT:
				choices.clear()
				choices[THIN_SQUARE] = line("thin_key", {"cm": SP811.number(float(tune(ID, "square_cm")), 0)})
			return page(ID, row.stage, lines, choices, not choices.has(THIN_SQUARE))
		"done":
			return page(ID, row.stage, [line("done")], {})
	return {}
