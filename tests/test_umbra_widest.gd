extends RefCounted

const Offers := preload("res://tests/test_load_offers.gd")
const Coop := preload("res://tests/test_umbra_coop.gd")
const Q := preload("res://scripts/quest/umbra_quests.gd")
const W := preload("res://scripts/quest/umbra_widest.gd")

var _coop := Coop.new()
var _net := _coop._net
var _meters := _coop._story._meters
var _pages := _coop._story._pages


func _start(farm: Node) -> void:
	Offers._before_widest(farm)
	_coop._story._offer(farm, Q.WIDEST)
	farm.umbra_changed.emit()


func _desk(farm: Node, who: String) -> void:
	farm.shuttle_trips.erase(who)
	farm.player_places.erase(who)
	farm._walkers().on_moon.erase(who)
	_meters._stand(farm._walkers(), who, Q.spot(Q.HESTER))


func _trip(farm: Node, who: String) -> void:
	farm.shuttle_trips[who] = {"moon": Shuttle.PHOBOS, "ends_at": Shuttle.trip_end(GameClock.elapsed_days)}
	farm.player_places[who] = [Shuttle.PHOBOS, 0]
	farm._walkers()._moon_walked(who, [4.0, 0.5, -3.0, 0.0, 0.0, CoopWalkers.moon_tag(UmbraLedge.ROOM)], Time.get_ticks_msec())


func _reload(farm: Node) -> String:
	farm.update_quests([] as Array[String], false)
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	var why: String = farm.farm_dict_problem(saved)
	if why == "":
		why = farm.farm_from_dict(saved)
	if why == "" and (farm.umbra_state != saved.umbra_state or farm.quest_state[Q.WIDEST] != saved.quest_state[Q.WIDEST]):
		return "Lost a step on load."
	return why


func test_exam_and_every_turn_of_the_globe() -> String:
	return _meters._alone(func(farm: Node, _w: Node, _heard: Array[int]) -> String:
		Offers._before_widest(farm)
		farm.quest_state.erase("shuttle_exam")
		_desk(farm, farm.local_player_id)
		_coop._story._offer(farm, Q.WIDEST)
		if farm.quest_state.has(Q.WIDEST) or farm.umbra_answer(Q.GLOBE, 0.0, W.NEAR).ok:
			return "Offered before the exam."
		_start(farm)
		var before: Dictionary = farm.umbra_state.duplicate(true)
		for start: int in W.TURNS:
			farm.umbra_state = before.duplicate(true)
			var wrong: Dictionary = farm.umbra_answer(Q.GLOBE, float(start), W.FAR)
			if wrong.ok or wrong.said != W.line("far") or farm.umbra_state != before:
				return "No free hint at %d." % start
			for i: int in W.TURNS:
				var turn: int = (start + i) % W.TURNS
				if farm.umbra_answer(Q.GLOBE, float(turn), W.NEAR).ok != (turn == 0):
					return "Turn %d from %d." % [turn, start]
				if turn == 0:
					break
			if farm.umbra_side != "near":
				return "Stranded at %d." % start
		return "")


func test_the_staff_needs_the_ledge_and_a_live_day_trip() -> String:
	return _meters._alone(func(farm: Node, w: Node, _heard: Array[int]) -> String:
		var me: String = farm.local_player_id
		_start(farm)
		_trip(farm, me)
		if farm.umbra_staff(-18.9, 18.9, 0).ok:
			return "Read before the camp was chosen."
		_desk(farm, me)
		w.lines[me] = {}
		if farm.umbra_answer(Q.GLOBE, 0.0, W.NEAR).ok:
			return "Busy hands turned the moon."
		w.lines.erase(me)
		if not farm.umbra_answer(Q.GLOBE, 0.0, W.NEAR).ok or farm.umbra_staff(-18.9, 18.9, 0).ok or farm.umbra_answer(Q.MINUTES, 48.0, 0).ok:
			return "Skipped the trip."
		_trip(farm, me)
		for args: Array in [[], [0, 0, 0], [-18.9, 18.9, 0, me]]:
			if FarmCommands.problem(&"umbra_staff", args) == "":
				return "Accepted malformed request."
		for edge: float in [INF, NAN, -21.2, -17.0]:
			if farm.umbra_staff(edge, 18.9, 0).ok or farm.umbra_staff(-18.9, -edge, 0).ok:
				return "Read with a misplaced marker."
		var entry: Dictionary = w.on_moon[me]
		entry.moon = Shuttle.PHOBOS
		if farm.umbra_staff(-18.9, 18.9, 0).ok:
			return "Read from the hub."
		entry.moon = UmbraLedge.ROOM
		entry.pose[0] = -4.0
		if farm.umbra_staff(-18.9, 18.9, 0).ok:
			return "Read out of reach."
		entry.pose[0] = 4.0
		w.lines[me] = {}
		if farm.umbra_staff(-18.9, 18.9, 0).ok:
			return "Busy hands raised the staff."
		w.lines.erase(me)
		if not farm.umbra_staff(-18.9, 18.9, 0).ok or farm.umbra_staff(-18.9, 18.9, 0).ok:
			return "A retry counted twice."
		GameClock.elapsed_days = farm.shuttle_trips[me].ends_at
		if farm.umbra_staff(-18.9, 18.9, 1).ok:
			return "Read after recall."
		_trip(farm, me)
		return "" if farm.umbra_staff(-18.9, 18.9, 1).ok else "No second trip.")


