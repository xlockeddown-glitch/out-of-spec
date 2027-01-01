class_name UmbraQuests
extends RefCounted

const PONCHO := "bring_a_poncho"
const BLINK := "blink"
const LINE := "stand_in_a_line"
const EDGE := "the_shadows_edge"
const WIDEST := "the_wrong_side_of_the_moon"
const DARK := "dark"
enum { HESTER, DESMOND, FIRST_MEMBER, BOARD = 11, MARKS, WATCH, LOSS, MOON, SPEED, SHADE, FLAG, GLOBE, STAFF, MINUTES }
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
	if state.stage == "blinked":
		return UmbraCase.hint(LINE_HINTS[state.seen]) if state.seen >= 0 and state.seen < LINE_HINTS.size() else ""
	if state.stage == "timed":
		return UmbraEdge.last_hint(state)
	if state.stage == "centered" and state.angles.size() == UmbraWidest.READS:
		return UmbraCase.hint(UmbraWidest.HINTS[state.seen]) if state.seen < UmbraWidest.HINTS.size() else ""
	if state.stage not in ["camped", "viewed"]:
		return ""
	var index: int = int(state.seen) & (WIDTH - 1)
	return UmbraCase.hint(HINTS[index]) if index < HINTS.size() else ""


static func _wait(state: Dictionary) -> String:
	var left: int = ceili((float(state.wait_until) - GameClock.elapsed_days - UmbraCase.TIME_SLACK) * 1440.0)
	if state.stage == "blinked":
		return line("wait").format({"n": Shuttle.span_text(maxi(1, left) / 60.0)})
	if state.stage == "timed":
		return UmbraEdge.line("wait").format({"n": Shuttle.span_text(maxi(1, left) / 60.0)})
	if state.stage == "centered":
		return UmbraWidest.line("wait").format({"n": Shuttle.span_text(maxi(1, left) / 60.0)})
	var key := "marks" if state.stage == "camped" else ("moon" if int(state.seen) & WIDTH else "loss")
	return words("wait/" + key).format({"n": Shuttle.span_text(maxi(1, left) / 60.0)})


static func paired(state: Dictionary) -> bool:
	for posts: int in UmbraMeters.kept(state, GameClock.elapsed_days).strip_posts:
		if posts & BOTH == BOTH:
			return true
	return false


static func question(farm: Node) -> int:
	if farm.umbra_stage == "blinked" and farm._quest_open(LINE):
		return SHADE if farm.umbra_state.line_seconds > 0.0 else SPEED
	if farm.umbra_stage == "timed" and farm._quest_open(EDGE):
		return FLAG
	if farm.umbra_stage == "centered" and farm._quest_open(WIDEST) and QuestEngine.is_done(farm, "shuttle_exam") and QuestEngine.is_done(farm, EDGE):
		if farm.umbra_side == "measured":
			return MINUTES
		return STAFF if farm.umbra_state.near_side else GLOBE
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
	if state.stage == "dark":
		return UmbraDark.line("desmond" if what == DESMOND else "hester")
	if state.stage == "sided" and what == HESTER and farm._quest_open(DARK):
		return UmbraDark.line("offer")
	if state.stage == "sided":
		return UmbraWidest.line("desmond" if what == DESMOND else "seats")
	var pause: bool = ask >= 0 and waiting(state)
	if ask in [GLOBE, STAFF, MINUTES]:
		if what == DESMOND:
			return UmbraWidest.line("desmond")
		return _wait(state) if pause else UmbraWidest.say(state)
	if what == DESMOND:
		if ask in [SPEED, SHADE]:
			return line("desmond_wait" if pause else "crossing")
		var key: String = str(state.stage)
		if pause and ask != FLAG:
			key = {MARKS: "marks", LOSS: "loss", MOON: "moon"}[ask]
		elif key == "viewed" and ask == MOON:
			key = "paper"
		elif UmbraMeters.stage_index(state) > UmbraCase.ORDER.find("blinked"):
			return line("repeat")
		return words("desmond/" + (key if key != "" else "first"))
	if pause:
		return _wait(state)
	if ask == FLAG or UmbraMeters.stage_index(state) > UmbraCase.ORDER.find("timed"):
		return UmbraEdge.say(farm)
	if ask == SPEED:
		return instructions(reading(state, farm.world_seed, GameClock.elapsed_days))
	if ask == SHADE:
		return line("width").format({"time": SP811.number(state.line_seconds)})
	if UmbraMeters.stage_index(state) >= UmbraCase.ORDER.find("timed"):
		return line("later")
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
	if what in [SPEED, SHADE]:
		if farm._walkers().is_in_area(who):
			return UmbraMeters.line("on_foot")
		if UmbraStone.is_open(farm):
			why = _tools(farm, who)
			if why != "":
				return why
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
	if what == FLAG:
		return UmbraEdge.see_ring(farm, who)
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
	if what == FLAG:
		return UmbraEdge.set_flag(farm, who, value, second)
	if what in [GLOBE, MINUTES]:
		return UmbraWidest.tell(farm, who, what, value, second)
	if what not in [LOSS, MOON, SPEED, SHADE] or not is_finite(value) or second != 0:
		return _reply(false, words("unknown"))
	var why: String = _problem(farm, who, what)
	return _reply(false, why) if why != "" else _judge(farm, who, what, value)


