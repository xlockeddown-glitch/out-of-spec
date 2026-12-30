class_name UmbraCase
extends RefCounted
## The Umbra Society (slice 560): how answers are judged, and one saved dictionary (`umbra_state`).
## Passes, strips, meter errors and middles are worked out (UmbraSky), never saved.
## Every judge gives "" for accepted, else the id of a hint. Limits and hints: data/umbra.json.

const TABLE: StringName = &"umbra"
## Saved ids: never rename or reorder these.
const ORDER: Array[String] = ["", "camped", "viewed", "blinked", "timed", "centered", "sided", "dark"]
const KEYS: Array[String] = ["stage", "viewers", "out", "since", "strips", "strip_posts", "now", "now_pass",
	"matched", "flag", "flag_pass", "seen", "wait_until", "by", "now_owner", "line_seconds", "bar_passes", "bars", "flag_at",
	"near_side", "angles", "lux_step", "lamp", "audience", "watched", "lin_due"]
const INT_KEYS: Array[String] = ["viewers", "out", "now_pass", "flag_pass", "seen", "lux_step", "lamp"]
const INT_LISTS: Array[String] = ["strips", "strip_posts", "bar_passes"]
const PASSES: int = 5
const VIEWERS: int = 11
const MAX_VIEWER_BITS: int = 4194303
const MAX_POST_BITS: int = 15
const MAX_STRIPS: int = 4
const MAX_BARS: int = 4  # Passes kept as measured, so one of the five is always left to foretell.
const PRESSES: int = 8
const EMPTY: float = -999.0
const MAX_PRESS_S: float = 60.0
const MAX_FLAG_KM: float = 30.0
const MAX_PLAYERS: int = 4
const MAX_ID: int = 64
const MAX_K: int = 10000000
## A strip is over, and a pass has begun, this many seconds from the pass's middle at the camp.
const OVER_S: float = 45.0
const BEGUN_S: float = 60.0
const MAX_WAIT_DAYS: float = 1.0 / 24.0
## The timetable a saved window number is held against. Fixed here, so that a change to the
## data can't turn a save away.
const SAVED_FIRST_MIDDLE_H: float = 3.0
const SAVED_BETWEEN_H: float = 11.0
## For floats that land a hair outside a limit they are meant to be on.
const SLACK: float = 1.0e-6
const TIME_SLACK: float = 1.0e-9


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, key, 0.0)


static func clean() -> Dictionary:
	var presses: Array = []
	presses.resize(PRESSES)
	presses.fill(EMPTY)
	return {
		"stage": "", "viewers": 0, "out": 0, "since": 0.0, "strips": [], "strip_posts": [], "now": presses,
		"now_pass": -1, "matched": false, "flag": 0.0, "flag_pass": 0, "seen": 0, "wait_until": 0.0, "by": [],
		"now_owner": ["", "", "", ""], "line_seconds": 0.0, "bar_passes": [], "bars": [], "flag_at": 0.0,
		"near_side": false, "angles": [], "lux_step": 0, "lamp": 0, "audience": {}, "watched": false, "lin_due": false,
	}


## A copy with every key, clean where an older save had none, and whole numbers as ints again after a trip through JSON.
## Only for a state that passed problem(): int() makes a number of anything.
static func filled(state: Dictionary) -> Dictionary:
	var out: Dictionary = clean()
	out.merge(state.duplicate(true), true)
	for key: String in INT_KEYS:
		out[key] = int(out[key])
	for who: String in out.audience:
		out.audience[who] = int(out.audience[who])
	for key: String in INT_LISTS:
		out[key] = (out[key] as Array).map(func(value: Variant) -> int: return int(value))
	return out


# --- For later slices ---------------------------------------------------------

## A new state with the strips of window `k` kept: four windows at most, the oldest goes first.
## `posts` has bit i for the meter of post i.
static func with_strip(state: Dictionary, k: int, posts: int) -> Dictionary:
	var out: Dictionary = state.duplicate(true)
	var strips: Array = out["strips"]
	var bits: Array = out["strip_posts"]
	var at: int = strips.find(k)
	if at >= 0:
		bits[at] = int(bits[at]) | posts
		return out
	at = strips.bsearch(k)
	strips.insert(at, k)
	bits.insert(at, posts)
	while strips.size() > MAX_STRIPS:
		strips.pop_front()
		bits.pop_front()
	return out


