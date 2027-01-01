class_name BeanbagQuest
extends SideRules
## "Nearest the Peg" (slice 1121): Dov and Ferro both won the same round of beanbags, because one measures
## from the near edge of a bag and the other from its middle. The player lays the tape, finds that out and
## picks one rule. Afterwards the camp plays a round every day, measured by that rule.
##
## Work with the tape and the bags comes in below zero and costs no time.

const ID := "nearest_the_peg"
const PICKS: Array[String] = ["edge", "middle"]
const PAIRS: Array[String] = ["ferro_edge", "ferro_middle", "dov_edge", "dov_middle"]
## Laying the tape is -1 to -4, one for each of PAIRS. In the daily round:
const SOFTER := -11.0
const HARDER := -12.0
const THROW := -13.0
## Answers have numbers of their own below zero, so one that arrives late is never taken for an answer to the next question.
const DEPENDS := -21.0
const FERRO := -22.0
const DOV := -23.0
const ANSWERS: Array[float] = [DEPENDS, FERRO, DOV]
const TAPED := 15
const SLIP_FERRO := 16
const SLIP_DOV := 32
const SLIP_ROUND := 64
const SLIPS := SLIP_FERRO | SLIP_DOV | SLIP_ROUND
const THROWS := 3
## `value` from "chosen" on: the day of the last round, counted from 1, times this, and how hard to throw.
const BASE := 100
## `found` from "chosen" on: throws made today, and 4 times the best one in centimeters. FAR is this or more.
const FAR := 255


func stages() -> Array[String]:
	return ["asked", "taped", "depends", "told", "chosen"]


func picks(at_stage: String) -> Array[String]:
	return PICKS if at_stage in ["told", "chosen"] else ([] as Array[String])


func costs(value: float) -> bool:
	return value >= 0.0 or value in ANSWERS


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "beanbags")


static func line(key: String, with: Dictionary = {}) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	return words.format(with) if words.contains("{") else words


static func offered(farm: Node) -> bool:
	return farm.groundfall_stage == "landed" and farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)


## The round of the day, once the camp has its rule.
static func open_daily(farm: Node) -> bool:
	return farm.groundfall_stage == "landed" and farm.side_state[ID].stage == "chosen"


# --- The bags on the ground --------------------------------------------------------

static func wide_cm(pair: String) -> int:
	return tune().ferro_wide_cm if pair.begins_with("ferro") else tune().dov_wide_cm


## Peg to the near edge, or half a bag more to its middle.
static func taped_cm(pair: String) -> int:
	var near: int = tune().ferro_edge_cm if pair.begins_with("ferro") else tune().dov_edge_cm
	return near + (wide_cm(pair) / 2 if pair.ends_with("middle") else 0)


static func middle_cm() -> int:
	return tune().round_edge_cm + tune().ferro_wide_cm / 2


# --- The round of the day -----------------------------------------------------------

## How far a bag flies, thrown up at 45 degrees.
static func flies_m(push: int) -> float:
	return pow(push * tune().push_ms, 2.0) / tune().gravity


## Seconds in the air.
static func flies_s(push: int) -> float:
	return push * tune().push_ms * sqrt(2.0) / tune().gravity


static func _today() -> int:
	return GameClock.get_day_index() + 1


static func right_push(farm: Node) -> int:
	return SideCase.seeded(farm, ID, _today() * 4).randi_range(tune().peg_least, tune().peg_most)


## The peg moves every morning. It is never more than a few centimeters from one of the throws.
static func peg_m(farm: Node) -> float:
	return snappedf(flies_m(right_push(farm)), 0.05)


## How far off a throw lands by the rule on the sign.
static func off_cm(farm: Node, push: int) -> int:
	return by_rule(roundi(absf(flies_m(push) - peg_m(farm)) * 100.0), farm.side_state[ID].pick)


static func by_rule(middle: int, rule: String) -> int:
	return maxi(0, middle - tune().ferro_wide_cm / 2) if rule == "edge" else middle


