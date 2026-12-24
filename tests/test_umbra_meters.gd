extends RefCounted
## The light meters (slice 563): the two commands, the marks, the strips that are kept, and co-op.

const GameStateScript = preload("res://scripts/autoload/GameState.gd")
const SaveTest = preload("res://tests/test_save_state.gd")
const CoopTest = preload("res://tests/test_burrow_coop.gd")
const SoilTest = preload("res://tests/test_burrow_soil.gd")
const SECOND: float = 1.0 / GameClock.DEFAULT_SECONDS_PER_DAY
## Day 12 at noon. The next pass after it is window 31.
const NOON: float = 11.25

var _net := CoopTest.new()


func _middle(k: int) -> float:
	return UmbraSky.middle_h(k) / 24.0


func _farm() -> GameStateScript:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(560)
	farm.local_player_id = GameStateScript.HOST_PLAYER_ID
	return farm


## A farm alone, at noon on day 12, with `heard` counting what it tells.
func _alone(body: Callable) -> String:
	var held_guest: bool = FarmCommands.guest
	var held_day: float = GameClock.elapsed_days
	var held_paused: bool = GameClock.paused
	FarmCommands.guest = false
	GameClock.paused = true
	GameClock.elapsed_days = NOON
	var farm: GameStateScript = _farm()
	var walkers: Node = SoilTest.new()._walkers_for(farm)
	var heard: Array[int] = [0]
	farm.umbra_changed.connect(func() -> void: heard[0] += 1)
	var got: Variant = body.call(farm, walkers, heard)
	walkers.free()
	farm.free()
	FarmCommands.guest = held_guest
	GameClock.elapsed_days = held_day
	GameClock.paused = held_paused
	return got if got is String else "The test stopped early."


func _stage(farm: GameStateScript, stage: String) -> void:
	var state: Dictionary = UmbraCase.clean()
	state["stage"] = stage
	farm.umbra_state = state


func _stand(walkers: Node, who: String, at: Vector2) -> void:
	walkers.stand(who, Vector3(at.x, 0.0, at.y))


## "" when `act` is refused with that line, and nothing was written or told.
func _no(what: String, farm: GameStateScript, heard: Array[int], key: String, act: Callable, stone: String = "") -> String:
	var before: Dictionary = farm.umbra_state.duplicate(true)
	heard[0] = 0
	var answer: Dictionary = act.call()
	if answer["ok"] or answer["line"] != UmbraMeters.line(key).format({"name": stone}):
		return "%s: %s, not '%s'." % [what, answer, key]
	return "" if farm.umbra_state == before and heard[0] == 0 else "%s changed or told something." % what


## The farm saves, passes the check, and loads and saves again the same.
func _saves(farm: GameStateScript) -> String:
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	var problem: String = farm.farm_dict_problem(saved)
	if problem != "":
		return "The farm can't be saved: %s" % problem
	var other: GameStateScript = _farm()
	problem = other.farm_from_dict(saved.duplicate(true))
	var again: Dictionary = other.farm_to_dict()
	other.free()
	return problem if problem != "" else SaveTest.new()._differs(saved, again, "after load")


func test_a_viewer_is_marked_and_marked_again() -> String:
	return _alone(func(farm: GameStateScript, walkers: Node, heard: Array[int]) -> String:
		_stage(farm, "camped")
		_stand(walkers, farm.local_player_id, UmbraMeters.card_at())
		var seen: int = 0
		for mark: int in [UmbraMeters.SAFE, UmbraMeters.UNSAFE]:
			heard[0] = 0
			var answer: Dictionary = farm.umbra_view(0, mark == UmbraMeters.SAFE, seen)
			if not answer["ok"] or UmbraMeters.marks(farm.umbra_state)[0] != mark or heard[0] != 1:
				return "The mark %d: %s, %s, told %d." % [mark, answer, farm.umbra_state, heard[0]]
			var problem: String = _saves(farm)
			if problem != "":
				return problem
			seen = mark
		return "")


