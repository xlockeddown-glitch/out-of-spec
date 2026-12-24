extends RefCounted

const Stones := preload("res://tests/test_umbra_stones_coop.gd")
const Story := preload("res://tests/test_umbra_quests.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const Q := preload("res://scripts/quest/umbra_quests.gd")
var _stones := Stones.new()
var _net := _stones.net
var _story := Story.new()


func _start(farm: Node) -> void:
	Offers._before_stand_in_a_line(farm)
	_story._offer(farm, Q.LINE)
	farm.umbra_changed.emit()


func _join() -> Node:
	var end: Node = _net._join()
	CoopSession.players.assign(_net._host_end.players)
	return end


func _ride(farm: Node, end: Node, post: int) -> bool:
	var who: String = end.commands.state.local_player_id
	_net._walk(who, UmbraStone.stand_spot())
	if not _net._ask(end, &"umbra_ride", [post]).ok:
		return false
	var id: String = UmbraStone.id_of(post)
	var w: Node = farm._walkers()
	w.area_walked(who, _stones._pose(id, UmbraStone.LAND), Time.get_ticks_msec())
	w.area_walked(who, _stones._pose(id, UmbraStone.CARD), Time.get_ticks_msec() + 5000)
	return w.is_in_area(who, id)


func _shared(farm: Node, ends: Array) -> bool:
	_net._now += 1000000
	_net._host_sync.tick(_net._now)
	return _net._both(func() -> bool:
		return ends.all(func(end: Node) -> bool: return end.commands.state.umbra_state == farm.umbra_state))


func _race(one: Node, two: Node, action: StringName, args: Array) -> Array:
	for link: Dictionary in _net._host_end._links.values():
		link.tokens = float(CoopSession.BURST)
	return _net._race(one, two, action, args)


func _phones(farm: Node, guest: Node, count: int, skew: int, thumb: float) -> String:
	_start(farm)
	var ends: Array[Node] = [_net._host_end, guest]
	var k: int = 31
	var middle: float = UmbraMeters._middle(k)
	GameClock.elapsed_days = middle - 0.04
	_net._walk(farm.local_player_id, UmbraMeters.rack_at())
	var events: Array[Dictionary] = []
	for post: int in count:
		if post >= ends.size():
			ends.append(_join())
		if post > 0 and (ends[post] == null or not _ride(farm, ends[post], post)):
			return "No ride to post %d." % post
		for up: bool in [false, true]:
			var t: float = UmbraSky.nearest_s(post) + (1 if up else -1) * UmbraSky.ten_seconds(post, 1) / 2.0
			t += thumb if post == 0 else -thumb
			var at: float = middle + t / 720.0
			events.append({"post": post, "up": up, "seconds": t, "at": at, "host": at - (skew / 1440.0 if post == 1 else 0.0)})
	events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.host < b.host)
	for event: Dictionary in events:
		var end: Node = ends[event.post]
		GameClock.elapsed_days = event.at
		var light: float = UmbraPass.share(GameClock.elapsed_days, event.post)
		if thumb == 0.0 and absf(light - 0.9) > 0.00001:
			return "Missed the mark on the local clock."
		var stamp: float = GameClock.elapsed_days
		_net._days[end] = stamp
		GameClock.elapsed_days = event.host
		var answer: Dictionary = _net._ask(end, &"umbra_now", [event.up, stamp])
		if not answer.ok or not _shared(farm, ends):
			return "Press lost: %s %s." % [event, answer]
		var saved: float = farm.umbra_state.now[2 * event.post + int(event.up)]
		if absf(saved - event.seconds) > 0.00001:
			return "Post %d at skew %d saved %s instead of local %s." % [event.post, skew, saved, event.seconds]
	var marks: Array = farm.umbra_state.now
	var gap: float = (marks[2] + marks[3] - marks[0] - marks[1]) / 2.0
	var crossing: Dictionary = Q.reading(farm.umbra_state, farm.world_seed, GameClock.elapsed_days)
	if crossing.is_empty() or absf(crossing.gap - gap) > 0.00001 or crossing.east.offset != 0.0:
		return "The desk changed the phone gap of %s s: %s." % [gap, crossing]
	var speed: float = snappedf(24.0 / crossing.gap, 0.01)
	if absf(gap - (12.435 - 2.0 * thumb)) > 0.001 or (thumb == 0.0 and absf(speed - 1.93) > 0.001):
		return "The phones gave %s s, %s km/s." % [gap, speed]
	var tell: Node = guest if skew != 0 else ends[0]
	var who: String = tell.commands.state.local_player_id
	if tell == guest:
		farm._walkers().leave_area(who)
	_net._walk(who, Q.spot(Q.HESTER))
	var xp: int = farm.lab_xp
	var points: int = QuestEngine.points_of(farm, who)
	if not _net._ask(tell, &"umbra_answer", [Q.SPEED, speed, 0]).ok or not _shared(farm, ends):
		return "The measured speed failed."
	var width: Array = [Q.SHADE, snappedf(speed * (marks[1] - marks[0]), 0.01), 0]
	var done: Dictionary = _net._ask(tell, &"umbra_answer", width)
	if not done.ok or done.said != Q.line("finish") or _net._ask(tell, &"umbra_answer", width).said != Q.words("told"):
		return "The finish or duplicate: %s." % done
	if not _shared(farm, ends) or guest.commands.state.umbra_stage != "timed" or farm.umbra_state.by != [who] or farm.umbra_state.now != marks:
		return "The guest lost the finish."
	if guest.commands.state.lab_xp != xp + 80 or QuestEngine.points_of(farm, who) != points + 1 or _story._senders(farm, "personal best") != ["Hester"]:
		return "Reward was not paid once."
	_net._walk(who, Q.spot(Q.DESMOND))
	return "" if _net._ask(tell, &"umbra_do", [Q.DESMOND]).said == Q.line("repeat") else "Desmond forgot."


