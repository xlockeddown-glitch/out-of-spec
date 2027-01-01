class_name OpeningNightQuest
extends SideRules
## "Opening Night" (slice 1035), the last quest of the circus. The player works out how many guests the
## tank has air for, sets down the seats, finds the middle of their own body on a plank that lies on a
## barrel, hangs their bar at the height where they swing in time with Gus, and then catches Zaza, first
## in a rehearsal and then before everybody. From then on there is a show every week.
##
## Numbers below zero are never answers, and none of them costs time: at "seats" minus the bench, at
## "plank" minus the centimeters from the boots to the middle, and later minus what happened in a catch.

const ID := "opening_night"
const BENCHES: int = 4
const A_BENCH: int = 4
const GUESTS: int = BENCHES * A_BENCH
## Zaza, Bruno, Flip, Dell, Gus and the player.
const PERFORMERS: int = 6
const SLIPS: Array[int] = [2, 4, 8]
## Set in `found` at "show" once the lanterns have opened the evening.
const OPENED: int = 16
const ASKING: Array[String] = ["asked", "bar"]
const CATCHING: Array[String] = ["try", "show", "done"]
const STEPS: Dictionary[String, Dictionary] = {"": {"talk": "asked"}, "told": {"serve": "done"}}

## What happened last, in the lowest place of `value`. Then comes a count that goes up by one each time,
## so that friends see it, and then the week's show.
enum { NOTHING, CAUGHT, CALL_EARLY, CALL_LATE, HANDS_EARLY, HANDS_LATE, OPENING }
const COUNT: int = 8
const TIMES: int = 8
const SHOW: int = COUNT * TIMES
const SHOWN: int = 1
const PAID: int = 2
const WEEK: int = 4


func stages() -> Array[String]:
	return ["asked", "seats", "plank", "bar", "try", "show", "told", "done"]


func costs(value: float) -> bool:
	return value >= 0.0


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "opening_night_tuning")


static func line(key: String, with: Dictionary = {}) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	return words.format(with) if words.contains("{") else words


static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)


static func row_of(farm: Node) -> Dictionary:
	return farm.side_state.get(ID, SideCase.EMPTY)


# --- Air and seats ---------------------------------------------------------------

## How many people the tank has air for.
static func air_for() -> int:
	return int(tune().air_lps / tune().breath_lps)


## Whether bench 0 to 3 stands in the ring. The seats stay for good.
static func has_bench(row: Dictionary, bench: int) -> bool:
	if row.stage == "seats":
		return bool(int(row.value) & (1 << bench))
	return row.stage not in ["", "asked"]


# --- The player's own bar --------------------------------------------------------

## From Bruno's bar down to the middle of his body.
static func bruno_cm() -> int:
	return roundi((CatchAct.tune().swing_m - CatchAct.tune().bruno_bar_m) * 100.0)


## From the player's bar down to the middle of theirs. Before the plank nobody knows it.
static func body_cm(row: Dictionary) -> int:
	return int(row.value) if row.stage == "bar" else int(tune().body_cm)


## How many centimeters higher than Bruno's the player's bar has to hang.
static func higher_cm(row: Dictionary) -> int:
	return body_cm(row) - bruno_cm()


# --- The show --------------------------------------------------------------------

static func this_week() -> int:
	return GameClock.get_day_index() / 7 + 1


static func happened(row: Dictionary) -> int:
	return int(row.value) % COUNT if row.stage in CATCHING or row.stage == "told" else NOTHING


## What has happened of this week's show. One that has begun goes on until somebody catches her, even if the
## week ends while they are on the bar.
static func _evening(row: Dictionary) -> int:
	var at: int = int(row.value) / SHOW
	return at % WEEK if row.stage == "done" and (at / WEEK == this_week() or at % WEEK == SHOWN) else 0


## Whether the lanterns have opened this evening, and the guests wait for the catch.
static func opened(row: Dictionary) -> bool:
	return bool(row.found & OPENED) if row.stage == "show" else bool(_evening(row) & SHOWN) and not _evening(row) & PAID


## Whether this week's show is still to come.
static func is_due(row: Dictionary) -> bool:
	return row.stage == "show" or (row.stage == "done" and not _evening(row) & PAID)


## Whether the guests sit on the benches.
static func has_guests(row: Dictionary) -> bool:
	return is_due(row) or row.stage == "told"


static func may_catch(row: Dictionary) -> bool:
	return row.stage in CATCHING and (not is_due(row) or opened(row))


# --- The rules -------------------------------------------------------------------

