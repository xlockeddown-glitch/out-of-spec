extends "res://tests/coop_farm.gd"
## A house call with two players over a real connection (slice 1190): each is told only their own gauge,
## writes down the other's number, and the host decides and pays once.

const HOST: String = GameState.HOST_PLAYER_ID
const CALL: String = "river_intake"


func _begun(body: Callable) -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		farm.lab_xp = 1000000
		HouseCall.start(farm, CALL, 7)
		_walk(HOST, HouseCall.spot(HouseCall.row(CALL)))
		_walk(_guest_id(), HouseCall.spot(HouseCall.row(CALL)) + Vector2(1.0, 0.0))
		if not _synced(guest):
			return "The guest never heard of the call."
		var result: Variant = body.call(farm, guest)
		return result if result is String else "The body stopped early.")


func _guest_id() -> String:
	for who: String in _host_end.players:
		if who != HOST:
			return who
	return ""


func _synced(guest: Node) -> bool:
	var farm: GameStateScript = _host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool: return copy.house_call_state == farm.house_call_state)


func _seen() -> int:
	return HouseCall.seen_of(_host_end.commands.state)


func _settle() -> void:
	(_host_end.commands.state as GameStateScript).house_call_still_at = 0


## Both open the page: the host at the gauge, the guest at the reference.
func _both_open(farm: GameStateScript, guest: Node) -> String:
	if not farm.house_call_step("open", _seen()).ok:
		return "The host couldn't open it."
	return _works(guest, &"house_call_step", ["open", _seen()])


## All points, each player passing on what only they were told.
func _read_all(farm: GameStateScript, guest: Node) -> String:
	for i: int in 5:
		_settle()
		var mine: Dictionary = farm.house_call_step("look", 0)
		var theirs: Variant = _ask(guest, &"house_call_step", ["look", 0])
		if not theirs is Dictionary or not theirs.ok or str(theirs.side) == str(mine.side):
			return "Point %d: the guest was told %s." % [i, theirs]
		if not farm.house_call_write(float(theirs.shows), -1.0, _seen()).ok:
			return "The host couldn't write."
		var why: String = _works(guest, &"house_call_write", [float(mine.shows), -1.0, _seen()])
		if why != "":
			return "The guest couldn't write: %s" % why
		why = _works(guest, &"house_call_step", ["next", _seen()])
		if why != "":
			return "Going on: %s" % why
	return ""


func _right(farm: GameStateScript) -> String:
	var secret: Dictionary = farm.house_call_secret
	return HouseCall.VERDICTS.find_key(HouseCall.verdict(HouseCall.row_of(farm), secret.gauges, secret.refs))


func test_two_players_tell_each_other_and_are_paid_once() -> String:
	return _begun(func(farm: GameStateScript, guest: Node) -> String:
		var why: String = _both_open(farm, guest)
		if why != "":
			return why
		var me: String = _guest_id()
		if HouseCall.side_of(farm, HOST) != HouseCall.GAUGE or HouseCall.side_of(farm, me) != HouseCall.REF \
				or HouseCall.writes(farm, HOST) != HouseCall.REF or HouseCall.writes(farm, me) != HouseCall.GAUGE:
			return "The roles are %s." % [HouseCall.call_of(farm).roles]
		if not _synced(guest):
			return "The guest doesn't see who reads what."
		var copy: GameStateScript = guest.commands.state
		if not copy.house_call_secret.is_empty() or copy.second_secret.has(HouseCall.KEY):
			return "The guest has both gauges."
		why = _read_all(farm, guest)
		if why != "":
			return why
		var judged: Variant = _ask(guest, &"house_call_step", ["look", 0])
		if judged.has("shows"):
			return "A gauge is still told while deciding."
		var had: int = farm.credits
		var lab: int = farm.lab_xp
		var xp: Array = [farm.player_skill_xp.duplicate(true), farm.farm_skill_xp.duplicate(true)]
		var pay: int = HouseCall.pay_now(farm, me)
		var seen: int = _seen()
		var job: String = _right(farm)
		var done: Variant = _ask(guest, &"house_call_step", [job, seen])
		if not done is Dictionary or not done.ok or not done.get("ended", false) or farm.credits != had + pay:
			return "Deciding gave %s, paid %d." % [done, farm.credits - had]
		var lab_once: int = farm.lab_xp
		var xp_once: Array = [farm.player_skill_xp.duplicate(true), farm.farm_skill_xp.duplicate(true)]
		if farm.house_call_step(job, seen).ok or _works(guest, &"house_call_step", [job, seen]) == "" or farm.credits != had + pay:
			return "The second press was paid too."
		if farm.lab_xp != lab_once or [farm.player_skill_xp, farm.farm_skill_xp] != xp_once or lab_once <= lab or xp_once == xp:
			return "The second press gave XP too: lab %d, %d, %d." % [lab, lab_once, farm.lab_xp]
		if not _synced(guest) or HouseCall.is_open(copy) or HouseCall.end_line(copy.house_call_state.ended) == "":
			return "The guest doesn't see how it ended."
		return "")


