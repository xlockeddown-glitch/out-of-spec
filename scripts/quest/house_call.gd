class_name HouseCall
extends RefCounted
## House calls (slice 1190): from lab level 41, every third day somebody the players know asks for one
## gauge to be checked where it stands. The gauge and the lab's reference face away from each other, so
## one player reads the gauge, the other reads the reference, and each writes down the number they are
## told. A player alone writes their own number, and the friend at the place reads and writes the other.
##
## The point goes up and comes down again, because a gauge with some play reads differently on the way
## down. At the end the largest error (gauge minus reference) is judged by CalUncertainty, as on the bench.
##
## `house_call_state` is saved and sent to everyone; absent parts mean "not yet":
##   last    the day the latest call came, done how many were finished, recent the id of the last one
##   seen    goes up with every step and every change at a gauge, and never starts again. A command names
##           the one its page showed, so a late one changes nothing, also not in the next visit
##   call    {} or { id, from, point, rows, roles, since, cuts }
##     from    what `seen` was when the call began
##     rows    one for each point: { gauge, ref }, each only once it is written down
##     roles   { gauge, ref } -> the player at it, or "" for the friend
##     since   { gauge, ref } -> what `seen` was when that player got there
##   ended   { id, verdict, worst, pay, day } of the last finished call
## What the two gauges really show is in `house_call_secret`, the host's alone ({ refs, gauges }). Each
## player is only told their own, in the answer to their own command.
## Places, numbers and words: data/house_calls.json.

const TABLE: StringName = &"house_calls"
## Both live in the saved second_state and second_secret, under this key: no new field in the save.
const KEY: String = "house_call"
const GATE: String = "house_calls"
const GAUGE: String = "gauge"
const REF: String = "ref"
const SIDES: Array[String] = [GAUGE, REF]
const STEPS: Array[String] = ["open", "look", "leave", "swap", "friend", "next", "back", "pass", "close", "fail"]
const VERDICTS: Dictionary[String, String] = { "pass": CalUncertainty.PASS, "close": CalUncertainty.INDETERMINATE, "fail": CalUncertainty.FAIL }
const DEFAULTS: Dictionary[String, float] = { "every_days": 3.0, "hours": 1.0, "wrong_cut_pct": 15.0, "most_cut_pct": 45.0,
	"settle_s": 2.5, "changed_note_s": 4.0, "reach_m": 2.6, "slack_m": 0.8, "pass_share": 45.0, "close_share": 25.0, "fail_share": 30.0 }
## The reference shows tenths.
const REF_STEP: float = 0.1
const TRIES: int = 2000
const MOST_SEEN: int = 1000000000000


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, DEFAULTS[key])


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, "lines/" + key, ""))


static func rows() -> Array:
	return DataManager.get_value(TABLE, "calls", [])


## The place's row, or {} for one the data no longer has.
static func row(id: String) -> Dictionary:
	for each: Dictionary in rows():
		if str(each.id) == id:
			return each
	return {}


static func clean() -> Dictionary:
	return { "last": 0, "done": 0, "recent": "", "seen": 0, "call": {}, "ended": {} }


static func call_of(farm: Node) -> Dictionary:
	return farm.house_call_state.get("call", {})


static func row_of(farm: Node) -> Dictionary:
	return row(str(call_of(farm).get("id", "")))


static func is_open(farm: Node) -> bool:
	return not row_of(farm).is_empty()


static func spot(place: Dictionary) -> Vector2:
	return Vector2(float(place.spot[0]), float(place.spot[1]))


## What the point is set to in each row: up, then down again.
static func points(place: Dictionary) -> Array:
	return place.points


## Whether this point is on the way down.
static func goes_down(place: Dictionary, point: int) -> bool:
	return point > 0 and float(points(place)[point]) < float(points(place)[point - 1])


# --- The calibration ------------------------------------------------------------

## The expanded uncertainty of one error here: the reference's spec, reading the gauge to half a mark, and
## how well the point holds still. The same terms and coverage factor as on the bench.
static func expanded(place: Dictionary) -> float:
	var reference: float = CalUncertainty.spec_to_standard(float(place.ref_spec), 95.0)
	var reading: float = CalUncertainty.resolution_to_standard(float(place.step))
	var holds: float = float(place.holds)
	return CalUncertainty.coverage_factor() * sqrt(reference * reference + reading * reading + holds * holds)


