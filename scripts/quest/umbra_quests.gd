class_name UmbraQuests
extends RefCounted

const PONCHO := "bring_a_poncho"
const BLINK := "blink"
enum { HESTER, DESMOND, FIRST_MEMBER, BOARD = 11, MARKS, WATCH, LOSS, MOON }
# Until blinked, seen's four validated bits are free. The high bit means loss accepted,
# the low three keep the last paid hint even when a friend edits the marks.
const WIDTH := 8
const HINTS := ["", "near", "none_pass", "all_pass", "two_meters", "what_was_left", "width_not_area"]
const LINE_HINTS := ["", "near", "clocks_unmatched", "clock_wrong_way", "time_it_stayed"]
const BOTH := (1 << UmbraSky.CAMP) | (1 << UmbraSky.EAST)
# Offsets shared by the figures, the prompt and the host.
const PLACES: Array[Vector2] = [
	Vector2(-2.5, 0), Vector2(-2.5, 3.1), Vector2(-7.1, -2.1), Vector2(-6.7, -4.1),
	Vector2(-3.3, -6.7), Vector2(-1.4, -6.2), Vector2(2.5, -6.8), Vector2(4.4, -6.2),
	Vector2(0.3, -2.4), Vector2(6.4, 1.5), Vector2(6.2, 3.4),
]


static func words(key: String) -> String:
	return str(DataManager.get_value(UmbraCase.TABLE, "society/" + key, ""))


static func opened(farm: Node) -> bool:
	return farm.quest_state.has(PONCHO) or farm.umbra_stage != ""


static func spot(what: int) -> Vector2:
	return UmbraCamp.CENTER + (UmbraCamp.BOARD_AT if what == BOARD else PLACES[what])


static func waiting(state: Dictionary) -> bool:
	return float(state.wait_until) > GameClock.elapsed_days + UmbraCase.TIME_SLACK


static func last_hint(state: Dictionary) -> String:
	if state.stage not in ["camped", "viewed"]:
		return ""
	var index: int = int(state.seen) & (WIDTH - 1)
	return UmbraCase.hint(HINTS[index]) if index < HINTS.size() else ""


static func _wait(state: Dictionary) -> String:
	var left: int = ceili((float(state.wait_until) - GameClock.elapsed_days - UmbraCase.TIME_SLACK) * 1440.0)
	var key := "marks" if state.stage == "camped" else ("moon" if int(state.seen) & WIDTH else "loss")
	return words("wait/" + key).format({"n": SP811.integer(maxi(1, left))})


static func paired(state: Dictionary) -> bool:
	for posts: int in UmbraMeters.kept(state, GameClock.elapsed_days).strip_posts:
		if posts & BOTH == BOTH:
			return true
	return false


static func question(farm: Node) -> int:
	if farm.umbra_stage == "viewed" and farm._quest_open(BLINK):
		return MOON if int(farm.umbra_state.seen) & WIDTH else LOSS
	return MARKS if farm.umbra_stage == "camped" and farm._quest_open(PONCHO) else -1


static func say_after_greeting(farm: Node) -> String:
	return words("test" if UmbraMeters.sunlight(farm) else "later")


static func say(farm: Node, what: int) -> String:
	var state: Dictionary = farm.umbra_state
	if what == BOARD:
		return words("pool" if farm.quest_state.has(BLINK) else "brochure")
	if what >= FIRST_MEMBER:
		return words("members/%d" % (what - FIRST_MEMBER))
	var ask: int = question(farm)
	var pause: bool = ask >= 0 and waiting(state)
	if what == DESMOND:
		var key: String = str(state.stage)
		if pause:
			key = {MARKS: "marks", LOSS: "loss", MOON: "moon"}[ask]
		elif key == "viewed" and ask == MOON:
			key = "paper"
		elif UmbraMeters.stage_index(state) > UmbraCase.ORDER.find("blinked"):
			key = "blinked"
		return words("desmond/" + (key if key != "" else "first"))
	if pause:
		return _wait(state)
	if state.stage == "":
		return words("hello")
	if ask == MARKS:
		if not UmbraMeters.passed_list(state).is_empty():
			return words("ready")
		return say_after_greeting(farm)
	if ask == LOSS or ask == MOON:
		if not paired(state):
			return words("watch")
		return words("loss" if ask == LOSS else "moon").format({"blur": SP811.number(UmbraSky.num("sky/blur_km"), 1)})
	return words("thanks" if state.stage == "viewed" else "fold")


static func _reply(ok: bool, said: String) -> Dictionary:
	return {"ok": ok, "said": said}


