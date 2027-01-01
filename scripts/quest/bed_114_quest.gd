class_name Bed114Quest
extends SideRules
## "Thank You, Bed 114" (slice 1120): a bedsheet with 114 sewn on it slowed the laundry pod down. The
## player drops a sheet with a bag of beans past a row of bells, and changes the beans until it falls as
## fast as the pod did. What one sheet carries then tells how many sheets the pod had.
##
## Only a count comes in above zero. Work at the pole costs no time. Every other answer has a number of its
## own below zero, so one that arrives late is never taken for an answer to the next question.

const ID := "thank_you_bed_114"
const PICKS: Array[String] = ["sheets", "all", "whose"]
const MORE := -1.0
const LESS := -2.0
const DROP := -3.0
## The bells to time between.
const LAST := -5.0
const WHOLE := -6.0
const FIRST := -7.0
## "It falls like the pod did."
const SAME := -4.0
const ANSWERS: Array[float] = [LAST, WHOLE, FIRST, SAME]
## Bits of `found`. DROPPED: the sheet fell with these beans, so the bells have their times.
const DROPPED := 1
const SLIP_WHOLE := 2
const SLIP_FIRST := 4
const SLIP_SAME := 8
const SLIP_COUNT := 16
const SLIPS := SLIP_WHOLE | SLIP_FIRST | SLIP_SAME | SLIP_COUNT


func stages() -> Array[String]:
	return ["asked", "bells", "beans", "count", "told", "chosen"]


func picks(at_stage: String) -> Array[String]:
	return PICKS if at_stage in ["told", "chosen"] else ([] as Array[String])


func costs(value: float) -> bool:
	return value >= 0.0 or value in ANSWERS


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "sheet_drop")


static func line(key: String, with: Dictionary = {}) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	return words.format(with) if words.contains("{") else words


static func offered(farm: Node) -> bool:
	return farm.groundfall_stage == "landed" and farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)


# --- The fall --------------------------------------------------------------------
# Drag grows with the square of the speed, so a falling sheet soon stops speeding up.

static func load_kg(scoops: int) -> float:
	return tune().bag_kg + scoops * tune().scoop_kg


## The speed at which the air holds the whole weight up.
static func steady_ms(kg: float) -> float:
	var t := tune()
	return sqrt(2.0 * kg * t.gravity / (t.air_kg_m3 * t.sheet_m2 * t.drag))


## Seconds from letting go to `down_m` below.
static func fall_s(kg: float, down_m: float) -> float:
	var speed: float = steady_ms(kg)
	return speed / tune().gravity * acosh(exp(down_m * tune().gravity / (speed * speed)))


## How far it has fallen after `seconds`.
static func fallen_m(kg: float, seconds: float) -> float:
	var speed: float = steady_ms(kg)
	return speed * speed / tune().gravity * log(cosh(seconds * tune().gravity / speed))


## What bell `i` shows, counted from 1 at the top. There is one at every meter.
static func bell_s(scoops: int, i: int) -> float:
	return snappedf(fall_s(load_kg(scoops), i), 0.01)


## The time over the last 2 meters, where it has stopped speeding up.
static func last_s(scoops: int) -> float:
	var bells: int = tune().bells
	return bell_s(scoops, bells) - bell_s(scoops, bells - 2)


static func pod_s() -> float:
	return snappedf(2.0 / tune().pod_ms, 0.01)


static func like_the_pod(scoops: int) -> bool:
	return absf(last_s(scoops) - pod_s()) <= tune().off_s


static func right_scoops() -> int:
	for scoops: int in range(tune().least, tune().most + 1):
		if like_the_pod(scoops):
			return scoops
	return -1


static func sheets() -> float:
	return tune().pod_kg / load_kg(right_scoops())


## Half a scoop either way is as close as the beans can tell.
static func unsure() -> int:
	return roundi(sheets() * tune().scoop_kg * 0.5 / load_kg(right_scoops()))


static func _s(seconds: float) -> String:
	return SP811.number(seconds, 2)


static func _words(scoops: int) -> Dictionary:
	return {"kg": SP811.number(load_kg(scoops), 1), "s": _s(last_s(scoops)), "pod_s": _s(pod_s()),
		"speed": SP811.number(tune().pod_ms, 1), "pod_kg": SP811.integer(tune().pod_kg),
		"n": SP811.integer(roundi(sheets())), "off": SP811.integer(unsure()), "bells": SP811.integer(tune().bells)}


static func scoops_of(row: Dictionary) -> int:
	if row.stage == "bells":
		return tune().start
	return clampi(int(row.value), tune().least, tune().most) if row.stage == "beans" else right_scoops()


# --- The rules -------------------------------------------------------------------

