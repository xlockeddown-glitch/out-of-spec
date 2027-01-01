class_name StandUpQuest
extends SideRules
## "Stand Up" (slice 1032): Flip swings faster when he stands on the bar. The player times him, then
## changes the rope of the test bag at the winch, half a meter at a time, until one swing takes half as
## long as before. That takes a quarter of the rope. Afterwards Flip has a tune for every day, and the
## bag can be set to its beat.
##
## Two kinds of numbers come in below zero, so they are never taken for an answer: a reading is minus
## the seconds on the stopwatch, and a turn of the winch is minus TURN and the new length's place.
## Neither costs time.

const ID := "stand_up"
const TURN: float = 100000.0
const RIGHT := 0.0
## Bits of `found`: wrong answers given on this page.
const SLIPS: Array[int] = [2, 4]
const TIMING: Array[String] = ["asked", "rope", "done"]
const ASKING: Array[String] = ["why", "rule", "dream"]
## The winch's lengths are numbered from the longest down.
const LENGTHS: int = 11
const BASE: int = 16
const LOOSE: Array[String] = ["rope", "done"]


func stages() -> Array[String]:
	return ["asked", "why", "rope", "rule", "dream", "told", "done"]


func costs(value: float) -> bool:
	return value >= 0.0


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "stand_up_tuning")


static func line(key: String, with: Dictionary = {}) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	return words.format(with) if words.contains("{") else words


static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)


static func stage(farm: Node) -> String:
	return farm.side_state.get(ID, SideCase.EMPTY).stage


# --- Lengths and times -----------------------------------------------------------

## From the hook to the middle of the body, when Flip stands on the bar.
static func standing_m() -> float:
	return CatchAct.tune().bar_m - tune().middle_m


static func length_m(place: int) -> float:
	return CatchAct.tune().swing_m - place * tune().step_m


static func period_s(length: float) -> float:
	return CatchAct.period_s(length, TenSwingsQuest.tune().gentle_deg)


static func standing_s() -> float:
	return period_s(standing_m())


## The place of the length whose swing takes half as long as the longest one's.
static func half_place() -> int:
	return roundi(CatchAct.tune().swing_m * 0.75 / tune().step_m)


static func dream_m() -> float:
	return CatchAct.tune().swing_m * 4.0


static func _m(meters: float) -> String:
	return SP811.number(meters, 1)


static func _s(seconds: float, places: int = 1) -> String:
	return SP811.number(seconds, places)


# --- What is written down --------------------------------------------------------
# `value` holds Flip's time in hundredths of a second at first. From "rope" on it is the winch's place
# and, 16 times as much each, either a bit for every length timed so far or the last day on which the bag
# was set to Flip's tune, counted from 1.

## Whether the bag hangs from the winch now. Before, it lies in the net.
static func hung(row: Dictionary) -> bool:
	return row.stage in ["rope", "rule", "dream", "told", "done"]


static func place_of(row: Dictionary) -> int:
	return clampi(int(row.value) % BASE, 0, LENGTHS - 1) if hung(row) else 0


static func was_timed(row: Dictionary, place: int) -> bool:
	return row.stage == "rope" and bool((int(row.value) / BASE) & (1 << place))


static func tuned_today(row: Dictionary) -> bool:
	return row.stage == "done" and int(row.value) / BASE == GameClock.get_day_index() + 1


static func tune_place() -> int:
	var order: Array = tune().tunes
	return order[posmod(GameClock.get_day_index(), order.size())]


## The time one swing should take now, as it is written everywhere.
static func wanted_place(row: Dictionary) -> int:
	return tune_place() if row.stage == "done" else half_place()


static func _wanted_text(row: Dictionary) -> String:
	return _s(period_s(length_m(wanted_place(row))))


# --- The rules -------------------------------------------------------------------

