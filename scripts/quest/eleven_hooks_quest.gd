class_name ElevenHooksQuest
extends SideRules
## "Eleven Hooks for Eleven Coats" (slice 1210): Ilse's class put up a rail of coat hooks along a ledge
## that runs downhill. The player levels it by eye first, and then with a clear hose of brine: still brine
## stands equally high at both ends, as long as there is no air in the hose.
##
## Heights are whole centimeters above one level line. `value` keeps the player's end of the hose and the
## hook together, so one row shows both players the same hose. Every number a page sends is below zero:
## the small ones move something and are free, and CHECK carries what the sender saw.

const ID := "eleven_hooks"
const PICKS: Array[String] = ["names", "rocks", "animals"]
const HOSE_STAGES: Array[String] = ["hose", "middle"]
## The floor in front of the rail. The stop is in the third of these, nearer to Ilse at the low end.
const CELLS: Array[Vector2i] = [Vector2i(10, 11), Vector2i(11, 11), Vector2i(12, 11), Vector2i(13, 11)]
const HOSE := -1000.0
const HOOK := -2000.0
const TAP := -3000.0
const COAT := -5000.0
const CHECK := -100000.0
## `found`: the taps so far in the two lowest bits, then what the last try got wrong.
const TAPS := 3
const SLIP_FIRST := 4
const SLIP_HOOK := 8
const SLIP_BUBBLE := 16
const SLIPS := SLIP_FIRST | SLIP_HOOK | SLIP_BUBBLE


func stages() -> Array[String]:
	return ["asked", "slid", "hose", "middle", "level", "hung"]


func picks(at_stage: String) -> Array[String]:
	return PICKS if at_stage in ["level", "hung"] else ([] as Array[String])


func costs(value: float) -> bool:
	return value <= CHECK


static func stop() -> Vector3:
	return TunnelRock.at(CELLS[2]) + Vector3.RIGHT * 0.5


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "coat_hooks")


static func line(key: String, with: Dictionary = {}) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	return words.format(with) if words.contains("{") else words


static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)


## The rail is on the wall from the day Ilse asks, and it stays.
static func stands(farm: Node) -> bool:
	return farm.quest_state.has(ID)


static func near_stop(at: Vector3) -> bool:
	return stands(GameState) and GameState.within_reach(at, stop())


## On these days eleven coats hang here. The whole class is with Ilse.
static func class_is_here(farm: Node) -> bool:
	return QuestEngine.is_done(farm, ID) and ChanceTalk.place_of(farm, "ilse") == LavaCrawl.ID


# --- The hose --------------------------------------------------------------------

static func both(near: int, hook: int) -> float:
	return near * 1000.0 + hook


static func near_of(row: Dictionary) -> int:
	return int(row.value) / 1000


static func hook_of(row: Dictionary) -> int:
	return int(row.value) % 1000


## The height of the far hook for the rail in the world: the last one until the middle one is being set.
static func rail_end(row: Dictionary) -> int:
	match row.stage:
		"": return tune().rail_cm
		"asked", "slid", "hose": return hook_of(row)
	return tune().first_cm


static func bubble_in(row: Dictionary) -> bool:
	return row.stage == "middle" and (row.found & TAPS) < TAPS


## Brine in the player's half. The hose always holds the same amount of it, so raising one end by 2 cm
## raises the brine by 1 cm in both.
static func near_level(near: int, at_stage: String) -> float:
	return (near + int(tune().far_cm[at_stage]) - tune().empty_cm) * 0.5


## Air takes up room, so the brine above a bubble stands higher by the bubble's length.
static func far_level(near: int, row: Dictionary) -> float:
	return near_level(near, row.stage) + (tune().bubble_cm if bubble_in(row) else 0.0)


static func at_first(row: Dictionary) -> bool:
	return absf(near_level(near_of(row), row.stage) - tune().first_cm) <= tune().off_cm


static func at_hook(row: Dictionary) -> bool:
	return absf(far_level(near_of(row), row) - hook_of(row)) <= tune().hook_off_cm


static func check_arg(row: Dictionary) -> float:
	var t := tune()
	return CHECK - (near_of(row) - t.hose_cm[0]) * 200.0 - (hook_of(row) - t.hook_cm[0])


## The row with the two heights a check carries, or {} for a number that is no check.
static func _checked(row: Dictionary, arg: float) -> Dictionary:
	var t := tune()
	var sum: int = int(CHECK - arg)
	var near: int = sum / 200 + int(t.hose_cm[0])
	var hook: int = sum % 200 + int(t.hook_cm[0])
	if arg != roundf(arg) or sum < 0 or near > t.hose_cm[1] or hook > t.hook_cm[1]:
		return {}
	var out := row.duplicate()
	out.value = both(near, hook)
	return out


## The height in `arg` when it moves what `code` moves, or -1.
static func _moved(arg: float, code: float, ends: Array) -> int:
	var to: float = code - arg
	return int(to) if to == roundf(to) and to >= ends[0] and to <= ends[1] else -1


# --- The rules -------------------------------------------------------------------