func test_a_mark_is_refused_free() -> String:
	return _alone(func(farm: GameStateScript, walkers: Node, heard: Array[int]) -> String:
		var who: String = farm.local_player_id
		_stage(farm, "camped")
		_stand(walkers, who, UmbraMeters.card_at())
		farm.umbra_view(0, false, 0)
		var rows: Array = [
			["Viewer -1", "bad_viewer", func() -> Dictionary: return farm.umbra_view(-1, true, 0)],
			["Viewer 11", "bad_viewer", func() -> Dictionary: return farm.umbra_view(11, true, 0)],
			["A mark not seen", "stale", func() -> Dictionary: return farm.umbra_view(0, true, 0)],
			["The mark it has", "same", func() -> Dictionary: return farm.umbra_view(0, false, UmbraMeters.UNSAFE)],
			["A stranger", "players_only", func() -> Dictionary: return farm.umbra_view(1, true, 0, "nobody")],
		]
		for row: Array in rows:
			var problem: String = _no(row[0], farm, heard, row[1], row[2])
			if problem != "":
				return problem
		var mark: Callable = func() -> Dictionary: return farm.umbra_view(1, true, 0)
		for hour: float in [7.0 + 59.0 / 60.0, 17.0 + 1.0 / 60.0]:
			GameClock.elapsed_days = 11.0 + (hour - GameClock.DAY_START_HOUR) / 24.0
			var problem: String = _no("At %s h" % hour, farm, heard, "no_sun", mark)
			if problem != "":
				return problem
		GameClock.elapsed_days = NOON
		_stand(walkers, who, UmbraMeters.card_at() + Vector2(3.1, 0.0))
		var far: String = _no("3.1 m away", farm, heard, "too_far", mark)
		walkers.out.erase(who)
		var away: String = _no("Not on foot", farm, heard, "on_foot", mark)
		if far != "" or away != "":
			return far + away
		_stand(walkers, who, UmbraMeters.card_at())
		for stage: String in ["", "viewed"]:
			farm.umbra_state["stage"] = stage
			var problem: String = _no("Stage '%s'" % stage, farm, heard, "wrong_stage", mark)
			if problem != "":
				return problem
		return "")


func test_the_marks_as_the_meter_reads_are_judged_right() -> String:
	return _alone(func(farm: GameStateScript, walkers: Node, _heard: Array[int]) -> String:
		_stage(farm, "camped")
		_stand(walkers, farm.local_player_id, UmbraMeters.card_at())
		var unsafe: Array[int] = []
		for i: int in UmbraCase.VIEWERS:
			var behind: float = UmbraCase.viewer_lux(i) - UmbraCase.num("viewers/cap_lux")
			var passes: bool = behind <= UmbraCase.num("viewers/safe_lux") + 1e-6
			if not passes:
				unsafe.append(i)
			if not farm.umbra_view(i, passes, 0)["ok"]:
				return "Viewer %d was not marked." % i
		var list: Array = UmbraMeters.passed_list(farm.umbra_state)
		if unsafe != [6] or list.size() != UmbraCase.VIEWERS or UmbraCase.judge_viewers(list) != "":
			return "Only index 6 is unsafe, and the list is right: %s, %s." % [unsafe, list]
		farm.umbra_state["viewers"] = int(farm.umbra_state["viewers"]) & ~(3 << 8)
		return "" if UmbraMeters.passed_list(farm.umbra_state).is_empty() else "With one untested there is no list.")


