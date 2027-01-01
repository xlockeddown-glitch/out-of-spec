class_name FifteenSwingsQuest
extends SideRules
## "Fifteen Swings" (slice 1034): the opening number of the show, fifteen paper lanterns on fifteen
## ropes. In 120 s the first lantern makes 15 swings, the next one 16, and the last one 29, so they start
## in one line, fall apart into waves, and stand in straight lines again after 30, 60, 90 and 120 s.
## The player works out the last rope and the middle one, pulls them off the winch, cuts them, sees how
## many swings they make, and then gives Gus the sign for every straight line.
##
## Numbers below zero are never answers. They are minus the seconds since the lanterns were let go,
## minus CUT, a thousand times the lantern and the rope's length in cm, or minus LET_GO. None costs time.
## `wait_until` holds the day, with its fraction, when the lanterns' time was 0. Nobody waits for it: it is
## there for whoever comes in while they swing.

const ID := "fifteen_swings"
const CUT: float = 100000.0
const LET_GO: float = 300000.0
const RIGHT := 0.0
const LANTERNS: int = 15
const LAST: int = 15
const MIDDLE: int = 8
## The ropes the player cuts, in this order. Everybody knows the first lantern's: Bruno hangs on one.
const TO_CUT: Array[int] = [LAST, MIDDLE]
## Bits of `found`: wrong answers on this page, and from SIGN on the signs that Gus has.
const SLIPS: Array[int] = [2, 4, 8]
const SIGN: int = 16
const ASKING: Array[String] = ["asked", "why"]
const SIGNING: Array[String] = ["all", "done"]
## Where each step leads. SideCase knows these four words for a step and no others.
const STEPS: Dictionary[String, Dictionary] = {"": {"talk": "asked"}, "cut": {"play": "swing"},
	"swing": {"talk": "cut", "open": "all"}, "told": {"serve": "done"}}
## At "cut" and "swing", `value` holds the last rope times this, and the middle one, both in cm.
const PAIR: int = 1000
## At "all", `value` counts how often the lanterns were let go. At "done" it holds that count (up to 3),
## the day's two signs, whether the day was paid, and the day counted from 1, each in its own place.
const TIMES: int = 4
const PAID: int = 16
const BASE: int = 32


func stages() -> Array[String]:
	return ["asked", "cut", "swing", "all", "why", "told", "done"]


func costs(value: float) -> bool:
	return value >= 0.0


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "fifteen_swings_tuning")


static func line(key: String, with: Dictionary = {}) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	return words.format(with) if words.contains("{") else words


static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)


static func row_of(farm: Node) -> Dictionary:
	return farm.side_state.get(ID, SideCase.EMPTY)


# --- Ropes and swings ------------------------------------------------------------

## How many swings lantern 1 to 15 makes before they all stand in one line again.
static func swings(lantern: int) -> int:
	return int(tune().least) + lantern - 1


## How long one swing of it may take.
static func swing_s(lantern: int) -> float:
	return tune().span_s / swings(lantern)


## The rope that does it, from the hook to the middle of the lantern.
static func rope_m(lantern: int) -> float:
	return pow(swing_s(lantern) / StandUpQuest.period_s(1.0), 2)


## How many swings a rope of this length makes in that time.
static func made(meters: float) -> float:
	return tune().span_s / StandUpQuest.period_s(meters)


static func fits(lantern: int, meters: float) -> bool:
	return absf(made(meters) - swings(lantern)) <= tune().off_swings


## The length that was cut for it, or 0.
static func cut_m(row: Dictionary, lantern: int) -> float:
	if row.stage not in ["cut", "swing"]:
		return 0.0
	return (int(row.value) / PAIR if lantern == LAST else int(row.value) % PAIR) / 100.0


## The lantern that still needs a rope, or 0.
static func next_cut(row: Dictionary) -> int:
	for lantern: int in TO_CUT if row.stage == "cut" else []:
		if cut_m(row, lantern) == 0.0:
			return lantern
	return 0


