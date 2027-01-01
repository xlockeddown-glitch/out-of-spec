class_name TenSwingsQuest
extends SideRules
## "Ten Swings" (slice 1031): how long does one swing take on Mars? The player times it by hand, finds
## that three tries don't agree, times ten swings in one go instead, and then does the same for Bruno,
## who weighs twice as much. Afterwards one of the family warms up every day and can be timed for practice.
##
## A reading comes in as a negative number of seconds, so one that arrives late is never taken for an
## answer to the question that has come up since. A reading never costs time, however far off it is.

const ID := "ten_swings"
const TEN: int = 10
const SINGLES: int = 3
const RIGHT := 0.0
## Bits of `found`. HELP: the player lost count once, so Flip counts along. SLIPS: wrong answers given on this page.
const HELP: int = 1
const SLIPS: Array[int] = [2, 4]
## How many swings each timing stage wants.
const TIMING: Dictionary[String, int] = {"asked": 1, "ten": TEN, "heavy": TEN}
const ASKING: Array[String] = ["ones", "divide", "why", "both"]
const WARMERS: Array[String] = ["flip", "dell", "bruno"]


func stages() -> Array[String]:
	return ["asked", "ones", "ten", "divide", "why", "heavy", "both", "told", "done"]


## Only a wrong answer takes an hour. A stopwatch may be stopped at any time of night.
func costs(value: float) -> bool:
	return value >= 0.0


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "ten_swings_tuning")


static func line(key: String, with: Dictionary = {}) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	return words.format(with) if words.contains("{") else words


static func swing_s() -> float:
	return CatchAct.period_s(CatchAct.tune().swing_m, tune().gentle_deg)


## The same swing today: shorter ropes, if that is what the family chose in "Gus Learns to Wait".
static func warm_s(farm: Node) -> float:
	return GusWaitsQuest.beat_s(GusWaitsQuest.row_of(farm))


static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)


static func stage(farm: Node) -> String:
	return farm.side_state.get(ID, SideCase.EMPTY).stage


## Who swings gently in the tank at this point: nobody before the player has the stopwatch.
static func swingers(row: Dictionary) -> Array[String]:
	if row.stage == "done":
		return [warmer()]
	if row.stage == "":
		return []
	if row.stage in ["heavy", "both", "told"]:
		return ["dell", "bruno"]
	return ["dell"]


static func warmer() -> String:
	return WARMERS[posmod(GameClock.get_day_index(), WARMERS.size())]


# --- What is written down --------------------------------------------------------
# `value` holds the readings in tenths of a second, two digits each. First the single swings. Then how
# far apart those were, Dell's ten and Bruno's ten, the last two counted from `ten_from_s`.

static func singles(row: Dictionary) -> Array[int]:
	var out: Array[int] = []
	var left: int = int(row.value)
	while left > 0:
		out.push_front(left % 100)
		left /= 100
	return out


static func apart_s(row: Dictionary) -> float:
	if row.stage in ["asked", "ones"]:
		var all: Array[int] = singles(row)
		return (all.max() - all.min()) / 10.0
	return int(row.value) / 10000 / 10.0


## The time for all ten swings.
static func ten_s(row: Dictionary, bruno: bool) -> float:
	return tune().ten_from_s + (int(row.value) if bruno else int(row.value) / 100) % 100 / 10.0


## How far apart one of Dell's swings and one of Bruno's came out.
static func gap_s(row: Dictionary) -> float:
	return snappedf(absf(ten_s(row, false) - ten_s(row, true)) / TEN, 0.01)


## The two times never come out exactly alike by hand. Says how little that is.
static func _close(row: Dictionary) -> String:
	var gap: float = gap_s(row)
	if gap == 0.0:
		return line("no_gap")
	return line("gap" if apart_s(row) >= gap * 2.0 else "gap_hand", figures(row))


static func _tenths(seconds: float) -> int:
	return roundi(seconds * 10.0)


static func seconds_text(seconds: float, places: int = 1) -> String:
	return SP811.number(seconds, places)