func place_problem(farm: Node, who: String, at_stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm) or who in farm._in_transit or farm.is_camping(who) or not HillQuests.is_at(farm, who, "tamsin"):
		return no
	var row: Dictionary = farm.side_state[ID]
	match at_stage:
		"": return "" if act == "step" and arg == "talk" else no
		"asked": return "" if act == "step" and arg == "open" else no
		"told": return "" if act == "choose" and arg in PICKS else no
	if act != "answer" or at_stage not in ["bells", "beans", "count"]:
		return no
	match at_stage:
		"bells":
			if not row.found & DROPPED:
				return "" if arg == DROP else no
			if arg == LAST:
				return ""
			if arg not in [WHOLE, FIRST]:
				return no
			return _hint(row, arg) if row.found & _slip(row.stage, arg) else ""
		"beans":
			if arg == MORE:
				return "" if row.value < tune().most else line("full")
			if arg == LESS:
				return "" if row.value > tune().least else line("light")
			if arg == SAME and row.found & DROPPED:
				return _hint(row, arg) if row.found & SLIP_SAME else ""
			return "" if arg == DROP and not row.found & DROPPED else no
	if arg in ANSWERS:
		return no
	if arg <= 0.0:
		return line("negative")
	return _hint(row, arg) if row.found & SLIP_COUNT and row.value == arg else ""


func step(_farm: Node, row: Dictionary, action: String) -> Dictionary:
	row.stage = {"talk": "asked", "open": "bells"}[action]
	row.found = 0
	row.value = 0.0
	return {"row": row, "line": card(row).lines[0]}


static func _slip(at_stage: String, value: float) -> int:
	match at_stage:
		"bells": return SLIP_WHOLE if value == WHOLE else SLIP_FIRST
		"beans": return SLIP_SAME
	return SLIP_COUNT


static func _hint(row: Dictionary, value: float) -> String:
	match row.stage:
		"bells": return line("wrong_whole" if value == WHOLE else "wrong_first")
		"beans": return line("wrong_slow" if last_s(scoops_of(row)) > pod_s() else "wrong_fast")
	return line("wrong_count", _words(right_scoops()))


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	if value in [MORE, LESS, DROP]:
		var out: Dictionary = {"right": true, "stage": row.stage, "value": row.value, "found": row.found}
		if value == DROP:
			out.found |= DROPPED
			out.line = line("rang", _words(scoops_of(row))) if row.stage == "bells" else line("compare", _words(scoops_of(row)))
			return out
		out.value += 1.0 if value == MORE else -1.0
		out.found = 0
		out.line = line("weighs", _words(int(out.value)))
		return out
	var right: bool
	match row.stage:
		"bells": right = value == LAST
		"beans": right = like_the_pod(scoops_of(row))
		_: right = absf(value - sheets()) <= tune().count_off
	if not right:
		return {"right": false, "line": "", "hint": _hint(row, value), "hint_bit": _slip(row.stage, value),
			"value": value if row.stage == "count" else row.value}
	var next: Dictionary = row.duplicate()
	next.stage = {"bells": "beans", "beans": "count", "count": "told"}[row.stage]
	# The bells keep the times of the drop that was just read.
	next.found = DROPPED
	next.value = float(tune().start) if row.stage == "bells" else 0.0
	return {"right": true, "found": next.found, "stage": next.stage, "value": next.value,
		"line": line("steady") if row.stage == "bells" else card(next).lines[0]}


func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "chosen"
	return {"row": row, "line": line("end_" + pick)}


# --- The page --------------------------------------------------------------------

static func card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_step", "cost": false}
	var with := _words(scoops_of(row))
	match row.stage:
		"":
			page.lines = [line("intro"), line("nobody")]
			page.choices = {"talk": line("start")}
		"asked":
			page.lines = [line("one_sheet"), line("pole", with)]
			page.choices = {"open": line("hang")}
		"bells":
			page.action = &"side_answer"
			page.keep_focus = true
			if not row.found & DROPPED:
				page.lines = [line("first", with)]
				page.choices = {DROP: line("drop")}
			else:
				page.lines = [line("rang", with), line("question_bells")]
				page.choices = {WHOLE: line("whole"), FIRST: line("top_two"), LAST: line("last_two")}
				page.cost = true
		"beans":
			page.action = &"side_answer"
			page.keep_focus = true
			page.lines = [line("match", with), line("compare" if row.found & DROPPED else "weighs", with)]
			page.choices = {MORE: line("more"), LESS: line("less")}
			if row.found & DROPPED:
				page.choices[SAME] = line("same")
				page.cost = true
			else:
				page.choices[DROP] = line("drop")
		"count":
			page.action = &"side_answer"
			page.lines = [line("carries", with), line("question_count", with)]
			page.unit = line("unit")
			page.cost = true
		"told":
			page.action = &"side_choose"
			page.lines = [line("counted", with), line("close", with), line("meant")]
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"chosen":
			page.lines = [line("end_" + row.pick), line("others", with)]
	if row.stage == "bells":
		for answer: float in [WHOLE, FIRST]:
			if row.found & _slip(row.stage, answer):
				page.choices.erase(answer)
				page.explanation = _hint(row, answer)
	elif row.found & (SLIP_SAME | SLIP_COUNT):
		page.choices.erase(SAME)
		page.explanation = _hint(row, row.value)
	# A hint takes the place of what was said first, so the small screen has room for both it and the question.
	if page.has("explanation"):
		page.lines = [page.lines[-1], page.explanation]
	return page