static func both_fit(row: Dictionary) -> bool:
	return TO_CUT.all(func(lantern: int) -> bool: return fits(lantern, cut_m(row, lantern)))


## Every lantern that hangs now, and on how much rope.
static func hung(row: Dictionary) -> Dictionary[int, float]:
	var out: Dictionary[int, float] = {}
	if row.stage in ["cut", "swing"]:
		out[1] = rope_m(1)
		for lantern: int in TO_CUT:
			if cut_m(row, lantern) > 0.0:
				out[lantern] = cut_m(row, lantern)
	elif row.stage in ["all", "why", "told", "done"]:
		for lantern: int in range(1, LANTERNS + 1):
			out[lantern] = rope_m(lantern)
	return out


static func _s(seconds: float) -> String:
	return SP811.number(seconds, 1)


static func _m(meters: float) -> String:
	return SP811.number(meters, 2)


# --- The signs -------------------------------------------------------------------

## When the lanterns stand in straight lines, as far as Gus wants to know now.
static func signs(row: Dictionary) -> Array:
	return tune().day_signs if row.stage == "done" else tune().signs


## The signs he has, one bit each.
static func given(row: Dictionary) -> int:
	if row.stage == "all":
		return row.found / SIGN
	return (int(row.value) / TIMES) % 4 if row.stage == "done" and int(row.value) / BASE == _today() else 0


static func _today() -> int:
	return GameClock.get_day_index() + 1


static func practiced_today(row: Dictionary) -> bool:
	return row.stage == "done" and int(row.value) / BASE == _today() and bool(int(row.value) & PAID)


## The signs that he doesn't have.
static func not_given(row: Dictionary) -> Array[float]:
	var out: Array[float] = []
	for i: int in signs(row).size():
		if not given(row) & (1 << i):
			out.append(signs(row)[i])
	return out


## The signs that the next run is for. If he has them all, it is for all of them again.
static func missing(row: Dictionary) -> Array[float]:
	var out: Array[float] = not_given(row)
	if out.is_empty():
		out.assign(signs(row))
	return out


## When the lanterns are let go, and how long they swing. Once Gus has some of the signs, it starts
## shortly before the first one that he missed.
static func run_of(row: Dictionary) -> Vector2:
	if row.stage == "swing":
		return Vector2(0.0, tune().span_s)
	var left: Array[float] = missing(row)
	var fresh: bool = given(row) == 0 or left.size() == signs(row).size()
	return Vector2(0.0 if fresh else maxf(left[0] - tune().lead_s, 0.0), left[-1] + tune().after_s)


## The day when the lanterns' time is 0, if they are let go now.
static func _day_of_zero(row: Dictionary) -> float:
	return maxf(GameClock.elapsed_days - run_of(row).x / maxf(GameClock.seconds_per_day, 1.0), 0.0)


## How far the lanterns' time is now, by the farm's clock, or INF while they hang still. The time in which
## they are held before they are let go is in it.
static func under_way_s(row: Dictionary) -> float:
	if row.wait_until <= 0.0 or not (row.stage == "swing" or row.stage in SIGNING):
		return INF
	var out: float = (GameClock.elapsed_days - row.wait_until) * GameClock.seconds_per_day
	return out if out < run_of(row).y else INF


# --- The rules -------------------------------------------------------------------