## A new state with one button press: the down or up mark at `post`, `at` seconds from the
## middle of window `k` at the camp. Another window's presses are cleared first.
static func with_press(state: Dictionary, k: int, post: int, up: bool, at: float, who: String = "") -> Dictionary:
	var out: Dictionary = state.duplicate(true)
	if out["now_pass"] != k:
		out["now"] = clean()["now"]
		out["now_pass"] = k
		out.now_owner = clean().now_owner
	if not out.has("now_owner"):
		out.now_owner = clean().now_owner
	out.now_owner[post] = "" if up else who
	out["now"][2 * post + (1 if up else 0)] = at
	return out


# --- The judging --------------------------------------------------------------

static func _within(value: float, low: float, high: float) -> bool:
	return value >= low - SLACK and value <= high + SLACK


## The accepted range first, then the slips.
static func _judge(what: String, value: float) -> String:
	if not is_finite(value):
		return "near"
	var accept: Array = DataManager.get_value(TABLE, "limits/%s/accept" % what, [])
	if _within(value, accept[0], accept[1]):
		return ""
	var slips: Dictionary = DataManager.get_value(TABLE, "limits/%s/slips" % what, {})
	for id: String in slips:
		for span: Array in slips[id]:
			if _within(value, span[0], span[1]):
				return id
	return "near"


## What the meter shows of viewer `i`: the light through it, and what it reads with its cap on.
static func viewer_lux(i: int) -> float:
	return float(DataManager.get_value(TABLE, "viewers/lux", [])[i]) + num("viewers/cap_lux")


## `passed` says of each viewer whether it is safe to look through.
static func judge_viewers(passed: Array) -> String:
	if passed.size() != VIEWERS or not passed.all(func(one: Variant) -> bool: return one is bool):
		return "near"
	if not passed.has(true):
		return "none_pass"
	if not passed.has(false):
		return "all_pass"
	var through: Array = DataManager.get_value(TABLE, "viewers/lux", [])
	for i: int in VIEWERS:
		if passed[i] != (float(through[i]) <= num("viewers/safe_lux")):
			return "near"
	return ""


static func judge_loss(percent: float) -> String:
	return _judge("loss", percent)


static func judge_moon(km: float) -> String:
	return _judge("moon", km)


static func judge_speed(km_s: float) -> String:
	return _judge("speed", km_s)


static func judge_width(km: float, seconds: float) -> String:
	if not (is_finite(km) and is_finite(seconds)) or seconds <= 0.0:
		return "near"
	var right: float = UmbraSky.num("sky/speed_km_s") * seconds
	var off: float = absf(km - right)
	# Huge numbers overflow, and infinite <= infinite would say yes.
	if not (is_finite(right) and is_finite(off)):
		return "near"
	return "" if off <= absf(right) * num("limits/width/share") + SLACK else "near"


## A width question must have a positive answer on the hundredths dial.
static func can_report_width(seconds: float) -> bool:
	var nearest: float = maxf(0.01, snappedf(seconds * UmbraSky.num("sky/speed_km_s"), 0.01))
	return judge_width(nearest, seconds) == ""


## The pass to predict from two measured ones: the nearest other, at a tie the higher. 0 for
## two that are not two different passes.
static func target_pass(a: int, b: int) -> int:
	return 0 if a == b else next_pass([a, b])


## The same for any `measured` pass numbers, never the pass `flagged` already has the flag for.
static func next_pass(measured: Array[int], flagged: int = 0) -> int:
	var best: int = 0
	var best_gap: int = PASSES
	if measured.size() < 2 or measured.any(func(one: int) -> bool: return one < 1 or one > PASSES):
		return 0
	for other: int in range(1, PASSES + 1):
		var gap: int = measured.map(func(one: int) -> int: return absi(other - one)).min()
		if other not in measured and other != flagged and gap <= best_gap:
			best = other
			best_gap = gap
	return best


## Where the middle of pass `pass_number` will be. `measured` holds the middles the player's own
## strips gave. Repeating one of those is refused even where it would do: neighbors are close.
static func judge_flag(km: float, pass_number: int, measured: Array) -> String:
	if not is_finite(km) or pass_number < 1 or pass_number > PASSES:
		return "near"
	for middle: float in measured:
		if absf(km - middle) <= num("limits/flag/same_km") + SLACK:
			return "same_middle"
	var truth: float = UmbraSky.middle_km(pass_number)
	if absf(km - truth) <= num("limits/flag/accept_km") + SLACK:
		return ""
	return "wrong_side" if absf(km + truth) <= num("limits/flag/wrong_side_km") + SLACK else "near"


