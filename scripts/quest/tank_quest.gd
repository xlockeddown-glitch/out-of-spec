class_name TankQuest
extends SideRules

const ID := "the_tank_that_wasnt_leaking"
const PICKS: Array[String] = ["leave", "paint", "badge"]
const HINT := 1
const READY := 2
# A late choice must never count as a depth or a lift.
const HOLE := -1.0
const LEAN := -2.0
const TAP := -3.0
# The moves with the jack. They are free, and `value` is how far up the far leg is once CRANKED is set.
const UP := -4.0
const DOWN := -5.0
const CALL_UP := -6.0
const CALL_DOWN := -7.0
const AGREE := -8.0
const SWAP := -9.0
const CRANKED := 4
const CALLED_UP := 16
const CALLED_DOWN := 32
const CALLS := CALLED_UP | CALLED_DOWN

## Who is asking. The host sets it just before `judge`.
static var _who: String

func costs(value: float) -> bool:
	return value > UP

func stages() -> Array[String]:
	return ["asked", "dry", "dipped", "mean", "why", "jacked", "chosen"]

func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["jacked", "chosen"] else ([] as Array[String])

static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "camp_tank")

static func depth() -> float:
	var t := tune()
	return (t.near_cm + t.far_cm) * 0.5

static func rise() -> float:
	var t := tune()
	return t.far_cm - t.near_cm

## How far the far leg is up. An older book can hold an answer to the sum that used to be here.
static func lift(row: Dictionary) -> float:
	return row.value if row.stage == "why" and row.found & CRANKED else 0.0

static func level(row: Dictionary) -> bool:
	return absf(lift(row) - rise()) <= tune().slip_cm

## Whoever cranked last is under the far leg. A call comes from the other player.
static func under_leg(row: Dictionary, who: String) -> bool:
	return row.found & CRANKED and (row.by == who) != (row.found & CALLS != 0)

static func friend_here(farm: Node, who: String) -> bool:
	return farm.players_present().any(func(other: String) -> bool: return other != who and HillQuests.is_at(farm, other, "ferro"))

## Under the leg nobody can see the two readings, and then a friend has to call them out.
static func blind(row: Dictionary) -> bool:
	return row.stage == "why" and under_leg(row, GameState.local_player_id) and friend_here(GameState, GameState.local_player_id)

static func readings(key: String, row: Dictionary) -> String:
	var half := lift(row) * 0.5
	return line(key).format({"here": cm(tune().near_cm + half), "there": cm(tune().far_cm - half)})

static func cm(value: float) -> String:
	return SP811.number(value, 0 if is_equal_approx(value, roundf(value)) else 1)

static func line(key: String) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	if not words.contains("{"):
		return words
	var t := tune()
	return words.format({"length": SP811.number(t.length_m, 1), "monday": SP811.integer(t.monday_cm),
		"near": SP811.integer(t.near_cm), "far": SP811.integer(t.far_cm),
		"up": SP811.integer(t.up_cm), "down": SP811.integer(t.down_cm), "here": "{here}", "there": "{there}",
		"mean": SP811.number(depth(), 0), "rise": SP811.number(rise(), 0)})

static func offered(farm: Node) -> bool:
	return farm.groundfall_stage == "landed" and QuestEngine.is_done(farm, HillQuests.ID) \
		and farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm) or who in farm._in_transit or farm.is_camping(who) or not HillQuests.is_at(farm, who, "ferro"):
		return no
	var row: Dictionary = farm.side_state[ID]
	match stage:
		"": return "" if act == "step" and arg == "talk" else no
		"asked": return "" if act == "step" and arg == "open" else no
		"dry": return "" if act == "step" and arg == "play" else no
		"jacked": return "" if act == "choose" and arg in PICKS else no
		"why" when row.found & READY: return "" if act == "step" and arg == "serve" else no
		"why":
			_who = who
			if act != "answer" or arg > UP or arg < SWAP or arg != roundf(arg):
				return no
			return line("stuck") if arg in [UP, DOWN] and _cranked(row, arg) == lift(row) else ""
	if act != "answer" or stage not in ["dipped", "mean"]:
		return no
	if stage == "mean" and arg not in [HOLE, LEAN, TAP]:
		return no
	if stage != "mean" and arg < 0:
		return line("negative")
	return hint(stage, arg) if row.found & HINT and row.value == arg else ""