static func limit(place: Dictionary) -> float:
	return CalUncertainty.acceptance_limit(float(place.allowed), expanded(place))


## The largest error still shown as passing, in the tenths that errors come in.
static func shown_limit(place: Dictionary) -> float:
	return floorf(limit(place) * 10.0 + 0.001) / 10.0


## Gauge minus reference. Both are in tenths, so the error is too.
static func error_of(gauge: float, ref: float) -> float:
	return snappedf(gauge - ref, REF_STEP)


## The error furthest from zero.
static func worst(gauges: Array, refs: Array) -> float:
	var out: float = 0.0
	for i: int in gauges.size():
		var off: float = error_of(float(gauges[i]), float(refs[i]))
		if absf(off) > absf(out):
			out = off
	return out


static func verdict(place: Dictionary, gauges: Array, refs: Array) -> String:
	# The allowance covers the rounding of the tenths.
	return CalUncertainty.classify(maxf(absf(worst(gauges, refs)) - 0.0001, 0.0), float(place.allowed), limit(place))


## What both gauges show at every point: { refs, gauges }. The verdict is picked first and then a gauge
## that earns it is looked for, so each of the three comes up often enough.
static func draw(place: Dictionary, seed_value: int) -> Dictionary:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value
	var wanted: String = CalUncertainty.PASS
	var roll: float = dice.randf() * (num("pass_share") + num("close_share") + num("fail_share"))
	if roll >= num("pass_share"):
		wanted = CalUncertainty.INDETERMINATE if roll < num("pass_share") + num("close_share") else CalUncertainty.FAIL
	var made: Dictionary = {}
	for i: int in TRIES:
		made = _one_gauge(place, dice)
		if verdict(place, made.gauges, made.refs) == wanted:
			break
	return made


## One made-up gauge: reads high or low everywhere (zero), more so further up (span), and lags on the way
## down (play).
static func _one_gauge(place: Dictionary, dice: RandomNumberGenerator) -> Dictionary:
	var allowed: float = float(place.allowed)
	var zero: float = dice.randf_range(-0.6, 0.6) * allowed
	var span: float = dice.randf_range(-0.9, 0.9) * allowed
	var play: float = dice.randf_range(0.1, 0.5) * allowed
	var refs: Array = []
	var gauges: Array = []
	for i: int in points(place).size():
		var at: float = float(points(place)[i])
		var really: float = at + dice.randf_range(-1.0, 1.0) * float(place.sets_within)
		var off: float = zero + span * at / float(place.full) + (play if goes_down(place, i) else 0.0)
		refs.append(snappedf(really, REF_STEP))
		gauges.append(clampf(snappedf(really + off, float(place.step)), 0.0, float(place.full)))
	return { "refs": refs, "gauges": gauges }


# --- Mornings (host) ------------------------------------------------------------

## Whether its friend is known by now and its place is there.
static func can_call(farm: Node, place: Dictionary) -> bool:
	match str(place.get("needs", "")):
		"roz":
			return bool(farm.claim_state.met)
		"odile":
			return Terrain.pucker_cut and str(farm.pucker_state.get("mark", "none")) != "none"
	return true


static func dawn(farm: Node, day: int) -> void:
	if FarmCommands.guest or not farm.lab_gate_open(GATE) or is_open(farm):
		return
	var state: Dictionary = farm.house_call_state
	if int(state.last) > 0 and day - int(state.last) < int(num("every_days")):
		return
	var ready: Array = rows().filter(func(each: Dictionary) -> bool: return can_call(farm, each))
	if ready.size() > 1:
		ready = ready.filter(func(each: Dictionary) -> bool: return str(each.id) != str(state.recent))
	if ready.is_empty():
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([farm.world_seed, "house_call", day])
	start(farm, str(ready[dice.randi_range(0, ready.size() - 1)].id), day)
	farm.post_phone(str(row_of(farm).phone))


