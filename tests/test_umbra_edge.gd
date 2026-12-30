extends RefCounted
## Slice 567, The Shadow's Edge: measured passes, the flag, a missed pass, the ring on the host's own
## clock, two friends at two stones, the Shadow Card's page, the place itself, and the calendar.

const Offers := preload("res://tests/test_load_offers.gd")
const Coop := preload("res://tests/test_umbra_coop.gd")
const Scenes := preload("res://tests/test_umbra_stone_scene.gd")
const CommandsScript := preload("res://scripts/autoload/FarmCommands.gd")
const PhoneTest := preload("res://tests/test_phone_pages.gd")
const Q := preload("res://scripts/quest/umbra_quests.gd")
const BOTH: int = 1 << UmbraSky.NORTH | 1 << UmbraSky.SOUTH
## The first window of each pass number from day 14 on.
const WINDOW: Dictionary[int, int] = {1: 31, 2: 33, 3: 35, 4: 44, 5: 46}

var _coop := Coop.new()
var _story := _coop._story
var _meters := _story._meters
var _pages := _story._pages
var _net := _coop._net


func _edge(farm: Node) -> void:
	Offers._before_the_shadows_edge(farm)
	farm.quest_state.erase(Q.EDGE)
	_story._offer(farm, Q.EDGE)


## After the last of `windows`, with a strip of each from North and South.
func _strips(farm: Node, windows: Array, posts: int = BOTH) -> void:
	var state: Dictionary = farm.umbra_state.duplicate(true)
	for k: int in windows:
		state = UmbraCase.with_strip(state, k, posts)
	farm.umbra_state = state
	GameClock.elapsed_days = maxf(GameClock.elapsed_days, UmbraMeters._middle(windows.max()) + 0.1)


func _rows(farm: Node) -> Array[Dictionary]:
	return UmbraEdge.measured(farm.umbra_state, farm.world_seed, GameClock.elapsed_days)


func _numbers(farm: Node) -> Array:
	return _rows(farm).map(func(row: Dictionary) -> int: return row.pass)


func _tell(farm: Node, km: float, number: int) -> Dictionary:
	return farm.umbra_answer(Q.FLAG, km, number)


## A farm alone at Hester's desk with the quest open.
func _desk(body: Callable) -> String:
	return _meters._alone(func(farm: Node, w: Node, _heard: Array[int]) -> String:
		_edge(farm)
		_meters._stand(w, farm.local_player_id, Q.spot(Q.HESTER))
		return body.call(farm, w))


## Goes into the flag's area now, by the host's own books.
func _at_flag(w: Node, who: String, post: int = UmbraSky.FLAG, cell: Vector2i = UmbraStone.LAND) -> void:
	w.enter_area(who, UmbraStone.id_of(post), _coop._stones._pose(UmbraStone.id_of(post), cell).slice(0, 5))


## Past every report of the ring the flag was set for.
func _miss(farm: Node) -> void:
	GameClock.elapsed_days = UmbraMeters._middle(UmbraEdge.next_window(farm.umbra_state.flag_pass, farm.umbra_state.flag_at)) + 0.05


# --- Two passes, a line, a flag -----------------------------------------------------------

func test_all_ten_pairs_lead_to_a_flag() -> String:
	for a: int in range(1, 6):
		for b: int in range(a + 1, 6):
			var why: String = _desk(func(farm: Node, _w: Node) -> String:
				for seed_value: int in [1, 7, 560, 98765]:
					farm.set_world_seed(seed_value)
					farm.umbra_state = UmbraCase.clean().merged({"stage": "timed"}, true)
					_strips(farm, [WINDOW[a], WINDOW[b]])
					var rows: Array[Dictionary] = _rows(farm)
					if rows.size() != 2 or farm.umbra_state.matched:
						return "Measured %s without a clock correction." % [rows]
					var target: int = UmbraEdge.target(farm.umbra_state, rows)
					if target in [0, a, b]:
						return "The card asks for pass %d." % target
					var km: float = snappedf(UmbraCardUI._along(rows, target), 0.1)
					var got: Dictionary = _tell(farm, km, target)
					if not got.ok or farm.umbra_state.flag_pass != target or farm.umbra_state.flag != km or farm.umbra_stage != "timed" or farm.umbra_state.by != [farm.local_player_id]:
						return "Seed %d, pass %d at %s: %s." % [seed_value, target, km, got]
				return _meters._saves(farm))
			if why != "":
				return "Passes %d and %d: %s" % [a, b, why]
	return ""


