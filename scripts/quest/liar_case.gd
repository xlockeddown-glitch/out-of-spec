class_name LiarCase
extends RefCounted
## The Kindest Liar (slice 456), part 4 of The Second Opinion. Ballast, the Quills' cargo
## robot, checks its range eye every morning against a brass stud at the far end of the hold,
## and writes each check down with a give or take. The give or takes are lovely and small, and
## the numbers don't agree with each other.
##
## The player counts how many of the page's twenty lines hold the stud's known distance: about
## half, where honest give or takes at k = 2 would have about nineteen. No one line proves
## anything; the page does. Then the player takes readings of the same stud with the same eye,
## sees how much it really scatters, and says how many times too small the log's give or takes
## are. Ballast, asked gently, owns up: it divides every one by the same number, so nobody
## would fret. Then one kind choice that lasts: tell the captain today, or let Ballast tell her
## itself in the morning.
##
## Rules only: LiarUI is the screen and LiarWorld the board that stays. The numbers here are
## [PLACEHOLDER]; the lines are in the table. The state rides in `second_state` under KEY and
## the host's draw in `second_secret` under the same key, so an older save loads as it is.

const TABLE: StringName = &"kindest_liar"
const QUEST_ID: String = "kindest_liar"
const QUESTS: Array[String] = [QUEST_ID]
const KEY: String = "liar"
const BEFORE: String = PingCase.QUEST_ID

## Ballast, where it always stands, and the board that goes up beside it at the end.
const AT: Vector2 = SecondCase.LANDING + Vector2(0.5, 4.0)
## East of Pim, clear of the hull: from the farm camera it stands to the right of the crew
## and hides none of them.
const BOARD_AT: Vector2 = SecondCase.LANDING + Vector2(5.6, 3.4)
const REACH_M: float = SecondCase.REACH_M
const BOARD_REACH_M: float = 1.6

## The brass stud at the far end of the hold, by the shipwright's certificate.
const KNOWN_M: float = 12.0
## What every line of the log says its give or take is, at k = 2.
const STATED_M: float = 0.02
const COVERAGE_K: float = 2.0
const LINES: int = 20
## How many lines honest give or takes should hold, more or less: 19 in 20 at k = 2.
const HONEST_HELD: int = 19
## How many times too small. One number, the same for every line, and the host's until
## Ballast says it.
const FACTOR_MIN: float = 2.6
const FACTOR_MAX: float = 3.8
## No reading is further out than this many of its real standard deviations.
const NOISE_MAX: float = 2.6
const STEP_M: float = 0.001
## A fair page: clearly too few lines hold the stud, and none sits so near the end of its give
## or take that counting it is a coin toss.
const HELD_MIN: int = 7
const HELD_MAX: int = 12
const CLEAR_M: float = 0.005
## No line is further from the stud than the page's bars have room for.
const TRACK_M: float = NOISE_MAX * FACTOR_MAX * STATED_M / COVERAGE_K + STEP_M
const TRUE_HELD_MIN: int = 18
## The player's own readings: this many before a spread means much, and no more than fit.
const READS_MIN: int = 6
const READS_MAX: int = 12
## A fair run of readings puts the real factor within this part of what they show, however
## many are taken. The answer taken is wider than that, so the truth is always inside it.
const FAIR_PART: float = 0.15
const ACCEPT_PART: float = 0.2
const TIMES_MIN: float = 1.5
const TIMES_MAX: float = 6.0
const TIMES_STEP: float = 0.5
const DRAW_TRIES: int = 4000
const WRONG_HOURS: float = 0.25
## Nana Bea's rover, as Ballast clocked it leaving: the "smidge", at full size.
const SMIDGE_MPS: float = 11.0
const SMIDGE_GIVE_MPS: float = 3.0
const CHOICES: Array[String] = ["now", "morning"]
const MISSES: Array[String] = ["count_low", "count_high", "times_low", "times_high"]
const STAGES: Array[String] = ["", "page", "readings", "found", "owned", "waiting", "done"]
const AFTER_LINES: int = 3


static func clean() -> Dictionary:
	return { "page": [], "count": 0, "reads": [], "times": 0.0, "factor": 0.0, "choice": "", "day": 0, "done": false,
		"miss": "", "tries": 0 }