func test_a_meter_goes_out_comes_in_and_is_refused() -> String:
	return _alone(func(farm: GameStateScript, walkers: Node, heard: Array[int]) -> String:
		var who: String = farm.local_player_id
		_stage(farm, "viewed")
		_stand(walkers, who, UmbraMeters.rack_at())
		# [post, out, bits after, since after]
		for row: Array in [[0, true, 1, NOON], [0, false, 0, 0.0], [0, true, 1, NOON + 0.1], [1, true, 3, NOON + 0.2], [1, false, 1, NOON + 0.2]]:
			if row[1]:
				GameClock.elapsed_days = row[3]
			heard[0] = 0
			var answer: Dictionary = farm.umbra_set(row[0], row[1])
			if not answer["ok"] or farm.umbra_state["out"] != row[2] or farm.umbra_state["since"] != row[3] or heard[0] != 1:
				return "After %s: %s, %s, told %d." % [row, answer, farm.umbra_state, heard[0]]
			var saved: String = _saves(farm)
			if saved != "":
				return saved
		var rows: Array = [
			["Post -1", "bad_post", func() -> Dictionary: return farm.umbra_set(-1, true)],
			["Post 4", "bad_post", func() -> Dictionary: return farm.umbra_set(4, true)],
			["Meter C", "no_stand", func() -> Dictionary: return farm.umbra_set(2, true), "North Stone"],
			["Meter D", "no_stand", func() -> Dictionary: return farm.umbra_set(3, true), "South Stone"],
			["A out again", "already_out", func() -> Dictionary: return farm.umbra_set(0, true)],
			["B in again", "already_in", func() -> Dictionary: return farm.umbra_set(1, false)],
			["A stranger", "players_only", func() -> Dictionary: return farm.umbra_set(0, false, "nobody")],
		]
		for row: Array in rows:
			var problem: String = _no(row[0], farm, heard, row[1], row[2], row[3] if row.size() > 3 else "")
			if problem != "":
				return problem
		var take: Callable = func() -> Dictionary: return farm.umbra_set(0, false)
		for stage: String in ["", "camped"]:
			farm.umbra_state["stage"] = stage
			var problem: String = _no("Stage '%s'" % stage, farm, heard, "viewers_first", take)
			if problem != "":
				return problem
		farm.umbra_state["stage"] = "blinked"
		var moved: String = _no("B from 'blinked' on", farm, heard, "no_stand", func() -> Dictionary: return farm.umbra_set(1, true), "East Stone")
		farm.umbra_state["stage"] = "viewed"
		_stand(walkers, who, UmbraMeters.rack_at() + Vector2(3.1, 0.0))
		var far: String = _no("3.1 m away", farm, heard, "too_far", take)
		walkers.out.erase(who)
		return moved + far + _no("Not on foot", farm, heard, "on_foot", take))


func test_no_meter_is_touched_while_a_strip_is_written() -> String:
	return _alone(func(farm: GameStateScript, walkers: Node, heard: Array[int]) -> String:
		_stage(farm, "viewed")
		_stand(walkers, farm.local_player_id, UmbraMeters.rack_at())
		farm.umbra_set(0, true)
		for after: float in [-30.0, -10.0, 44.0]:
			GameClock.elapsed_days = _middle(31) + after * SECOND
			var problem: String = _no("Taking in at %s s" % after, farm, heard, "writing", func() -> Dictionary: return farm.umbra_set(0, false)) \
				+ _no("Putting out at %s s" % after, farm, heard, "writing", func() -> Dictionary: return farm.umbra_set(1, true))
			if problem != "":
				return problem
		GameClock.elapsed_days = _middle(31) + 46.0 * SECOND
		return "" if farm.umbra_set(0, false)["ok"] and farm.umbra_state["strips"] == [31] else "46 s after the middle it comes in: %s." % farm.umbra_state)


# --- The strips that are kept -----------------------------------------------------------

func _out(since: float) -> Dictionary:
	var state: Dictionary = UmbraCase.clean()
	state.merge({ "stage": "viewed", "out": 1, "since": since }, true)
	return state


func test_kept_writes_the_passes_the_meters_stood_out_for() -> String:
	# [out since, now, the strips]
	var far: Array = range(600).filter(func(k: int) -> bool: return UmbraSky.pass_of(k) > 0 and _middle(k) + 45.0 * SECOND <= 200.0).slice(-4)
	var rows: Array = [
		[_middle(31) - 30.0 * SECOND, _middle(31) + 45.0 * SECOND, [31]],
		[_middle(31) - 29.0 * SECOND, _middle(31) + 45.0 * SECOND, []],
		[_middle(31) - 30.0 * SECOND, _middle(31) + 44.0 * SECOND, []],
		[_middle(31) - 1.0, _middle(55) + 0.5, [35, 44, 46, 55]],
		[0.0, 200.0, far],
	]
	for row: Array in rows:
		var state: Dictionary = _out(row[0])
		var before: Dictionary = state.duplicate(true)
		var kept: Dictionary = UmbraMeters.kept(state, row[1])
		if kept["strips"] != row[2] or kept["strip_posts"].size() != row[2].size():
			return "Out since %s, at %s: %s, not %s." % [row[0], row[1], kept["strips"], row[2]]
		for posts: int in kept["strip_posts"]:
			if posts != state["out"]:
				return "Strip has posts %d with %d out." % [posts, state["out"]]
		if state != before or UmbraMeters.kept(kept, row[1]) != kept:
			return "The given state was altered, or asking twice differs: %s, %s." % [state, kept]
		if UmbraCase.problem(kept, row[1]) != "":
			return "A kept state must load: %s" % UmbraCase.problem(kept, row[1])
	var none: Dictionary = _out(0.0)
	none["out"] = 0
	return "" if UmbraMeters.kept(none, 200.0) == none else "With no meter out nothing is written."