func place_problem(farm: Node, who: String, at_stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not (offered(farm) or at_stage == "done") or not TenSwingsQuest._in_tank(farm, who):
		return no
	var row: Dictionary = farm.side_state[ID]
	if act == "step":
		return "" if STEPS.get(at_stage, {}).has(arg) else no
	if act != "answer":
		return no
	if arg < 0.0:
		return "" if arg == roundf(arg) and _may_send(row, int(-arg)) else no
	if at_stage not in ASKING:
		return no
	var slip: int = _slip(row, arg)
	return line(_hint(at_stage, slip)) if slip >= 0 and row.found & SLIPS[slip] else ""


static func _may_send(row: Dictionary, what: int) -> bool:
	match row.stage:
		"seats":
			return what <= BENCHES and not has_bench(row, what - 1)
		"plank":
			return absi(what - int(tune().body_cm)) <= int(tune().level_cm)
		"try", "show", "done":
			if what == OPENING:
				return is_due(row) and row.stage != "try" and not opened(row)
			return what < OPENING and may_catch(row)
	return false


func step(_farm: Node, row: Dictionary, action: String) -> Dictionary:
	# The evening that was just played is this week's show.
	row.value = 0.0 if row.stage == "" else float((int(row.value) % SHOW) + SHOW * (this_week() * WEEK + SHOWN + PAID))
	row.stage = STEPS[row.stage][action]
	row.found = 0
	return {"row": row, "line": card(row).lines[0]}


## Which slip an answer is, or -1 for the right one.
static func _slip(row: Dictionary, value: float) -> int:
	if row.stage == "asked":
		if is_equal_approx(value, GUESTS):
			return -1
		if value > GUESTS and value <= air_for():
			return 0
		return 1 if value > air_for() else 2
	if absf(value - higher_cm(row)) <= 1.0:
		return -1
	if absf(value - body_cm(row)) <= 1.0:
		return 0
	return 1 if absf(value - body_cm(row) - bruno_cm()) <= 1.0 else 2


static func _hint(at_stage: String, slip: int) -> String:
	return "%s_wrong_%d" % [at_stage, slip + 1]


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var out: Dictionary = {"right": true, "found": row.found, "value": row.value, "stage": row.stage, "line": ""}
	if value >= 0.0:
		var slip: int = _slip(row, value)
		if slip >= 0:
			return {"right": false, "line": "", "hint": line(_hint(row.stage, slip)), "hint_bit": SLIPS[slip], "value": row.value}
		out.stage = "seats" if row.stage == "asked" else "try"
		out.value = 0.0
		out.found = 0
		out.line = line("right_" + row.stage)
	elif row.stage == "seats":
		out.value = float(int(row.value) | (1 << int(-value) - 1))
		out.line = line("bench_down")
		if int(out.value) == (1 << BENCHES) - 1:
			out.stage = "plank"
			out.value = 0.0
			out.line = line("all_down")
	elif row.stage == "plank":
		out.stage = "bar"
		out.value = -value
		out.line = line("level", {"cm": SP811.integer(int(-value))})
	else:
		_happens(row, int(-value), out)
	return out


## Somebody began the show or hung from the bar. Everybody sees it, because the count changes.
static func _happens(row: Dictionary, what: int, out: Dictionary) -> void:
	var evening: int = int(row.value) / SHOW
	out.line = line(said(what))
	if row.stage == "done" and _evening(row) == 0:
		evening = this_week() * WEEK
	if what == OPENING:
		if row.stage == "show":
			out.found = OPENED
		else:
			evening |= SHOWN
	elif what == CAUGHT:
		if row.stage == "try":
			out.stage = "show"
		elif row.stage == "show":
			out.stage = "told"
			out.found = 0
		elif opened(row):
			evening |= PAID
			out.lab_xp = int(tune().show_xp)
			out.line = line("show_done")
	out.value = float(what + COUNT * ((int(row.value) / COUNT + 1) % TIMES) + SHOW * evening)


## What Zaza says to it.
static func said(what: int) -> String:
	return ["", "caught", "call_early", "call_late", "hands_early", "hands_late", "lanterns_open"][what]


# --- The page --------------------------------------------------------------------

## From the hook to the middle of somebody who swings in time with Gus.
static func middle_m() -> float:
	return CleanCatch.rig(GusWaitsQuest.hung_short(GameState.side_state.get(GusWaitsQuest.ID, SideCase.EMPTY))).swing_m


## How to catch. With mini-games off there is nothing to time.
static func _how() -> Array:
	return [line("no_hands")] if MinigameSettings.mode() == MinigameSettings.Mode.OFF else [line("call"), line("hands")]


## Aggie Tolliver works below ground, and only somebody who knows her can have her here.
static func aggie_is_here() -> bool:
	return BridgeCase.is_up(GameState, "aggie")


static func card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_step", "cost": row.stage in ASKING}
	match row.stage:
		"":
			page.lines = [line("intro"), line("before")]
			page.choices = {"talk": line("start")}
		"asked":
			page.lines = [line("air", {"air": SP811.integer(int(tune().air_lps)), "breath": SP811.integer(int(tune().breath_lps))}), line("breath"), line("question_asked")]
			page.unit = line("unit_asked")
		"seats":
			page.lines = [line("benches"), line("marks")]
		"plank":
			page.lines = [line("empty_place"), line("middle", {"m": SP811.number(middle_m(), 2)}), line("plank")]
		"bar":
			page.lines = [line("yours", {"cm": SP811.integer(body_cm(row))}), line("brunos", {"cm": SP811.integer(bruno_cm())}), line("question_bar")]
			page.unit = line("unit_bar")
		"try":
			page.lines = [line("clips_aggie" if aggie_is_here() else "clips")] + _how()
			if happened(row) > CAUGHT:
				page.lines = [line(said(happened(row)))] + page.lines.slice(1)
		"show":
			page.lines = [line("full"), line("aggie_sits" if aggie_is_here() else "nervous")]
			if opened(row):
				page.lines = [line("your_turn")] + _how()
				if happened(row) in range(CALL_EARLY, OPENING):
					page.lines = [line(said(happened(row))), line("they_wait")]
		"told":
			page.lines = [line("bow"), line("tripped"), line("swing")]
			page.choices = {"serve": line("say")}
		"done":
			page.lines = [line("weekly"), line("your_turn" if opened(row) else "tonight" if is_due(row) else "next_week")]
			if happened(row) in range(CALL_EARLY, OPENING) and may_catch(row):
				page.lines.append(line(said(happened(row))))
	if page.cost:
		page.action = &"side_answer"
		# A wrong answer leaves its reason on the page.
		for i: int in SLIPS.size():
			if row.found & SLIPS[i]:
				page.explanation = line(_hint(row.stage, i))
				page.lines.append(page.explanation)
	return page