func test_local_seconds_two_and_four_phones() -> String:
	for row: Array in [[2, -10, 0.0], [2, 0, 0.0], [2, 10, 0.0], [4, 10, 0.0], [4, 0, 0.3], [2, -10, -0.3]]:
		var why: String = _net._play(_phones.bind(row[0], row[1], row[2]))
		if why != "":
			return "%s: %s" % [row, why]
	return ""


func test_leave_after_moving_preserves_other_half() -> String:
	return _net._play(func(farm: Node, first: Node) -> String:
		_start(farm)
		GameClock.elapsed_days = UmbraMeters._middle(31)
		farm.umbra_state = UmbraCase.with_strip(farm.umbra_state, 7, 3)
		if not _ride(farm, first, 1) or not _net._ask(first, &"umbra_now", [false, GameClock.elapsed_days]).ok:
			return "No first half."
		var second: Node = _join()
		if second == null or second.commands.state.umbra_state != farm.umbra_state or not _ride(farm, second, 2):
			return "Late join lost the pending mark."
		var who: String = first.commands.state.local_player_id
		farm._walkers().leave_area(who)
		_net._walk(who, UmbraMeters.rack_at())
		var both: Array = _race(first, second, &"umbra_now", [false, GameClock.elapsed_days])
		if both.size() != 2 or not both[0].ok or not both[1].ok:
			return "Different posts collided."
		_net._walk(farm.local_player_id, UmbraMeters.rack_at())
		GameClock.elapsed_days += 0.01
		if farm.umbra_now(true, GameClock.elapsed_days).ok or not _net._ask(first, &"umbra_now", [true, GameClock.elapsed_days]).ok:
			return "Wrong owner."
		var heard: Array[int] = [0]
		farm.umbra_changed.connect(func() -> void: heard[0] += 1)
		first.leave()
		if not _net._both(func() -> bool: return _net._host_end.players.size() == 2):
			return "No departure."
		_net._stopped.clear()
		CoopSession.players.assign(_net._host_end.players)
		var state: Dictionary = farm.umbra_state
		if heard[0] != 1 or state.now[2] != UmbraCase.EMPTY or state.now_owner[1] != "" or state.now[1] <= state.now[0] or state.strips != [7]:
			return "Wrong marks cleared on departure."
		if not _net._ask(second, &"umbra_now", [true, GameClock.elapsed_days]).ok or not _shared(farm, [second]):
			return "The surviving owner could not finish North."
		GameClock.elapsed_days = UmbraMeters._middle(33)
		if farm.umbra_now(true, GameClock.elapsed_days).ok or farm.umbra_state.now_pass != 31:
			return "An invalid up cleared a pass."
		if not farm.umbra_now(false, GameClock.elapsed_days).ok or farm.umbra_state.now.count(UmbraCase.EMPTY) != 7:
			return "A valid down kept the last pass."
		return "")