## Opens a call at a place, new and unread.
static func start(farm: Node, id: String, day: int) -> void:
	var state: Dictionary = farm.house_call_state
	farm.house_call_state = state  # The first one ever: it has to be kept.
	state.last = day
	state.recent = id
	state.call = { "id": id, "from": _raise(farm), "point": 0, "rows": _blank(row(id)), "roles": { GAUGE: "", REF: "" },
		"since": { GAUGE: 0, REF: 0 }, "cuts": 0 }
	farm.house_call_secret = draw(row(id), ClaimCase.host_salted(farm.world_seed))
	_changed(farm)


static func _blank(place: Dictionary) -> Array:
	var out: Array = []
	for i: int in points(place).size():
		out.append({})
	return out


## The host's own numbers. A save that lost them gets new ones, and the sheet starts again with them.
static func _secret(farm: Node) -> Dictionary:
	if (farm.house_call_secret as Dictionary).is_empty():
		var place: Dictionary = row_of(farm)
		farm.house_call_secret = draw(place, ClaimCase.host_salted(farm.world_seed))
		var open: Dictionary = call_of(farm)
		open.rows = _blank(place)
		open.point = 0
		_raise(farm)
	return farm.house_call_secret


## After a load: a place the data no longer has closes its call, and changed points start the sheet again.
static func mend(farm: Node) -> void:
	if FarmCommands.guest:
		return
	if secret_problem((farm.second_secret as Dictionary).get(KEY, {})) != "":
		(farm.second_secret as Dictionary).erase(KEY)
	if call_of(farm).is_empty():
		return
	var place: Dictionary = row_of(farm)
	if place.is_empty():
		farm.house_call_state.call = {}
		farm.house_call_secret = {}
		return
	for side: String in SIDES:
		_seat(farm, side, "")  # Nobody is at the gauges yet.
	if (call_of(farm).rows as Array).size() != points(place).size() or not _can_show(place, farm.house_call_secret):
		farm.house_call_secret = {}
	_secret(farm)


## Whether the two gauges of this place can show these numbers. Others could never be written down.
static func _can_show(place: Dictionary, secret: Dictionary) -> bool:
	var refs: Array = secret.get("refs", [])
	var gauges: Array = secret.get("gauges", [])
	if refs.size() != points(place).size() or gauges.size() != refs.size():
		return false
	for i: int in refs.size():
		if absf(float(refs[i]) - float(points(place)[i])) > float(place.sets_within) + REF_STEP or not _on_step(refs[i], REF_STEP) \
				or float(gauges[i]) < 0.0 or float(gauges[i]) > float(place.full) or not _on_step(gauges[i], float(place.step)):
			return false
	return true


static func _on_step(value: float, each: float) -> bool:
	return absf(snappedf(value, each) - value) < 0.001


# --- Who reads what -------------------------------------------------------------

## The player at a side, or "" when the friend is: also when that player has left the game.
static func holder(farm: Node, side: String) -> String:
	var who: String = str((call_of(farm).get("roles", {}) as Dictionary).get(side, ""))
	return who if who != "" and who in farm.players_present() else ""


static func seen_of(farm: Node) -> int:
	return int(farm.house_call_state.get("seen", 0))


## Host: one further, so what was pressed before this is late.
static func _raise(farm: Node) -> int:
	farm.house_call_state.seen = seen_of(farm) + 1
	return seen_of(farm)


## Host: every change of who is at a gauge comes through here or "swap". It changes which number each
## player writes, so it raises `seen`.
static func _seat(farm: Node, side: String, who: String) -> void:
	call_of(farm).roles[side] = who
	call_of(farm).since[side] = _raise(farm)


## Host: gives back the gauges of players who are no longer in the game, and of `gone`, who just left.
static func free_seats(farm: Node, gone: String = "") -> void:
	if FarmCommands.guest or not is_open(farm):
		return
	for side: String in SIDES:
		var who: String = str(call_of(farm).roles[side])
		if who != "" and (who == gone or who not in farm.players_present()):
			_seat(farm, side, "")
			_changed(farm)


static func side_of(farm: Node, who: String) -> String:
	for side: String in SIDES:
		if who != "" and holder(farm, side) == who:
			return side
	return ""


static func other(side: String) -> String:
	return REF if side == GAUGE else GAUGE