func place_problem(farm: Node, who: String, at_stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm) or not at_hub_stop(farm, who, ZoneDepth.ZONE, stop()):
		return no
	var t := tune()
	match at_stage:
		"": return "" if act == "step" and arg == "talk" else no
		"slid": return "" if act == "step" and arg == "open" else no
		"level": return "" if act == "choose" and arg in PICKS else no
	if act != "answer":
		return no
	if at_stage == "asked":
		return "" if _moved(arg, HOOK, t.hook_cm) >= 0 or _moved(arg, COAT, t.hook_cm) >= 0 else no
	if at_stage not in HOSE_STAGES:
		return no
	var row: Dictionary = farm.side_state[ID]
	if arg == TAP:
		return "" if bubble_in(row) else line("tap_none")
	if _moved(arg, HOSE, t.hose_cm) >= 0 or _moved(arg, HOOK, t.hook_cm) >= 0:
		return ""
	var seen := _checked(row, arg)
	if seen.is_empty():
		return no
	# The same try again gets the same words for free.
	return _hint(row) if row.found & SLIPS and seen.value == row.value else ""


func step(_farm: Node, row: Dictionary, action: String) -> Dictionary:
	var t := tune()
	if action == "talk":
		row.stage = "asked"
		row.value = both(0, t.rail_cm)
	else:
		row.stage = "hose"
		row.value = both(t.hose_start_cm, hook_of(row))
	row.found = 0
	return {"row": row, "line": card(row).lines[0]}


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var t := tune()
	var out := {"right": true, "stage": row.stage, "value": row.value, "found": row.found & ~SLIPS, "line": ""}
	if row.stage == "asked":
		var hung: bool = value <= COAT
		out.value = both(0, _moved(value, COAT if hung else HOOK, t.hook_cm))
		if hung:
			out.stage = "slid"
			out.line = line(_slid(int(out.value)))
		return out
	if value == TAP:
		out.found += 1
		out.line = line("tap_out" if out.found & TAPS == TAPS else "tap_up")
		return out
	if value > CHECK:
		var near := _moved(value, HOSE, t.hose_cm)
		out.value = both(near, hook_of(row)) if near >= 0 else both(near_of(row), _moved(value, HOOK, t.hook_cm))
		return out
	var seen := _checked(row, value)
	seen.found = out.found
	out.value = seen.value
	var slip: int = 0
	if not at_first(seen):
		slip = SLIP_FIRST
	elif not at_hook(seen):
		slip = SLIP_HOOK
	elif bubble_in(seen):
		slip = SLIP_BUBBLE
	if slip:
		seen.found |= slip
		return {"right": false, "line": "", "hint": _hint(seen), "hint_bit": slip, "value": out.value, "found": out.found}
	out.found = 0
	if row.stage == "hose":
		out.merge({"stage": "middle", "value": both(t.hose_middle_cm, t.middle_cm), "line": line("right_last")}, true)
	else:
		out.merge({"stage": "level", "value": both(near_of(seen), t.first_cm), "line": line("right_middle", _words())}, true)
	return out


func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "hung"
	return {"row": row, "line": line("end_" + pick)}


static func _words() -> Dictionary:
	return {"bubble": SP811.integer(tune().bubble_cm)}


## Which way a coat slides along the rail. Where it slid is the lower end.
static func slide(hook: int) -> int:
	var off: int = hook - int(tune().first_cm)
	return 0 if absi(off) <= tune().eye_cm else signi(-off)


static func _slid(hook: int) -> String:
	match slide(hook):
		1: return "slid_last"
		-1: return "slid_first"
	return "slid_none"


static func _hint(row: Dictionary) -> String:
	if row.found & SLIP_FIRST:
		return line("wrong_first")
	if row.found & SLIP_BUBBLE:
		return line("wrong_bubble", _words())
	return line("wrong_high" if far_level(near_of(row), row) > hook_of(row) else "wrong_low")


# --- The page --------------------------------------------------------------------

## `friends`: somebody else is playing, so two people can hold something each.
static func card(row: Dictionary, friends: bool = false) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_step", "cost": row.stage in HOSE_STAGES}
	match row.stage:
		"":
			page.lines = [line("intro"), line("why")]
			page.choices = {"talk": line("start")}
		"asked":
			page.action = &"side_answer"
			page.lines = [line("eye"), line("coat")]
			page.choices = {COAT: line("hang")}
		"slid":
			page.lines = [line(_slid(hook_of(row))), line("nothing_level"), line("brine")]
			page.choices = {"open": line("take")}
		"hose", "middle":
			page.action = &"side_answer"
			var last: bool = row.stage == "hose"
			if row.found & SLIPS:
				page.lines = [_hint(row)]
			elif at_first(row):
				page.lines = [line("there" if last else "there_middle"), line("set_last" if last else "set_middle")]
			else:
				page.lines = [line("hold" if last else "bumped"), line("two" if friends else "to_first")]
			page.choices = {TAP: line("tap"), CHECK: line("screw")}
		"level":
			page.action = &"side_choose"
			page.lines = [line("straight"), line("ask_pick")]
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"hung":
			page.lines = [line("end_" + row.pick), line("again")]
	return page