func test_last_guest_leaves_a_half_at_east() -> String:
	return _net._play(func(farm: Node, guest: Node) -> String:
		_start(farm)
		GameClock.elapsed_days = UmbraMeters._middle(31)
		if not _ride(farm, guest, 1) or not _net._ask(guest, &"umbra_now", [false, GameClock.elapsed_days]).ok:
			return "Could not start East."
		_net._walk(farm.local_player_id, UmbraMeters.rack_at())
		if not farm.umbra_now(false, GameClock.elapsed_days).ok:
			return "Could not start camp."
		guest.leave()
		if not _net._both(func() -> bool: return _net._host_end.players.size() == 1):
			return "The last guest never left."
		_net._stopped.clear()
		CoopSession.players.assign(_net._host_end.players)
		GameClock.elapsed_days += 0.01
		if farm.umbra_state.now[2] != UmbraCase.EMPTY or farm.umbra_state.now_owner[1] != "":
			return "The last guest left East occupied."
		return "" if farm.umbra_now(true, GameClock.elapsed_days).ok else "The host lost the camp mark.")


func test_same_edge_and_desk_races() -> String:
	return _net._play(func(farm: Node, first: Node) -> String:
		var second: Node = _join()
		if second == null:
			return "Missing second guest."
		_start(farm)
		GameClock.elapsed_days = UmbraMeters._middle(31)
		for end: Node in [first, second]:
			_net._walk(end.commands.state.local_player_id, UmbraMeters.rack_at())
		var got: Array = _race(first, second, &"umbra_now", [false, GameClock.elapsed_days])
		if got.size() != 2 or got[0].ok == got[1].ok:
			return "Two downs at camp: %s." % [got]
		for end: Node in [first, second]:
			_net._walk(end.commands.state.local_player_id, Q.spot(Q.HESTER))
		farm.umbra_state = UmbraCase.with_strip(farm.umbra_state, 22, 3)
		farm.umbra_state.matched = true
		var xp: int = farm.lab_xp
		for args: Array in [[Q.SPEED, 1.93, 0], [Q.SHADE, 39.0, 0]]:
			got = _race(first, second, &"umbra_answer", args)
			if got.size() != 2 or got[0].ok == got[1].ok or got[int(got[0].ok)].said != Q.words("told"):
				return "Two answers: %s." % [got]
		return "" if farm.lab_xp == xp + 80 and _shared(farm, [first, second]) else "Duplicate pay.")