## The side whose number this player writes down: the other player's, who reads it to them, or their own
## when the friend is at the other one.
static func writes(farm: Node, who: String) -> String:
	var side: String = side_of(farm, who)
	if side == "":
		return ""
	return side if holder(farm, other(side)) == "" else other(side)


static func friend_name(place: Dictionary) -> String:
	return str(place.friend)


static func row_now(farm: Node) -> Dictionary:
	var open: Dictionary = call_of(farm)
	var point: int = int(open.get("point", 0))
	return open.rows[point] if point < (open.get("rows", []) as Array).size() else {}


static func both_written(farm: Node) -> bool:
	return row_now(farm).has(GAUGE) and row_now(farm).has(REF)


## All points are read, and only the decision is left.
static func is_judging(farm: Node) -> bool:
	return is_open(farm) and int(call_of(farm).point) >= (call_of(farm).rows as Array).size()


## Nothing is written down yet.
static func is_fresh(farm: Node) -> bool:
	return (call_of(farm).rows as Array).all(func(each: Dictionary) -> bool: return each.is_empty())


# --- The host's commands --------------------------------------------------------

static func _guard(farm: Node, who: String) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	if not is_open(farm):
		return line("none_open")
	return ""


## Where you stand.
static func reach_problem(farm: Node, who: String, slack: float = 0.0) -> String:
	var at: Vector2 = ClaimCase.foot_of(farm, who)
	if not at.is_finite():
		return line("on_foot")
	return line("too_far") if at.distance_to(spot(row_of(farm))) > num("reach_m") + slack else ""


static func step(farm: Node, who: String, job: String, seen: int) -> Dictionary:
	var why: String = _guard(farm, who)
	if why != "" or job not in STEPS:
		return _no(why if why != "" else line("unknown"))
	free_seats(farm)
	if job == "leave":  # Also from far away.
		_give_up(farm, who, seen)
		return { "ok": true, "line": "" }
	why = reach_problem(farm, who, num("slack_m"))
	if why != "":
		return _no(why)
	_secret(farm)
	if job == "open":
		return _open(farm, who) if seen >= int(call_of(farm).from) else _no(line("moved_on"))
	var side: String = side_of(farm, who)
	if side == "":
		return _reply(farm, who, false, line("not_yours").format(words(farm)))
	if job == "look":
		return _reply(farm, who, true, "")
	if seen != seen_of(farm):
		return _reply(farm, who, false, line("moved_on"))
	var open: Dictionary = call_of(farm)
	match job:
		"swap":
			if not is_fresh(farm):
				return _reply(farm, who, false, line("no_swap"))
			open.roles = { GAUGE: open.roles[REF], REF: open.roles[GAUGE] }
			open.since = { GAUGE: open.since[REF], REF: open.since[GAUGE] }
			return _go_to(farm, who, int(open.point), line("swapped"))
		"friend":
			if holder(farm, other(side)) == "":
				return _reply(farm, who, false, line("friend_already").format(words(farm)))
			_seat(farm, other(side), "")
			_friend_writes(farm, side)
			return _go_to(farm, who, int(open.point), line("friend_reads").format(words(farm)))
		"back":
			if int(open.point) == 0:
				return _reply(farm, who, false, line("first_point"))
			return _go_to(farm, who, int(open.point) - 1, line("went_back"))
		"next":
			if is_judging(farm):
				return _reply(farm, who, false, line("decide_now"))
			if holder(farm, other(side)) == "":
				_friend_writes(farm, side)
			if not both_written(farm):
				return _reply(farm, who, false, line("write_first"))
			return _go_to(farm, who, int(open.point) + 1, "")
	return _decide(farm, who, job)


## The number this player was told, or read themselves when the friend has the other gauge. `was` is what
## stood in its place on their page, or -1: both may write at once, and an old number never comes back
## over a corrected one.
static func write(farm: Node, who: String, value: float, was: float, seen: int) -> Dictionary:
	var why: String = _guard(farm, who)
	if why == "":
		why = reach_problem(farm, who, num("slack_m"))
	if why != "":
		return _no(why)
	free_seats(farm)
	_secret(farm)
	var side: String = writes(farm, who)
	if side == "":
		why = line("not_yours").format(words(farm))
	elif seen != seen_of(farm) or not absf(float(row_now(farm).get(side, -1.0)) - was) < 0.01:
		why = line("moved_on")
	elif is_judging(farm):
		why = line("decide_now")
	elif still_ms(farm) > 0:
		why = line("still_moving")
	elif not is_finite(value) or value < 0.0 or value > 2.0 * float(row_of(farm).full):
		why = line("bad_number")
	if why != "":
		return _reply(farm, who, false, why)
	row_now(farm)[side] = snappedf(value, REF_STEP)
	if side == side_of(farm, who):
		_friend_writes(farm, side)
	_changed(farm)
	return _reply(farm, who, true, line("written"))