static func _judge(farm: Node, who: String, what: int, value: float) -> Dictionary:
	var state: Dictionary = farm.umbra_state.duplicate(true)
	if what != question(farm):
		var late: bool = (what == MARKS and state.stage == "viewed") or (what == LOSS and question(farm) == MOON) or state.stage == "blinked"
		if what in [SPEED, SHADE]:
			late = question(farm) == SHADE or UmbraMeters.stage_index(state) >= UmbraCase.ORDER.find("timed")
		return _reply(false, words("told" if late else "closed"))
	var marks: Array = UmbraMeters.passed_list(state)
	if (what == MARKS and marks.is_empty()) or (what in [LOSS, MOON] and not paired(state)):
		return _reply(false, say(farm, HESTER))
	if waiting(state):
		return _reply(false, _not_yet(state, who))
	var crossing: Dictionary = {}
	if what == SPEED:
		crossing = reading(state, farm.world_seed, GameClock.elapsed_days)
		if crossing.is_empty():
			return _reply(false, line("need"))
	if what in [SPEED, SHADE] and GameClock.waits_within(UmbraCase.MAX_WAIT_DAYS):
		return _reply(false, GameState.NO_TIME_TONIGHT)
	var slip: String
	match what:
		MARKS: slip = UmbraCase.judge_viewers(marks)
		LOSS: slip = UmbraCase.judge_loss(value)
		MOON: slip = UmbraCase.judge_moon(value)
		SPEED: slip = UmbraCase.judge_speed(value)
		SHADE: slip = UmbraCase.judge_width(value, state.line_seconds)
	state.by = [who]
	if slip != "":
		state.wait_until = GameClock.elapsed_days + UmbraCase.MAX_WAIT_DAYS
		state.seen = (WIDTH if what == MOON else 0) | (LINE_HINTS if what in [SPEED, SHADE] else HINTS).find(slip)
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
	if what == SPEED:
		state.line_seconds = crossing.seconds
		return _write(farm, state, line("accepted"))
	if what == SHADE:
		state.line_seconds = 0.0
		state.stage = "timed"
		return _write(farm, state, line("finish"))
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


## A friend who sent the same answer in the same moment hears that it was told.
static func _not_yet(state: Dictionary, who: String) -> String:
	var together: bool = float(state.wait_until) - GameClock.elapsed_days >= UmbraCase.MAX_WAIT_DAYS - UmbraCase.TIME_SLACK
	return words("told") if together and who not in state.by else _wait(state)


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
		if post < 0 or post >= UmbraSky.POSTS:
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
	var marked: Dictionary = UmbraCase.with_press(state, k, post, up, seconds, who)
	return _record(farm, UmbraEdge.noted(marked, farm.world_seed, host) if up else marked, "up" if up else "down")


static func left(farm: Node, who: String) -> void:
	if who == "" or who not in farm.umbra_state.now_owner:
		return
	var state: Dictionary = farm.umbra_state.duplicate(true)
	for post: int in UmbraSky.POSTS:
		if state.now_owner[post] == who:
			state.now[2 * post] = UmbraCase.EMPTY
			state.now_owner[post] = ""
	_write(farm, state, "")


# Take both marks from one instrument. Strip labels stay on their printed clock. Within one post
# (`alone`) no clock needs matching.
static func _pair(state: Dictionary, seed_value: int, k: int, post: int, alone: bool = false) -> Dictionary:
	var down: float = state.now[2 * post]
	var up: float = state.now[2 * post + 1]
	if k == state.now_pass and down != UmbraCase.EMPTY and up > down:
		return {"down": down, "up": up, "offset": 0.0, "source": line("phone")}
	var slot: int = state.strips.find(k)
	if not (state.matched or alone) or slot < 0 or not (int(state.strip_posts[slot]) & (1 << post)):
		return {}
	var read: Dictionary = UmbraSky.read_strip(UmbraSky.strip(seed_value, k, post))
	if not read.is_empty():
		read.offset = UmbraSky.clock_offsets()[post]
		read.source = UmbraStone.word(post, "meter")
	return read


static func _middle(pair: Dictionary) -> float:
	return (pair.down + pair.up) / 2.0 - pair.offset


static func reading(book: Dictionary, seed_value: int, days: float) -> Dictionary:
	var state: Dictionary = UmbraMeters.kept(book, days)
	var windows: Array = state.strips.duplicate()
	if state.now_pass >= 0 and state.now_pass not in windows:
		windows.insert(windows.bsearch(state.now_pass), state.now_pass)
	windows.reverse()
	for k: int in windows:
		var camp: Dictionary = _pair(state, seed_value, k, UmbraSky.CAMP)
		var east: Dictionary = _pair(state, seed_value, k, UmbraSky.EAST)
		if camp.is_empty() or east.is_empty():
			continue
		var gap: float = _middle(east) - _middle(camp)
		var seconds: float = camp.up - camp.down
		if gap > 0.0 and UmbraCase.can_report_width(seconds):
			return {"k": k, "camp": camp, "east": east, "gap": gap, "seconds": seconds}
	return {}


static func _row(pair: Dictionary, post: int) -> String:
	return line("row").format({"place": UmbraStone.word(post, "place"), "source": pair.source,
		"down": SP811.number(pair.down), "up": SP811.number(pair.up), "offset": SP811.signed(pair.offset, 1)})


static func instructions(crossing: Dictionary) -> String:
	if crossing.is_empty():
		return line("need")
	return line("speed").format({"day": SP811.integer(floori(UmbraMeters._middle(crossing.k)) + 1),
		"camp": _row(crossing.camp, UmbraSky.CAMP), "east": _row(crossing.east, UmbraSky.EAST),
		"km": SP811.integer(UmbraStone.km(UmbraSky.EAST))})
