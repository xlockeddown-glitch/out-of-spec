class_name RopeScaleQuest
extends FieldDay
## "Who Pulls Harder" (slice 1264): a scale in a rope reads what one side pulls, not both sides added up, and a
## post pulls back as hard as a person does. The player feels that by pulling, and then finds out how many can
## pull on each side before the safety ribbon tears. Afterwards the rope stays for a game every day.

const ID := "who_pulls_harder"
const PICKS: Array[String] = ["bell", "mitten", "pompom"]
## Held in the green against Ferro, and against the post.
const HELD := -11.0
const HELD_POST := -12.0
## Answers have numbers of their own, so a late one is never taken for an answer to the next question.
const BOTH := -21.0
const SAME := -22.0
const NOTHING := -23.0
## Teams of 1 to MOST on each side are TEAM - 1 to TEAM - MOST.
const TEAM := -30.0
const MOST := 4
## The most tenths of a second in the daily game.
const LONGEST := 999
const SLIP_BOTH := 1
const SLIP_NOTHING := 2
const SLIP_TORN := 4


func stages() -> Array[String]:
	return ["asked", "guess", "post", "teams", "told", "chosen"]


func picks(at_stage: String) -> Array[String]:
	return PICKS if at_stage in ["told", "chosen"] else ([] as Array[String])


func costs(value: float) -> bool:
	return value >= 0.0 or value in [BOTH, SAME, NOTHING, TEAM - fits_each(), TEAM - MOST]


static func line(key: String, with: Dictionary = {}) -> String:
	return words_of(ID, key, with)


static func offered(farm: Node) -> bool:
	return is_offered(farm, ID)


static func open_daily(farm: Node) -> bool:
	return is_open_daily(farm, ID)


static func pull_n() -> int:
	return tune().pull_n


## What the ribbon feels: one side's pull.
static func team_n(each_side: int) -> int:
	return each_side * int(tune().each_n)


## The most on each side that the ribbon holds.
static func fits_each() -> int:
	return (int(tune().tears_n) - 1) / int(tune().each_n)


# --- The game of the day --------------------------------------------------------------

## The one from the camp to beat today, and for how long that one held it, in tenths of a second.
static func rival(farm: Node) -> String:
	return ["dov", "ferro", "posy", "tamsin"][SideCase.seeded(farm, ID, today() * 2).randi_range(0, 3)]


static func theirs(farm: Node) -> int:
	return SideCase.seeded(farm, ID, today() * 2 + 1).randi_range(tune().rope_least, tune().rope_most)


## The middle of the green after `time` seconds of today's game. It wanders more and more.
static func green_at(farm: Node, time: float) -> float:
	var start: float = SideCase.seeded(farm, ID, today() * 2).randf_range(0.0, 3.0)
	var far: float = minf(1.0, time / 12.0) * 85.0
	return pull_n() + far * (0.6 * sin(time * 0.9 + start) + 0.4 * sin(time * 1.7))


## Half of the green, which gets narrower.
static func half_at(time: float) -> float:
	return maxf(tune().green_least, tune().green_half - time)


## What the page sends for the daily game. The day is in it, so that it can't count for a later one.
static func result(tenths: int) -> float:
	return -kept(tenths)


static func seconds(tenths: int) -> String:
	return SP811.number(tenths / 10.0, 1)


static func _words(farm: Node, row: Dictionary) -> Dictionary:
	return {"pull": n(pull_n()), "need": n(tune().hold_s, 1), "tears": n(tune().tears_n), "each": n(tune().each_n),
		"n": n(row.value), "force": n(team_n(int(row.value))),
		"who": GroundfallCase.line("people/" + rival(farm)), "theirs": seconds(theirs(farm)), "best": seconds(best_of(row, 0))}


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
		"asked": return "" if arg == HELD else no
		"guess":
			if arg not in [BOTH, SAME, NOTHING]:
				return no
			return _hint(row, arg) if row.found & _slip(arg) else ""
		"post": return "" if arg == HELD_POST else no
		"teams":
			if arg < TEAM - MOST or arg >= TEAM or arg != roundf(arg):
				return no
			return _hint(row, arg) if arg == TEAM - MOST and row.found & SLIP_TORN else ""
		"chosen":
			if arg > -BASE or arg != roundf(arg):
				return no
			if int(-arg) / BASE != today():
				return line("yesterday")
			var time: int = int(-arg) % BASE
			return "" if time > best_of(row, -1) else line("shorter", {"time": seconds(time), "best": seconds(best_of(row, 0))})
	return no