## Everything the lines may name.
static func figures(row: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	if row.stage in ["asked", "ones"]:
		var all: Array[int] = singles(row)
		for i: int in all.size():
			out["abc"[i]] = seconds_text(all[i] / 10.0)
		if all.size() == SINGLES:
			out.apart = seconds_text(apart_s(row))
	elif row.stage not in ["", "ten", "done"]:
		out = {"apart": seconds_text(apart_s(row)), "ten": seconds_text(ten_s(row, false)), "gap": seconds_text(gap_s(row), 2),
			"dell": seconds_text(ten_s(row, false) / TEN, 2), "bruno": seconds_text(ten_s(row, true) / TEN, 2)}
	return out


# --- The rules -------------------------------------------------------------------

static func _in_tank(farm: Node, who: String) -> bool:
	return who not in farm._in_transit and not farm.is_camping(who) \
		and not farm._walkers().area_poses(CircusTank.ID).get(who, []).is_empty()


## Everything works from anywhere in the ring, because the page comes up where the last reading was taken.
func place_problem(farm: Node, who: String, at_stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not (offered(farm) or at_stage == "done") or not _in_tank(farm, who):
		return no
	if act == "answer" and arg < 0.0:
		return "" if TIMING.has(at_stage) or at_stage == "done" else no
	if act == "step":
		return "" if [at_stage, arg] in [["", "talk"], ["told", "serve"]] else no
	if act != "answer" or at_stage not in ASKING:
		return no
	var row: Dictionary = farm.side_state[ID]
	if at_stage != "divide" and arg not in [RIGHT, 1.0, 2.0]:
		return no
	var slip: int = _slip(row, arg)
	return _hint(row, slip) if slip >= 0 and row.found & SLIPS[slip] else ""


func step(_farm: Node, row: Dictionary, action: String) -> Dictionary:
	row.stage = {"talk": "asked", "serve": "done"}[action]
	row.value = 0.0
	row.found = 0
	return {"row": row, "line": card(row).lines[0]}


## Which slip an answer is, or -1 for the right one.
static func _slip(row: Dictionary, value: float) -> int:
	if row.stage != "divide":
		return int(value) - 1
	var one: float = ten_s(row, false) / TEN
	if absf(value - one) <= tune().divide_off_s:
		return -1
	return 0 if absf(value - one * TEN) <= tune().near_off_s else 1


static func _hint(row: Dictionary, slip: int) -> String:
	return line("%s_wrong_%d" % [row.stage, slip + 1], figures(row))


func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	if value < 0.0:
		# The watch shows tenths, so tenths are what counts.
		var seconds: float = snappedf(-value, 0.1)
		return _warm_up(row, seconds, warm_s(farm)) if row.stage == "done" else _reading(row, seconds)
	var slip: int = _slip(row, value)
	if slip >= 0:
		return {"right": false, "line": "", "hint": _hint(row, slip), "hint_bit": SLIPS[slip], "value": row.value}
	var next: Dictionary = row.duplicate()
	if row.stage == "ones":
		next.value = float(_tenths(apart_s(row)) * 10000)
	next.stage = {"ones": "ten", "divide": "why", "why": "heavy", "both": "told"}[row.stage]
	next.found = 0
	return {"right": true, "found": 0, "value": next.value, "stage": next.stage, "line": card(next).lines[0]}


static func _reading(row: Dictionary, seconds: float) -> Dictionary:
	var out: Dictionary = {"right": true, "found": row.found, "value": row.value, "stage": row.stage}
	var wanted: int = TIMING[row.stage]
	if absf(seconds - wanted * swing_s()) > (tune().one_off_s if wanted == 1 else tune().ten_off_s):
		out.line = _miscounted(seconds, wanted)
		if wanted == TEN and roundi(seconds / swing_s()) != TEN:
			out.found |= HELP
		return out
	var with: Dictionary = {"s": seconds_text(seconds)}
	if wanted == 1:
		var done: int = singles(row).size() + 1
		out.value = row.value * 100.0 + _tenths(seconds)
		out.line = line("read_%d" % done, with)
		if done == SINGLES:
			out.stage = "ones"
		return out
	var tenths: int = _tenths(seconds - tune().ten_from_s)
	out.value = row.value + (tenths * 100 if row.stage == "ten" else tenths)
	out.stage = "divide" if row.stage == "ten" else "both"
	out.found = 0
	out.line = line("read_ten", with)
	return out


## Says what the stopwatch really caught, when it isn't what was wanted.
static func _miscounted(seconds: float, wanted: int) -> String:
	var swings: float = seconds / swing_s()
	var whole: int = roundi(swings)
	var with: Dictionary = {"s": seconds_text(seconds), "n": SP811.integer(whole)}
	if wanted == 1 and absf(swings - 0.5) < 0.2:
		return line("half", with)
	if absf(seconds - whole * swing_s()) > tune().near_off_s or whole < 1:
		return line("between", with)
	if whole == wanted:
		return line("near_one" if wanted == 1 else "near_ten", with)
	if whole == 1:
		return line("just_one", with)
	if whole == wanted - 1:
		return line("one_short", with)
	return line("one_over" if whole == wanted + 1 and wanted == TEN else "other_count", with)


# --- Every day afterwards ----------------------------------------------------------
# `value` is now the last day a warm-up was timed well, counted from 1.

static func timed_today(row: Dictionary) -> bool:
	return row.stage == "done" and int(row.value) == GameClock.get_day_index() + 1


static func _warm_up(row: Dictionary, seconds: float, swing: float) -> Dictionary:
	var out: Dictionary = {"right": true, "found": row.found, "value": row.value, "stage": "done"}
	var whole: int = roundi(seconds / swing)
	if whole < 1 or absf(seconds - whole * swing) > tune().near_off_s:
		out.line = line("between", {"s": seconds_text(seconds)})
		return out
	var one: float = seconds / whole
	var with: Dictionary = {"n": SP811.integer(whole), "s": seconds_text(seconds), "one": seconds_text(one, 2)}
	var good: bool = absf(one - swing) <= tune().warm_off_s
	if good:
		out.line = line("warm_one" if whole == 1 else "warm_good", with)
	else:
		out.line = line("warm_more_one" if whole == 1 else "warm_more", with)
	if good and not timed_today(row):
		out.value = float(GameClock.get_day_index() + 1)
		out.lab_xp = int(tune().warm_xp)
	return out


# --- The stopwatch -----------------------------------------------------------------

static func may_time(row: Dictionary) -> bool:
	return TIMING.has(row.stage) or row.stage == "done"


## What Zaza reads when she holds the stopwatch, for players who have switched the mini-games off.
## Her hand isn't perfect either, so her three single readings differ as well.
static func zaza_s(row: Dictionary, swing: float = swing_s()) -> float:
	if row.stage == "done":
		return snappedf(tune().zaza.done[0] * swing / swing_s(), 0.1)
	var reads: Array = tune().zaza[row.stage]
	return reads[mini(singles(row).size(), reads.size() - 1) if row.stage == "asked" else 0]


## What there is to time now.
static func job(row: Dictionary) -> String:
	if not may_time(row):
		return ""
	var with: Dictionary = {"n": SP811.integer(singles(row).size() + 1)} if row.stage == "asked" else {}
	return line("job_" + (warmer() if row.stage == "done" else row.stage), with)


## [seconds, words] said while a long timing runs.
static func chat(at_stage: String) -> Array:
	return tune().chat.get(at_stage, []).map(func(when: float) -> Array:
		return [when, line("chat_%s_%d" % [at_stage, tune().chat[at_stage].find(when)])])


# --- The page --------------------------------------------------------------------

static func card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_step"}
	var with: Dictionary = figures(row)
	match row.stage:
		"":
			page.lines = [line("intro"), line("gentle")]
			page.choices = {"talk": line("start")}
		"asked":
			page.lines = [line("how"), line("three")]
			var all: Array[int] = singles(row)
			if not all.is_empty():
				page.lines.append(line("so_far_%d" % all.size(), with))
		"ones":
			page.lines = [line("all_same" if apart_s(row) == 0.0 else "all_three", with), line("question_ones")]
		"ten":
			page.lines = [line("agreed"), line("count"), line("counted" if row.found & HELP else "takes")]
		"divide":
			page.lines = [line("says", with), line("question_divide")]
			page.unit = line("unit")
		"why":
			page.lines = [line("one_is", with), line("question_why")]
		"heavy":
			page.lines = [line("shared"), line("bruno"), line("counted" if row.found & HELP else "together")]
		"both":
			page.lines = [line("two_answers", with), _close(row), line("question_both")]
		"told":
			page.lines = [line("weight"), line("glad")]
			page.choices = {"serve": line("say")}
		"done":
			page.lines = [line("earth"), line("think"), line("warm_done" if timed_today(row) else "warm_" + warmer())]
	page.cost = row.stage in ASKING
	if not page.cost:
		return page
	page.action = &"side_answer"
	# A wrong answer leaves its reason on the page. A wrong choice also leaves the list.
	for i: int in SLIPS.size():
		if row.found & SLIPS[i]:
			page.explanation = _hint(row, i)
			page.lines.append(page.explanation)
	if row.stage != "divide":
		for pick: int in tune().order[row.stage]:
			if pick == 0 or not row.found & SLIPS[pick - 1]:
				page.choices[float(pick)] = line("%s_pick_%d" % [row.stage, pick])
	return page