static func _problem(farm: Node, who: String, what: int) -> String:
	var why: String = UmbraMeters._guard(farm, who)
	if why != "":
		return why
	if not opened(farm):
		return words("closed")
	if what == WATCH:
		var foot: Vector2 = ClaimCase.foot_of(farm, who)
		if not foot.is_finite():
			return UmbraMeters.line("on_foot")
		return "" if UmbraCamp.covers(foot) else UmbraMeters.line("too_far")
	return UmbraMeters.reach_problem(farm, who, spot(what if what <= BOARD else HESTER))


static func _write(farm: Node, state: Dictionary, said: String, ok: bool = true) -> Dictionary:
	var problem: String = UmbraCase.problem(state, GameClock.elapsed_days)
	if problem != "":
		return _reply(false, problem)
	farm.umbra_state = state
	farm.umbra_changed.emit()
	return _reply(ok, said)


static func visit(farm: Node, who: String, what: int) -> Dictionary:
	if what < HESTER or what > WATCH:
		return _reply(false, words("unknown"))
	var why: String = _problem(farm, who, what)
	if why != "":
		return _reply(false, why)
	if what == MARKS:
		return _judge(farm, who, what, 0.0)
	var state: Dictionary = farm.umbra_state.duplicate(true)
	if what == WATCH:
		var now: float = GameClock.elapsed_days
		if state.stage != "viewed" or not farm._quest_open(BLINK) or UmbraPass.share(now) >= 1.0:
			return _reply(false, words("watch"))
		# The Society runs both for an eyewitness. Only kept() produces strips.
		var start: float = UmbraPass._middle_days(UmbraPass._window(now)) - UmbraMeters._days(UmbraMeters.num("before_s"))
		if state.out & BOTH == BOTH and state.since <= start:
			return _reply(false, UmbraMeters.line("writing"))
		state = UmbraMeters.kept(state, now).duplicate(true)
		state.out |= BOTH
		state.since = start
		return _write(farm, state, UmbraMeters.line("writing"))
	if what != HESTER or state.stage != "":
		return _reply(true, say(farm, what))
	if not farm._quest_open(PONCHO):
		return _reply(false, words("closed"))
	state.stage = "camped"
	return _write(farm, state, words("hello") + " " + words("safety") + " " + say_after_greeting(farm))


static func answer(farm: Node, who: String, what: int, value: float, second: int) -> Dictionary:
	if what not in [LOSS, MOON] or not is_finite(value) or second != 0:
		return _reply(false, words("unknown"))
	var why: String = _problem(farm, who, what)
	return _reply(false, why) if why != "" else _judge(farm, who, what, value)


static func _judge(farm: Node, who: String, what: int, value: float) -> Dictionary:
	var state: Dictionary = farm.umbra_state.duplicate(true)
	if what != question(farm):
		var late: bool = (what == MARKS and state.stage == "viewed") or (what == LOSS and question(farm) == MOON) or state.stage == "blinked"
		return _reply(false, words("told" if late else "closed"))
	var marks: Array = UmbraMeters.passed_list(state)
	if (what == MARKS and marks.is_empty()) or (what != MARKS and not paired(state)):
		return _reply(false, say(farm, HESTER))
	if waiting(state):
		var together: bool = float(state.wait_until) - GameClock.elapsed_days >= UmbraCase.MAX_WAIT_DAYS - UmbraCase.TIME_SLACK
		return _reply(false, words("told") if together and who not in state.by else _wait(state))
	var slip: String
	match what:
		MARKS: slip = UmbraCase.judge_viewers(marks)
		LOSS: slip = UmbraCase.judge_loss(value)
		MOON: slip = UmbraCase.judge_moon(value)
	state.by = [who]
	if slip != "":
		state.wait_until = GameClock.elapsed_days + UmbraCase.MAX_WAIT_DAYS
		state.seen = (WIDTH if what == MOON else 0) | HINTS.find(slip)
		return _write(farm, state, last_hint(state) + " " + _wait(state), false)
	state.wait_until = 0.0
	state.seen = 0
	if what == MARKS:
		state.stage = "viewed"
		state.viewers = 0
		return _write(farm, state, words("shoes"))
	if what == LOSS:
		state.seen = WIDTH
		return _write(farm, state, words("third"))
	state.stage = "blinked"
	state.strips.clear()
	state.strip_posts.clear()
	state.out &= ~BOTH
	if state.out == 0:
		state.since = 0.0
	var done: Dictionary = _write(farm, state, words("fold"))
	if done.ok:
		farm.post_phone("DR. LIN: " + words("lin"))  # Her own line, so that the log keeps it as hers.
	return done