func test_five_km_either_way_and_the_hints() -> String:
	return _desk(func(farm: Node, _w: Node) -> String:
		# A measured middle inside the five kilometers cuts them short on its side; pass 5's upper end is free.
		for row: Array in [[[1, 2], 3, -2.5, ""], [[1, 2], 3, 5.5, ""], [[1, 2], 3, 5.51, "near"], [[4, 5], 3, -4.5, ""], [[4, 5], 3, -4.51, "near"],
				[[1, 2], 3, -4.0, "same_middle"], [[1, 2], 3, -8.5, "same_middle"], [[3, 4], 5, 14.5, ""], [[3, 4], 5, 14.51, "near"], [[3, 4], 5, -9.5, "wrong_side"], [[3, 4], 5, 5.0, "same_middle"]]:
			farm.umbra_state = UmbraCase.clean().merged({"stage": "timed"}, true)
			_strips(farm, row[0].map(func(number: int) -> int: return WINDOW[number]))
			if UmbraEdge.target(farm.umbra_state, _rows(farm)) != row[1]:
				return "%s: another pass is asked for." % [row]
			var got: Dictionary = _tell(farm, row[2], row[1])
			if got.ok != (row[3] == ""):
				return "%s: %s" % [row, got]
			if row[3] == "":
				continue
			if not UmbraCase.hint(row[3]) in got.said or farm.umbra_state.flag_pass != 0 or not Q.waiting(farm.umbra_state):
				return "%s: no hint or no wait: %s" % [row, got]
			var before: Dictionary = farm.umbra_state.duplicate(true)
			if _tell(farm, UmbraSky.middle_km(row[1]), row[1]).ok or farm.umbra_state != before:
				return "%s: the wait didn't hold." % [row]
			var saved: String = _meters._saves(farm)
			if saved != "":
				return saved
			GameClock.elapsed_days = farm.umbra_state.wait_until
			if not _tell(farm, UmbraSky.middle_km(row[1]), row[1]).ok:
				return "%s: no second try." % [row]
			GameClock.elapsed_days = _meters.NOON
		return "")


func test_what_is_no_measured_pair_and_free_refusals() -> String:
	return _desk(func(farm: Node, w: Node) -> String:
		var who: String = farm.local_player_id
		var clean: Dictionary = farm.umbra_state.duplicate(true)
		if _tell(farm, 0.5, 3).said != UmbraEdge.line("need"):
			return "No word on what to time."
		_strips(farm, [31], 1 << UmbraSky.NORTH)
		_strips(farm, [33], 1 << UmbraSky.SOUTH | 1)
		if not _rows(farm).is_empty():
			return "Half a pair counted."
		farm.umbra_state = clean.duplicate(true)
		_strips(farm, [31, 55])  # Pass 1 twice.
		var before: Dictionary = farm.umbra_state.duplicate(true)
		var got: Dictionary = _tell(farm, 0.5, 3)
		if _numbers(farm) != [1] or got.ok or got.said != UmbraEdge.line("one").format({"pass": "1"}) or farm.umbra_state != before:
			return "Two windows of one number: %s" % got
		farm.umbra_state = clean.duplicate(true)
		_strips(farm, [31, 33])
		before = farm.umbra_state.duplicate(true)
		for args: Array in [[INF, 3], [NAN, 3], [0.5, 1], [5.0, 4], [0.5, 0], [0.5, 6], [0.5, -1]]:
			if _tell(farm, args[0], args[1]).ok or farm.umbra_state != before:
				return "Took %s or made it cost something." % [args]
		_meters._stand(w, who, Q.spot(Q.HESTER) + Vector2(12, 0))
		if _tell(farm, 0.5, 3).ok or farm.umbra_state != before:
			return "The desk was told from afar."
		# A slipped thumb gives bars that no one shadow cuts, and they don't get in the way of a good one.
		farm.umbra_state = clean.duplicate(true)
		var state: Dictionary = farm.umbra_state
		for post: int in [UmbraSky.NORTH, UmbraSky.SOUTH]:
			state = UmbraCase.with_press(UmbraCase.with_press(state, 33, post, false, 0.0), 33, post, true, 1.0)
		farm.umbra_state = state
		if not _rows(farm).is_empty():
			return "Two bars of a second counted."
		_strips(farm, [31, 33])
		return "" if _numbers(farm) == [2, 1] else "A slip hid the strips.")


# --- A missed pass --------------------------------------------------------------------------

func test_a_missed_pass_comes_again_after_eleven_days() -> String:
	return _desk(func(farm: Node, w: Node) -> String:
		var who: String = farm.local_player_id
		_strips(farm, [31, 33])
		if not _tell(farm, 0.5, 3).ok:
			return "No flag."
		if UmbraEdge.next_window(3, GameClock.elapsed_days) != 35 or UmbraEdge.next_window(3, UmbraMeters._middle(35) + 0.01) != 59 or not is_equal_approx(UmbraMeters._middle(59) - UmbraMeters._middle(35), 11.0):
			return "Pass 3 isn't back in eleven days."
		GameClock.elapsed_days = UmbraMeters._middle(35)
		if farm.umbra_do(Q.FLAG).ok or farm.umbra_stage != "timed":
			return "The ring was seen from the camp."
		_at_flag(w, who)
		for days: float in [UmbraMeters._middle(35) + 0.04, UmbraMeters._middle(44), UmbraMeters._middle(57), UmbraMeters._middle(59) - 0.04]:
			GameClock.elapsed_days = days
			var got: Dictionary = farm.umbra_do(Q.FLAG)
			if got.ok or got.said != UmbraEdge.line("no_ring") or farm.umbra_stage != "timed":
				return "Day %s: %s" % [days, got]
		var saved: String = _meters._saves(farm)
		if saved != "":
			return saved
		GameClock.elapsed_days = UmbraMeters._middle(59) + 5.0 / 720.0
		var xp: int = farm.lab_xp
		var got: Dictionary = farm.umbra_do(Q.FLAG)
		if not got.ok or farm.umbra_stage != "centered" or farm.umbra_state.flag_pass != 3 or farm.umbra_state.flag != 0.5 or farm.umbra_state.by != [who]:
			return "The second ring: %s %s" % [got, farm.umbra_state]
		farm.update_quests()
		if farm.lab_xp != xp + 90 or not farm.umbra_do(Q.FLAG).ok or farm.lab_xp != xp + 90:
			return "Paid %d." % (farm.lab_xp - xp)
		return _meters._saves(farm))