func test_late_presses_change_nothing() -> String:
	return _begun(func(farm: GameStateScript, guest: Node) -> String:
		var why: String = _both_open(farm, guest)
		if why != "":
			return why
		_settle()
		var seen: int = _seen()
		farm.house_call_write(float(farm.house_call_secret.refs[0]), -1.0, seen)
		_ask(guest, &"house_call_write", [float(farm.house_call_secret.gauges[0]), -1.0, seen])
		if not farm.house_call_step("next", seen).ok:
			return "The host couldn't go on."
		for step: Array in [[&"house_call_step", ["next", seen]], [&"house_call_step", ["back", seen]], [&"house_call_write", [7.0, -1.0, seen]], [&"house_call_step", ["swap", seen]], [&"house_call_step", ["friend", seen]]]:
			if _works(guest, step[0], step[1]) == "":
				return "A late %s worked." % [step]
		if int(HouseCall.call_of(farm).point) != 1 or not HouseCall.row_now(farm).is_empty():
			return "A late press moved it: %s." % [HouseCall.call_of(farm)]
		for args: Array in [["open"], [1, 2], ["open", "x"], [["open"], 0], ["open", 0, HOST]]:
			if _works(guest, &"house_call_step", args) == "":
				return "%s was taken." % [args]
		return "" if _works(guest, &"house_call_write", ["ten", -1.0, _seen()]) != "" else "A word was written down.")


func test_a_partner_who_leaves_does_not_hold_it_up() -> String:
	return _begun(func(farm: GameStateScript, guest: Node) -> String:
		var why: String = _both_open(farm, guest)
		if why != "":
			return why
		_settle()
		farm.house_call_write(float(farm.house_call_secret.refs[0]), -1.0, _seen())
		guest.leave()
		if not _both(func() -> bool: return _host_end.players.size() == 1):
			return "The guest never left."
		CoopSession.players.assign(_host_end.players)
		if HouseCall.writes(farm, HOST) != HouseCall.GAUGE:
			return "The host still waits for somebody who left."
		for i: int in 5:
			_settle()
			var mine: Dictionary = farm.house_call_step("look", 0)
			if not farm.house_call_write(float(mine.shows), -1.0, _seen()).ok or not farm.house_call_step("next", _seen()).ok:
				return "Point %d can't be finished alone." % i
		return "" if farm.house_call_step(_right(farm), _seen()).ok else "It can't be decided alone.")


func test_a_number_on_its_way_when_the_partner_drops_out_is_not_taken_for_the_other_gauge() -> String:
	return _begun(func(farm: GameStateScript, guest: Node) -> String:
		var why: String = _both_open(farm, guest)
		if why != "":
			return why
		_settle()
		_host_end.player_left.connect(farm.forget_place)  # As CoopScenes does.
		var me: String = _guest_id()
		var seen: int = _seen()
		guest.leave()
		if not _both(func() -> bool: return _host_end.players.size() == 1):
			return "The guest never left."
		CoopSession.players.assign(_host_end.players)
		if _seen() == seen or str(HouseCall.call_of(farm).roles.ref) != "":
			return "The host did not free the reference: %s" % [HouseCall.call_of(farm)]
		var late: Dictionary = farm.house_call_write(float(farm.house_call_secret.refs[0]), -1.0, seen)
		if late.ok or not HouseCall.is_fresh(farm):
			return "The reference's number was taken for the gauge's: %s" % [HouseCall.row_now(farm)]
		CoopSession.players.append(me)  # Back again, and not at the gauge until they open the page.
		return "" if HouseCall.side_of(farm, me) == "" else "The old place came back with them.")