## What Dov and Ferro threw today. Neither is ever as near as the best throw there is.
static func theirs_cm(farm: Node, who: String) -> int:
	return SideCase.seeded(farm, ID, _today() * 4 + (1 if who == "dov" else 2)).randi_range(tune().friend_least_cm, tune().friend_most_cm)


static func push_of(row: Dictionary) -> int:
	return clampi(int(row.value) % BASE, tune().push_least, tune().push_most)


static func thrown(row: Dictionary) -> int:
	return row.found % 4 if int(row.value) / BASE == _today() else 0


static func best_cm(row: Dictionary) -> int:
	return row.found / 4 if thrown(row) > 0 else FAR


static func won(farm: Node, row: Dictionary) -> bool:
	return best_cm(row) < mini(theirs_cm(farm, "dov"), theirs_cm(farm, "ferro"))


static func _cm(value: int) -> String:
	return SP811.integer(value)


static func _words(farm: Node, row: Dictionary) -> Dictionary:
	return {"wide": _cm(tune().ferro_wide_cm), "small": _cm(tune().dov_wide_cm), "edge": _cm(tune().round_edge_cm),
		"peg": SP811.number(peg_m(farm), 2), "push": SP811.integer(push_of(row)), "left": SP811.integer(THROWS - thrown(row)),
		"dov": _cm(theirs_cm(farm, "dov")), "ferro": _cm(theirs_cm(farm, "ferro")), "best": _cm(best_cm(row))}


# --- The rules -------------------------------------------------------------------