## The friend reads the other gauge and writes it down, once this player's own number is there.
static func _friend_writes(farm: Node, side: String) -> void:
	if is_judging(farm) or still_ms(farm) > 0 or not row_now(farm).has(side):
		return
	row_now(farm)[other(side)] = reading(farm, other(side))


static func _open(farm: Node, who: String) -> Dictionary:
	if side_of(farm, who) != "":  # Asked twice. They are there already, so nothing changes.
		return _reply(farm, who, true, "")
	if is_fresh(farm) and SIDES.all(func(side: String) -> bool: return holder(farm, side) == ""):
		_set_moving(farm)  # Whoever is there first turns it up to the first point.
	for side: String in SIDES:
		if holder(farm, side) == "":
			_seat(farm, side, who)
			_changed(farm)
			return _reply(farm, who, true, "")
	return _no(line("full"))


## Only if they have not sat down again since.
static func _give_up(farm: Node, who: String, seen: int) -> void:
	for side: String in SIDES:
		if call_of(farm).roles[side] == who and seen >= int(call_of(farm).since[side]):
			_seat(farm, side, "")
			_changed(farm)


static func _go_to(farm: Node, who: String, point: int, said: String, ok: bool = true) -> Dictionary:
	var open: Dictionary = call_of(farm)
	if point != int(open.point) and point < (open.rows as Array).size():
		_set_moving(farm)
	open.point = point
	_raise(farm)
	_changed(farm)
	return _reply(farm, who, ok, said)


static func _set_moving(farm: Node) -> void:
	farm.house_call_still_at = Time.get_ticks_msec() + roundi(num("settle_s") * 1000.0)


## How long the needle still moves, on the host's clock. Never saved: after a load it has stopped.
static func still_ms(farm: Node) -> int:
	return clampi(farm.house_call_still_at - Time.get_ticks_msec(), 0, roundi(num("settle_s") * 1000.0))


static func _decide(farm: Node, who: String, job: String) -> Dictionary:
	if not is_judging(farm):
		return _reply(farm, who, false, line("read_all_first"))
	var open: Dictionary = call_of(farm)
	var place: Dictionary = row_of(farm)
	var secret: Dictionary = _secret(farm)
	# A number that is not what the gauge showed: back to that point, and nothing lost. The friend, who
	# may have taken over halfway, puts their own right, and then this answer was to another sheet.
	var fixed: bool = false
	var slip: Array = []
	for i: int in (open.rows as Array).size():
		for side: String in SIDES:
			var shown: float = float((secret.gauges if side == GAUGE else secret.refs)[i])
			if absf(float(open.rows[i].get(side, -1.0)) - shown) < 0.01:
				continue
			if holder(farm, side) == "":
				open.rows[i][side] = shown
				fixed = true
			elif slip.is_empty():
				slip = [i, side]
	if fixed:
		return _go_to(farm, who, int(open.point), line("sheet_fixed").format(words(farm)), false)
	if not slip.is_empty():
		open.rows[slip[0]].erase(slip[1])
		return _go_to(farm, who, slip[0], line("check_row").format({ "n": SP811.integer(slip[0] + 1), "friend": friend_name(place),
			"which": str(place.gauge_name) if slip[1] == GAUGE else line("the_reference") }), false)
	var right: String = verdict(place, secret.gauges, secret.refs)
	var most: float = worst(secret.gauges, secret.refs)
	var said: Dictionary = words(farm)
	said.merge({ "worst": amount(place, absf(most)), "way": line("high") if most > 0.0 else line("low") })
	if VERDICTS[job] != right:
		var before: int = pay_now(farm, who)
		open.cuts = int(open.cuts) + 1
		var pay: String = line("pay_lower" if pay_now(farm, who) < before else "pay_floor")
		return _go_to(farm, who, int(open.point), line("wrong_" + right).format(said) + " " + pay, false)
	var hours: float = num("hours") / GameClock.HOURS_PER_DAY
	if GameClock.waits_within(hours):
		return _reply(farm, who, false, farm.NO_TIME_TONIGHT)
	var paid: int = pay_now(farm, who)
	var crew: Array = SIDES.map(func(side: String) -> String: return holder(farm, side)).filter(func(each: String) -> bool: return each != "")
	# The call is closed before the clock moves: a morning on the way finds it done, and nothing pays twice.
	var state: Dictionary = farm.house_call_state
	state.ended = { "id": str(place.id), "verdict": right, "worst": most, "pay": paid, "day": GameClock.get_day_index() }
	state.done = int(state.done) + 1
	state.call = {}
	_raise(farm)
	farm.house_call_secret = {}
	farm.add_credits(paid)
	farm.house_call_xp(crew, paid)
	farm.post_phone(line("paid").format({ "friend": friend_name(place), "pay": SP811.integer(paid), "item": str(place.item) }))
	_changed(farm)
	GameClock.advance(hours)
	return { "ok": true, "line": end_line(state.ended), "ended": (state.ended as Dictionary).duplicate() }