func test_strange_clocks_leave_a_book_that_loads() -> String:
	return _alone(func(farm: GameStateScript, walkers: Node, _heard: Array[int]) -> String:
		_stand(walkers, farm.local_player_id, UmbraMeters.rack_at())
		for now: float in [-0.75, 0.0, 1.0e7, 1.0e15, 1.0e300]:
			var kept: Dictionary = UmbraMeters.kept(_out(0.0), now)
			if kept["strips"].size() != (4 if now > 1.0 else 0) or UmbraMeters.writing(_out(0.0), now):
				return "At %s: %s." % [now, kept]
			GameClock.elapsed_days = now
			farm.umbra_state = _out(0.0)
			var answer: Dictionary = farm.umbra_set(1, true)
			var why: String = UmbraCase.problem(farm.umbra_state, maxf(now, 0.0))
			if not answer["ok"] or why != "":
				return "Put out at %s: %s, '%s'." % [now, answer, why]
		return "")


func test_no_strip_is_lost_when_a_meter_moves() -> String:
	return _alone(func(farm: GameStateScript, walkers: Node, _heard: Array[int]) -> String:
		_stage(farm, "viewed")
		_stand(walkers, farm.local_player_id, UmbraMeters.rack_at())
		farm.umbra_set(0, true)
		GameClock.elapsed_days = _middle(31) + 0.2
		farm.umbra_set(0, false)
		if farm.umbra_state["strips"] != [31] or farm.umbra_state["strip_posts"] != [1] or farm.umbra_state["out"] != 0:
			return "A's strip stays when A comes in: %s." % farm.umbra_state
		var problem: String = _saves(farm)
		if problem != "":
			return problem
		_stage(farm, "viewed")
		GameClock.elapsed_days = NOON
		farm.umbra_set(0, true)
		GameClock.elapsed_days = _middle(31) + 0.2
		farm.umbra_set(1, true)
		if farm.umbra_state["strips"] != [31] or farm.umbra_state["strip_posts"] != [1]:
			return "A's first strip has only A's bit: %s." % farm.umbra_state
		var later: Dictionary = UmbraMeters.kept(farm.umbra_state, _middle(33) + 0.1)
		return _saves(farm) if later["strips"] == [31, 33] and later["strip_posts"] == [1, 3] else "Then both write: %s." % later)


# --- Co-op -------------------------------------------------------------------------------

func _play(body: Callable) -> String:
	return _net._play(func(farm: GameStateScript, one: Node) -> String:
		GameClock.elapsed_days = NOON
		_stage(farm, "camped")
		var two: Node = _net._join()
		if two == null:
			return "A second guest failed to join."
		CoopSession.players.assign(_net._host_end.players)
		return body.call(farm, one, two))


func _sent(farm: GameStateScript, ends: Array) -> bool:
	_net._now += 1000000
	_net._host_sync.tick(_net._now)
	return _net._both(func() -> bool: return ends.all(func(end: Node) -> bool: return end.commands.state.umbra_state == farm.umbra_state))


