extends RefCounted
## House calls (slice 1190): what the gauges may show, the sheet, the decision and the pay, mornings,
## and saves. The two-player side is in test_house_call_coop.gd, the page in test_house_call_ui.gd.

const Base: GDScript = preload("res://tests/test_second_case.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const AWAY: Vector2 = Vector2(12.0, 30.0)


var _base: RefCounted = Base.new()


## A farm whose lab gets house calls.
func _lab_farm(body: Callable) -> String:
	return _base._with_farm(func(farm: Node, _walkers: Node) -> String:
		farm.lab_xp = 1000000
		farm.credits = 1000
		var result: Variant = body.call(farm)
		return result if result is String else "The body stopped early.", false)


static func stand(farm: Node, who: String, at: Vector2) -> void:
	farm.player_places[who] = [ZonePresence.FARM, 0]
	farm._walkers().out[who] = [at.x, 0.0, at.y, 0.0, 0.0]


## A call at `id` with the player at it.
static func begin(farm: Node, id: String = "river_intake") -> Dictionary:
	HouseCall.start(farm, id, GameClock.get_day_index())
	stand(farm, HOST, HouseCall.spot(HouseCall.row(id)))
	return farm.house_call_step("open", _seen(farm))


## The needle has stopped.
static func settle(farm: Node) -> void:
	farm.house_call_still_at = 0


## Alone, all points, every number right: "" or what the farm said against it.
static func read_all(farm: Node) -> String:
	for i: int in HouseCall.points(HouseCall.row_of(farm)).size():
		settle(farm)
		var seen: Dictionary = farm.house_call_step("look", 0)
		var wrote: Dictionary = farm.house_call_write(float(seen.shows), -1.0, int(seen.seen))
		if not wrote.ok:
			return "Point %d: %s" % [i, wrote.line]
		var moved: Dictionary = farm.house_call_step("next", _seen(farm))
		if not moved.ok:
			return "After point %d: %s" % [i, moved.line]
	return "" if HouseCall.is_judging(farm) else "Nothing to decide."


static func _seen(farm: Node) -> int:
	return HouseCall.seen_of(farm)


static func right_job(farm: Node) -> String:
	var secret: Dictionary = farm.house_call_secret
	return HouseCall.VERDICTS.find_key(HouseCall.verdict(HouseCall.row_of(farm), secret.gauges, secret.refs))


static func wrong_job(farm: Node) -> String:
	return "fail" if right_job(farm) != "fail" else "pass"


# --- The gauges ------------------------------------------------------------------

func test_every_place_can_end_all_three_ways_and_the_reference_is_good_enough() -> String:
	for place: Dictionary in HouseCall.rows():
		var tally: Dictionary = {}
		for i: int in 300:
			var drawn: Dictionary = HouseCall.draw(place, i)
			var was: String = HouseCall.verdict(place, drawn.gauges, drawn.refs)
			tally[was] = int(tally.get(was, 0)) + 1
			for at: int in HouseCall.points(place).size():
				if absf(float(drawn.refs[at]) - float(HouseCall.points(place)[at])) > float(place.sets_within) + 0.051:
					return "%s: a point is set too far off." % place.id
				if absf(fposmod(float(drawn.gauges[at]) + 0.001, float(place.step))) > 0.01 or float(drawn.gauges[at]) < 0.0 or float(drawn.gauges[at]) > float(place.full):
					return "%s: nobody can read %s on that gauge." % [place.id, drawn.gauges[at]]
		for want: String in [CalUncertainty.PASS, CalUncertainty.INDETERMINATE, CalUncertainty.FAIL]:
			if int(tally.get(want, 0)) < 45:
				return "%s: %s came up %d times in 300." % [place.id, want, int(tally.get(want, 0))]
		if float(place.allowed) / HouseCall.expanded(place) < CalUncertainty.tur_floor():
			return "%s: the reference isn't good enough for the gauge." % place.id
		if HouseCall.draw(place, 5) != HouseCall.draw(place, 5) or HouseCall.draw(place, 5) == HouseCall.draw(place, 6):
			return "%s: the same seed gives the same gauge, another seed another." % place.id
	return ""


func test_the_sheet_settles_the_answer_to_the_tenth() -> String:
	# What the players can work out from the sheet and the limits shown to them has to be the right answer.
	for place: Dictionary in HouseCall.rows():
		for i: int in 400:
			var drawn: Dictionary = HouseCall.draw(place, 7000 + i)
			var most: float = 0.0
			for at: int in drawn.refs.size():
				most = maxf(most, absf(snappedf(float(drawn.gauges[at]) - float(drawn.refs[at]), 0.1)))
			var read: String = CalUncertainty.PASS
			if most > float(place.allowed) + 0.001:
				read = CalUncertainty.FAIL
			elif most > HouseCall.shown_limit(place) + 0.001:
				read = CalUncertainty.INDETERMINATE
			if read != HouseCall.verdict(place, drawn.gauges, drawn.refs):
				return "%s: %.1f reads as %s and is judged %s." % [place.id, most, read, HouseCall.verdict(place, drawn.gauges, drawn.refs)]
	return ""


func test_words_are_there_and_fit() -> String:
	var source: String = FileAccess.get_file_as_string("res://scripts/quest/house_call.gd")
	var asked := RegEx.create_from_string("line\\(\"([a-z_]+)\"\\)")
	for hit: RegExMatch in asked.search_all(source):
		if HouseCall.line(hit.get_string(1)) == "":
			return "No words for %s." % hit.get_string(1)
	for verdict: String in HouseCall.VERDICTS.values():
		if HouseCall.line("wrong_" + verdict) == "" or HouseCall.line("done_" + verdict) == "":
			return "No words for %s." % verdict
		# It takes the place of the to-do line, which has one row on a phone.
		if HouseCall.line("wrong_" + verdict).length() > 125:
			return "wrong_%s is %d characters." % [verdict, HouseCall.line("wrong_" + verdict).length()]
	for place: Dictionary in HouseCall.rows():
		for key: String in ["end_pass", "end_indeterminate", "end_fail", "up", "down", "phone"]:
			if str(place.get(key, "")) == "" or key != "phone" and str(place[key]).length() > 145:
				return "%s/%s is %d characters." % [place.id, key, str(place.get(key, "")).length()]
		if not StationLayout.site_at(str(place.place)).is_finite():
			return "%s is at no known place." % place.id
		for said: String in HouseCall.limit_lines(place):
			if said.contains("{"):
				return "Not filled in: %s" % said
	return ""


# --- Mornings --------------------------------------------------------------------

func test_a_call_comes_every_third_day_from_lab_41() -> String:
	return _lab_farm(func(farm: Node) -> String:
		if farm.lab_gate_level(HouseCall.GATE) != 41:
			return "The lab level is %d." % farm.lab_gate_level(HouseCall.GATE)
		farm.lab_xp = 0
		HouseCall.dawn(farm, 10)
		if HouseCall.is_open(farm):
			return "A young lab got one."
		farm.lab_xp = 1000000
		HouseCall.dawn(farm, 10)
		if str(HouseCall.call_of(farm).get("id", "")) != "river_intake":
			return "Rick is the only one they know, and it's %s." % [HouseCall.call_of(farm)]
		if farm.phone_log.is_empty() or not str(farm.phone_log[-1]).contains("intake gauge"):
			return "Nobody phoned."
		var first: Dictionary = HouseCall.call_of(farm).duplicate(true)
		HouseCall.dawn(farm, 14)
		if HouseCall.call_of(farm) != first:
			return "An open call was changed by a new morning."
		farm.house_call_state.call = {}
		HouseCall.dawn(farm, 12)
		if HouseCall.is_open(farm):
			return "The next one came after two days."
		farm.claim_state.met = true
		HouseCall.dawn(farm, 13)
		return "" if str(HouseCall.call_of(farm).get("id", "")) == "claim_hook" else "The same place twice in a row.")


func test_the_morning_really_brings_it() -> String:
	return _lab_farm(func(farm: Node) -> String:
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0
		farm._on_day_started(GameClock.get_day_index())
		return "" if HouseCall.is_open(farm) else "No call on the first morning of a lab this far on.")


# --- The work --------------------------------------------------------------------

func test_one_player_alone_reads_writes_decides_and_is_paid() -> String:
	return _lab_farm(func(farm: Node) -> String:
		var opened: Dictionary = begin(farm)
		if not opened.ok or str(opened.get("side", "")) != HouseCall.GAUGE or not opened.has("shows"):
			return "Opening said %s." % [opened]
		if HouseCall.writes(farm, HOST) != HouseCall.GAUGE:
			return "Alone you write what you read."
		if farm.house_call_step("next", _seen(farm)).ok or farm.house_call_step("pass", _seen(farm)).ok:
			return "It went on with nothing written."
		var why: String = read_all(farm)
		if why != "":
			return why
		for i: int in 5:
			var row: Dictionary = HouseCall.call_of(farm).rows[i]
			if float(row.ref) != float(farm.house_call_secret.refs[i]):
				return "Rick wrote another number in row %d." % i
		var xp: int = farm.lab_xp
		var hour: float = GameClock.elapsed_days
		var pay: int = HouseCall.pay_now(farm, HOST)
		if pay < 250:
			return "It pays %d." % pay
		var done: Dictionary = farm.house_call_step(right_job(farm), _seen(farm))
		if not done.ok or not done.get("ended", false) or str(done.line) == "":
			return "Deciding said %s." % [done]
		if farm.credits != 1000 + pay or int(farm.house_call_state.ended.pay) != pay or farm.lab_xp <= xp:
			return "Paid %d of %d, lab XP %d." % [farm.credits - 1000, pay, farm.lab_xp - xp]
		if not is_equal_approx(GameClock.elapsed_days - hour, 1.0 / 24.0):
			return "It took %.3f days." % (GameClock.elapsed_days - hour)
		if farm.house_call_step("pass", 0).ok or farm.house_call_write(5.0, -1.0, 0).ok or farm.credits != 1000 + pay:
			return "A finished call took another press."
		return "" if farm.house_call_secret.is_empty() and not farm.second_secret.has(HouseCall.KEY) else "The secret stayed.")


func test_a_wrong_number_goes_back_to_its_point_and_costs_nothing() -> String:
	return _lab_farm(func(farm: Node) -> String:
		begin(farm)
		var full: int = HouseCall.pay_now(farm, HOST)
		var why: String = read_all(farm)
		if why != "":
			return why
		HouseCall.call_of(farm).rows[2].gauge = float(farm.house_call_secret.gauges[2]) + 3.0
		var said: Dictionary = farm.house_call_step(right_job(farm), _seen(farm))
		if said.ok or said.has("ended") or int(HouseCall.call_of(farm).point) != 2 or HouseCall.row_now(farm).has("gauge") or not str(said.line).contains("row 3"):
			return "The wrong number gave %s." % [said]
		if HouseCall.pay_now(farm, HOST) != full:
			return "A slip of the pen cost money."
		settle(farm)
		farm.house_call_write(float(farm.house_call_secret.gauges[2]), -1.0, _seen(farm))
		for i: int in 3:
			if not farm.house_call_step("next", _seen(farm)).ok:
				return "The rows after it were lost."
		return "" if farm.house_call_step(right_job(farm), _seen(farm)).ok else "It couldn't be finished.")


func test_a_wrong_decision_is_told_plainly_and_costs_a_little() -> String:
	return _lab_farm(func(farm: Node) -> String:
		for day: int in 12:  # All three right answers come by.
			begin(farm, ["river_intake", "claim_hook", "pucker_bath"][day % 3])
			var full: int = HouseCall.pay_now(farm, HOST)
			var why: String = read_all(farm)
			if why != "":
				return why
			var had: int = farm.credits
			var lower: String = HouseCall.line("pay_lower")
			var said: Dictionary = farm.house_call_step(wrong_job(farm), _seen(farm))
			if said.ok or not HouseCall.is_judging(farm) or str(said.line).contains("{") or str(said.line).length() > 170:
				return "A wrong decision said %s." % [said]
			if farm.credits != had or absi(HouseCall.pay_now(farm, HOST) - roundi(full * 0.85)) > 2:
				return "It pays %d of %d now." % [HouseCall.pay_now(farm, HOST), full]
			for i: int in 6:
				var was: int = HouseCall.pay_now(farm, HOST)
				var again: String = str(said.line)
				if again.ends_with(lower) == (i >= 3) or i >= 3 and not again.ends_with(HouseCall.line("pay_floor")):
					return "After %d wrong decisions it said: %s" % [i + 1, again]
				said = farm.house_call_step(wrong_job(farm), _seen(farm))
				if str(said.line).ends_with(lower) != (HouseCall.pay_now(farm, HOST) < was):
					return "The pay went from %d to %d: %s" % [was, HouseCall.pay_now(farm, HOST), said.line]
			if absi(HouseCall.pay_now(farm, HOST) - roundi(full * 0.55)) > 2:
				return "The pay fell to %d of %d." % [HouseCall.pay_now(farm, HOST), full]
			if not farm.house_call_step(right_job(farm), _seen(farm)).ok:
				return "It couldn't be tried again."
		return "")


func test_what_is_not_possible_says_so() -> String:
	return _lab_farm(func(farm: Node) -> String:
		if farm.house_call_step("open", _seen(farm)).ok:
			return "There is no call."
		begin(farm)
		stand(farm, HOST, AWAY)
		if farm.house_call_step("look", 0).ok or farm.house_call_write(20.0, -1.0, _seen(farm)).ok:
			return "It works from far away."
		if not farm.house_call_step("leave", _seen(farm)).ok or HouseCall.side_of(farm, HOST) != "":
			return "You can't leave from far away."
		farm._walkers().out.erase(HOST)  # In a rover.
		var riding: Dictionary = farm.house_call_step("open", _seen(farm))
		if riding.ok or str(riding.line) != HouseCall.line("on_foot"):
			return "From a rover it said %s." % [riding]
		begin(farm)
		var seen: int = _seen(farm)
		if farm.house_call_write(20.0, -1.0, seen).ok:
			return "A number was written while the needle moved."
		settle(farm)
		for bad: float in [NAN, INF, -1.0, 9999.0]:
			if farm.house_call_write(bad, -1.0, seen).ok:
				return "%s was written." % bad
		if farm.house_call_step("fly", seen).ok or farm.house_call_step("back", seen).ok or farm.house_call_write(20.0, -1.0, seen + 1).ok:
			return "A press that makes no sense worked."
		if not farm.house_call_write(float(farm.house_call_secret.gauges[0]), -1.0, seen).ok:
			return "The right number was not written."
		if farm.house_call_step("swap", seen).ok:
			return "Changing places with a number down."
		if not farm.house_call_step("next", seen).ok or farm.house_call_step("next", seen).ok:
			return "The second press of NEXT went on again."
		if farm.house_call_write(50.0, -1.0, _seen(farm)).ok:
			return "A moving needle was read."
		return "" if farm.house_call_step("back", _seen(farm)).ok and int(HouseCall.call_of(farm).point) == 0 else "There is no way back.")


func test_a_press_from_an_earlier_visit_changes_nothing() -> String:
	return _lab_farm(func(farm: Node) -> String:
		begin(farm)
		var old: int = _seen(farm)
		farm.house_call_step("leave", old)
		farm.house_call_step("open", _seen(farm))
		farm.house_call_step("leave", old)
		if HouseCall.side_of(farm, HOST) == "":
			return "An old leave took the gauge away after opening it again."
		old = _seen(farm)
		HouseCall.start(farm, "river_intake", GameClock.get_day_index() + 3)
		if farm.house_call_step("open", old).ok:
			return "An old open took a gauge in the next call."
		farm.house_call_step("open", _seen(farm))
		settle(farm)
		for seen: int in range(0, _seen(farm)):  # Whatever number an old one may have carried.
			for job: String in ["leave", "open", "swap", "next", "back"]:
				farm.house_call_step(job, seen)
			farm.house_call_write(20.0, -1.0, seen)
			if HouseCall.side_of(farm, HOST) != HouseCall.GAUGE or not HouseCall.is_fresh(farm) or _seen(farm) != old + 2:
				return "A press from %d changed the new call: %s" % [seen, farm.house_call_state]
		return "")


func test_an_old_number_never_comes_back_over_a_corrected_one() -> String:
	return _lab_farm(func(farm: Node) -> String:
		begin(farm)
		settle(farm)
		var seen: int = _seen(farm)
		if not farm.house_call_write(22.0, -1.0, seen).ok or not farm.house_call_write(24.0, 22.0, seen).ok:
			return "A number could not be corrected."
		var late: Dictionary = farm.house_call_write(22.0, -1.0, seen)
		return "" if not late.ok and float(HouseCall.row_now(farm).gauge) == 24.0 else "The old one came back: %s" % [HouseCall.row_now(farm)])


func test_late_at_night_it_waits_for_tomorrow() -> String:
	return _lab_farm(func(farm: Node) -> String:
		begin(farm)
		var why: String = read_all(farm)
		if why != "":
			return why
		GameClock.morning_waits = true
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 0.99
		var said: Dictionary = farm.house_call_step(right_job(farm), _seen(farm))
		return "" if not said.ok and str(said.line) == farm.NO_TIME_TONIGHT and HouseCall.is_judging(farm) and farm.credits == 1000 else "It said %s." % [said])


# --- Saves -----------------------------------------------------------------------

func _again(farm: Node, change: Callable = Callable()) -> String:
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	if change.is_valid():
		change.call(saved)
	var error: String = farm.farm_from_dict(saved)
	if error == "":
		farm.update_quests_on_load()  # As SaveGame does after every load.
	return error


func test_an_open_call_and_an_old_save_load() -> String:
	return _lab_farm(func(farm: Node) -> String:
		begin(farm)
		settle(farm)
		farm.house_call_write(float(farm.house_call_secret.gauges[0]), -1.0, _seen(farm))
		farm.house_call_step("next", _seen(farm))
		var secret: Dictionary = farm.house_call_secret.duplicate(true)
		var rows: Array = HouseCall.call_of(farm).rows.duplicate(true)
		var why: String = _again(farm)
		if why != "" or farm.house_call_secret != secret or HouseCall.call_of(farm).rows != rows or int(HouseCall.call_of(farm).point) != 1:
			return "An open call came back as %s, %s." % [farm.house_call_state, why]
		if HouseCall.side_of(farm, HOST) != "":
			return "Somebody is at a gauge right after loading."
		# The ship's clock quest keeps its own secret beside this one.
		if SecondCase.ensure_secret(farm).size() != 3 or farm.house_call_secret != secret:
			return "The two secrets got in each other's way."
		why = _again(farm, func(saved: Dictionary) -> void:
			saved.second_state.erase(HouseCall.KEY)
			saved.second_secret.erase(HouseCall.KEY))
		if why != "" or farm.house_call_state != HouseCall.clean() or HouseCall.is_open(farm):
			return "A save from before house calls came back as %s, %s." % [farm.house_call_state, why]
		return "")


## The host's numbers for the river, with these two in the first row.
static func _shows(gauge: float, ref: float = -1.0) -> Dictionary:
	var out: Dictionary = { "gauges": [], "refs": [] }
	for point: Variant in HouseCall.points(HouseCall.row("river_intake")):
		out.gauges.append(float(point))
		out.refs.append(float(point))
	out.gauges[0] = gauge
	if ref >= 0.0:
		out.refs[0] = ref
	return out


func test_lost_parts_start_the_sheet_again() -> String:
	return _lab_farm(func(farm: Node) -> String:
		for broken: Variant in [null, 5, {}, { "refs": [1.0], "gauges": [1.0] }, { "refs": "x", "gauges": [] },
				# Numbers, and as many as there should be, but nothing these two gauges could ever show.
				_shows(999.0, 999.0), _shows(999.0), _shows(-10.0), _shows(20.7), _shows(20.0, 190.0), _shows(20.0, 20.04)]:
			begin(farm)
			settle(farm)
			farm.house_call_write(float(farm.house_call_secret.gauges[0]), -1.0, _seen(farm))
			var why: String = _again(farm, func(saved: Dictionary) -> void:
				saved.second_secret[HouseCall.KEY] = broken)
			if why != "" or not HouseCall.is_open(farm) or not HouseCall.is_fresh(farm) or farm.house_call_secret.refs.size() != 5:
				return "A lost secret (%s) gave %s, %s." % [broken, farm.house_call_state, why]
			# The same call, not a new one: it would be in the way of every later one.
			if not farm.house_call_step("open", _seen(farm)).ok or read_all(farm) != "" or not farm.house_call_step(right_job(farm), _seen(farm)).ok:
				return "With %s it couldn't be done afterwards." % [broken]
		begin(farm)
		var gone: String = _again(farm, func(saved: Dictionary) -> void:
			saved.second_state[HouseCall.KEY].call.id = "a_place_that_was_taken_out")
		return "" if gone == "" and not HouseCall.is_open(farm) else "A place that's gone gave %s, %s." % [farm.house_call_state, gone])


func test_a_damaged_sheet_is_refused() -> String:
	return _lab_farm(func(farm: Node) -> String:
		begin(farm)
		var good: Dictionary = farm.farm_to_dict()
		var changes: Array[Callable] = [
			func(state: Dictionary) -> void: state.last = -1,
			func(state: Dictionary) -> void: state.extra = 1,
			func(state: Dictionary) -> void: state.call.rows = 5,
			func(state: Dictionary) -> void: state.call.rows[0] = { "gauge": NAN },
			func(state: Dictionary) -> void: state.call.roles = {},
			func(state: Dictionary) -> void: state.call.point = 99,
			func(state: Dictionary) -> void: state.ended = { "id": 3 },
			func(state: Dictionary) -> void: state.seen = -1,
			func(state: Dictionary) -> void: state.call.from = int(state.seen) + 1,
			func(state: Dictionary) -> void: state.call.since.gauge = int(state.seen) + 1,
		]
		for i: int in changes.size():
			var bad: Dictionary = good.duplicate(true)
			changes[i].call(bad.second_state[HouseCall.KEY])
			if farm.farm_dict_problem(bad) == "":
				return "Damage %d was let in." % i
		return farm.farm_dict_problem(good))


## "What now" offers the open call before the board, and lets go of it when it is done.
func test_what_now_offers_the_call() -> String:
	return _lab_farm(func(farm: Node) -> String:
		farm.quest_state.clear()
		farm.player_quest_state.clear()
		farm.active_jobs.clear()
		if _what_now(farm) != {}:
			return "Offered with no call open: %s" % [_what_now(farm)]
		HouseCall.start(farm, "claim_hook", GameClock.get_day_index())
		var idea: Dictionary = _what_now(farm)
		if idea.is_empty():
			return "The open call is not offered: %s" % [WhatNow.ideas(farm, HOST)]
		if not StationLayout.site_at(idea.place).is_finite() or idea.text == "" or idea.why.contains("{"):
			return "The idea needs words and a real place: %s" % [idea]
		if WhatNow._done(farm, HOST, idea):
			return "An open call counts as done."
		farm.player_places[HOST] = [ZonePresence.DOME, 0]
		if not WhatNow.waits(farm, HOST, idea):
			return "The call should wait while its player is indoors."
		begin(farm, "claim_hook")
		var why: String = read_all(farm)
		if why != "" or not farm.house_call_step(right_job(farm), _seen(farm)).ok:
			return "Could not finish it: " + why
		return "" if WhatNow._done(farm, HOST, idea) and _what_now(farm) == {} else "A finished call is still offered.")


func _what_now(farm: Node) -> Dictionary:
	for idea: Dictionary in WhatNow.ideas(farm, HOST):
		if idea.id.begins_with("house_call/"):
			return idea
	return {}