func _solo(farm: Node, minutes: float) -> String:
	var me: String = farm.local_player_id
	_start(farm)
	_desk(farm, me)
	var xp: int = farm.lab_xp
	if not farm.umbra_answer(Q.GLOBE, 0.0, W.NEAR).ok:
		return "No near side."
	for i: int in W.READS:
		var why: String = _reload(farm)
		if why != "":
			return why
		_trip(farm, me)
		if not farm.umbra_staff(-19.0, 19.0, i).ok:
			return "No reading %d." % i
		var angle: float = farm.umbra_state.angles[i]
		if absf(angle - W.CHORD) > 1.01:
			return "Outside the staff's accuracy."
	for miss: float in [54.0, 44.9, 51.1]:
		var why: String = _reload(farm)
		if why != "":
			return why
		_desk(farm, me)
		var got: Dictionary = farm.umbra_answer(Q.MINUTES, miss, 0)
		var hint: String = UmbraCase.hint("mars_widest" if miss == 54.0 else "near")
		if got.ok or not got.said.begins_with(hint) or "48" in got.said or farm.umbra_answer(Q.MINUTES, minutes, 0).ok:
			return "Wrong slip or wait for %s: %s." % [miss, got]
		GameClock.elapsed_days = farm.umbra_state.wait_until
	if not farm.umbra_answer(Q.MINUTES, minutes, 0).ok or _reload(farm) != "":
		return "Did not keep %s." % minutes
	_desk(farm, me)
	if farm.umbra_answer(Q.MINUTES, minutes, 0).ok or farm.umbra_stage != "sided":
		return "Answered twice."
	farm.update_quests([] as Array[String], false)
	return "" if farm.lab_xp == xp + 100 and QuestEngine.is_done(farm, Q.WIDEST) else "Wrong payout."


func test_minutes_and_reload_at_every_step() -> String:
	for minutes: float in [45.0, 48.0, 51.0]:
		var why: String = _meters._alone(func(farm: Node, _w: Node, _heard: Array[int]) -> String:
			return _solo(farm, minutes))
		if why != "":
			return why
	return ""


func test_old_and_bad_books() -> String:
	return _meters._alone(func(farm: Node, _w: Node, _heard: Array[int]) -> String:
		_start(farm)
		var saved: Dictionary = farm.farm_to_dict()
		saved.umbra_state.erase("near_side")
		saved.umbra_state.erase("angles")
		if farm.farm_from_dict(saved) != "" or Q.question(farm) != Q.GLOBE:
			return "An old book couldn't start."
		for row: Array in [[false, [38.0]], [1, []], [true, [38]], [true, [INF]], [true, [NAN]], [true, [36.7]], [true, [38.9]], [true, [37.8, 37.8, 37.8, 37.8]]]:
			saved.umbra_state.merge({"near_side": row[0], "angles": row[1]}, true)
			if farm.farm_dict_problem(saved) == "":
				return "Loaded %s." % [row]
		return "")


func test_guest_leaves_a_reading_and_friends_race_to_finish() -> String:
	return _net._play(func(farm: Node, guest: Node) -> String:
		_start(farm)
		var who: String = guest.commands.state.local_player_id
		_desk(farm, who)
		if not _net._ask(guest, &"umbra_answer", [Q.GLOBE, 0.0, W.NEAR]).ok:
			return "Guest couldn't choose."
		_trip(farm, who)
		var first: Dictionary = _net._ask(guest, &"umbra_staff", [-18.9, 18.9, 0])
		if not first.ok or not _coop._shared(farm, [guest]):
			return "No shared reading: %s." % first
		var other: Node = _coop._join()
		if other == null or other.commands.state.umbra_state != farm.umbra_state:
			return "No reading on late join."
		guest.leave()
		if not _net._both(func() -> bool: return _net._host_end.players.size() == 2):
			return "No departure."
		_net._stopped.clear()
		CoopSession.players.assign(_net._host_end.players)
		who = other.commands.state.local_player_id
		_trip(farm, who)
		for i: int in [1, 2]:
			if not _net._ask(other, &"umbra_staff", [-18.9, 18.9, i]).ok:
				return "Reading %d lost." % i
		var last: Node = _coop._join()
		if last == null:
			return "No third guest."
		for end: Node in [other, last]:
			_desk(farm, end.commands.state.local_player_id)
		var xp: int = farm.lab_xp
		var got: Array = _coop._race(other, last, &"umbra_answer", [Q.MINUTES, 48.0, 0])
		if got.size() != 2 or got[0].ok == got[1].ok or not _coop._shared(farm, [other, last]):
			return "Two answers: %s." % [got]
		return "" if farm.lab_xp == xp + 100 and last.commands.state.lab_xp == farm.lab_xp else "Wrong shared pay.")