func test_a_flag_moves_only_after_its_pass_was_missed() -> String:
	return _desk(func(farm: Node, w: Node) -> String:
		var who: String = farm.local_player_id
		_strips(farm, [31, 33])
		_tell(farm, 0.5, 3)
		var middle: float = UmbraMeters._middle(35)
		var before: Dictionary = farm.umbra_state.duplicate(true)
		for days: float in [GameClock.elapsed_days, middle, middle + 16.0 / 720.0]:
			GameClock.elapsed_days = days
			for args: Array in [[5.0, 4], [15.0, 4], [0.5, 3]]:
				var got: Dictionary = _tell(farm, args[0], args[1])
				if got.ok or got.said != UmbraEdge.ride(before, days) or farm.umbra_state != before:
					return "Day %s, %s: a flag was replaced or it cost something: %s" % [days, args, got]
		_miss(farm)
		if _tell(farm, 0.5, 3).ok or farm.umbra_state != before:
			return "The same pass again."
		_at_flag(w, "player_2")
		var got: Dictionary = _tell(farm, 5.0, 4)
		if got.ok or got.said != UmbraEdge.line("occupied") or farm.umbra_state != before:
			return "The flag was pulled from under a friend: %s" % got
		w.leave_area("player_2")
		# A slip with a flag up leaves the flag, and whose it is.
		if UmbraEdge.target(farm.umbra_state, _rows(farm)) != 4 or _tell(farm, 15.0, 4).ok or farm.umbra_state.flag_pass != 3 or farm.umbra_state.by != before.by or farm.umbra_state.flag_at != before.flag_at:
			return "A slip took the flag down."
		GameClock.elapsed_days = farm.umbra_state.wait_until
		if not _tell(farm, 5.0, 4).ok or farm.umbra_state.flag_pass != 4 or farm.umbra_state.flag_at != GameClock.elapsed_days or UmbraEdge.missed(farm.umbra_state, GameClock.elapsed_days):
			return "The flag did not move to pass 4."
		_at_flag(w, who)
		GameClock.elapsed_days = UmbraMeters._middle(UmbraEdge.next_window(4, GameClock.elapsed_days))
		return _meters._saves(farm) if farm.umbra_do(Q.FLAG).ok and farm.umbra_stage == "centered" else "No ring for the moved flag.")


func test_the_hosts_own_ride_is_over_when_they_are_back() -> String:
	return _desk(func(farm: Node, w: Node) -> String:
		var who: String = farm.local_player_id
		_strips(farm, [31, 33])
		_tell(farm, 0.5, 3)
		_miss(farm)
		_meters._stand(w, who, UmbraStone.stand_spot())
		if not farm.umbra_ride(UmbraSky.FLAG).ok or not w.is_bound_for(UmbraStone.id_of(UmbraSky.FLAG)):
			return "No ride."
		_at_flag(w, who)
		w.leave_area(who)
		_meters._stand(w, who, Q.spot(Q.HESTER))
		return "" if _tell(farm, 5.0, 4).ok and farm.umbra_state.flag_pass == 4 else "Back at the desk, and still in the way.")