func test_free_guards_and_exact_edges() -> String:
	return _story._meters._alone(func(farm: Node, w: Node, heard: Array[int]) -> String:
		var who: String = farm.local_player_id
		var mid: float = UmbraMeters._middle(31)
		GameClock.elapsed_days = mid
		_story._meters._stand(w, who, UmbraMeters.rack_at())
		if farm.umbra_now(false, mid).ok or farm.umbra_match().ok:
			return "Tools before Blink."
		_start(farm)
		var clean: Dictionary = farm.umbra_state.duplicate(true)
		heard[0] = 0
		for args: Array in [[], [1, mid], [false, 1], [true, mid, who], [0, false, mid, 31]]:
			if FarmCommands.problem(&"umbra_now", args) == "":
				return "Accepted malformed arguments."
		for t: float in [INF, -INF, NAN, -1.0, 1.0e300, mid - 15.001 / 1440.0, mid + 15.001 / 1440.0]:
			if farm.umbra_now(false, t).ok or not is_equal_approx(GameClock.elapsed_days, mid):
				return "Bad timestamp counted."
		if farm.umbra_now(false, mid, "absent").ok or farm.umbra_match(farm.MANAGER_ID).ok:
			return "Non-player."
		for t: float in [mid - 60.001 / 720.0, mid + 60.001 / 720.0, UmbraMeters._middle(30), UmbraMeters._middle(10000007)]:
			GameClock.elapsed_days = t
			if farm.umbra_now(false, t).ok:
				return "Bad pass counted."
		GameClock.elapsed_days = mid - 61.0 / 720.0
		if farm.umbra_now(false, mid - 60.0 / 720.0).ok:
			return "The pass hadn't begun on the host."
		GameClock.elapsed_days = mid
		for place: String in [ZonePresence.DOME, Shuttle.DEIMOS]:
			farm.player_places[who] = [place, 0]
			if farm.umbra_now(false, mid).ok or farm.umbra_match().ok:
				return "Used a stale farm pose from " + place
		farm.player_places.erase(who)
		_story._meters._stand(w, who, UmbraMeters.rack_at() + Vector2(3.01, 0.0))
		if farm.umbra_now(false, mid).ok or farm.umbra_match().ok:
			return "Reached beyond the rack."
		_story._meters._stand(w, who, UmbraMeters.rack_at())
		w.riding[who] = "rover_1"
		if farm.umbra_now(false, mid).ok or farm.umbra_match().ok:
			return "A passenger wrote."
		w.riding.erase(who)
		var id: String = UmbraStone.id_of(1)
		for room: String in [id, "elsewhere"]:
			w.in_area[who] = {"area": room, "pose": _stones._pose(id, UmbraStone.SHELF).slice(0, 5)}
			if farm.umbra_now(false, mid).ok or farm.umbra_match().ok:
				return "Fell through to an old rack pose."
		w.in_area.erase(who)
		if heard[0] != 0 or farm.umbra_state != clean:
			return "A free refusal was published."
		for sign_value: float in [-1.0, 1.0]:
			for delta: float in [7.5, 60.0]:
				var at: float = mid + sign_value * delta / 720.0
				GameClock.elapsed_days = mid if delta < 10.0 else at
				farm.umbra_state = clean.duplicate(true)
				if not farm.umbra_now(false, at).ok or farm.umbra_now(true, at).ok or farm.umbra_now(false, at).ok:
					return "Exact edge or duplicate at %s." % at
		_story._meters._stand(w, who, Q.spot(Q.HESTER))
		GameClock.elapsed_days = GameClock.elapsed_at_hour(16, 5.5)
		var was_waiting: bool = GameClock.morning_waits
		GameClock.morning_waits = true
		farm.umbra_state = UmbraCase.with_strip(clean, 7, 3)
		var missing: Dictionary = farm.umbra_answer(Q.SPEED, 1.93, 0)
		farm.umbra_state.matched = true
		var before: Dictionary = farm.umbra_state.duplicate(true)
		var late: Dictionary = farm.umbra_answer(Q.SPEED, 1.93, 0)
		GameClock.morning_waits = was_waiting
		if missing.said != Q.line("need") or late.said != GameState.NO_TIME_TONIGHT or farm.umbra_state != before:
			return "Evening checks: %s %s." % [missing, late]
		return "")