func test_marks_reach_everybody_and_nobody_is_overwritten() -> String:
	return _play(func(farm: GameStateScript, one: Node, two: Node) -> String:
		_net._walk(_net._id(one), UmbraMeters.card_at())
		_net._walk(_net._id(two), UmbraMeters.card_at())
		_net._walk(farm.local_player_id, UmbraMeters.card_at())
		if not _net._ask(_net._host_end, &"umbra_view", [0, true, 0])["ok"] or not _net._ask(two, &"umbra_view", [1, false, 0])["ok"] or not _sent(farm, [one, two]):
			return "Both marks should reach both: %s." % farm.umbra_state
		FarmCommands.guest = true
		var first: Array = _net._send(one, &"umbra_view", [2, true, 0])
		var second: Array = _net._send(two, &"umbra_view", [2, false, 0])
		FarmCommands.guest = false
		if not _net._both(func() -> bool: return not first.is_empty() and not second.is_empty()):
			return "An answer is missing: %s, %s." % [first, second]
		var won: bool = first[0]["ok"]
		var told: Dictionary = second[0] if won else first[0]
		var mark: int = UmbraMeters.marks(farm.umbra_state)[2]
		if first[0]["ok"] == second[0]["ok"] or told["line"] != UmbraMeters.line("stale") \
				or mark != (UmbraMeters.SAFE if won else UmbraMeters.UNSAFE) or not _sent(farm, [one, two]):
			return "One mark stands and the other player is told: %s, %s, %d." % [first, second, mark]
		var copy: GameStateScript = one.commands.state
		var before: Dictionary = copy.umbra_state.duplicate(true)
		FarmCommands.guest = true
		var straight: Array = [copy.umbra_view(3, true, 0), copy.umbra_set(0, true)]
		FarmCommands.guest = false
		return "" if straight.all(func(answer: Dictionary) -> bool: return answer["line"] == UmbraMeters.line("not_host")) \
			and copy.umbra_state == before else "A guest calling straight is refused: %s." % [straight])


func test_two_at_one_meter() -> String:
	return _play(func(farm: GameStateScript, one: Node, two: Node) -> String:
		farm.umbra_state["stage"] = "viewed"
		for end: Node in [one, two]:
			_net._walk(_net._id(end), UmbraMeters.rack_at())
		for out: bool in [true, false]:
			if not out:
				GameClock.elapsed_days = _middle(31) + 0.1
			FarmCommands.guest = true
			var first: Array = _net._send(one, &"umbra_set", [0, out])
			var second: Array = _net._send(two, &"umbra_set", [0, out])
			FarmCommands.guest = false
			if not _net._both(func() -> bool: return not first.is_empty() and not second.is_empty()):
				return "An answer is missing: %s, %s." % [first, second]
			var told: Dictionary = second[0] if first[0]["ok"] else first[0]
			if first[0]["ok"] == second[0]["ok"] or told["line"] != UmbraMeters.line("already_out" if out else "already_in"):
				return "One moves it and the other is told: %s, %s." % [first, second]
			if not _sent(farm, [one, two]) or farm.umbra_state["out"] != (1 if out else 0):
				return "Both should see it: %s." % farm.umbra_state
		return "" if farm.umbra_state["strips"] == [31] and farm.umbra_state["strip_posts"] == [1] else "Its strip is lost: %s." % farm.umbra_state)


func test_both_see_the_same_strip_after_a_sleep() -> String:
	return _play(func(farm: GameStateScript, one: Node, two: Node) -> String:
		farm.umbra_state["stage"] = "viewed"
		_net._walk(_net._id(one), UmbraMeters.rack_at())
		if not _net._ask(one, &"umbra_set", [0, true])["ok"] or not _sent(farm, [one, two]):
			return "The meter should be out for all: %s." % farm.umbra_state
		GameClock.elapsed_days = _middle(31) - 0.1
		GameClock.skip_to_next_morning()
		if not _sent(farm, [one, two]):
			return "The guests lost the book overnight."
		var mine: Dictionary = UmbraMeters.kept(farm.umbra_state, GameClock.elapsed_days)
		if mine["strips"] != [31]:
			return "The pass was not written: %s." % mine
		var written: Dictionary = UmbraSky.strip(farm.world_seed, 31, UmbraSky.CAMP)
		for end: Node in [one, two]:
			var copy: GameStateScript = end.commands.state
			if UmbraMeters.kept(copy.umbra_state, GameClock.elapsed_days) != mine \
					or UmbraSky.strip(copy.world_seed, 31, UmbraSky.CAMP) != written:
				return "A guest sees another strip: %s." % copy.umbra_state
		return "" if written["lux"].size() > 0 else "The strip is empty.")