func test_taking_over_a_side_shows_the_corrected_sheet_before_it_costs_anything() -> String:
	return _begun(func(farm: GameStateScript, guest: Node) -> String:
		var why: String = _both_open(farm, guest)
		if why == "":
			why = _read_all(farm, guest)
		if why != "":
			return why
		var full: int = HouseCall.pay_now(farm, HOST)
		HouseCall.call_of(farm).rows[1].ref = float(farm.house_call_secret.refs[1]) + 9.0
		guest.leave()
		if not _both(func() -> bool: return _host_end.players.size() == 1):
			return "The guest never left."
		CoopSession.players.assign(_host_end.players)
		var right: String = _right(farm)
		for job: String in ["pass" if right != "pass" else "fail", right]:  # Whatever they say to the old sheet.
			HouseCall.call_of(farm).rows[1].ref = float(farm.house_call_secret.refs[1]) + 9.0
			HouseCall.free_seats(farm)
			var said: Dictionary = farm.house_call_step(job, _seen())
			if said.ok or said.line != HouseCall.line("sheet_fixed").format(HouseCall.words(farm)) or not HouseCall.is_judging(farm):
				return "%s on a sheet that was wrong said %s." % [job, said]
			if HouseCall.pay_now(farm, HOST) != full or float(HouseCall.call_of(farm).rows[1].ref) != float(farm.house_call_secret.refs[1]):
				return "It pays %d of %d, and the sheet is %s." % [HouseCall.pay_now(farm, HOST), full, HouseCall.call_of(farm).rows]
		return "" if farm.house_call_step(right, _seen()).ok and int(farm.house_call_state.ended.pay) == full else "It can't be decided then.")


func test_a_partner_who_stops_reading_can_be_replaced() -> String:
	return _begun(func(farm: GameStateScript, guest: Node) -> String:
		var why: String = _both_open(farm, guest)
		if why != "":
			return why
		if not farm.house_call_step("friend", _seen()).ok or HouseCall.side_of(farm, _guest_id()) != "":
			return "Rick couldn't take over."
		if _works(guest, &"house_call_step", ["look", 0]) == "":
			return "The guest still reads."
		why = _works(guest, &"house_call_step", ["open", _seen()])
		if why != "" or HouseCall.side_of(farm, _guest_id()) != HouseCall.REF:
			return "The guest couldn't come back: %s" % why
		# Away from the place the page gives the gauge back by itself.
		_walk(_guest_id(), Vector2(12.0, 30.0))
		for step: Array in [[&"house_call_step", ["look", 0]], [&"house_call_write", [20.0, -1.0, _seen()]], [&"house_call_step", ["next", _seen()]]]:
			var said: Variant = _ask(guest, step[0], step[1])
			if said.ok or said.has("shows") or str(said.line) != HouseCall.line("too_far"):
				return "From far away %s was told %s." % [step, said]
		why = _works(guest, &"house_call_step", ["leave", _seen()])
		return "" if why == "" and HouseCall.writes(farm, HOST) == HouseCall.GAUGE else "Leaving said %s." % why)


func test_they_can_change_places_and_a_late_guest_sees_it() -> String:
	return _begun(func(farm: GameStateScript, guest: Node) -> String:
		var why: String = _both_open(farm, guest)
		if why == "":
			why = _works(guest, &"house_call_step", ["swap", _seen()])
		if why != "" or HouseCall.side_of(farm, _guest_id()) != HouseCall.GAUGE or HouseCall.side_of(farm, HOST) != HouseCall.REF:
			return "Changing places: %s, %s." % [why, HouseCall.call_of(farm).roles]
		_settle()
		farm.house_call_write(float(farm.house_call_secret.gauges[0]), -1.0, _seen())
		var late: Node = _join()
		if late == null:
			return "A third player got no farm."
		var copy: GameStateScript = late.commands.state
		if copy.house_call_state != farm.house_call_state or copy.second_secret.has(HouseCall.KEY):
			return "A third player got %s." % [copy.house_call_state]
		CoopSession.players.assign(_host_end.players)
		var third: String = _host_end.players[-1]
		_walk(third, HouseCall.spot(HouseCall.row(CALL)))
		var said: Variant = _ask(late, &"house_call_step", ["open", _seen()])
		return "" if not said.ok and said.line == HouseCall.line("full") and not said.has("shows") else "The third was told %s." % [said])