static func judge_dark_minutes(minutes: float) -> String:
	return _judge("dark_minutes", minutes)


static func judge_dark_lux(lux: float) -> String:
	return _judge("dark_lux", lux)


## The words for a hint id, "" for accepted.
static func hint(id: String) -> String:
	return "" if id == "" else str(DataManager.get_value(TABLE, "hints/" + id, ""))


# --- The save -----------------------------------------------------------------

## An int, or a whole float as JSON gives it back.
static func _int_in(value: Variant, low: int, high: int) -> bool:
	if typeof(value) == TYPE_FLOAT:
		return is_finite(value) and value == floorf(value) and value >= low and value <= high
	return typeof(value) == TYPE_INT and value >= low and value <= high


static func _float_in(value: Variant, low: float, high: float) -> bool:
	return typeof(value) == TYPE_FLOAT and is_finite(value) and value >= low and value <= high


static func _one_of(value: Variant, known: Array[String]) -> bool:
	return typeof(value) == TYPE_STRING and value in known


static func _only_from(raw: Variant, keys: Array[String]) -> bool:
	return raw is Dictionary and (raw as Dictionary).keys().all(func(key: Variant) -> bool: return key is String and key in keys)


static func _list_of(value: Variant, most: int) -> bool:
	return value is Array and (value as Array).size() <= most


## True when window `value` is a pass whose middle, moved by `after_s`, is not after `now`.
static func _pass_by(value: Variant, after_s: float, now: float) -> bool:
	if not _int_in(value, 0, MAX_K) or UmbraSky.pass_of(int(value)) == 0:
		return false
	var middle: float = (SAVED_FIRST_MIDDLE_H + int(value) * SAVED_BETWEEN_H) / 24.0
	return middle + after_s / GameClock.DEFAULT_SECONDS_PER_DAY <= now + TIME_SLACK