## Near enough to turn the handle.
static func at_winch(farm: Node, who: String) -> bool:
	if not TenSwingsQuest._in_tank(farm, who):
		return false
	var at: Vector3 = CoopWalkers.spot(farm._walkers().area_poses(CircusTank.ID)[who])
	return at.distance_to(WalkArea.get_area(CircusTank.ID).cell_to_world(CircusTank.WINCH)) <= WalkArea.REACH_M + 0.5


## The page comes up where the last reading was taken, so all but the winch works anywhere in the ring.
func place_problem(farm: Node, who: String, at_stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not (offered(farm) or at_stage == "done") or not TenSwingsQuest._in_tank(farm, who):
		return no
	if act == "step":
		return "" if [at_stage, arg] in [["", "talk"], ["told", "serve"]] else no
	if act != "answer":
		return no
	if arg <= -TURN:
		if at_stage not in LOOSE or not at_winch(farm, who):
			return no
		return "" if range(LENGTHS).any(func(place: int) -> bool: return -arg - TURN == place) else no
	if arg < 0.0:
		return "" if at_stage in TIMING else no
	if at_stage not in ASKING or (at_stage != "dream" and arg not in [RIGHT, 1.0, 2.0]):
		return no
	var slip: int = _slip(at_stage, arg)
	return line(_hint(at_stage, slip)) if slip >= 0 and farm.side_state[ID].found & SLIPS[slip] else ""


func step(_farm: Node, row: Dictionary, action: String) -> Dictionary:
	row.stage = {"talk": "asked", "serve": "done"}[action]
	row.value = float(int(row.value) % BASE) if action == "serve" else 0.0
	row.found = 0
	return {"row": row, "line": card(row).lines[0]}


## Which slip an answer is, or -1 for the right one.
static func _slip(at_stage: String, value: float) -> int:
	if at_stage != "dream":
		return int(value) - 1
	if absf(value - dream_m()) <= tune().dream_off_m:
		return -1
	return 0 if absf(value - dream_m() * 0.5) <= tune().dream_off_m else 1


static func _hint(at_stage: String, slip: int) -> String:
	return "%s_wrong_%d" % [at_stage, slip + 1]


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	if value <= -TURN:
		var place: int = int(-value - TURN)
		return {"right": true, "found": row.found, "stage": row.stage, "value": row.value - int(row.value) % BASE + place,
			"line": line("turned", {"m": _m(length_m(place))})}
	if value < 0.0:
		return _reading(row, snappedf(-value, 0.1))  # The watch shows tenths, so tenths are what counts.
	var slip: int = _slip(row.stage, value)
	if slip >= 0:
		return {"right": false, "line": "", "hint": line(_hint(row.stage, slip)), "hint_bit": SLIPS[slip], "value": row.value}
	var next: Dictionary = row.duplicate()
	next.stage = {"why": "rope", "rule": "dream", "dream": "told"}[row.stage]
	next.found = 0
	if row.stage == "why":  # Everybody knows what the longest rope does: Dell was timed on it.
		next.value = float(BASE)
	return {"right": true, "found": 0, "value": next.value, "stage": next.stage, "line": card(next).lines[0]}


static func _reading(row: Dictionary, seconds: float) -> Dictionary:
	var out: Dictionary = {"right": true, "found": row.found, "value": row.value, "stage": row.stage}
	var place: int = place_of(row)
	var flip: bool = row.stage == "asked"
	var real: float = standing_s() if flip else period_s(length_m(place))
	var swings: int = roundi(seconds / real)
	var with: Dictionary = {"s": _s(seconds), "n": SP811.integer(swings), "m": _m(length_m(place)), "t": _wanted_text(row)}
	if swings < 1 or absf(seconds - swings * real) > tune().off_s:
		out.line = TenSwingsQuest.line("between", with)
		return out
	var one: float = seconds / swings
	with.one = _s(one)
	if flip and swings < tune().least:
		out.line = line("only_one" if swings == 1 else "too_few", with)
	elif absf(one - real) > tune().one_off_s:
		out.line = line("uneven_one" if swings == 1 else "uneven", with)
	elif flip:
		out.value = roundf(one * 100.0)
		out.stage = "why"
		out.found = 0
		out.line = line("read_flip", with)
	else:
		_bag_timed(row, place, with, out)
	return out


## The bag was timed well. Says whether that is the swing that is wanted, and if not, which way it is off.
static func _bag_timed(row: Dictionary, place: int, with: Dictionary, out: Dictionary) -> void:
	var wanted: int = wanted_place(row)
	if row.stage == "rope":
		out.value = float(int(row.value) | (BASE << place))
	if place != wanted:
		out.line = line("slow" if place < wanted else "quick", with)
		if row.stage == "rope" and is_equal_approx(length_m(place) * 2.0, CatchAct.tune().swing_m):
			out.line = line("half_rope", with)
	elif row.stage == "rope":
		out.stage = "rule"
		out.found = 0
		out.line = line("found" if with.one == with.t else "found_near", with)
	else:
		out.line = line("in_tune" if with.one == with.t else "in_tune_near", with)
		if not tuned_today(row):
			out.value = float((GameClock.get_day_index() + 1) * BASE + place)
			out.lab_xp = int(tune().tune_xp)


# --- The stopwatch and the winch ---------------------------------------------------

static func job(row: Dictionary) -> String:
	return line("job_" + row.stage, {"t": _wanted_text(row)}) if row.stage in TIMING else ""


## What Zaza reads for players who have the mini-games off: a few swings, pressed a tenth late.
static func zaza_s(row: Dictionary) -> float:
	var flip: bool = row.stage == "asked"
	var one: float = standing_s() if flip else period_s(length_m(place_of(row)))
	return snappedf(one * (tune().least if flip else tune().zaza_swings), 0.1) + 0.1


static func chat(at_stage: String) -> Array:
	var out: Array = []
	for when: float in tune().chat if at_stage == "asked" else []:
		out.append([when, line("chat_%d" % out.size())])
	return out


## What the plate by the winch's keys says: the length, and the time of a swing once that was found out.
static func rope_text(row: Dictionary) -> String:
	var place: int = place_of(row)
	return line("length_timed" if was_timed(row, place) else "length", {"m": _m(length_m(place)), "s": _s(period_s(length_m(place)))})


# --- The page --------------------------------------------------------------------

static func _so_far(row: Dictionary) -> String:
	var all: Array[String] = []
	for place: int in LENGTHS:
		if was_timed(row, place):
			all.append(line("length_timed", {"m": _m(length_m(place)), "s": _s(period_s(length_m(place)))}))
	return line("so_far", {"list": "; ".join(all)})


static func card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_step"}
	match row.stage:
		"":
			page.lines = [line("intro"), line("before")]
			page.choices = {"talk": line("start")}
		"asked":
			page.lines = [line("how"), line("ends")]
		"why":
			page.lines = [line("saw", {"one": _s(row.value / 100.0)}), line("question_why")]
		"rope":
			page.lines = [line("middle", {"m": _m(standing_m())}), line("half"), line("winch"), _so_far(row)]
		"rule":
			page.lines = [line("both"), line("question_rule")]
		"dream":
			page.lines = [line("rule"), line("slowest"), line("question_dream")]
			page.unit = line("unit")
		"told":
			page.lines = [line("roof"), line("taller")]
			page.choices = {"serve": line("say")}
		"done":
			page.lines = [line("counts"), line("tune_done" if tuned_today(row) else "tune", {"t": _wanted_text(row)})]
	page.cost = row.stage in ASKING
	if not page.cost:
		return page
	page.action = &"side_answer"
	# A wrong answer leaves its reason on the page. A wrong choice also leaves the list.
	for i: int in SLIPS.size():
		if row.found & SLIPS[i]:
			page.explanation = line(_hint(row.stage, i))
			page.lines.append(page.explanation)
	if row.stage != "dream":
		for pick: int in tune().order[row.stage]:
			if pick == 0 or not row.found & SLIPS[pick - 1]:
				page.choices[float(pick)] = line("%s_pick_%d" % [row.stage, pick])
	return page