## The meters stay out and write by themselves. Nobody notes anything but the game.
func test_the_strips_roll_over_while_the_meters_stand() -> String:
	return _desk(func(farm: Node, w: Node) -> String:
		var who: String = farm.local_player_id
		GameClock.elapsed_days = UmbraMeters._middle(31) - 0.1
		for post: int in [UmbraSky.NORTH, UmbraSky.SOUTH]:
			_at_flag(w, who, post, UmbraStone.SHELF)
			if not farm.umbra_set(post, true).ok:
				return "No meter out at %d." % post
		w.leave_area(who)
		_meters._stand(w, who, Q.spot(Q.HESTER))
		GameClock.elapsed_days = UmbraMeters._middle(33) + 0.1
		if _numbers(farm) != [2, 1] or not _tell(farm, 0.5, 3).ok:
			return "No flag from the meters: %s." % [_numbers(farm)]
		for k: int in [35, 44, 46, 55, 57, 59, 68, 70, 79, 81, 83]:
			GameClock.elapsed_days = UmbraMeters._middle(k) + 0.1
			var asked: int = UmbraEdge.target(farm.umbra_state, _rows(farm))
			if _rows(farm).size() < 2 or asked in _numbers(farm) + [0, 3] or k not in UmbraMeters.kept(farm.umbra_state, GameClock.elapsed_days).strips:
				return "After window %d: %s, asked for %d." % [k, _numbers(farm), asked]
			var saved: String = _meters._saves(farm)
			if saved != "":
				return saved
		# Taken in, the bars stay.
		var rows: Array[Dictionary] = _rows(farm)
		for post: int in [UmbraSky.NORTH, UmbraSky.SOUTH]:
			_at_flag(w, who, post, UmbraStone.SHELF)
			if not farm.umbra_set(post, false).ok:
				return "No meter in at %d." % post
		w.leave_area(who)
		_meters._stand(w, who, Q.spot(Q.HESTER))
		GameClock.elapsed_days += 30.0
		var target: int = UmbraEdge.target(farm.umbra_state, _rows(farm))
		if _rows(farm) != rows or not _tell(farm, UmbraSky.middle_km(target), target).ok:
			return "The bars went with the meters: %s, %s." % [rows, _rows(farm)]
		return _meters._saves(farm))


func test_who_comes_after_the_ring_saw_nothing() -> String:
	return _desk(func(farm: Node, w: Node) -> String:
		var who: String = farm.local_player_id
		_strips(farm, [31, 33])
		_tell(farm, 0.5, 3)
		var before: Dictionary = farm.umbra_state.duplicate(true)
		# The ring ends 4 s past the middle, and clocks may be 7.5 s apart.
		for row: Array in [[11.6, 12.0, false], [14.0, 16.0, false], [11.4, 12.0, true]]:
			farm.umbra_state = before.duplicate(true)
			GameClock.elapsed_days = UmbraMeters._middle(35) + row[0] / 720.0
			_at_flag(w, who)
			GameClock.elapsed_days = UmbraMeters._middle(35) + row[1] / 720.0
			var got: Dictionary = farm.umbra_do(Q.FLAG)
			if got.ok != row[2] or (not got.ok and (got.said != UmbraEdge.line("no_ring") or farm.umbra_state != before)):
				return "In at %s s, told at %s s: %s" % [row[0], row[1], got]
			w.leave_area(who)
		return "")


## A rough estimate still sends everybody to where the flag really stands.
func test_the_way_told_is_to_the_flag_itself() -> String:
	var held: Dictionary = GameState.umbra_state
	var why: String = _desk(func(farm: Node, _w: Node) -> String:
		_strips(farm, [31, 33])
		var got: Dictionary = _tell(farm, -2.5, 3)
		GameState.umbra_state = farm.umbra_state
		if not got.ok or not UmbraEdge.side(0.5) in got.said or UmbraEdge.side(-2.5) in got.said or not UmbraEdge.side(0.5) in UmbraEdge.say(farm):
			return "Sent the wrong way: %s" % got
		return "" if UmbraStone.km(UmbraSky.FLAG) == 1 else "The rover says %d km." % UmbraStone.km(UmbraSky.FLAG))
	GameState.umbra_state = held
	return why


# --- Friends ----------------------------------------------------------------------------------

## One guest drives north and one south. They press through two passes, and a third player who joins
## late sees the ring with a clock `skew` farm minutes off the host's.
func _friends(farm: Node, north: Node, skew: int) -> String:
	_edge(farm)
	farm.umbra_changed.emit()
	var south: Node = _coop._join()
	if south == null or not _coop._ride(farm, north, UmbraSky.NORTH) or not _coop._ride(farm, south, UmbraSky.SOUTH):
		return "No ride."
	var ends: Array[Node] = [north, south]
	for k: int in [31, 33]:
		var events: Array[Dictionary] = []
		for i: int in 2:
			var post: int = [UmbraSky.NORTH, UmbraSky.SOUTH][i]
			for up: bool in [false, true]:
				var t: float = UmbraSky.nearest_s(post) + (1 if up else -1) * UmbraSky.ten_seconds(post, UmbraSky.pass_of(k)) / 2.0
				events.append({"end": ends[i], "up": up, "at": UmbraMeters._middle(k) + t / 720.0})
		events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)
		for event: Dictionary in events:
			GameClock.elapsed_days = event.at
			_net._days[event.end] = event.at
			var got: Dictionary = _net._ask(event.end, &"umbra_now", [event.up, event.at])
			if not got.ok or not _coop._shared(farm, ends):
				return "A press was lost: %s" % got
	if _numbers(farm) != [2, 1] or _rows(farm) != UmbraEdge.measured(north.commands.state.umbra_state, farm.world_seed, GameClock.elapsed_days):
		return "The thumbs measured %s." % [_rows(farm)]
	# South drops out. North goes home and tells it.
	south.leave()
	if not _net._both(func() -> bool: return _net._host_end.players.size() == 2):
		return "South never left."
	_net._stopped.clear()
	CoopSession.players.assign(_net._host_end.players)
	var who: String = north.commands.state.local_player_id
	farm._walkers().leave_area(who)
	_net._walk(farm.local_player_id, Q.spot(Q.HESTER))
	_net._walk(who, UmbraStone.stand_spot())
	if _net._ask(north, &"umbra_ride", [UmbraSky.FLAG]).ok:
		return "A ride to no flag."
	_net._walk(who, Q.spot(Q.HESTER))
	var km: float = snappedf(UmbraCardUI._along(_rows(farm), 3), 0.1)
	var flag: Dictionary = _net._ask(north, &"umbra_answer", [Q.FLAG, km, 3])
	if not flag.ok or farm.umbra_state.by != [who, farm.local_player_id] or not _coop._shared(farm, [north]):
		return "The guest's flag: %s by %s." % [flag, farm.umbra_state.by]
	var late: Node = _coop._join()
	if late == null or late.commands.state.umbra_state != farm.umbra_state or not _coop._ride(farm, late, UmbraSky.FLAG):
		return "The late friend found no flag."
	var middle: float = UmbraMeters._middle(35)
	# The ring has just gone by the guest's clock.
	GameClock.elapsed_days = middle + (UmbraEdge.num("ring_s") + 0.5) / 720.0 - skew / 1440.0
	_net._days[late] = GameClock.elapsed_days + skew / 1440.0
	if _net._ask(north, &"umbra_do", [Q.FLAG]).ok:
		return "Seen from the camp."
	if not _net._ask(late, &"umbra_do", [Q.FLAG]).ok or farm.umbra_stage != "centered" or not _coop._shared(farm, [north, late]):
		return "The late friend's ring didn't count."
	if north.commands.state.umbra_stage != "centered" or not UmbraEdge.has_calendar(late.commands.state) or farm.umbra_state.by != [who, farm.local_player_id]:
		return "The calendar didn't reach everybody."
	return _guest_home(farm, late)