## The ropes are pulled across the ring, and the page comes up where the last sign was given, so all of it
## works anywhere in the ring.
func place_problem(farm: Node, who: String, at_stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not (offered(farm) or at_stage == "done") or not TenSwingsQuest._in_tank(farm, who):
		return no
	var row: Dictionary = farm.side_state[ID]
	if act == "step":
		if not STEPS.get(at_stage, {}).has(arg):
			return no
		if at_stage == "cut" and next_cut(row) != 0:
			return line("still_to_cut")
		return no if at_stage == "swing" and (arg == "open") != both_fit(row) else ""
	if act != "answer":
		return no
	if arg == -LET_GO:
		return "" if at_stage in SIGNING else no
	if arg <= -CUT:
		var cm: int = int(-arg - CUT) % PAIR
		var lantern: int = int(-arg - CUT) / PAIR
		var whole: bool = -arg - CUT == cm + lantern * PAIR
		return "" if at_stage == "cut" and whole and lantern > 0 and lantern == next_cut(row) and cm >= shortest_cm() and cm <= longest_cm() else no
	if arg < 0.0:
		return "" if at_stage in SIGNING else no
	if at_stage not in ASKING or (at_stage == "why" and arg not in [RIGHT, 1.0, 2.0]):
		return no
	var slip: int = _slip(at_stage, arg)
	return line(_hint(at_stage, slip)) if slip >= 0 and row.found & SLIPS[slip] else ""


static func shortest_cm() -> int:
	return roundi(tune().shortest_m * 100.0)


static func longest_cm() -> int:
	return roundi(tune().longest_m * 100.0)


func step(_farm: Node, row: Dictionary, action: String) -> Dictionary:
	if action == "talk" and row.stage == "swing":  # A rope that fits stays up.
		row.value = float((int(row.value) / PAIR * PAIR if fits(LAST, cut_m(row, LAST)) else 0)
			+ (int(row.value) % PAIR if fits(MIDDLE, cut_m(row, MIDDLE)) else 0))
	elif action != "play":
		row.value = 0.0
	row.stage = STEPS[row.stage][action]
	row.found = 0
	row.wait_until = _day_of_zero(row) if action == "play" else 0.0
	return {"row": row, "line": card(row).lines[0]}


## Which slip an answer is, or -1 for the right one.
static func _slip(at_stage: String, value: float) -> int:
	if at_stage == "why":
		return int(value) - 1
	if absf(value - swing_s(LAST)) <= tune().answer_off_s:
		return -1
	if absf(value - 1.0 / swing_s(LAST)) <= 0.01:
		return 0
	return 1 if absf(value - swing_s(1)) <= 0.1 else 2


static func _hint(at_stage: String, slip: int) -> String:
	return "%s_wrong_%d" % [at_stage, slip + 1]


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var out: Dictionary = {"right": true, "found": row.found, "value": row.value, "stage": row.stage, "line": ""}
	if value == -LET_GO:
		_let_go(row, out)
	elif value <= -CUT:
		var cm: int = int(-value - CUT) % PAIR
		var lantern: int = int(-value - CUT) / PAIR
		out.value = row.value + cm * (PAIR if lantern == LAST else 1)
		out.line = line("cut_last" if lantern == LAST else "cut_middle", {"m": _m(cm / 100.0)})
	elif value < 0.0:
		_sign(row, snappedf(-value, 0.1), out)
	else:
		var slip: int = _slip(row.stage, value)
		if slip >= 0:
			return {"right": false, "line": "", "hint": line(_hint(row.stage, slip)), "hint_bit": SLIPS[slip], "value": row.value}
		out.stage = "cut" if row.stage == "asked" else "told"
		out.value = 0.0
		out.found = 0
		out.line = line("right_" + row.stage)
	return out


## Everybody sees the lanterns go because the count changes.
static func _let_go(row: Dictionary, out: Dictionary) -> void:
	out.line = line("away")
	if row.stage == "all":
		out.value = float((int(row.value) + 1) % BASE)
	else:
		var keeps: int = _this_day(row)
		if given(row) == 3:
			keeps -= 3 * TIMES
		out.value = float(keeps - keeps % TIMES + (keeps + 1) % TIMES)
	out.wait_until = _day_of_zero(row.merged({"value": out.value}, true))


## What is saved after the quest, without yesterday's signs. The count goes on, or nobody would see the
## lanterns go when today's first try has the number of yesterday's last one.
static func _this_day(row: Dictionary) -> int:
	return int(row.value) if int(row.value) / BASE == _today() else _today() * BASE + int(row.value) % TIMES


## Somebody gave Gus a sign this many seconds after the lanterns were let go.
static func _sign(row: Dictionary, seconds: float, out: Dictionary) -> void:
	var at: Array = signs(row)
	var near: int = 0
	for i: int in at.size():
		if absf(at[i] - seconds) < absf(at[near] - seconds):
			near = i
	var off: float = seconds - at[near]
	if absf(off) > tune().sign_off_s:
		out.line = line("not_now" if absf(off) > tune().near_s else "late" if off > 0.0 else "early")
		return
	if given(row) & (1 << near):
		out.line = line("had_it")
		return
	out.line = line("sign_" + kind(at[near]))
	var have: int = given(row) | (1 << near)
	var all: bool = have == (1 << at.size()) - 1
	if row.stage == "all":
		out.found = have * SIGN
		if all:
			out.stage = "why"
			out.value = 0.0
			out.found = 0
		return
	var today: int = _this_day(row)
	out.value = float(today - given(row) * TIMES + have * TIMES)
	if all and not practiced_today(row):
		out.value += PAID
		out.lab_xp = int(tune().day_xp)
		out.line = line("practice_done")


## What the lanterns look like at a sign: three lines, two lines or one.
static func kind(at_s: float) -> String:
	var part: float = at_s / tune().span_s
	return "line" if is_equal_approx(part, 1.0) else "two" if is_equal_approx(part, 0.5) else "three"


# --- The page --------------------------------------------------------------------

static func card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_step", "cost": row.stage in ASKING}
	match row.stage:
		"":
			page.lines = [line("intro"), line("before")]
			page.choices = {"talk": line("start")}
		"asked":
			page.lines = [line("first"), line("more"), line("question_asked")]
			page.unit = line("unit")
		"cut":
			page.lines = [line("quarter"), line("winch"), line("numbers")]
			for lantern: int in TO_CUT:
				if cut_m(row, lantern) > 0.0:
					page.lines.append(line("cut_last" if lantern == LAST else "cut_middle", {"m": _m(cut_m(row, lantern))}))
			if next_cut(row) == 0:
				page.lines = page.lines.slice(3) + [line("both_hang")]
				page.choices = {"play": line("let_go")}
		"swing":
			var good: bool = both_fit(row)
			page.lines = [line("photo_good" if good else "photo_bad")]
			for lantern: int in TO_CUT:
				page.lines.append(_made_text(row, lantern))
			if not good:
				page.lines.append(line("square"))
			page.choices = {"open": line("hang_all")} if good else {"talk": line("cut_again")}
		"all":
			page.lines = [line("all_hang"), line("teach"), line("straight")]
			if given(row) > 0:
				page.lines.append(line("has_some", {"n": SP811.integer(signs(row).size() - missing(row).size()), "all": SP811.integer(signs(row).size())}))
		"why":
			page.lines = [line("red"), line("question_why")]
			for pick: int in tune().order.why:
				if pick == 0 or not row.found & SLIPS[pick - 1]:
					page.choices[float(pick)] = line("why_pick_%d" % pick)
		"told":
			page.lines = [line("half"), line("opening"), line("bruno")]
			page.choices = {"serve": line("say")}
		"done":
			page.lines = [line("opens"), line("practiced" if practiced_today(row) else "practice")]
	if page.cost:
		page.action = &"side_answer"
		# A wrong answer leaves its reason on the page.
		for i: int in SLIPS.size():
			if row.found & SLIPS[i]:
				page.explanation = line(_hint(row.stage, i))
				page.lines.append(page.explanation)
	return page


## How many swings the player's rope made, and what that means for it.
static func _made_text(row: Dictionary, lantern: int) -> String:
	var meters: float = cut_m(row, lantern)
	var with: Dictionary = {"m": _m(meters), "n": _s(made(meters)), "all": SP811.integer(swings(lantern))}
	var how: String = "fits" if fits(lantern, meters) else "long" if made(meters) < swings(lantern) else "short"
	# Halfway between the two ropes isn't halfway between the two numbers of swings.
	if lantern == MIDDLE and absf(meters - (rope_m(1) + rope_m(LAST)) * 0.5) < tune().halfway_off_m:
		how = "halfway"
	return line("%s_%s" % ["last" if lantern == LAST else "middle", how], with)