func step(_farm: Node, row: Dictionary, action: String) -> Dictionary:
	row.stage = {"talk": "asked", "open": "dry", "play": "dipped", "serve": "jacked"}[action]
	row.found = 0
	return {"row": row, "line": card(row).lines[0]}

static func hint(stage: String, value: float) -> String:
	if stage == "dipped":
		return line("average")
	return line("ground" if value == HOLE else "shut")

static func _cranked(row: Dictionary, move: float) -> float:
	return clampf(lift(row) + (tune().up_cm if move == UP else -tune().down_cm), 0.0, tune().top_cm)

## One turn of the jack, one call, or the word that both ends agree.
static func _turn(farm: Node, row: Dictionary, move: float) -> Dictionary:
	var said := {"right": true, "stage": "why", "value": lift(row), "found": CRANKED}
	match move:
		UP, DOWN:
			said.value = _cranked(row, move)
			said.line = line("went_up" if move == UP else "went_down")
		CALL_UP, CALL_DOWN:
			said.found |= CALLED_UP if move == CALL_UP else CALLED_DOWN
			said.line = line("called")
		SWAP:
			said.line = line("swapped")
		AGREE:
			if level(row):
				return {"right": true, "stage": "jacked", "value": lift(row), "found": 0, "line": line("level")}
			# From the one at the glass, this tells the one at the crank which way to go.
			if not under_leg(row, _who) and friend_here(farm, _who):
				said.found |= CALLED_UP if lift(row) < rise() else CALLED_DOWN
			said.line = readings("not_yet", row)
	return said

func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	if row.stage == "why":
		return _turn(farm, row, value)
	var right: bool = value == LEAN if row.stage == "mean" else absf(value - depth()) <= tune().slip_cm
	if not right:
		return {"right": false, "line": "", "hint": hint(row.stage, value), "hint_bit": HINT}
	if row.stage == "dipped":
		return {"right": true, "found": 0, "stage": "mean", "line": line("same")}
	return {"right": true, "found": 0, "stage": "why", "line": line("sank")}

func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "chosen"
	return {"row": row, "line": line("end_" + pick)}

static func card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "again": line("again"), "lines": [], "choices": {}, "action": &"side_step"}
	match row.stage:
		"":
			page.lines = [line("intro"), line("help")]
			page.choices = {"talk": line("start")}
		"asked":
			page.lines = [line("glass"), line("patches")]
			page.choices = {"open": line("look")}
		"dry":
			page.lines = [line("dry"), line("stick")]
			page.choices = {"play": line("dip")}
		"dipped":
			page.lines = [line("read"), line("depth")]
			page.unit = "cm"
		"mean":
			page.lines = [line("same")]
			page.action = &"side_answer"
			page.choices = {TAP: line("tap"), HOLE: line("hole"), LEAN: line("lean")}
		"why":
			if row.found & READY:
				page.lines = [line("ready")]
				page.choices = {"serve": line("crank")}
			else:
				_at_the_jack(page, row)
		"jacked":
			page.lines = [line("level"), line("decide")]
			page.action = &"side_choose"
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"chosen":
			page.lines = [line("end_" + row.pick)]
	page.cost = page.has("unit") or row.stage == "mean"
	if row.found & HINT and row.stage != "why":
		page.explanation = hint(row.stage, row.value)
		page.lines.append(page.explanation)
	return page

static func _at_the_jack(page: Dictionary, row: Dictionary) -> void:
	page.action = &"side_answer"
	page.notice = ""  # Look again twice a second, because a friend can walk up or away.
	var friend := friend_here(GameState, GameState.local_player_id)
	if not row.found & CRANKED:
		page.lines = [line("sank"), line("lift")]
		page.choices = {UP: line("up")}
	elif friend and not under_leg(row, GameState.local_player_id):
		page.lines = [readings("at_glass", row), line("call")]
		page.choices = {CALL_UP: line("call_up"), CALL_DOWN: line("call_down"), AGREE: line("agree"), SWAP: line("swap")}
		page.columns = 2
	else:
		page.lines = [line("under") if friend else readings("reads", row)]
		if row.found & CALLS:
			page.lines.append(line("heard_up" if row.found & CALLED_UP else "heard_down"))
		page.choices = {UP: line("up"), DOWN: line("down"), AGREE: line("ask_agree" if friend else "agree")}