## What it pays now: less for each wrong decision, down to a floor.
static func pay_now(farm: Node, who: String) -> int:
	var cut: float = minf(num("wrong_cut_pct") * int(call_of(farm).cuts), num("most_cut_pct"))
	return SkillPaths.pay(farm, roundi(float(row_of(farm).pay) * (100.0 - cut) / 100.0), "job_pay", who)


static func reading(farm: Node, side: String) -> float:
	var secret: Dictionary = farm.house_call_secret
	return float((secret.gauges if side == GAUGE else secret.refs)[int(call_of(farm).point)])


## To somebody who may not do it, or not from there: nothing about the gauges.
static func _no(said: String) -> Dictionary:
	return { "ok": false, "line": said }


## Every other answer tells the asker what their own gauge shows, and nothing about the other one.
static func _reply(farm: Node, who: String, ok: bool, said: String) -> Dictionary:
	var out: Dictionary = { "ok": ok, "line": said }
	if FarmCommands.guest or not is_open(farm) or (farm.house_call_secret as Dictionary).is_empty():
		return out
	var side: String = side_of(farm, who)
	if side == "":
		return out
	out.side = side
	out.seen = seen_of(farm)
	if not is_judging(farm):
		out.shows = reading(farm, side)
		out.still_ms = still_ms(farm)
	return out


static func _changed(farm: Node) -> void:
	farm.second_changed.emit()


# --- Words for the page and the signs -------------------------------------------

static func words(farm: Node) -> Dictionary:
	var place: Dictionary = row_of(farm)
	return {} if place.is_empty() else place_words(place)


static func place_words(place: Dictionary) -> Dictionary:
	return { "friend": friend_name(place), "where": str(place.where), "gauge": str(place.gauge_name), "item": str(place.item),
		"allowed": amount(place, float(place.allowed)), "limit": amount(place, shown_limit(place)), "u": amount(place, expanded(place)) }


## "3.5 kPa"
static func amount(place: Dictionary, value: float) -> String:
	return "%s %s" % [SP811.number(value, 1), place.unit]


## "+1.5", "−0.4" or "0.0".
static func signed(value: float) -> String:
	return ("+" if value > 0.049 else "") + SP811.number(value, 1)


## What happens at this point: "Rick opens the valve to about 50 kPa."
static func setting_line(farm: Node) -> String:
	var place: Dictionary = row_of(farm)
	var point: int = int(call_of(farm).point)
	var key: String = "down" if goes_down(place, point) else "up"
	return str(place[key]).format({ "v": "%s %s" % [SP811.number(float(points(place)[point]), 0), place.unit] })


