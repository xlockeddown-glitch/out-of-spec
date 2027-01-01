class_name GusWaitsQuest
extends SideRules
## "Gus Learns to Wait" (slice 1033): the drummer's tape still counts the act at the speed of Earth, a beat
## every 4.9 s, while a swing on the same ropes takes 8.0 s here. The player times his drum, works out
## where that leaves Bruno, and then settles how the family flies from now on: on shorter ropes that fit
## the old beat, or on the old ropes to a slower beat that Gus is taught. Then Bruno catches Dell.
##
## Numbers below zero are never answers. They are minus the seconds on the stopwatch, minus the seconds
## between the first and the last sign for Gus, or minus TURN and the winch's new place. None costs time.

const ID := "gus_learns_to_wait"
const TURN: float = 100000.0
const RIGHT := 0.0
## Bits of `found`. SLIPS: wrong answers given on this page. SHORT: the family chose the shorter ropes.
const SLIPS: Array[int] = [2, 4]
const SHORT: int = 8
const ASKING: Array[String] = ["why"]
const SIGNING: Array[String] = ["beat", "done"]
## The winch's places, numbered from the longest rope down.
const LENGTHS: int = 13
const BASE: int = 16
## Where each step leads. SideCase knows these four words for a step and no others.
const STEPS: Dictionary[String, Dictionary] = {"": {"talk": "asked"}, "choose": {"open": "cut", "play": "beat"},
	"cut": {"talk": "choose"}, "beat": {"talk": "choose"}, "ready": {"play": "caught"}, "caught": {"serve": "done"}}


func stages() -> Array[String]:
	return ["asked", "why", "choose", "cut", "beat", "ready", "caught", "done"]


func costs(value: float) -> bool:
	return value >= 0.0


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "gus_tuning")


static func line(key: String, with: Dictionary = {}) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	return words.format(with) if words.contains("{") else words


static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)


static func row_of(farm: Node) -> Dictionary:
	return farm.side_state.get(ID, SideCase.EMPTY)


## Whether Gus has come to Mars.
static func here(farm: Node) -> bool:
	return offered(farm) or row_of(farm).stage != ""


# --- Lengths and times -----------------------------------------------------------

static func length_m(place: int) -> float:
	return tune().long_m - place * tune().step_m


## The place of the rope that swings as fast as Gus drums.
static func drum_place() -> int:
	return roundi((tune().long_m - (CatchAct.tune().swing_m - tune().short_rig.cut_m)) / tune().step_m)


## Whether the flyers and Bruno have the shorter ropes now.
static func hung_short(row: Dictionary) -> bool:
	return bool(row.found & SHORT) and row.stage in ["ready", "caught", "done"]


## How long Bruno takes for one swing now, and so how long Gus has to wait from beat to beat.
static func beat_s(row: Dictionary) -> float:
	return StandUpQuest.period_s(length_m(drum_place())) if hung_short(row) else TenSwingsQuest.swing_s()


static func _m(meters: float) -> String:
	return SP811.number(meters, 2)


static func _s(seconds: float) -> String:
	return SP811.number(seconds, 1)


# --- What is written down --------------------------------------------------------
# `value` holds the time between two beats in hundredths of a second at "why". At "cut" it is the winch's
# place, and 16 times as much each, a bit for every length timed so far. At "done" it is the last day on
# which Gus practiced, counted from 1 and times 16, and how many times he has, so that everybody in the
# tank sees each catch.

static func place_of(row: Dictionary) -> int:
	return clampi(int(row.value) % BASE, 0, LENGTHS - 1) if row.stage == "cut" else 0


static func was_timed(row: Dictionary, place: int) -> bool:
	return row.stage == "cut" and bool((int(row.value) / BASE) & (1 << place))


static func practiced_today(row: Dictionary) -> bool:
	return row.stage == "done" and int(row.value) / BASE == GameClock.get_day_index() + 1