## This quest's part of `second_state`. A farm that has not got to it yet has none saved.
static func of(second: Dictionary) -> Dictionary:
	var held: Variant = second.get(KEY)
	return held if held is Dictionary else clean()


static func _mine(farm: Node) -> Dictionary:
	return (farm.second_state as Dictionary).get_or_add(KEY, clean())


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func stage(second: Dictionary) -> String:
	var state: Dictionary = of(second)
	if bool(state.done):
		return "done"
	if str(state.choice) != "":
		return "waiting"
	if float(state.factor) > 0.0:
		return "owned"
	if float(state.times) > 0.0:
		return "found"
	if int(state.count) > 0:
		return "readings"
	return "page" if not (state.page as Array).is_empty() else ""


static func open(farm: Node) -> bool:
	return (farm.quest_state as Dictionary).has(QUEST_ID)


static func done(farm: Node) -> bool:
	return bool(of(farm.second_state).done)


# --- What only the host knows ---------------------------------------------------

static func _noise(rng: RandomNumberGenerator, factor: float) -> float:
	var sd: float = factor * STATED_M / COVERAGE_K
	return clampf(rng.randfn(0.0, sd), -NOISE_MAX * sd, NOISE_MAX * sd)


## Host only: the twenty lines of the log this secret writes.
static func page_of(secret: Dictionary) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:page" % int(secret.page))
	var out: Array = []
	for i: int in LINES:
		out.append(snappedf(KNOWN_M + _noise(rng, float(secret.factor)), STEP_M))
	return out


