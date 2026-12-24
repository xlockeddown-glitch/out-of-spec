class_name UmbraMeters
extends RefCounted
## The Umbra Society's light meters (slice 563): where the viewers are marked and the meters are
## put out, and which strips they have written by now. Only the host writes `umbra_state`, never
## its stage. Lines and reach: data/umbra.json, "meter_pages".

const UNSAFE: int = 1
const SAFE: int = 3
## A meter has to stand out this long before a pass's middle to write its strip.
const BEFORE_S: float = 30.0


static func value(key: String) -> Variant:
	return DataManager.get_value(UmbraCase.TABLE, "meter_pages/" + key, null)


static func line(key: String) -> String:
	return str(DataManager.get_value(UmbraCase.TABLE, "meter_pages/" + key, ""))


static func card_at() -> Vector2:
	return UmbraCamp.CENTER + UmbraCamp.SUN_CARD_AT


static func rack_at() -> Vector2:
	return UmbraCamp.CENTER + UmbraCamp.RACK_AT


static func stage_index(state: Dictionary) -> int:
	return UmbraCase.ORDER.find(str(state["stage"]))


static func reach_problem(farm: Node, who: String, at: Vector2) -> String:
	var foot: Vector2 = ClaimCase.foot_of(farm, who)
	if not foot.is_finite():
		return line("on_foot")
	return "" if foot.distance_to(at) <= float(value("reach_m")) else line("too_far")


static func sun_up() -> bool:
	var hour: float = GameClock.get_hour()
	return hour >= float(value("day_from_h")) and hour <= float(value("day_until_h"))


## The mark of each viewer: 0 untested, UNSAFE or SAFE.
static func marks(state: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for i: int in UmbraCase.VIEWERS:
		out.append((int(state["viewers"]) >> (2 * i)) & 3)
	return out


## What UmbraCase.judge_viewers takes, empty while one viewer is untested.
static func passed_list(state: Dictionary) -> Array:
	var each: Array[int] = marks(state)
	return [] if each.has(0) else each.map(func(mark: int) -> bool: return mark == SAFE)


## Where the meter of `post` is handled, INF where it has no stand. A later slice adds the stones.
static func place_of(state: Dictionary, post: int) -> Vector2:
	if post == UmbraSky.CAMP or (post == UmbraSky.EAST and stage_index(state) < UmbraCase.ORDER.find("blinked")):
		return rack_at()
	return Vector2.INF


## The first window whose middle is after `now`, give or take one.
static func _last_window(now: float) -> int:
	return floori((now * 24.0 - UmbraSky.middle_h(0)) / (UmbraSky.middle_h(1) - UmbraSky.middle_h(0))) + 1


static func _middle(k: int) -> float:
	return UmbraSky.middle_h(k) / 24.0


static func _days(seconds: float) -> float:
	return seconds / GameClock.DEFAULT_SECONDS_PER_DAY


## Whether the meters have stood out long enough to write window `k`.
static func _stood_for(state: Dictionary, k: int) -> bool:
	return UmbraSky.pass_of(k) > 0 and float(state["since"]) <= _middle(k) - _days(BEFORE_S) + UmbraCase.TIME_SLACK


## The state with every strip the meters that are out have finished by `now`. So a pass writes
## while all sleep or are away, with no timer. Strips are read through this and nowhere else.
static func kept(state: Dictionary, now: float) -> Dictionary:
	if int(state["out"]) == 0:
		return state
	var last: int = _last_window(now)
	var found: Array[int] = []
	for k: int in range(last, maxi(-1, last - UmbraSky.SEASON - 1), -1):
		if _stood_for(state, k) and _middle(k) + _days(UmbraCase.OVER_S) <= now + UmbraCase.TIME_SLACK:
			found.push_front(k)
			if found.size() == UmbraCase.MAX_STRIPS:
				break
	var out: Dictionary = state
	for k: int in found:
		out = UmbraCase.with_strip(out, k, int(state["out"]))
	return out


static func writing(state: Dictionary, now: float) -> bool:
	if int(state["out"]) == 0:
		return false
	var last: int = _last_window(now)
	for k: int in range(maxi(0, last - 1), last + 2):
		if _stood_for(state, k) and now >= _middle(k) - _days(BEFORE_S) \
				and now + UmbraCase.TIME_SLACK < _middle(k) + _days(UmbraCase.OVER_S):
			return true
	return false


static func _guard(farm: Node, who: String) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	return ""


static func _answer(ok: bool, said: String) -> Dictionary:
	return { "ok": ok, "line": said }


## `seen` is the mark the player last saw, so that nobody writes over a friend's unseen.
static func do_view(farm: Node, who: String, index: int, pass_it: bool, seen: int) -> Dictionary:
	var why: String = _guard(farm, who)
	if why == "":
		why = reach_problem(farm, who, card_at())
	if why == "" and farm.umbra_stage != "camped":
		why = line("wrong_stage")
	if why == "" and (index < 0 or index >= UmbraCase.VIEWERS):
		why = line("bad_viewer")
	if why == "" and not sun_up():
		why = line("no_sun")
	if why != "":
		return _answer(false, why)
	var mark: int = SAFE if pass_it else UNSAFE
	var held: int = marks(farm.umbra_state)[index]
	if seen != held:
		return _answer(false, line("stale"))
	if mark == held:
		return _answer(false, line("same"))
	farm.umbra_state["viewers"] = (int(farm.umbra_state["viewers"]) & ~(3 << (2 * index))) | (mark << (2 * index))
	farm.umbra_changed.emit()
	return _answer(true, line("marked").format({ "n": SP811.integer(index + 1), "mark": line("mark_%d" % mark) }))


static func do_set(farm: Node, who: String, post: int, out: bool) -> Dictionary:
	var why: String = _guard(farm, who)
	if why == "" and not ClaimCase.foot_of(farm, who).is_finite():
		why = line("on_foot")
	if why == "" and stage_index(farm.umbra_state) <= UmbraCase.ORDER.find("camped"):
		why = line("viewers_first")
	if why == "" and (post < 0 or post >= UmbraSky.POSTS):
		why = line("bad_post")
	if why == "" and not place_of(farm.umbra_state, post).is_finite():
		why = line("no_stand")
	if why == "":
		why = reach_problem(farm, who, place_of(farm.umbra_state, post))
	if why != "":
		return _answer(false, why)
	var bit: int = 1 << post
	if (int(farm.umbra_state["out"]) & bit != 0) == out:
		return _answer(false, line("already_out" if out else "already_in"))
	var now: float = GameClock.elapsed_days
	if writing(farm.umbra_state, now):
		return _answer(false, line("writing"))
	# First what has been written, so that no strip is lost with the change.
	var state: Dictionary = kept(farm.umbra_state, now).duplicate(true)
	state["out"] = int(state["out"]) | bit if out else int(state["out"]) & ~bit
	if out:
		state["since"] = maxf(now, 0.0)
	elif state["out"] == 0:
		state["since"] = 0.0
	farm.umbra_state = state
	farm.umbra_changed.emit()
	var letter: String = str(DataManager.get_value(UmbraCase.TABLE, "meters/posts", [])[post]["meter"])
	return _answer(true, line("put_out" if out else "taken_in").format({ "letter": letter }))