## Who lets go for Bruno today.
static func flyer() -> String:
	var all: Array = tune().flyers
	return all[posmod(GameClock.get_day_index(), all.size())]


# --- The rules -------------------------------------------------------------------

## The page comes up where the last reading was taken, so all but the winch works anywhere in the ring.
func place_problem(farm: Node, who: String, at_stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not (offered(farm) or at_stage == "done") or not TenSwingsQuest._in_tank(farm, who):
		return no
	if act == "step":
		return "" if STEPS.get(at_stage, {}).has(arg) else no
	if act != "answer":
		return no
	if arg <= -TURN:
		if at_stage != "cut" or not StandUpQuest.at_winch(farm, who):
			return no
		return "" if range(LENGTHS).any(func(place: int) -> bool: return -arg - TURN == place) else no
	if arg < 0.0:
		return "" if at_stage in ["asked", "cut"] + SIGNING else no
	if at_stage not in ASKING or arg not in [RIGHT, 1.0, 2.0]:
		return no
	var slip: int = int(arg) - 1
	return line(_hint(slip)) if slip >= 0 and farm.side_state[ID].found & SLIPS[slip] else ""


func step(_farm: Node, row: Dictionary, action: String) -> Dictionary:
	row.stage = STEPS[row.stage][action]
	row.value = 0.0
	row.found &= SHORT
	return {"row": row, "line": card(row).lines[0]}


static func _hint(slip: int) -> String:
	return "why_wrong_%d" % (slip + 1)


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var out: Dictionary = {"right": true, "found": row.found, "value": row.value, "stage": row.stage}
	if value <= -TURN:
		var place: int = int(-value - TURN)
		out.value = row.value - int(row.value) % BASE + place
		out.line = StandUpQuest.line("turned", {"m": _m(length_m(place))})
		return out
	if value < 0.0:
		# The watch shows tenths, so tenths are what counts.
		var seconds: float = snappedf(-value, 0.1)
		if row.stage in SIGNING:
			_signs(row, seconds, out)
		else:
			_reading(row, seconds, out)
		return out
	var slip: int = int(value) - 1
	if slip >= 0:
		return {"right": false, "line": "", "hint": line(_hint(slip)), "hint_bit": SLIPS[slip], "value": row.value}
	_go_to("choose", row, out)
	out.line = line("right")
	return out


static func _go_to(next: String, row: Dictionary, out: Dictionary) -> void:
	out.stage = next
	out.value = 0.0
	out.found = row.found & SHORT


## The drum at "asked", or the test bag at "cut".
static func _reading(row: Dictionary, seconds: float, out: Dictionary) -> void:
	var drum: bool = row.stage == "asked"
	var place: int = place_of(row)
	var real: float = tune().drum_s if drum else StandUpQuest.period_s(length_m(place))
	var many: int = roundi(seconds / real)
	var with: Dictionary = {"s": _s(seconds), "n": SP811.integer(many), "m": _m(length_m(place)), "t": _s(tune().drum_s)}
	if many < 1 or absf(seconds - many * real) > tune().off_s:
		out.line = line("between", with) if drum else TenSwingsQuest.line("between", with)
		return
	var one: float = seconds / many
	with.one = _s(one)
	if drum and many < tune().least:
		out.line = line("only_one" if many == 1 else "too_few", with)
	elif not drum and absf(one - real) > tune().one_off_s:
		out.line = StandUpQuest.line("uneven_one" if many == 1 else "uneven", with)
	elif drum:
		_go_to("why", row, out)
		out.value = roundf(one * 100.0)
		out.line = line("read_drum", with)
	elif place == drum_place():
		_go_to("ready", row, out)
		out.found |= SHORT
		out.line = line("found", with)
	else:
		out.value = float(int(row.value) | (BASE << place))
		out.line = StandUpQuest.line("slow" if place < drum_place() else "quick", with)
		# The rope that is shorter by the same share as the time.
		if is_equal_approx(length_m(place), tune().trap_m):
			out.line = line("trap", with)


## Somebody gave Gus the sign for a few beats: `seconds` went by from the first one to the last.
static func _signs(row: Dictionary, seconds: float, out: Dictionary) -> void:
	var one: float = seconds / (tune().signs - 1)
	var off: float = one - beat_s(row)
	var with: Dictionary = {"one": _s(one), "t": _s(beat_s(row))}
	if absf(off) > tune().sign_off_s:
		out.line = line("too_slow" if off > 0.0 else "too_fast", with)
		return
	out.line = line("sign_good" if row.stage == "done" else "sign_learned", with)
	if row.stage == "beat":
		_go_to("ready", row, out)
		out.found &= ~SHORT
		return
	if not practiced_today(row):
		out.lab_xp = int(tune().day_xp)
	out.value = float((GameClock.get_day_index() + 1) * BASE + (int(row.value) + 1) % BASE)


# --- The stopwatch and the signs ---------------------------------------------------

static func job(row: Dictionary) -> String:
	return line("job_" + row.stage, {"t": _s(tune().drum_s)}) if row.stage in ["asked", "cut"] + SIGNING else ""


## What is sent for players who have the mini-games off, a tenth late like any hand.
static func zaza_s(row: Dictionary) -> float:
	var one: float = beat_s(row)
	var many: int = tune().signs - 1
	if row.stage == "asked":
		one = tune().drum_s
		many = tune().least
	elif row.stage == "cut":
		one = StandUpQuest.period_s(length_m(place_of(row)))
		many = tune().zaza_swings
	return snappedf(one * many, 0.1) + 0.1


static func rope_text(row: Dictionary, place: int = place_of(row)) -> String:
	return StandUpQuest.line("length_timed" if was_timed(row, place) else "length",
		{"m": _m(length_m(place)), "s": _s(StandUpQuest.period_s(length_m(place)))})


# --- The page --------------------------------------------------------------------

static func card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_step", "cost": row.stage in ASKING}
	var with: Dictionary = {"t": _s(beat_s(row)), "m": _m(length_m(drum_place())), "one": _s(row.value / 100.0)}
	match row.stage:
		"":
			page.lines = [line("intro"), line("before")]
			page.choices = {"talk": line("start")}
		"asked":
			page.lines = [line("how"), line("ends")]
		"why":
			page.lines = [line("says", with), line("question_why", with)]
			page.action = &"side_answer"
			# A wrong choice leaves the list, and its reason stays on the page.
			for i: int in SLIPS.size():
				if row.found & SLIPS[i]:
					page.explanation = line(_hint(i))
					page.lines.append(page.explanation)
			for pick: int in tune().order.why:
				if pick == 0 or not row.found & SLIPS[pick - 1]:
					page.choices[float(pick)] = line("why_pick_%d" % pick)
		"choose":
			page.lines = [line("relief"), line("sorry"), line("two_ways")]
			page.choices = {"open": line("ropes"), "play": line("beat")}
		"cut":
			page.lines = [line("winch"), line("quarter")]
			var all: Array[String] = []
			for place: int in LENGTHS:
				if was_timed(row, place):
					all.append(rope_text(row, place))
			if not all.is_empty():
				page.lines.append(StandUpQuest.line("so_far", {"list": "; ".join(all)}))
			page.choices = {"talk": line("back")}
		"beat":
			page.lines = [line("teach"), line("five")]
			page.choices = {"talk": line("back")}
		"ready":
			page.lines = [line("ready_ropes" if row.found & SHORT else "ready_beat", with), line("plan")]
			page.choices = {"play": line("go")}
		"caught":
			page.lines = [line("have_her"), line("my_drum"), line("first")]
			page.choices = {"serve": line("clap")}
		"done":
			page.lines = [line("stays_ropes" if row.found & SHORT else "stays_beat", with), line("practiced" if practiced_today(row) else "practice")]
	return page