func place_problem(farm: Node, who: String, at_stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not (offered(farm) or open_daily(farm)) or who in farm._in_transit or farm.is_camping(who) or not HillQuests.is_at(farm, who, "dov"):
		return no
	var row: Dictionary = farm.side_state[ID]
	match at_stage:
		"": return "" if act == "step" and arg == "talk" else no
		"told": return "" if act == "choose" and arg in PICKS else no
	if act != "answer":
		return no
	match at_stage:
		"asked":
			return "" if arg in [-1.0, -2.0, -3.0, -4.0] and not row.found & (1 << int(-arg - 1)) else no
		"taped":
			if arg not in [DEPENDS, FERRO, DOV]:
				return no
			return _hint(row, arg) if arg != DEPENDS and row.found & _slip(row.stage, arg) else ""
		"depends":
			if arg in ANSWERS:
				return no
			if arg <= 0.0:
				return line("negative")
			return _hint(row, arg) if row.found & SLIP_ROUND and row.value == arg else ""
		"chosen":
			if arg == SOFTER:
				return "" if push_of(row) > tune().push_least else line("softest")
			if arg == HARDER:
				return "" if push_of(row) < tune().push_most else line("hardest")
			return "" if arg == THROW and thrown(row) < THROWS else no
	return no


func step(farm: Node, row: Dictionary, _action: String) -> Dictionary:
	row.stage = "asked"
	row.found = 0
	row.value = 0.0
	return {"row": row, "line": card_of(farm, row).lines[0]}


static func _slip(at_stage: String, value: float) -> int:
	return SLIP_ROUND if at_stage == "depends" else SLIP_FERRO if value == FERRO else SLIP_DOV


static func _hint(row: Dictionary, value: float) -> String:
	if row.stage == "taped":
		return line("wrong_ferro" if value == FERRO else "wrong_dov")
	if is_equal_approx(value, tune().round_edge_cm + tune().ferro_wide_cm):
		return line("wrong_far_edge")
	return line("wrong_round", {"edge": _cm(tune().round_edge_cm), "wide": _cm(tune().ferro_wide_cm)})


func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	if row.stage == "chosen":
		return _play(farm, row, value)
	if row.stage == "asked":
		var i: int = int(-value - 1)
		var found: int = row.found | (1 << i)
		return {"right": true, "stage": "taped" if found == TAPED else "asked", "value": 0.0, "found": found,
			"line": line("read_" + PAIRS[i], {"cm": _cm(taped_cm(PAIRS[i]))})}
	var right: bool = value == DEPENDS if row.stage == "taped" else absf(value - middle_cm()) <= 0.5
	if not right:
		return {"right": false, "line": "", "hint": _hint(row, value), "hint_bit": _slip(row.stage, value),
			"value": value if row.stage == "depends" else row.value}
	var next: Dictionary = row.duplicate()
	next.stage = "depends" if row.stage == "taped" else "told"
	next.found = TAPED
	next.value = 0.0
	return {"right": true, "stage": next.stage, "found": TAPED, "value": 0.0, "line": card_of(farm, next).lines[0]}


static func _play(farm: Node, row: Dictionary, value: float) -> Dictionary:
	var push: int = push_of(row)
	var throws: int = thrown(row)
	var best: int = best_cm(row)
	var out: Dictionary = {"right": true, "stage": row.stage}
	if value != THROW:
		push += 1 if value == HARDER else -1
		out.line = line("push", {"push": SP811.integer(push)})
	else:
		var before: bool = won(farm, row)
		var off: int = off_cm(farm, push)
		throws += 1
		best = mini(best, mini(off, FAR))
		var far: float = flies_m(push) - peg_m(farm)
		out.line = line("on_it" if off == 0 else "short" if far < 0.0 else "long", {"cm": _cm(off)})
		if not before and best < mini(theirs_cm(farm, "dov"), theirs_cm(farm, "ferro")):
			out.lab_xp = int(tune().win_xp)
	out.value = float(_today() * BASE + push)
	out.found = throws + 4 * best
	return out


func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "chosen"
	row.found = 0
	row.value = float(tune().push_start)
	return {"row": row, "line": line("end_" + pick)}


# --- The page --------------------------------------------------------------------

static func card(row: Dictionary) -> Dictionary:
	return card_of(GameState, row)


static func card_of(farm: Node, row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_answer", "cost": false}
	var with := _words(farm, row)
	match row.stage:
		"":
			page.action = &"side_step"
			page.lines = [line("intro"), line("no_mine")]
			page.choices = {"talk": line("start")}
		"asked":
			page.keep_focus = true
			page.lines = [line("sizes", with), line("tape")]
			# One bag at a time, so the keys fit on a phone.
			for i: int in PAIRS.size():
				if not row.found & (1 << i) and (i < 2 or row.found & 3 == 3):
					page.choices[-1.0 - i] = line("lay_" + PAIRS[i])
		"taped":
			page.cost = true
			page.lines = [line("all_read"), line("question")]
			page.choices = {FERRO: line("ferro"), DOV: line("dov"), DEPENDS: line("depends")}
			for who: float in [FERRO, DOV]:
				if row.found & _slip(row.stage, who):
					page.choices.erase(who)
					page.explanation = _hint(row, who)
		"depends":
			page.cost = true
			page.lines = [line("both_right"), line("next_round", with)]
			page.unit = "cm"
			if row.found & SLIP_ROUND:
				page.explanation = _hint(row, row.value)
		"told":
			page.action = &"side_choose"
			page.lines = [line("agreed", with), line("decide")]
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"chosen":
			page.keep_focus = true
			page.lines = _daily_lines(farm, row, with)
			if int(row.value) / BASE == 0:
				page.choices = {THROW: line("first_throw")}
			elif thrown(row) < THROWS:
				page.choices = {SOFTER: line("softer"), HARDER: line("harder"), THROW: line("throw")}
	# A hint takes the place of what was said first, so the small screen has room for both it and the question.
	if page.has("explanation"):
		page.lines = [page.lines[-1], page.explanation]
	return page


static func _daily_lines(farm: Node, row: Dictionary, with: Dictionary) -> Array:
	if int(row.value) / BASE == 0:
		return [line("end_" + row.pick), line("cord")]
	var out: Array = [line("today", with)]
	if thrown(row) == 0:
		out.append(line("drift"))
	else:
		out.append(line("best" if best_cm(row) < FAR else "best_far", with))
	if thrown(row) < THROWS:
		out.append(line("setting", with))
	else:
		out.append(line("won" if won(farm, row) else "lost"))
	return out