## Why a saved umbra_state can't be loaded, or "". `now` is the save's own clock, in farm days.
## Keys an older save didn't have count as clean, as filled() makes them; an unknown key is refused.
static func problem(raw: Variant, now: float) -> String:
	# Only an empty book can be older than day 1.
	if not is_finite(now) or (now < 0.0 and (not raw is Dictionary or clean().merged(raw, true) != clean())):
		return UmbraMeters.line("bad_clock")
	if not _only_from(raw, KEYS):
		return "'umbra_state' must be a dictionary with only its own keys."
	# A clock before the first day still loads a book with nothing under way.
	now = maxf(now, 0.0)
	var state: Dictionary = clean()
	state.merge(raw, true)
	if not _one_of(state["stage"], ORDER):
		return "'umbra_state' has an unknown stage."
	if not _int_in(state["viewers"], 0, MAX_VIEWER_BITS):
		return "'umbra_state' has bad viewers."
	for i: int in VIEWERS:
		if (int(state["viewers"]) >> (2 * i)) & 3 == 2:
			return "'umbra_state' has a viewer passed but not tested."
	if not _int_in(state["out"], 0, MAX_POST_BITS) or not _int_in(state["seen"], 0, MAX_POST_BITS):
		return "'umbra_state' has a bad 'out' or 'seen'."
	if not _float_in(state["since"], 0.0, now + TIME_SLACK):
		return "'umbra_state' has its meters out since no real time."
	var strips: Variant = state["strips"]
	var bits: Variant = state["strip_posts"]
	if not _list_of(strips, MAX_STRIPS) or not _list_of(bits, MAX_STRIPS) or (strips as Array).size() != (bits as Array).size():
		return "'umbra_state' has strips that are no lists, too many, or not of one length."
	var last: int = -1
	for i: int in (strips as Array).size():
		if not _pass_by(strips[i], OVER_S, now) or int(strips[i]) <= last:
			return "'umbra_state' has a strip that is no pass, not over, or out of order."
		last = int(strips[i])
		if not _int_in(bits[i], 1, MAX_POST_BITS):
			return "'umbra_state' has a strip from no post."
	var presses: Variant = state["now"]
	if not presses is Array or (presses as Array).size() != PRESSES:
		return "'umbra_state' has the wrong number of presses."
	var pressed: bool = false
	for at: Variant in presses:
		if typeof(at) != TYPE_FLOAT or not (at == EMPTY or _float_in(at, -MAX_PRESS_S, MAX_PRESS_S)):
			return "'umbra_state' has a press at no real second."
		pressed = pressed or at != EMPTY
	if not _int_in(state["now_pass"], -1, MAX_K):
		return "'umbra_state' has a bad 'now_pass'."
	if int(state["now_pass"]) == -1:
		if pressed:
			return "'umbra_state' has presses with no pass."
	elif not _pass_by(state["now_pass"], -BEGUN_S, now):
		return "'umbra_state' has presses at a window that is no pass, or has not begun."
	if not _list_of(state.now_owner, UmbraSky.POSTS) or state.now_owner.size() != UmbraSky.POSTS:
		return "'umbra_state' has the wrong number of owners."
	for post: int in UmbraSky.POSTS:
		var owner: Variant = state.now_owner[post]
		var down: float = presses[2 * post]
		var up: float = presses[2 * post + 1]
		# Before the tools open, older books can hold independent marks.
		if state.stage == "blinked" and up != EMPTY and (down == EMPTY or up <= down):
			return "'umbra_state' has a rising mark without an earlier falling mark."
		if not owner is String or owner.length() > MAX_ID:
			return "'umbra_state' has a bad owner."
		if owner != "" and (down == EMPTY or up != EMPTY):
			return "'umbra_state' has an owner without a pending down."
	if not _float_in(state.line_seconds, 0.0, 2.0 * MAX_PRESS_S):
		return "'umbra_state' has a bad camp duration."
	if state.line_seconds > 0.0 and (state.stage != "blinked" or not can_report_width(state.line_seconds)):
		return "'umbra_state' has a bad camp duration."
	if state.stage == "blinked" and state.seen >= UmbraQuests.LINE_HINTS.size():
		return "'umbra_state' has a bad timing hint."
	if typeof(state["matched"]) != TYPE_BOOL:
		return "'umbra_state' has a bad 'matched'."
	if not _float_in(state["flag"], -MAX_FLAG_KM, MAX_FLAG_KM) or not _int_in(state["flag_pass"], 0, PASSES):
		return "'umbra_state' has a bad flag."
	if int(state["flag_pass"]) == 0 and state["flag"] != 0.0:
		return "'umbra_state' has a flag for no pass."
	if not _float_in(state.flag_at, 0.0, now + MAX_WAIT_DAYS + TIME_SLACK) or (int(state.flag_pass) == 0 and state.flag_at != 0.0):
		return "'umbra_state' has a flag from no real time."
	if not _float_in(state["wait_until"], 0.0, now + MAX_WAIT_DAYS + TIME_SLACK):
		return "'umbra_state' waits until no real time."
	if not _list_of(state.bar_passes, MAX_BARS) or not state.bars is Array or state.bars.size() != 2 * state.bar_passes.size():
		return "'umbra_state' has measured bars that are no lists, too many, or not two to a pass."
	last = -1
	var numbers: Array[int] = []
	for k: Variant in state.bar_passes:
		if not _pass_by(k, -BEGUN_S, now) or int(k) <= last or UmbraSky.pass_of(int(k)) in numbers:
			return "'umbra_state' has bars of no pass, not begun, out of order, or of one number twice."
		last = int(k)
		numbers.append(UmbraSky.pass_of(last))
	for bar: Variant in state.bars:
		if not _float_in(bar, SLACK, 2.0 * MAX_PRESS_S):
			return "'umbra_state' has a bar of no real length."
	if not state.near_side is bool or (state.near_side and state.stage not in ["centered", "sided", "dark"]):
		return "'umbra_state' has a bad choice of camp."
	if not _list_of(state.angles, UmbraWidest.READS) or (not state.near_side and not state.angles.is_empty()):
		return "'umbra_state' has readings without a camp or too many readings."
	for angle: Variant in state.angles:
		if not _float_in(angle, 36.8, 38.8):
			return "'umbra_state' has an impossible staff reading."
	if not UmbraDark.valid(state):
		return "'umbra_state' has a bad ledge record."
	if not _list_of(state["by"], MAX_PLAYERS):
		return "'umbra_state' has a 'by' that is no list, or too long."
	var by: Array = state["by"]
	for id: Variant in by:
		if typeof(id) != TYPE_STRING or id == "" or (id as String).length() > MAX_ID or by.count(id) != 1:
			return "'umbra_state' has a bad player in 'by', or one twice."
	return ""