## Host only: what the range eye reads the `index`th time a player asks it. The same every
## time it is worked out, so a save and a load change nothing.
static func reading(secret: Dictionary, index: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:read:%d" % [int(secret.reads), index])
	return snappedf(KNOWN_M + _noise(rng, float(secret.factor)), STEP_M)


## Whether a page is one the count can be made on, and honest once the give or takes are.
static func page_fair(page: Array, factor: float) -> bool:
	var holding: int = held(page, STATED_M)
	if holding < HELD_MIN or holding > HELD_MAX or held(page, true_give(factor)) < TRUE_HELD_MIN:
		return false
	for raw: Variant in page:
		var off: float = absf(float(raw) - KNOWN_M)
		if absf(off - STATED_M) < CLEAR_M - 0.00001 or absf(off - true_give(factor)) < 2.0 * STEP_M - 0.00001:
			return false
	return true


## Whether these readings, cut off anywhere a player may stop, show a spread near the real one.
static func reads_fair(reads: Array, factor: float) -> bool:
	for size: int in range(READS_MIN, READS_MAX + 1):
		var shown: float = estimate(reads.slice(0, size))
		if absf(factor - shown) > FAIR_PART * shown:
			return false
	return true


## { factor, page, reads }: how many times too small, and what the page and the readings are
## worked from. Drawn again until both are fair; the odds are never against it for long.
static func draw_secret(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:liar" % seed_value)
	var secret: Dictionary = { "factor": snappedf(rng.randf_range(FACTOR_MIN, FACTOR_MAX), 0.1), "page": 1, "reads": 1 }
	for i: int in DRAW_TRIES:
		secret.page = rng.randi_range(1, 1 << 30)
		if page_fair(page_of(secret), float(secret.factor)):
			break
	for i: int in DRAW_TRIES:
		secret.reads = rng.randi_range(1, 1 << 30)
		var reads: Array = []
		for index: int in READS_MAX:
			reads.append(reading(secret, index))
		if reads_fair(reads, float(secret.factor)):
			break
	return secret


## The host draws it when the page is asked for. A guest never has one.
static func ensure_secret(farm: Node) -> Dictionary:
	if FarmCommands.guest:
		return {}
	var all: Dictionary = SecondCase.ensure_secret(farm)
	if not all.get(KEY) is Dictionary:
		var secret: Dictionary = draw_secret(ClaimCase.host_salted(farm.world_seed))
		# Owned up to already, and the secret lost since: the number everybody heard stands.
		var said: float = float(of(farm.second_state).factor)
		if said > 0.0:
			secret.factor = clampf(said, FACTOR_MIN, FACTOR_MAX)
		all[KEY] = secret
	return all[KEY]


## Host only: a damaged save can hold a page and no secret. The number drawn next is another
## one, so the old page would be telling a different fib: Ballast hands out a fresh page.
## Whether it did anything.
static func mend(farm: Node) -> bool:
	if FarmCommands.guest:
		return false
	dawn(farm, GameClock.get_day_index())  # a morning that came while nobody was looking
	if (farm.second_secret as Dictionary).get(KEY) is Dictionary:
		return false
	var state: Dictionary = of(farm.second_state)
	if (state.page as Array).is_empty() or float(state.factor) > 0.0:
		return false
	farm.second_state[KEY] = clean()
	var entry: Variant = (farm.quest_state as Dictionary).get(QUEST_ID)
	if entry is Dictionary:
		(entry.steps_done as Array).clear()
	farm.post_phone(line("ballast_again"))
	farm.second_changed.emit()
	return true


# --- The arithmetic -------------------------------------------------------------

## How many of the page's lines hold the stud's known distance inside `give_m`.
static func held(page: Array, give_m: float) -> int:
	var total: int = 0
	for raw: Variant in page:
		if absf(float(raw) - KNOWN_M) <= give_m + 0.00001:
			total += 1
	return total


## The spread of some readings as a give or take at k = 2: twice their standard deviation
## about their own mean, to the millimeter. 0 with fewer than two.
static func spread_m(reads: Array) -> float:
	if reads.size() < 2:
		return 0.0
	var mean: float = mean_m(reads)
	var sum: float = 0.0
	for raw: Variant in reads:
		sum += (float(raw) - mean) * (float(raw) - mean)
	return snappedf(COVERAGE_K * sqrt(sum / float(reads.size() - 1)), STEP_M)


static func mean_m(reads: Array) -> float:
	var sum: float = 0.0
	for raw: Variant in reads:
		sum += float(raw)
	return sum / float(reads.size()) if not reads.is_empty() else 0.0


## How many times too small the log's give or take is, going by these readings.
static func estimate(reads: Array) -> float:
	return spread_m(reads) / STATED_M


## Whether `times` is an answer these readings bear out.
static func pick_ok(reads: Array, times: float) -> bool:
	var shown: float = estimate(reads)
	return reads.size() >= READS_MIN and absf(times - shown) <= ACCEPT_PART * shown + 0.00001


## What the log's give or take should have been all along.
static func true_give(factor: float) -> float:
	return snappedf(factor * STATED_M, STEP_M)


static func _on_step(times: float) -> bool:
	return is_finite(times) and times >= TIMES_MIN - 0.0001 and times <= TIMES_MAX + 0.0001 \
		and is_equal_approx(times, snappedf(times, TIMES_STEP))


# --- What everybody may see -----------------------------------------------------

static func _n(value: float, decimals: int = 3) -> String:
	return SP811.number(value, decimals)


static func row_line(index: int, value: float, give_m: float) -> String:
	return line("row") % [SP811.integer(index + 1), _n(value), _n(give_m)]


static func count_line(holding: int) -> String:
	return line("count_is") % [SP811.integer(holding), SP811.integer(LINES), SP811.integer(HONEST_HELD)]


static func spread_line(reads: Array) -> String:
	if reads.size() < 2:
		return line("spread_none")
	var text: String = line("spread") % [SP811.integer(reads.size()), _n(mean_m(reads)), _n(spread_m(reads)), _n(STATED_M)]
	return text if reads.size() >= READS_MIN else text + " " + line("spread_more") % SP811.integer(READS_MIN)


static func miss_line(state: Dictionary) -> String:
	var miss: String = str(state.miss)
	if miss.begins_with("times"):
		return line("miss_" + miss) % [_n(spread_m(state.reads)), _n(STATED_M)]
	return line("miss_" + miss) if miss in MISSES else ""


## What Ballast says when it owns up, with its number in.
static func owned_lines(factor: float) -> Array[String]:
	return [line("ballast_owns") % [_n(factor, 1), _n(true_give(factor)), _n(STATED_M)], line("ballast_why"), line("ballast_ask")]


## What is said when it is all out, by the road taken.
static func done_lines(state: Dictionary) -> Array[String]:
	var factor: float = float(state.factor)
	var out: Array[String] = []
	for key: String in ["%s_ballast", "%s_ondine", "%s_pim"]:
		out.append(line(key % str(state.choice)))
	out.append(line("after_search") % [_n(factor, 1), _n(factor * factor, 0)])
	out.append(line("after_smidge") % [_n(SMIDGE_MPS, 0), _n(SMIDGE_GIVE_MPS, 0)])
	return out


## What Ballast says today, once it is all out: large, proud numbers, and a little of the road
## taken in how it says them. A different one each day.
static func said_after(state: Dictionary, day: int) -> String:
	var give: String = _n(true_give(float(state.factor)))
	return line("after_%s_%d" % [str(state.choice), posmod(day, AFTER_LINES)]) % give


static func board_line(state: Dictionary) -> String:
	return line("board_" + str(state.choice)) % _n(true_give(float(state.factor))) if bool(state.done) else ""


## Everything the screen draws. It reads only what every player has.
static func view(farm: Node) -> Dictionary:
	var state: Dictionary = of(farm.second_state)
	var now: String = stage(farm.second_state)
	var honest: bool = float(state.factor) > 0.0
	var give: float = true_give(float(state.factor)) if honest else STATED_M
	var rows: Array[Dictionary] = []
	for i: int in (state.page as Array).size():
		var value: float = float(state.page[i])
		rows.append({ "text": row_line(i, value, give), "value": value, "holds": absf(value - KNOWN_M) <= give + 0.00001 })
	var read_lines: Array[String] = []
	for i: int in (state.reads as Array).size():
		read_lines.append(line("read") % [SP811.integer(i + 1), _n(float(state.reads[i]))])
	var said: Array[String] = []
	if now in ["owned", "waiting"]:
		said = owned_lines(float(state.factor))
	elif now == "done":
		said = done_lines(state)
	return { "stage": now, "rows": rows, "give": give, "known": KNOWN_M, "honest": honest,
		"known_line": line("known") % _n(KNOWN_M), "count": int(state.count),
		"count_line": count_line(held(state.page, give)) if int(state.count) > 0 else "",
		"reads": (state.reads as Array).duplicate(), "read_lines": read_lines, "spread": spread_m(state.reads), "spread_line": spread_line(state.reads),
		"can_answer": (state.reads as Array).size() >= READS_MIN, "can_read": (state.reads as Array).size() < READS_MAX,
		"times": float(state.times), "times_line": line("times_is") % _n(float(state.times), 1) if float(state.times) > 0.0 else "",
		"miss": miss_line(state), "said": said, "choice": str(state.choice),
		"today": said_after(state, GameClock.get_day_index()) if now == "done" else "", "board": board_line(state) }


## What E does at `at`, on foot: { liar, at, verb }, or {}. `liar` is "log" (Ballast and its
## page) or "board" (what stays).
static func use_at(second: Dictionary, at: Vector2) -> Dictionary:
	if not at.is_finite():
		return {}
	var now: String = stage(second)
	if now == "done" and at.distance_to(BOARD_AT) <= BOARD_REACH_M and at.distance_to(BOARD_AT) <= at.distance_to(AT):
		return { "liar": "board", "at": BOARD_AT, "verb": line("verb_board") }
	if at.distance_to(AT) <= REACH_M:
		return { "liar": "log", "at": AT, "verb": line("verb_ask" if now == "" else "verb_talk" if now == "done" else "verb_log") }
	return {}


## Where to walk next, for the hint line: { name, at }, or {}.
static func next_spot(second: Dictionary) -> Dictionary:
	return {} if stage(second) in ["waiting", "done"] else { "name": line("name_ballast"), "at": AT }


# --- What a player does ---------------------------------------------------------

static func _reply(ok: bool, said: String) -> Dictionary:
	return { "ok": ok, "line": said }


## "" when `who` may do something at Ballast's side with the quest at `needed`.
static func _guard(farm: Node, who: String, needed: String) -> String:
	if FarmCommands.guest:
		return line("not_host")
	mend(farm)
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	if not open(farm):
		return line("not_asked")
	var at: Vector2 = ClaimCase.foot_of(farm, who)
	if not at.is_finite():
		return line("on_foot")
	if at.distance_to(AT) > REACH_M:
		return line("too_far")
	var now: String = stage(farm.second_state)
	if now != needed:
		return line("done_already") if STAGES.find(now) > STAGES.find(needed) else line("not_yet")
	return ""


static func _changed(farm: Node) -> void:
	farm.second_changed.emit()
	if not FarmCommands.guest and QuestEngine.update(farm, farm.players_present(), true, {}, QUESTS):
		farm.quests_changed.emit()


static func _wrong(farm: Node, state: Dictionary, miss: String) -> Dictionary:
	state.miss = miss
	state.tries = int(state.tries) + 1
	GameClock.advance(WRONG_HOURS / GameClock.HOURS_PER_DAY)
	_changed(farm)
	return _reply(true, miss_line(state))


## Asks Ballast for the page of its log.
static func take(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who, "")
	if why != "":
		return _reply(false, why)
	var secret: Dictionary = ensure_secret(farm)
	_mine(farm).page = page_of(secret)
	for key: String in ["ondine_page", "ballast_page"]:
		farm.post_phone(line(key))
	_changed(farm)
	return _reply(true, line("taken"))


## Says how many of the page's lines hold the stud's known distance.
static func say_count(farm: Node, lines: int, who: String) -> Dictionary:
	var why: String = _guard(farm, who, "page")
	if why == "" and (lines < 0 or lines > LINES):
		why = line("count_range")
	if why != "":
		return _reply(false, why)
	var state: Dictionary = _mine(farm)
	var real: int = held(state.page, STATED_M)
	if lines != real:
		return _wrong(farm, state, "count_low" if lines < real else "count_high")
	state.count = lines
	state.miss = ""
	for key: String in ["ondine_count", "pim_count"]:
		farm.post_phone(line(key))
	_changed(farm)
	return _reply(true, count_line(real))


## Has Ballast's range eye read the stud once more.
static func take_reading(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who, "readings")
	if why == "" and (of(farm.second_state).reads as Array).size() >= READS_MAX:
		why = line("reads_full")
	if why != "":
		return _reply(false, why)
	var state: Dictionary = _mine(farm)
	var reads: Array = state.reads
	reads.append(reading(ensure_secret(farm), reads.size()))
	state.miss = ""
	if reads.size() == READS_MIN:
		farm.post_phone(line("ballast_reads"))
	_changed(farm)
	return _reply(true, line("read") % [SP811.integer(reads.size()), _n(float(reads[-1]))])


## Says how many times too small the log's give or takes are.
static func say_times(farm: Node, times: float, who: String) -> Dictionary:
	var why: String = _guard(farm, who, "readings")
	if why == "" and not _on_step(times):
		why = line("times_range")
	if why == "" and (of(farm.second_state).reads as Array).size() < READS_MIN:
		why = line("reads_first") % SP811.integer(READS_MIN)
	if why != "":
		return _reply(false, why)
	var state: Dictionary = _mine(farm)
	if not pick_ok(state.reads, times):
		return _wrong(farm, state, "times_low" if times < estimate(state.reads) else "times_high")
	state.times = snappedf(times, TIMES_STEP)
	state.miss = ""
	for key: String in ["ondine_times", "ballast_quiet"]:
		farm.post_phone(line(key))
	_changed(farm)
	return _reply(true, line("times_is") % _n(float(state.times), 1))


## Asks Ballast, gently. It owns up, and its number is everybody's from here on.
static func ask(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who, "found")
	if why != "":
		return _reply(false, why)
	var state: Dictionary = _mine(farm)
	state.factor = float(ensure_secret(farm).factor)
	for said: String in owned_lines(float(state.factor)):
		farm.post_phone(said)
	_changed(farm)
	return _reply(true, line("owned"))


## The choice, made once, by whoever answers: the captain hears today, or Ballast tells her
## itself in the morning.
static func choose(farm: Node, pick: String, who: String) -> Dictionary:
	var why: String = _guard(farm, who, "owned")
	if why == "" and pick not in CHOICES:
		why = line("no_such_choice")
	if why != "":
		return _reply(false, why)
	var state: Dictionary = _mine(farm)
	state.choice = pick
	state.day = GameClock.get_day_index()
	if pick == "now":
		return _finish(farm, state)
	farm.post_phone(line("morning_practise"))
	_changed(farm)
	return _reply(true, line("chosen_morning"))


static func _finish(farm: Node, state: Dictionary) -> Dictionary:
	state.done = true
	for said: String in done_lines(state):
		farm.post_phone(said)
	_changed(farm)
	return _reply(true, line("chosen_" + str(state.choice)))


## Host only, at each dawn: the morning Ballast was waiting for. Whether it came.
static func dawn(farm: Node, day: int) -> bool:
	if FarmCommands.guest:
		return false
	var state: Dictionary = of(farm.second_state)
	if stage(farm.second_state) != "waiting" or day <= int(state.day):
		return false
	_finish(farm, state)
	return true


# --- Saves ----------------------------------------------------------------------

const BAD: String = "'second_state' has a bad log page."
const ORDER: String = "'second_state' has a log page out of order."


static func _values_ok(raw: Array) -> bool:
	for value: Variant in raw:
		if not ClaimCase._num(value) or not is_finite(float(value)) or absf(float(value) - KNOWN_M) > TRACK_M + 0.00001:
			return false
	return true


static func _whole(value: Variant, most: float) -> bool:
	return ClaimCase._num(value) and is_finite(float(value)) and float(value) == floorf(float(value)) and float(value) >= 0.0 and float(value) <= most


## "" or why a saved `second_state.liar` can't be: wrong keys, or steps out of order.
static func problem(raw: Variant) -> String:
	var blank: Dictionary = clean()
	if not raw is Dictionary or (raw as Dictionary).size() != blank.size():
		return BAD
	for key: String in blank:
		var value: Variant = (raw as Dictionary).get(key)
		if key in ["count", "day", "tries", "times", "factor"]:
			if not ClaimCase._num(value) or not is_finite(float(value)):
				return BAD
		elif typeof(value) != typeof(blank[key]):
			return BAD
	var state: Dictionary = raw
	var page: Array = state.page
	var reads: Array = state.reads
	if not _whole(state.count, LINES) or not _whole(state.day, 1.0e9) or not _whole(state.tries, 1.0e9):
		return BAD
	if page.size() not in [0, LINES] or reads.size() > READS_MAX or not _values_ok(page) or not _values_ok(reads):
		return BAD
	var times: float = float(state.times)
	var real: float = float(state.factor)
	if times != 0.0 and not _on_step(times) or real != 0.0 and (real < FACTOR_MIN - 0.0001 or real > FACTOR_MAX + 0.0001):
		return BAD
	if str(state.choice) not in [""] + CHOICES or str(state.miss) not in [""] + MISSES:
		return BAD
	if page.is_empty() and (int(state.count) > 0 or int(state.tries) > 0 or str(state.miss) != ""):
		return ORDER
	if int(state.count) > 0 and int(state.count) != held(page, STATED_M) or int(state.count) == 0 and (not reads.is_empty() or times > 0.0):
		return ORDER
	if times > 0.0 and not pick_ok(reads, times) or times == 0.0 and real > 0.0:
		return ORDER
	if real == 0.0 and str(state.choice) != "" or (str(state.choice) == "") != (int(state.day) == 0):
		return ORDER
	if bool(state.done) != (str(state.choice) == "now") and not (bool(state.done) and str(state.choice) == "morning"):
		return ORDER
	var miss: String = str(state.miss)
	if miss != "" and (int(state.tries) < 1 or miss.begins_with("count") != (int(state.count) == 0) or times > 0.0):
		return ORDER
	if miss.begins_with("times") and reads.size() < READS_MIN:
		return ORDER
	return ""


static func secret_problem(raw: Variant) -> String:
	var bad: String = "'second_secret' has a bad log page."
	if not raw is Dictionary or (raw as Dictionary).size() != 3:
		return bad
	var secret: Dictionary = raw
	for key: String in ["factor", "page", "reads"]:
		if not ClaimCase._num(secret.get(key)) or not is_finite(float(secret[key])):
			return bad
	if float(secret.factor) < FACTOR_MIN - 0.0001 or float(secret.factor) > FACTOR_MAX + 0.0001:
		return bad
	for key: String in ["page", "reads"]:
		if float(secret[key]) < 1.0 or float(secret[key]) > float(1 << 30) or float(secret[key]) != floorf(float(secret[key])):
			return bad
	return ""