func _tap(page: UmbraPage, key: String, how: String) -> void:
	page._hold_until = 0
	page._buttons[key].grab_focus()
	_pages._press(how, page._buttons[key].get_global_rect().get_center())


func test_phone_globe_and_staff() -> String:
	return await _pages._play(false, "centered", Q.spot(Q.HESTER), func() -> String:
		_pages._root().content_scale_size = Vector2i(844, 390)
		_start(GameState)
		for how: String in ["key", "pad", "mouse"]:
			_pages._root().content_scale_factor = {"key": 1.0, "pad": 1.15, "mouse": 1.25}[how]
			_pages._book("centered")
			var talk: UmbraTalkUI = await _coop._story._open_talk()
			if talk == null or not talk._buttons.card.visible:
				return "No globe at the desk."
			_tap(talk, "card", how)
			await _pages._world._frames(6)
			var globe := _pages._world._tree().get_first_node_in_group(UmbraPage.GROUP) as UmbraGlobeUI
			if globe == null:
				return "No globe by " + how
			var why: String = _pages._fits(globe)
			if why != "":
				return "Globe: " + why
			for i: int in W.TURNS:
				if globe._turn == 0:
					break
				_tap(globe, "turn", how)
			_tap(globe, "near", how)
			await _pages._world._frames(4)
			why = _pages._fits(globe)
			if why != "" or GameState.umbra_side != "near":
				return "Globe by %s: %s" % [how, why]
			globe.free()
		var trip := preload("res://tests/test_umbra_ledge.gd").new()
		var result: String = await trip._visit(_staff_page.bind(trip))
		if result != "":
			return result
		_desk(GameState, GameState.local_player_id)
		_pages._book("centered", {"near_side": true, "angles": [37.4, 37.8, 38.2]})
		var desk: UmbraTalkUI = await _coop._story._open_talk()
		if desk == null or not desk._dial.visible or not "37.8" in desk._speech.text:
			return "No average at the desk."
		await _pages._world._frames(6)
		if not desk.get_viewport().get_visible_rect().encloses(desk._panel.get_global_rect()):
			return "Minutes overflow: %s (minimum %s) in %s" % [desk._panel.get_global_rect(),
				desk._panel.get_combined_minimum_size(), desk.get_viewport().get_visible_rect()]
		for key: Key in [KEY_4, KEY_8]:
			_pages._root().push_input(_pages._world._press(key))
		_tap(desk, "report", "pad")
		return "" if GameState.umbra_stage == "sided" else "Hester missed the report.")


func _staff_page(trip: RefCounted) -> String:
	_pages._book("centered", {"near_side": true})
	var room: WalkAreaScene = trip._ledge()
	room.walker.position = Vector3(4, 1, -3)
	await _pages._world._frames(5)
	if room.ledge.ring.light.dark or room.ledge.ring.counter.visible:
		return "The scouting trip showed the dark."
	room.use_nearest()
	await _pages._world._frames(4)
	var staff := _pages._world._tree().get_first_node_in_group(UmbraPage.GROUP) as UmbraStaffUI
	if staff == null:
		return "No staff at the rail."
	for how: String in ["key", "pad", "mouse"]:
		_pages._root().content_scale_factor = {"key": 1.0, "pad": 1.15, "mouse": 1.25}[how]
		await _pages._world._frames(5)
		var why: String = _pages._fits(staff)
		if why != "":
			return "Staff: " + why
		var before: int = staff._count
		for i: int in 4:
			_tap(staff, "left_minus" if before != 1 else "left_plus", how)
			_tap(staff, "right_minus" if before != 1 else "right_plus", how)
		_tap(staff, "read", how)
		await _pages._world._frames(4)
		if staff._count != before + 1:
			return "Staff by %s: %s" % [how, staff._message.text]
	GameState.shuttle_trips.clear()
	await _pages._world._frames(3)
	return "" if not is_instance_valid(staff) and not RoverController.input_blocked else "Staff stayed up on recall."