## What this player does next, in one line.
static func todo(farm: Node, who: String, moving: bool, sat: bool = true) -> String:
	var said: Dictionary = words(farm)
	var side: String = side_of(farm, who)
	if side == "":
		if SIDES.all(func(each: String) -> bool: return holder(farm, each) != ""):
			return line("full")
		# Only somebody who had a gauge can have lost it to the friend.
		return line("not_yours").format(said) if sat else job_line(farm)
	if is_judging(farm):
		return line("todo_judge").format(said)
	var partner: String = holder(farm, other(side))
	said.partner = line("partner") if partner != "" else friend_name(row_of(farm))
	said.mine = said.gauge if side == GAUGE else line("the_reference")
	said.theirs = said.gauge if side == REF else line("the_reference")
	if both_written(farm):
		return line("todo_next_last" if int(call_of(farm).point) == (call_of(farm).rows as Array).size() - 1 else "todo_next")
	if moving:
		return setting_line(farm) + " " + line("todo_wait")
	if partner == "":
		return line("todo_alone").format(said)
	return line("todo_told" if not row_now(farm).has(writes(farm, who)) else "todo_partner").format(said)


## The three lines the decision rests on.
static func limit_lines(place: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for key: String in ["allowed", "ours", "passes", "close", "fails"]:
		out.append(line("limit_" + key).format(place_words(place)))
	return out


## What the friend says at the end. `ended` is the state's own, or the one in the host's answer.
static func end_line(ended: Dictionary) -> String:
	var place: Dictionary = row(str(ended.get("id", "")))
	return "" if place.is_empty() else str(place["end_" + str(ended.verdict)])


## The WHAT NOW line and the hint by the place.
static func job_line(farm: Node) -> String:
	return line("job").format(words(farm)) if is_open(farm) else ""


# --- Saves ----------------------------------------------------------------------

static func _whole(raw: Variant, most: int = MOST_SEEN) -> bool:
	return (raw is int or raw is float) and is_finite(float(raw)) and float(raw) == floorf(float(raw)) and float(raw) >= 0.0 and float(raw) <= most


static func _number(raw: Variant) -> bool:
	return (raw is int or raw is float) and is_finite(float(raw)) and absf(float(raw)) < 1.0e6


## "" or why a save's state can't be used. Only its shape: the data may have other places by now.
static func problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'house_call_state' is not a dictionary."
	var state: Dictionary = raw
	if state.size() != clean().size() or not state.has_all(clean().keys()) or not _whole(state.last) or not _whole(state.done) or not _whole(state.seen) \
			or not state.recent is String or not state.call is Dictionary or not state.ended is Dictionary:
		return "'house_call_state' has the wrong keys or types."
	var ended: Dictionary = state.ended
	if not ended.is_empty() and (ended.size() != 5 or not ended.get("id") is String or not ended.get("verdict") in VERDICTS.values()
			or not _number(ended.get("worst")) or not _whole(ended.get("pay")) or not _whole(ended.get("day"))):
		return "'house_call_state' has a bad last call."
	var open: Dictionary = state.call
	if open.is_empty():
		return ""
	if open.size() != 7 or not open.get("id") is String or not _whole(open.get("from"), int(state.seen)) or not open.get("rows") is Array \
			or not open.get("roles") is Dictionary or not open.get("since") is Dictionary or not _whole(open.get("cuts")) \
			or not _whole(open.get("point"), (open.rows as Array).size()) or (open.rows as Array).is_empty() or (open.rows as Array).size() > 20:
		return "'house_call_state' has a bad call."
	if open.roles.size() != 2 or not SIDES.all(func(side: String) -> bool: return open.roles.get(side) is String) \
			or open.since.size() != 2 or not SIDES.all(func(side: String) -> bool: return _whole(open.since.get(side), int(state.seen))):
		return "'house_call_state' has a bad reader."
	for each: Variant in open.rows:
		if not each is Dictionary or not (each as Dictionary).keys().all(func(side: Variant) -> bool: return side in SIDES and _number(each[side])):
			return "'house_call_state' has a bad reading."
	return ""


static func secret_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'house_call_secret' is not a dictionary."
	var secret: Dictionary = raw
	if secret.is_empty():
		return ""
	if secret.size() != 2 or not secret.get("refs") is Array or not secret.get("gauges") is Array or secret.refs.size() != secret.gauges.size() \
			or not (secret.refs + secret.gauges).all(_number):
		return "'house_call_secret' has the wrong keys or types."
	return ""