## A guest's own way back: from the rover at the flag to beside it on the farm.
func _guest_home(farm: Node, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var w: Node = farm._walkers()
	w.area_walked(who, _coop._stones._pose(UmbraStone.id_of(UmbraSky.FLAG), UmbraStone.ROVER), Time.get_ticks_msec() + 10000)
	w.leave_area(who)
	return "" if w.is_out_on_farm(who) and ClaimCase.foot_of(farm, who).distance_to(UmbraStone.stand_spot()) < 0.1 else "The guest did not land beside the rover."


func test_two_stones_a_leaver_a_late_friend_and_three_clocks() -> String:
	for skew: int in [-10, 0, 10]:
		var why: String = _net._play(_friends.bind(skew))
		if why != "":
			return "At %d min: %s" % [skew, why]
	return ""


## A flag set by the host for pass 3, from passes 1 and 2.
func _net_flag(farm: Node) -> bool:
	_edge(farm)
	_strips(farm, [31, 33])
	_net._walk(farm.local_player_id, Q.spot(Q.HESTER))
	return _tell(farm, 0.5, 3).ok


func test_a_late_answer_holds_nothing_up_and_pays_once() -> String:
	return _net._play(func(farm: Node, guest: Node) -> String:
		if not _net_flag(farm) or not _coop._ride(farm, guest, UmbraSky.FLAG):
			return "No ride to the flag."
		GameClock.elapsed_days = UmbraMeters._middle(35) + 5.0 / 720.0
		_net._days[guest] = GameClock.elapsed_days
		farm.update_quests()
		var xp: int = farm.lab_xp
		var timeout: int = guest.answer_timeout_ms
		guest.answer_timeout_ms = -1
		var got: Array = _net._request(guest, &"umbra_do", [Q.FLAG])
		OS.delay_msec(2)
		FarmCommands.guest = true
		guest.poll()  # The host is silent, and the wait ends by itself.
		FarmCommands.guest = false
		if got.is_empty() or got[0].ok or got[0].reason != CommandsScript.MAYBE_DONE_TEXT or guest.commands._waiting:
			return "Still waiting for a lost answer: %s" % [got]
		guest.answer_timeout_ms = timeout
		for i: int in 3:
			var again: Variant = _net._ask(guest, &"umbra_do", [Q.FLAG])
			if not again is Dictionary or not again.ok:
				return "Try %d: %s" % [i + 1, again]
			farm.update_quests()
		return "" if farm.umbra_stage == "centered" and farm.lab_xp == xp + 90 else "Paid %d." % (farm.lab_xp - xp))


func test_the_flag_waits_for_friends_but_not_for_leavers() -> String:
	return _net._play(func(farm: Node, guest: Node) -> String:
		var late: Node = _coop._join()
		if late == null or not _net_flag(farm):
			return "No flag."
		_miss(farm)
		var before: Dictionary = farm.umbra_state.duplicate(true)
		var stays := func(what: String) -> String:
			var got: Dictionary = _tell(farm, 5.0, 4)
			return "" if got.said == UmbraEdge.line("occupied") and farm.umbra_state == before else "%s: %s" % [what, got]
		if not _coop._ride(farm, guest, UmbraSky.FLAG):
			return "No ride."
		var why: String = stays.call("At the flag")
		if why == "":
			why = _guest_home(farm, guest)
		if why == "" and farm._walkers().is_bound_for(UmbraStone.id_of(UmbraSky.FLAG)):
			why = "Home, and still in the way."
		if why != "":
			return why
		# One leaves in the middle of a ride.
		if not _net._ask(guest, &"umbra_ride", [UmbraSky.FLAG]).ok:
			return "No second ride."
		why = stays.call("On the way")
		if why != "":
			return why
		guest.leave()
		if not _net._both(func() -> bool: return _net._host_end.players.size() == 2):
			return "The rider never left."
		_net._stopped.clear()
		CoopSession.players.assign(_net._host_end.players)
		# The other leaves from the desk. What they drew on their card was theirs alone.
		_net._walk(late.commands.state.local_player_id, Q.spot(Q.HESTER))
		if not _coop._shared(farm, [late]):
			return "The late friend has another book."
		late.leave()
		if not _net._both(func() -> bool: return _net._host_end.players.size() == 1):
			return "The other never left."
		_net._stopped.clear()
		CoopSession.players.assign(_net._host_end.players)
		if farm.umbra_state != before:
			return "Leaving changed the book."
		var got: Dictionary = _tell(farm, 5.0, 4)
		return "" if got.ok and farm.umbra_state.flag_pass == 4 else "Left behind, the host can't go on: %s" % got)


func test_a_guest_drops_a_card_half_drawn() -> String:
	return await _pages._play(true, "timed", Q.spot(Q.HESTER), func() -> String:
		var host: Node = _pages._host
		for farm: Node in [host, GameState]:
			_edge(farm)
		_pages._book("timed", {"strips": [7, 9], "strip_posts": [BOTH, BOTH]})
		var before: Dictionary = host.umbra_state.duplicate(true)
		if not UmbraCardUI.open_for(_pages._root()):
			return "No card."
		await _pages._world._frames(4)
		var page := _pages._world._tree().get_first_node_in_group(UmbraPage.GROUP) as UmbraCardUI
		_push(page, "key", "small_south")
		if page._slides.is_empty():
			return "Nothing drawn."
		page.free()
		await _pages._world._frames(2)
		return "" if host.umbra_state == before and GameState.umbra_state == before else "A half-drawn card changed the book.")


# --- The Shadow Card --------------------------------------------------------------------------

func _card_page() -> String:
	for how: String in ["key", "pad", "mouse"]:
		_pages._root().content_scale_factor = {"key": 1.0, "pad": 1.15, "mouse": 1.25}[how]
		_edge(GameState)
		_pages._book("timed", {"strips": [7, 9], "strip_posts": [BOTH, BOTH]})
		var talk: UmbraTalkUI = await _story._open_talk()
		if talk == null or not talk._buttons.card.is_visible_in_tree():
			return "No way in from Hester."
		talk._hold_until = 0
		talk._buttons.card.grab_focus()
		_pages._press(how, talk._buttons.card.get_global_rect().get_center())
		await _pages._world._frames(6)
		var page := _pages._world._tree().get_first_node_in_group(UmbraPage.GROUP) as UmbraCardUI
		if page == null:
			return "Hester's button opens no card."
		var why: String = _pages._fits(page)
		if why != "":
			return "%s: %s" % [how, why]
		if not page._buttons.plant.disabled or page._tab != 7:
			return "The flag is ready before the bars are."
		for row: Array in [["tab_1", -8.5], ["tab_0", -4.0]]:
			if not page._buttons[row[0]].disabled:
				_push(page, how, row[0])
			var from: float = page._slides.get(page._tab, 0.0)
			for i: int in roundi((from - row[1]) / 0.5):
				_push(page, how, "small_south")
			if not is_equal_approx(page._slides[page._tab], row[1]) or not page._matched(page._row_of(page._tab)):
				return "%s: pass at %s, not %s." % [how, page._slides, row[1]]
		_push(page, how, "tab_4")
		if page._buttons.plant.disabled or page._target != 3:
			return "%s: the line can't be drawn on." % how
		_push(page, how, "small_north")
		why = _pages._fits(page)
		if why != "":
			return "%s, flag: %s" % [how, why]
		_push(page, how, "plant")
		await _pages._world._frames(4)
		if GameState.umbra_state.flag_pass != 3 or GameState.umbra_state.flag != 0.5:
			return "%s: no flag: %s" % [how, page._message.text]
		if not is_instance_valid(page):
			return "%s: the page closed." % how
		why = _standing(page, 3)
		if why != "":
			return "%s, set: %s" % [how, why]
		# Its pass goes by. Only now may it move, and by a choice of its own.
		_miss(GameState)
		page._refresh()
		await _pages._world._frames(2)
		why = _pages._fits(page)
		if why != "" or not page._buttons.plant.visible or page._buttons.plant.disabled or not "4" in page._buttons.plant.text:
			return "%s, missed: %s, '%s'." % [how, why, page._buttons.plant.text]
		_push(page, how, "plant")
		await _pages._world._frames(2)
		if GameState.umbra_state.flag_pass != 3 or page._target != 4 or page._flag != 0.0:
			return "%s: the choice alone moved the flag." % how
		_push(page, how, "tab_4")
		for i: int in 10:
			_push(page, how, "small_north")
		_push(page, how, "plant")
		await _pages._world._frames(4)
		why = _standing(page, 4)
		if why != "" or GameState.umbra_state.flag != 5.0:
			return "%s, moved: %s %s" % [how, why, page._message.text]
		page.free()
	return ""


## The card shows the flag on its own pass, says when to ride, and has nothing live that changes it.
func _standing(page: UmbraCardUI, number: int) -> String:
	if GameState.umbra_state.flag_pass != number or page._tab != UmbraCardUI.FLAG_TAB or page._target != number or page._flag != UmbraSky.middle_km(number):
		return "Pass %d at %s, not the flag." % [page._target, page._flag]
	if page._buttons.plant.visible or UmbraCardUI.STEPS.keys().any(func(key: String) -> bool: return not page._buttons[key].disabled):
		return "The flag can be changed by accident."
	for word: String in [UmbraEdge.when(UmbraEdge.next_window(number, GameClock.elapsed_days)).day, "Take our rover", UmbraEdge.side(UmbraSky.middle_km(number))]:
		if not word in page._said.text.replace("\u00a0", " "):
			return "No '%s' in '%s'." % [word, page._said.text]
	return _pages._fits(page)


func _push(page: UmbraCardUI, how: String, key: String) -> void:
	page._hold_until = 0
	page._buttons[key].grab_focus()
	_pages._press(how, page._buttons[key].get_global_rect().get_center())


func test_the_card_by_key_pad_and_mouse() -> String:
	return await _pages._play(false, "timed", Q.spot(Q.HESTER), _card_page)


func test_a_patch_at_the_measured_middle_cuts_the_measured_bars() -> String:
	return _desk(func(farm: Node, _w: Node) -> String:
		_strips(farm, [31, 33, 35, 44], BOTH | 1)
		for row: Dictionary in _rows(farm):
			for post: int in UmbraCardUI.POSTS:
				var cut: float = UmbraSky.bar_seconds(UmbraSky._post(post, "north_km") - row.middle)
				if absf(cut - row[UmbraCardUI.POSTS[post]]) > 0.5:
					return "Pass %d, %s: cut %s, timed %s." % [row.pass, UmbraCardUI.POSTS[post], cut, row[UmbraCardUI.POSTS[post]]]
		return "")


# --- The place ----------------------------------------------------------------------------------

func test_the_eleven_the_ring_and_the_way_back() -> String:
	var seen: Array[int] = [0]
	var scenes := Scenes.new()
	var why: String = await scenes._at_each(func(scene: WalkAreaScene, place: UmbraStonePlace, post: int) -> String:
		if post != UmbraSky.FLAG:
			return ""
		seen[0] += 1
		_edge(GameState)
		GameState.umbra_state.merge({"flag": 0.5, "flag_pass": 3}, true)
		var flag := place as UmbraFlagPlace
		if flag == null or flag.people.size() != 11 or flag.find_children("Card", "Node3D", true, false).size() < 11:
			return "Not all eleven stand there with a card."
		var middle: float = UmbraMeters._middle(35)
		var steps: Array = []
		for t: float in [-30.0, 0.0, 4.5, 7.0, 11.0, 16.0]:
			GameClock.elapsed_days = middle + t / 720.0
			await _pages._world._frames(4)
			var moon: Vector2 = flag._picture.get_shader_parameter(&"moon")
			if t == 0.0 and moon.length() > 0.42:
				return "No whole ring in the middle: %s." % moon
			if t < 4.0 and GameState.umbra_stage != "timed":
				return "Over before the ring was."
			steps.append([flag._step, flag._bubble.visible])
		if steps != [[0, false], [0, false], [1, false], [2, false], [3, true], [4, false]]:
			return "Nobody claps, then everybody, then Hester: %s." % [steps]
		if GameState.umbra_stage != "centered" or not UmbraEdge.line("lovely") in flag._bubble.text:
			return "The ring didn't count: %s." % GameState.umbra_stage
		ZoneDepth.arrive_at = Transform3D(Basis.IDENTITY, Vector3(40.0, 1.0, 30.0))
		return await scenes._home(scene, post), true)
	return why if why != "" or seen[0] == 1 else "The flag's place never opened."


func test_the_ring_stays_whole_for_eight_seconds() -> String:
	var held: Dictionary = GameState.umbra_state
	var why: String = ""
	for number: int in WINDOW:
		GameState.umbra_state = UmbraCase.clean().merged({"stage": "timed", "flag": 0.0, "flag_pass": number}, true)
		for t: float in [-3.9, 0.0, 3.9]:
			var card: Dictionary = UmbraPass.at_card(UmbraMeters._middle(WINDOW[number]) + t / 720.0, UmbraSky.FLAG)
			var off: float = INF if card.is_empty() else card.at.length() / (UmbraSky.num("sky/blur_km") / 2.0)
			if off > 1.0 - UmbraSky.num("sky/moon_km") / UmbraSky.num("sky/blur_km"):
				why = "Pass %d at %s s: the Moon is %s off." % [number, t, off]
	GameState.umbra_state = held
	return why


# --- The calendar ---------------------------------------------------------------------------------

func test_the_calendar_and_who_signed_it() -> String:
	return _desk(func(farm: Node, _w: Node) -> String:
		for stage: String in UmbraCase.ORDER:
			farm.umbra_state.stage = stage
			if UmbraCalendar.lines(farm, 13.0).is_empty() == (stage in ["centered", "sided", "dark"]):
				return "The calendar at '%s'." % stage
		farm.umbra_state.stage = "centered"
		var rows: Array[Dictionary] = UmbraEdge.calendar(13.0, 5)
		if rows.map(func(row: Dictionary) -> int: return row.k) != [31, 33, 35, 44, 46] or rows.map(func(row: Dictionary) -> int: return row.pass) != [1, 2, 3, 4, 5]:
			return "The next five: %s" % [rows]
		for row: Dictionary in rows:
			var hour: float = UmbraSky.middle_h(row.k) + GameClock.DAY_START_HOUR
			if row.day != str(int(UmbraSky.middle_h(row.k) / 24.0) + 1):  # A farm day begins at 06:00.
				return "Window %d on day %s." % [row.k, row.day]
			if row.hour != "%02d" % (roundi(hour) % 24):
				return "Window %d at %s, not %s." % [row.k, row.hour, hour]
		if rows[0].side != UmbraEdge.side(-8.5) or not "8.5" in rows[0].side or not "south" in rows[0].side or not "north" in rows[4].side:
			return "The middles: %s." % [rows]
		if UmbraEdge.calendar(UmbraMeters._middle(31) + 0.001, 1)[0].k != 33:
			return "A pass gone by is still coming."
		var me: String = farm.local_player_id
		farm.player_loadouts["player_7"] = {"name": "Mika"}
		for row: Array in [[[me], CoopUI.player_name(me, farm)], [["player_7"], "Mika"], [["nobody_9"], "a friend"], [["nobody_8", "nobody_9"], "friends"], [["player_7", "nobody_9"], "Mika and a friend"], [[], "a friend"]]:
			farm.umbra_state.by = row[0]
			if UmbraEdge.signed_by(farm) != "worked out by " + row[1]:
				return "%s signs as '%s'." % [row[0], UmbraEdge.signed_by(farm)]
		return "")


func _phone_calendar(phone: RefCounted) -> String:
	for round: int in 2:  # The phone is made anew with each farm scene.
		_pages._book("timed")
		GameClock.elapsed_days = 13.0
		var hud: FieldPhoneHUD = phone._hud()
		await _pages._world._frames(4)
		var card := hud.find_child("CalendarCard", true, false) as Control
		var list := hud.find_child("UmbraCalendar", true, false) as UmbraCalendar
		var texts := func() -> Array: return list.get_children().map(func(one: Label) -> String: return one.text)
		var why: String = ""
		if card == null or list == null or card.visible:
			why = "A calendar before the ring."
		else:
			var older: Dictionary = bytes_to_var(var_to_bytes(GameState.farm_to_dict()))
			_pages._book("centered", {"flag": 0.5, "flag_pass": 3, "flag_at": 12.0, "by": [GameState.local_player_id]})
			var first: Array = texts.call()
			if not card.visible or first.size() != 8 or not UmbraCalendar.lines(GameState, 13.0)[0] in first:
				why = "Unlocked, it shows %s." % [first]
			GameClock.elapsed_days = UmbraMeters._middle(31) + 1.0
			list._until = 0.0
			await _pages._world._frames(3)
			var next: Array = texts.call()
			if why == "" and (next.size() != 8 or next == first or not UmbraCalendar.lines(GameState, GameClock.elapsed_days)[0] in next):
				why = "A day later it shows %s." % [next]
			var loaded: String = GameState.farm_from_dict(older)
			if why == "" and (loaded != "" or card.visible or list.get_child_count() != 0):
				why = "Another farm has this one's calendar: %s %s" % [loaded, texts.call()]
		phone._free(hud)
		if why != "":
			return "Phone %d: %s" % [round + 1, why]
	return ""


func test_the_calendar_on_the_live_phone() -> String:
	var phone := PhoneTest.new()
	return await phone._own(func() -> String:
		return await _pages._play(false, "timed", Q.spot(Q.HESTER), _phone_calendar.bind(phone)))


func test_a_save_from_before_the_flag_loads() -> String:
	return _desk(func(farm: Node, _w: Node) -> String:
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		saved.umbra_state.erase("bar_passes")
		saved.umbra_state.erase("bars")
		saved.umbra_state.erase("flag_at")
		var why: String = farm.farm_dict_problem(saved)
		if why == "":
			why = farm.farm_from_dict(saved)
		if why != "" or farm.umbra_state.bars != [] or farm.umbra_state.bar_passes != []:
			return "An older save: %s" % why
		_strips(farm, [31, 33])
		return "" if _tell(farm, 0.5, 3).ok else "An older save gets no flag.")
