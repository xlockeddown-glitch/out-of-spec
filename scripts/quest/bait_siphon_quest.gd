class_name BaitSiphonQuest
extends SideRules

const ID := "marits_bait_siphon"
const STAGES: Array[String] = ["dry", "fill", "thumb", "lower", "release", "flow", "set", "kept"]
const CONFIRM := 10
const HINT := 1 << 3
const TRIED := 1 << 4

static func line(key: String, facts: Dictionary = {}) -> String:
	return TunnelBench.line(ID, key).format(facts)

static func tune() -> Dictionary:
	return TunnelBench.tune(ID)

## Equal cross sections. Flow stops when the two surfaces share a height.
static func liters_left(offset_cm: float) -> float:
	var d := tune()
	return (d.bait_l + d.spare_l + d.l_per_cm * offset_cm) * 0.5

static func initial_head(offset_cm: float) -> float:
	var d := tune()
	return (d.bait_l - d.spare_l) / d.l_per_cm - offset_cm

static func facts(offset_cm: float) -> Dictionary:
	var d := tune()
	return {"bait": SP811.integer(d.bait_l), "spare": SP811.integer(d.spare_l),
		"target": SP811.integer(d.target_l), "left": SP811.integer(liters_left(offset_cm)),
		"head": SP811.integer(initial_head(offset_cm))}

func stages() -> Array[String]:
	return STAGES

func mended(row: Dictionary) -> void:
	row.value = float(clampi(int(row.value), 0, tune().heights_cm.size() - 1))

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not TunnelBench.in_reach(farm, who, ID):
		return line("near")
	if stage == "":
		return "" if act == "step" and arg == "talk" else no
	if stage in STAGES.slice(0, STAGES.find("flow")):
		return "" if act == "step" and arg == "play" else no
	if act == "answer" and stage in ["flow", "set", "kept"]:
		if arg in [0.0, 1.0, 2.0]:
			return ""
		if stage == "set" and arg == CONFIRM + int(farm.side_state[ID].value) and can_leave(farm.side_state[ID]):
			return ""
	return no

static func can_leave(row: Dictionary) -> bool:
	return (int(row.found) & (HINT | TRIED)) == TRIED

func step(_farm: Node, row: Dictionary, _task: String) -> Dictionary:
	row.stage = STAGES[STAGES.find(row.stage) + 1]
	return {"row": row, "line": line(row.stage)}

func costs(value: float) -> bool:
	return value >= CONFIRM

func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var trial := value < CONFIRM
	var position := int(value) if trial else int(value) - CONFIRM
	var d := tune()
	if row.stage == "flow":
		var found: int = int(row.found) | (1 << position)
		var ready: bool = found == (1 << d.heads_cm.size()) - 1
		var report: String = ["fast", "slow", "level"][position]
		return {"right": true, "stage": "set" if ready else "flow", "value": 0.0 if ready else float(position),
			"found": found, "line": line(report, facts(d.heads_cm[position]))}
	var offset: float = d.heights_cm[position]
	var result := facts(offset)
	var right := is_equal_approx(liters_left(offset), float(tune().target_l))
	if not trial and not right:
		return {"right": false, "value": float(position), "hint_bit": HINT, "line": line("tried", result), "hint": line("adjust")}
	return {"right": true, "stage": row.stage if trial else "kept", "value": float(position), "found": (int(row.found) | TRIED) & ~HINT,
		"line": line("tried" if trial else "thanks", result)}

static func card(row: Dictionary) -> Dictionary:
	var stage: String = row.stage
	var d := tune()
	var settling: bool = stage == "kept" or (stage == "set" and (int(row.found) & TRIED) != 0)
	var offset: float = d.heights_cm[int(row.value)] if stage in ["set", "kept"] else d.heads_cm[int(row.value)]
	var values := facts(offset)
	var page := {"title": line("title"), "lines": [], "choices": {}, "in_person": true, "cost": stage == "set"}
	page.station = {"offset": offset, "settled": settling, "wet": stage in ["thumb", "lower", "release", "flow", "set", "kept"],
		"speed": sqrt(maxf(0.0, initial_head(offset))) if stage == "flow" else 0.0,
		"bait": liters_left(offset) if settling else float(d.bait_l),
		"spare": d.bait_l + d.spare_l - liters_left(offset) if settling else float(d.spare_l)}
	if stage == "":
		page.lines = [line("intro", values), line("ask")]
		page.action = &"side_step"
		page.choices["talk"] = line("start")
	elif stage in STAGES.slice(0, STAGES.find("flow")):
		page.lines = [line(stage, values)]
		page.action = &"side_step"
		page.choices["play"] = line(["lay", "fill_hose", "cover", "drop", "let_go"][STAGES.find(stage)])
	elif stage == "flow":
		page.lines = [line("flow", values)]
		page.action = &"side_answer"
		for i: int in d.heads_cm.size():
			page.choices[float(i)] = line(["drop_far", "drop_near", "raise_level"][i])
	else:
		page.action = &"side_answer"
		page.columns = 2
		page.lines = [line("set" if stage == "set" else "kept", values)]
		if settling:
			page.lines.append(line("tried", values))
		for i: int in d.heights_cm.size():
			page.choices[float(i)] = line(["try_low", "try_level", "try_high"][i])
		if stage == "set" and can_leave(row):
			page.choices[float(CONFIRM + int(row.value))] = line("leave")
	return page