func step(farm: Node, row: Dictionary, _action: String) -> Dictionary:
	row.stage = "asked"
	return {"row": row, "line": card_of(farm, row).lines[0]}


static func _slip(value: float) -> int:
	return SLIP_BOTH if value == BOTH else SLIP_NOTHING if value == NOTHING else 0


static func _hint(row: Dictionary, value: float) -> String:
	if row.stage == "guess":
		return line("wrong_both" if value == BOTH else "wrong_nothing")
	return line("torn", {"force": n(team_n(MOST)), "tears": n(tune().tears_n)})


func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	if row.stage == "chosen":
		var time: int = int(-value) % BASE
		var out := {"right": true, "stage": row.stage, "value": kept(time), "line": line("held", {"time": seconds(time)})}
		if time > theirs(farm) and best_of(row, 0) <= theirs(farm):
			out.lab_xp = int(tune().win_xp)
		return out
	var next: Dictionary = row.duplicate()
	next.found = 0
	next.value = 0.0
	match row.stage:
		"asked": next.stage = "guess"
		"post": next.stage = "teams"
		"guess":
			if value != SAME:
				return {"right": false, "line": "", "hint": _hint(row, value), "hint_bit": _slip(value), "value": value}
			next.stage = "post"
		"teams":
			var each: int = int(TEAM - value)
			if each == MOST:
				return {"right": false, "line": "", "hint": _hint(row, value), "hint_bit": SLIP_TORN, "value": float(each)}
			if each < fits_each():
				next.stage = "teams"
				next.found = row.found
				next.value = float(each)
				return {"right": true, "stage": "teams", "found": row.found, "value": float(each), "line": line("room_left", _words(farm, next))}
			next.stage = "told"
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
	var with := _words(farm, row)
	match row.stage:
		"":
			page.action = &"side_step"
			page.lines = [line("intro"), line("list")]
			page.choices = {"talk": line("start")}
		"asked":
			page.lines = [line("scales"), line("steady", with)]
		"guess":
			page.cost = true
			page.lines = [line("covered", with)]
			page.choices = {BOTH: line("both", {"n": n(2 * pull_n())}), SAME: line("same", {"n": n(pull_n())}), NOTHING: line("nothing", {"n": n(0)})}
			for value: float in [BOTH, NOTHING]:
				if row.found & _slip(value):
					page.choices.erase(value)
					# The latest wrong answer is the one to explain.
					if row.value == value or not page.has("explanation"):
						page.explanation = _hint(row, value)
		"post":
			page.lines = [line("uncovered", with), line("tied", with)]
		"teams":
			page.cost = true
			page.lines = [line("post_too", with), line("ribbon", with)]
			if row.value > 0.0 and row.value < MOST:
				page.lines = [page.lines[1], line("room_left", with)]
			page.columns = 2
			for each: int in range(1, MOST + 1):
				if each < MOST or not row.found & SLIP_TORN:
					page.choices[TEAM - each] = line("team", {"n": n(each)})
			if row.found & SLIP_TORN and int(row.value) == MOST:
				page.explanation = _hint(row, TEAM - MOST)
		"told":
			page.action = &"side_choose"
			page.lines = [line("holds", {"n": n(fits_each())}), line("snail")]
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"chosen":
			page.lines = [line("today", with)]
			if row.value == 0.0:
				page.lines.push_front(line("end_" + row.pick))
			elif best_of(row, -1) >= 0:
				page.lines.append(line("won" if best_of(row, 0) > theirs(farm) else "best", with))
	if page.has("explanation"):
		page.lines = [page.lines[-1], page.explanation]
	return page