static func line(key: String) -> String:
	return str(DataManager.get_value(UmbraCase.TABLE, "line_test/" + key, ""))


static func _tools(farm: Node, who: String) -> String:
	var why: String = UmbraMeters._guard(farm, who)
	if why != "":
		return why
	var walkers: Node = farm._walkers()
	if walkers.is_riding(who) or walkers.is_in_zone(who) or walkers.on_moon.has(who) or farm.place_of(who) != ZonePresence.FARM:
		return UmbraMeters.line("on_foot")
	return "" if UmbraStone.is_open(farm) else words("closed")


static func _record(farm: Node, state: Dictionary, key: String) -> Dictionary:
	var result: Dictionary = _write(farm, state, line(key))
	return UmbraMeters._answer(result.ok, result.said)


static func match_clocks(farm: Node, who: String) -> Dictionary:
	var why: String = _tools(farm, who)
	if why == "" and farm._walkers().is_in_area(who):
		why = UmbraMeters.line("on_foot")
	if why == "":
		why = UmbraMeters.reach_problem(farm, who, UmbraMeters.rack_at())
	if why == "" and farm.umbra_state.out != 0:
		why = line("out")
	if why != "":
		return UmbraMeters._answer(false, why)
	var state: Dictionary = farm.umbra_state.duplicate(true)
	state.matched = true
	return _record(farm, state, "matched")


static func at_card(at: Vector3, post: int) -> bool:
	var card: Vector3 = WalkArea.get_area(UmbraStone.id_of(post)).cell_to_world(UmbraStone.CARD)
	return Vector2(at.x - card.x, at.z - card.z).length() <= WalkArea.REACH_M


static func press(farm: Node, who: String, up: bool, at: float) -> Dictionary:
	var why: String = _tools(farm, who)
	if why != "":
		return UmbraMeters._answer(false, why)
	var walkers: Node = farm._walkers()
	var post: int = UmbraSky.CAMP
	if walkers.is_in_area(who):
		post = UmbraStone.post_of(walkers.in_area[who].area)
		if post < 0:
			return UmbraMeters._answer(false, UmbraMeters.line("on_foot"))
		if not at_card(walkers.spot(walkers.in_area[who].pose), post):
			return UmbraMeters._answer(false, UmbraMeters.line("too_far"))
	else:
		why = UmbraMeters.reach_problem(farm, who, UmbraMeters.rack_at())
		if why != "":
			return UmbraMeters._answer(false, why)
	# Each phone saw the needle on its own clock. Receipt time only bounds the stamp.
	var host: float = GameClock.elapsed_days
	var skew: float = UmbraCase.num("line_test/skew_minutes") / 1440.0
	if not is_finite(at) or at < 0.0 or at > UmbraMeters._middle(UmbraCase.MAX_K) + 1.0 or absf(host - at) > skew + UmbraCase.TIME_SLACK:
		return UmbraMeters._answer(false, words("unknown"))
	var k: int = UmbraMeters._nearest(at)
	var seconds: float = UmbraPass._seconds_from(k, at)
	if absf(seconds) > UmbraCase.MAX_PRESS_S + UmbraCase.SLACK or not UmbraCase._pass_by(k, -UmbraCase.BEGUN_S, host):
		return UmbraMeters._answer(false, line("miss"))
	seconds = clampf(seconds, -UmbraCase.MAX_PRESS_S, UmbraCase.MAX_PRESS_S)
	var state: Dictionary = farm.umbra_state
	var same: bool = state.now_pass == k
	var i: int = 2 * post
	if same and (state.now[i + int(up)] != UmbraCase.EMPTY or (not up and state.now[i + 1] != UmbraCase.EMPTY)):
		return UmbraMeters._answer(false, line("taken"))
	if up:
		if not same or state.now[i] == UmbraCase.EMPTY or seconds <= state.now[i]:
			return UmbraMeters._answer(false, line("order"))
		if state.now_owner[post] != who:
			return UmbraMeters._answer(false, line("owner"))
	return _record(farm, UmbraCase.with_press(state, k, post, up, seconds, who), "up" if up else "down")


static func left(farm: Node, who: String) -> void:
	if who == "" or who not in farm.umbra_state.now_owner:
		return
	var state: Dictionary = farm.umbra_state.duplicate(true)
	for post: int in UmbraSky.POSTS:
		if state.now_owner[post] == who:
			state.now[2 * post] = UmbraCase.EMPTY
			state.now_owner[post] = ""
	_write(farm, state, "")
