extends RefCounted
## "How Fast Is the River?" (slice 1212): the speeds, rowing with a friend or with Rick, the stopwatch,
## the boat that holds still, the best time, saves, and the boat and its keys on the farm.

const PhonePages := preload("res://tests/test_phone_readable.gd")
const Q := preload("res://scripts/quest/river_speed_quest.gd")
const ID: String = "how_fast_is_the_river"
const HOST: String = GameState.HOST_PLAYER_ID
const First := preload("res://tests/test_barrel_case.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const Bottles := preload("res://scripts/world/river_bottles.gd")
const World := preload("res://tests/test_claim_world.gd")
const FarmSpots := preload("res://scripts/world/farm_spots.gd")
const STEP: float = 1.0 / 30.0
const RICK := DownstreamCase.RILL_AT + Vector2(-1.0, 0.0)
var net := preload("res://tests/test_claim_coop.gd").new()


static func _put(row: Dictionary, stage: String, value: float = 0.0, found: int = 0) -> void:
	row.merge({"stage": stage, "value": value, "found": found, "wait_until": 0.0}, true)


static func _later(seconds: float) -> void:
	GameClock.elapsed_days += seconds / GameClock.seconds_per_day


static func _timed(seconds: float) -> float:
	return -Q.TIMED - roundf(seconds * 10.0)


static func _stand(farm: Node, who: String, at: Vector2) -> void:
	farm._walkers().stand(who, ClaimPatch.ground(at))


# --- The sums --------------------------------------------------------------------

func test_the_speeds_are_those_of_the_lesson() -> String:
	if not is_equal_approx(Q.down_ms(), 3.0) or not is_equal_approx(Q.up_ms(), 2.0):
		return "Down %s and up %s." % [Q.down_ms(), Q.up_ms()]
	if not is_equal_approx(Q.post_s("down"), 10.0) or not is_equal_approx(Q.post_s("up"), 15.0):
		return "The times are %s and %s." % [Q.post_s("down"), Q.post_s("up")]
	# The shortcut that Rick tries gives another number: 60 m in 25 s.
	if not is_equal_approx(2.0 * Q.course_m() / (Q.post_s("down") + Q.post_s("up")), 2.4) or Q.tune().boat_ms != 2.5:
		return "The shortcut gives the same speed."
	# Only the two right speeds fit both times. Each time alone fits a whole row of pairs.
	var both: Array[Vector2i] = []
	var one: int = 0
	for boat: int in int(Q.tune().most_boat) + 1:
		for river: int in int(Q.tune().most_river) + 1:
			var speeds := Vector2(boat, river) / 10.0
			if Q.fits("down", speeds) and Q.fits("up", speeds):
				both.append(Vector2i(boat, river))
			elif Q.fits("down", speeds):
				one += 1
	return "" if both == [Vector2i(25, 5)] and one > 5 and Q.would_take_s("up", Vector2(1, 1)) == INF else "Both fit for %s, and the first for %d more." % [both, one]


## What the boat shows is what the watch measures: the picture passes the posts when it should.
func test_the_boat_passes_the_posts_on_time() -> String:
	for stage: String in ["down", "up"]:
		var first: float = Q.first_post_s(stage)
		var posts: Array = [Q.tune().post_1_m, Q.tune().post_2_m]
		if stage == "up":
			posts.reverse()
		if absf(Q.at_m(stage, first) - posts[0]) > 0.001 or absf(Q.at_m(stage, first + Q.post_s(stage)) - posts[1]) > 0.001:
			return "%s passes at %.2f and %.2f m." % [stage, Q.at_m(stage, first), Q.at_m(stage, first + Q.post_s(stage))]
		if Q.at_m(stage, 1.0) != Q.at_m(stage, 0.0) or absf(Q.at_m(stage, Q.run_s(stage) + 2.0) - Q.at_m(stage, Q.run_s(stage))) > 0.001:
			return "%s doesn't rest before and after." % stage
	return "" if Q.at_m("down", 99.0) == Q.at_m("up", 0.0) else "The way up starts somewhere else."


func test_the_boat_stays_on_the_water() -> String:
	for m: int in range(int(Q.tune().moor_m), int(Q.tune().end_m) + 1):
		var at: Vector3 = Q.river(m)
		if at.z < 1.6:
			return "The river is %.1f m wide at %d m." % [at.z * 2.0, m]
		if WestRiver.on_bridge(Vector2(at.x, at.y)) or Q.flow(m).length() < 0.99:
			return "Something lies across the river at %d m." % m
	for spot: Vector2 in [Q.LANDING, Q.STAND, Q.BOARD]:
		if WestRiver.depth_m(spot) > 0.0:
			return "%s is in the water." % spot
		for other: Vector2 in [Bottles.BANK, DownstreamCase.RILL_AT]:
			if spot.distance_to(other) < 4.0:
				return "%s is too close to %s." % [spot, other]
	return ""


# --- The quest -------------------------------------------------------------------

func _with_quest(body: Callable) -> String:
	return First.new()._with_farm(func(farm: Node, _w: Node) -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 9.0)
		Offers._before_river_speed(farm)
		farm.side_quests()
		return body.call(farm))


## One player, and Rick takes the other part. Once at the oars and once with the stopwatch.
func test_alone_from_the_offer_to_the_end() -> String:
	for rows: bool in [true, false]:
		var why: String = First.new()._with_farm(func(farm: Node, _w: Node) -> String:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 9.0)
			Offers._done(farm, "in_equals_out")
			farm.lab_xp = farm.xp_for_level(21)
			farm.side_quests()
			if farm.quest_state.has(ID):
				return "Offered before lab 22."
			farm.lab_xp = farm.xp_for_level(22)
			farm.side_quests()
			if not Q.offered(farm) or Q.has_boat(farm):
				return "Not offered at lab 22, or the boat is there before Rick spoke of it."
			var xp: int = farm.lab_xp
			for deed: Array in _way(rows):
				if deed[0] == "later":
					_later(deed[1])
					continue
				var at: Vector2 = RICK if deed[0] == "step" or deed[1] >= 0.0 else Q.LANDING if rows or deed[1] in [Q.START, Q.HELD] else Q.STAND
				_stand(farm, HOST, Vector2(0, 0))
				if farm.call("side_" + deed[0], ID, deed[1]).ok:
					return "%s worked from far away." % [deed]
				_stand(farm, HOST, at)
				var reply: Dictionary = farm.call("side_" + deed[0], ID, deed[1])
				if not reply.ok or reply.line == "" or farm.side_state[ID].stage != deed[2]:
					return "%s got %s at %s." % [deed, reply, farm.side_state[ID].stage]
				var why: String = _reload(farm)
				if why != "":
					return "%s: %s" % [deed, why]
			return "" if QuestEngine.is_done(farm, ID) and farm.lab_xp == xp + 80 else "Wrong pay: %d." % (farm.lab_xp - xp))
		if why != "":
			return "%s: %s" % ["At the oars" if rows else "With the watch", why]
	return ""


static func _way(rows: bool) -> Array:
	var out: Array = [["step", "talk", "down"]]
	for run: Array in [["down", "up"], ["up", "sums"]]:
		out.append_array([["answer", Q.START if rows else Q.RICK_ROWS, run[0]], ["later", Q.run_s(run[0])], ["answer", Q.THERE if rows else _timed(Q.post_s(run[0]) + 0.3), run[1]]])
	return out + [["answer", 2505.0, "why"], ["answer", 0.0, "hold"], ["answer", Q.START, "hold"], ["later", 12.0], ["answer", Q.HELD, "told"], ["step", "serve", "done"]]


func _reload(farm: Node) -> String:
	var copy: Node = Offers.new()._farm()
	var why: String = copy.farm_from_dict(Offers.new()._saved(farm))
	if copy.side_state[ID] != farm.side_state[ID] or Q.card(copy.side_state[ID]) != Q.card(farm.side_state[ID]):
		why += " Lost progress."
	copy.free()
	return why


func test_a_save_from_before_gets_the_quest() -> String:
	return _with_quest(func(farm: Node) -> String:
		var saved: Dictionary = Offers.new()._saved(farm)
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		saved.quests_known.erase(ID)
		var copy: Node = Offers.new()._farm()
		var why: String = copy.farm_from_dict(saved)
		copy.side_quests()
		if why == "" and (copy.side_state[ID] != SideCase.EMPTY or not Q.offered(copy)):
			why = "An older farm has no boat."
		copy.free()
		return why)


func test_what_does_not_belong_is_refused() -> String:
	return _with_quest(func(farm: Node) -> String:
		# The stage, how long the boat has been out or -1, the run's number, and the deed.
		for case: Array in [["down", -1, 2, Q.THERE], ["down", -1, 2, Q.LEFT], ["down", -1, 2, _timed(10.0)], ["down", 5, 2, Q.START], ["down", 5, 2, Q.RICK_ROWS],
				["down", 5, 2, Q.THERE], ["down", 5, 2, _timed(10.0)], ["down", 16, 2, Q.HELD], ["down", 16, 2, -3260.0], ["down", 16, 2, _timed(0.0)], ["down", 16, 2, -1100.5],
				["down", 30, 2, Q.THERE], ["hold", 20, 2, Q.THERE], ["hold", 5, 2, Q.HELD], ["hold", 20, 2, _timed(10.0)], ["up", 2, 2, _timed(1.0)],
				["done", 40, 0, -3140.0], ["done", 20, 0, -3260.0], ["done", 40, 0, Q.THERE], ["done", -1, 0, Q.RICK_ROWS], ["done", -1, 0, -3260.0], ["sums", -1, 0, Q.START]]:
			_stand(farm, HOST, Q.LANDING)
			_put(farm.side_state[ID], case[0], case[2])
			farm.side_state[ID].by = HOST
			if case[1] >= 0:
				farm.side_state[ID].wait_until = GameClock.elapsed_days - case[1] / GameClock.seconds_per_day
			var before: Dictionary = farm.side_state[ID].duplicate()
			if farm.side_answer(ID, case[3]).ok or farm.side_state[ID] != before:
				return "%s was taken." % [case]
		_stand(farm, HOST, RICK)
		for case: Array in [["sums", 2505.5], ["sums", 5105.0], ["sums", 2531.0], ["why", 3.0], ["why", 0.5], ["down", 2505.0], ["hold", 0.0]]:
			_put(farm.side_state[ID], case[0])
			var before: Dictionary = farm.side_state[ID].duplicate()
			if farm.side_answer(ID, case[1]).ok or farm.side_state[ID] != before:
				return "%s was taken." % [case]
		return "")


func test_wrong_answers_cost_an_hour_once_and_say_why() -> String:
	return _with_quest(func(farm: Node) -> String:
		_stand(farm, HOST, RICK)
		for case: Array in [["sums", 3000.0, 1], ["sums", 2000.0, 0], ["sums", 1515.0, 1], ["why", 1.0, 0], ["why", 2.0, 1]]:
			_put(farm.side_state[ID], case[0])
			var before: float = GameClock.elapsed_days
			var said: String = Q.line("%s_wrong_%d" % [case[0], case[2] + 1])
			for press: int in 2:
				var reply: Dictionary = farm.side_answer(ID, case[1])
				if reply.ok or said not in reply.line:
					return "%s said %s." % [case, reply]
			if absf((GameClock.elapsed_days - before) * 24.0 - 1.0) > 1e-6:
				return "%s cost %.2f hours." % [case, (GameClock.elapsed_days - before) * 24.0]
			if said not in Q.card(farm.side_state[ID]).lines:
				return "The page forgot the reason after %s." % [case]
		return "")


## A watch that was pressed late or early ends the run, costs nothing, and says which it was.
func test_a_wrong_stopwatch_needs_another_run() -> String:
	return _with_quest(func(farm: Node) -> String:
		_stand(farm, HOST, Q.STAND)
		for case: Array in [[10.7, "up"], [9.3, "up"], [10.9, "timed_long"], [8.8, "timed_short"]]:
			_put(farm.side_state[ID], "down")
			farm.side_answer(ID, Q.RICK_ROWS)
			_later(16.0)
			var before: float = GameClock.elapsed_days
			var reply: Dictionary = farm.side_answer(ID, _timed(case[0]))
			var row: Dictionary = farm.side_state[ID]
			if case[1] == "up":
				if row.stage != "up":
					return "%.1f s is refused: %s" % [case[0], reply]
			elif not reply.ok or row.stage != "down" or Q.under_way_s(row) != INF or reply.line != Q.line(case[1], {"s": Q.seconds_text(case[0])}):
				return "%.1f s: %s" % [case[0], reply]
			if GameClock.elapsed_days != before:
				return "A stopwatch costs time."
		return "")


func test_the_board_keeps_the_best_time() -> String:
	return _with_quest(func(farm: Node) -> String:
		_put(farm.side_state[ID], "done")
		Offers._done(farm, ID)
		_stand(farm, HOST, Q.LANDING)
		if Q.best(farm.side_state[ID]) != {"s": 26.0, "who": ""} or Q.best_name(farm.side_state[ID]) != "Rick":
			return "The board starts with %s." % Q.best(farm.side_state[ID])
		for ride: int in 11:  # The rides' number runs over, and the best time stays.
			if not farm.side_answer(ID, Q.START).ok:
				return "The boat stays at the landing on ride %d." % ride
			_later(60.0)
			for lap: Array in [[27.0, "lap"], [25.0 - ride * 0.1, "lap_best"], [26.0, "lap"]]:
				var reply: Dictionary = farm.side_answer(ID, -Q.LAP - roundf(lap[0] * 10.0))
				if not reply.ok or reply.line.get_slice(" ", 0) != Q.line(lap[1]).format({"s": Q.seconds_text(lap[0])}).get_slice(" ", 0):
					return "%s got %s." % [lap, reply]
			if absf(Q.best(farm.side_state[ID]).s - (25.0 - ride * 0.1)) > 0.01 or Q.best(farm.side_state[ID]).who != HOST:
				return "Ride %d: %s" % [ride, Q.best(farm.side_state[ID])]
			if farm.side_answer(ID, Q.START).ok or Q.under_way_s(farm.side_state[ID]) == INF:
				return "A lap ends the ride."
			if not farm.side_answer(ID, Q.LEFT).ok or Q.under_way_s(farm.side_state[ID]) != INF:
				return "The boat never comes back."
			var why: String = _reload(farm)
			if why != "":
				return why
		return "" if (999.0 * Q.PLAYERS + 99) * Q.COUNTS < 1e6 else "Too large to save.")


## Who leaves the farm in the boat keeps nobody from it, and neither does a run that is long over.
func test_the_boat_never_gets_stuck() -> String:
	return _with_quest(func(farm: Node) -> String:
		_stand(farm, HOST, Q.LANDING)
		for stage: String in ["down", "up", "hold", "done"]:
			_put(farm.side_state[ID], stage)
			if stage == "done":
				Offers._done(farm, ID)
			farm.side_state[ID].merge({"by": "player_7", "wait_until": GameClock.elapsed_days - 4.0 / GameClock.seconds_per_day}, true)
			if not farm.side_answer(ID, Q.START).ok or farm.side_state[ID].by != HOST:
				return "Player 7 left with the boat in %s." % stage
			if farm.side_answer(ID, Q.START).ok:
				return "One boat, and two are out in %s." % stage
			_later(Q.run_s(stage) + Q.LATE_S + 1.0)
			if not farm.side_answer(ID, Q.START).ok:
				return "An old run blocks the boat in %s." % stage
		# Before a morning that waits, time stands still, and so would the boat.
		_later(1000.0)
		GameClock.morning_waits = true
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0 - 10.0 / GameClock.seconds_per_day
		var late: Dictionary = farm.side_answer(ID, Q.START)
		return "" if not late.ok and Q.line("too_late") in late.line else "The boat goes out into the night: %s" % late)


func test_no_line_keeps_a_blank() -> String:
	var row: Dictionary = SideCase.EMPTY.duplicate()
	for stage: String in [""] + Q.new().stages():
		for found: int in [0, 2, 6]:
			_put(row, stage, 0.0, found)
			var page: Dictionary = Q.card(row)
			for line: String in page.lines:
				if "{" in line or line == "":
					return "%s: %s" % [stage, line]
			for caption: String in page.choices.values():
				if caption.length() > 32:
					return "Too long: " + caption
	return ""


# --- Two players -----------------------------------------------------------------

## One rows and the other has the stopwatch, and they change places for the way back.
func test_two_players_share_the_runs() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_river_speed(farm)
		farm.side_quests()
		net._host_sync.send_farm()
		var copy: Node = guest.commands.state
		var who: String = copy.local_player_id
		if not net._both(func() -> bool: return copy.quest_state.has(ID)):
			return "The guest never heard of it."
		var ask: Callable = func(person: String, kind: String, arg: Variant) -> Dictionary:
			var reply: Variant = net._ask(guest, StringName("side_" + kind), [ID, arg]) if person == who else farm.call("side_" + kind, ID, arg)
			return reply if reply is Dictionary else {"ok": false, "line": str(reply)}
		_stand(farm, who, RICK)
		if not ask.call(who, "step", "talk").ok:
			return "The guest can't say yes to Rick."
		for run: Array in [["down", who, HOST, "up"], ["up", HOST, who, "sums"]]:
			_stand(farm, run[1], Q.LANDING)
			_stand(farm, run[2], Q.STAND)
			if not ask.call(run[1], "answer", Q.START).ok:
				return "%s can't row %s." % [run[1], run[0]]
			if ask.call(run[2], "answer", Q.START).ok or ask.call(run[2], "answer", Q.LEFT).ok:
				return "%s takes the boat from under %s." % [run[2], run[1]]
			_later(Q.run_s(run[0]))
			if ask.call(run[2], "answer", Q.THERE).ok:
				return "%s says where %s's boat is." % [run[2], run[1]]
			var reply: Dictionary = ask.call(run[2], "answer", _timed(Q.post_s(run[0]) - 0.2))
			if not reply.ok or farm.side_state[ID].stage != run[3]:
				return "%s's stopwatch got %s." % [run[2], reply]
			if ask.call(run[1], "answer", Q.THERE).ok:
				return "Rick's time came in after the friend's."
			net._host_sync.send_farm()
			if not net._both(func() -> bool: return copy.side_state == farm.side_state):
				return "The guest's book differs after %s." % run[0]
		_stand(farm, who, RICK)
		for answer: float in [2505.0, 0.0]:
			if not ask.call(who, "answer", answer).ok:
				return "The guest can't answer %s." % answer
		_stand(farm, who, Q.LANDING)
		if not ask.call(who, "answer", Q.START).ok:
			return "The guest can't hold the boat."
		_later(11.0)
		if not ask.call(who, "answer", Q.HELD).ok:
			return "The guest's ten seconds don't count."
		# Rovers, camps and the way to another place are no boats.
		net._park(who, Q.LANDING)
		_put(farm.side_state[ID], "hold")
		net._host_sync.send_farm()
		if not net._both(func() -> bool: return copy.side_state == farm.side_state):
			return "The guest never hears of hold."
		if ask.call(who, "answer", Q.START).ok:
			return "The guest rows from a rover."
		_stand(farm, who, Q.LANDING)
		farm._in_transit[who] = true
		if farm.side_answer(ID, Q.START, who).ok:
			return "The guest rows while on the way elsewhere."
		farm._in_transit.erase(who)
		_put(farm.side_state[ID], "told")
		net._host_sync.send_farm()
		if not net._both(func() -> bool: return copy.side_state == farm.side_state):
			return "The guest never hears of told."
		_stand(farm, who, RICK)
		var reply: Dictionary = ask.call(who, "step", "serve")
		if not reply.ok or not QuestEngine.is_done(farm, ID):
			return "The guest can't finish it: %s" % reply
		# The guest's ride goes on the board under their own name.
		_stand(farm, who, Q.LANDING)
		ask.call(who, "answer", Q.START)
		_later(40.0)
		if not ask.call(who, "answer", -Q.LAP - 240.0).ok or Q.best(farm.side_state[ID]) != {"s": 24.0, "who": who}:
			return "The board says %s." % Q.best(farm.side_state[ID])
		net._host_sync.send_farm()
		var late: Node = net._join()
		return "" if late != null and late.commands.state.side_state[ID] == farm.side_state[ID] else "A late guest missed the end.")


# --- The boat and its keys on the farm -------------------------------------------

## Runs body(scene, boat) on the open farm. The clock and the boat only move in _run.
func _on_farm(stage: String, body: Callable) -> String:
	var world: World = World.new()
	var held: Dictionary = world._saved()
	var clock: Array = [GameClock.paused, GameClock.morning_waits, GameClock.is_processing(), RoverController.input_blocked, MinigameSettings.mode()]
	GameClock.set_process(false)
	GameClock.morning_waits = false
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 9.0)
	var scene: Node = await world._open_farm()
	Offers._before_river_speed(GameState)
	GameState.side_quests()
	if stage == "done":
		Offers._done(GameState, ID)
	_put(GameState.side_state[ID], stage)
	GameClock.paused = false
	scene._boat.set_process(false)
	await world._stand(Q.LANDING)
	var why: Variant = await body.call(scene, scene._boat)
	world._end_farm(scene)
	world._put_back(held)
	GameClock.paused = clock[0]
	GameClock.morning_waits = clock[1]
	GameClock.set_process(clock[2])
	RoverController.input_blocked = clock[3]
	_mode(clock[4])
	return why if why is String else "Stopped early."


static func _mode(mode: int) -> void:
	MinigameSettings.set_mode(mode)


## Presses E like a player, and hands back what opened.
func _open(boat: RiverBoat) -> RiverHud:
	var world: World = World.new()
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames(3)
	if not is_instance_valid(boat.hud):
		return null
	boat.hud.set_process(false)
	boat.hud._held_until = 0
	boat._process(0.0)
	boat.hud._process(0.0)
	return boat.hud


## `each` is asked before every step, until the time is up or the page has closed.
func _run(boat: RiverBoat, seconds: float, each := Callable()) -> void:
	for i: int in roundi(seconds / STEP):
		if not is_instance_valid(boat.hud) or boat.hud.is_queued_for_deletion():
			return
		if each.is_valid():
			each.call()
		_later(STEP)
		boat._process(STEP)
		boat.hud._process(STEP)


func _stage() -> String:
	return GameState.side_state[ID].stage


func test_rowing_on_the_beat_ends_both_runs() -> String:
	return await _on_farm("down", func(scene: Node, boat: RiverBoat) -> String:
		var hud: RiverHud = await _open(boat)
		if hud == null or hud.watches or boat.aboard != HOST:
			return "E at the landing should get the player into the boat."
		if not RoverController.input_blocked or boat.followed != boat._hull:
			return "The walker can still walk, or the camera stays on the bank."
		await World.new()._frames(3)
		if scene.find_child("World", true, false).get_node("IsoCamera").target != boat._hull or scene._walkers._own.model.visible:
			return "The camera should follow the boat, and nobody stays at the landing."
		for stage: String in ["down", "up"]:
			if _stage() != stage:
				return "Rowing %s: the quest is at %s." % [stage, _stage()]
			hud.press()
			_run(boat, 0.1)
			var beat: Array[int] = [2]
			var far: Array[float] = [0.0]
			_run(boat, Q.run_s(stage) + 2.0, func() -> void:
				far[0] = maxf(far[0], absf(boat.m - Q.at_m(stage, boat.gone)))
				# A little late on every second one, and never more than a fifth of a second.
				if boat.gone >= beat[0] + 1 + 0.15 * (beat[0] % 2) and beat[0] + 1 <= Q.run_s(stage):
					beat[0] += 1
					hud.press())
			if hud._bad > 0 or _stage() != stage or far[0] > 0.4:
				return "%s: %d missed, %.1f m off, stage %s." % [stage, hud._bad, far[0], _stage()]
			_run(boat, 1.0)
		if _stage() != "sums":
			return "Rick wrote down nothing: " + _stage()
		_run(boat, 5.0)
		await World.new()._frames(3)
		return "" if not is_instance_valid(boat.hud) and not RoverController.input_blocked and boat.aboard == HOST or boat.aboard == "" else "The page stays open.")


func test_a_run_off_the_beat_starts_again() -> String:
	return await _on_farm("down", func(_scene: Node, boat: RiverBoat) -> String:
		var hud: RiverHud = await _open(boat)
		hud.press()
		_run(boat, 0.1)
		hud.press()
		if hud._bad > 0 or hud._caption.text != Q.line("wait_ticks"):
			return "A pull before the third tick should only wait: " + hud._caption.text
		_run(boat, 9.0)
		if boat.gone != INF or _stage() != "down" or hud._caption.text != Q.line("uneven"):
			return "Nobody pulled, and it says %s." % hud._caption.text
		# The next run starts right away, and somebody who pulls twice a second is no better.
		_run(boat, 4.0)
		hud.press()
		var next: Array[float] = [3.0]
		_run(boat, 9.0, func() -> void:
			if boat.gone != INF and boat.gone >= next[0]:
				next[0] += 0.5
				hud.press())
		return "" if boat.gone == INF and _stage() == "down" else "Two pulls a second are fine, %d bad." % hud._bad)


func test_leaving_gives_the_boat_back() -> String:
	return await _on_farm("down", func(scene: Node, boat: RiverBoat) -> String:
		var hud: RiverHud = await _open(boat)
		hud.press()
		_run(boat, 5.0)
		if boat.gone == INF or boat.m < 9.0:
			return "The boat isn't out."
		hud.close()
		await World.new()._frames(3)
		boat._process(STEP)
		await World.new()._frames(3)
		if boat.gone != INF or boat.aboard != "" or boat.followed != null or RoverController.input_blocked:
			return "The boat is still out: %s, %s." % [boat.gone, boat.aboard]
		return "" if scene._walkers._own.model.visible and scene.find_child("World", true, false).get_node("IsoCamera").target == scene._walkers._own else "The player is gone.")


func test_a_mistimed_pull_counts_once() -> String:
	return await _on_farm("down", func(_scene: Node, boat: RiverBoat) -> String:
		var hud: RiverHud = await _open(boat)
		var most: int = int(Q.tune().most_misses)
		for side: float in [1.0, -1.0]:
			hud.press()
			_run(boat, 0.1)
			# Halfway between what still counts and the next beat.
			var next: Array[float] = [3.0 + side * (hud._reach_s() + 0.5) / 2.0]
			var pull := func() -> void:
				if boat.gone != INF and boat.gone >= next[0]:
					next[0] += 1.0
					hud.press()
			_run(boat, 2.4 + most, pull)
			if boat.gone == INF or hud._bad != most:
				return "%d pulls %s are %d mistakes." % [most, "too late" if side > 0.0 else "too early", hud._bad]
			_run(boat, 1.0, pull)
			if boat.gone != INF or _stage() != "down":
				return "One mistake more should end the run."
			_run(boat, 4.0)
		return "")


## Everybody can have the boat, and this player is back on the bank. The page is closed.
func _handed_back(scene: Node, boat: RiverBoat, when: String) -> String:
	boat._process(STEP)
	if boat.aboard != "" or boat.followed != null or not scene._river_pump_site.rill.visible:
		return "%s: %s sits in the boat, and nobody has its page." % [when, boat.aboard]
	await World.new()._frames(3)
	var row: Dictionary = GameState.side_state[ID]
	if row.wait_until != 0.0 or boat.under_way_s(row) != INF:
		return when + ": friends still hear that the boat is out."
	# The player is shown again on a physics tick, and three quick drawn frames can pass without one.
	for _tick: int in 2:
		await World.new()._tree().physics_frame
	return "" if scene._walkers._own.model.visible else when + ": the player can't be seen."


func test_a_save_from_the_middle_of_a_run_frees_the_boat() -> String:
	return await _on_farm("down", func(scene: Node, boat: RiverBoat) -> String:
		for case: Array in [["down", Q.START], ["hold", Q.START], ["down", Q.RICK_ROWS], ["done", Q.START]]:
			if case[0] == "done":
				Offers._done(GameState, ID)
			_put(GameState.side_state[ID], case[0])
			await World.new()._stand(Q.LANDING if case[1] == Q.START else Q.STAND)
			var hud: RiverHud = await _open(boat)
			if hud == null or hud.watches != (case[1] == Q.RICK_ROWS):
				return "%s: the wrong page." % [case]
			hud.press()
			_run(boat, 5.0)
			if boat.gone == INF or GameState.side_state[ID].wait_until <= 0.0:
				return "%s: nobody is out." % [case]
			var saved: Dictionary = SaveGame.snapshot()
			hud.queue_free()
			await World.new()._frames(3)
			SaveGame.restore(saved)
			if GameState.side_state[ID].wait_until <= 0.0:
				return "%s: the save has no run in it." % [case]
			# The save can put the player anywhere.
			await World.new()._stand(RICK)
			if RICK.distance_to(Q.LANDING) <= Q.REACH_M + Q.LAG_M:
				return "Rick stands too near the boat for this test."
			var why: String = await _handed_back(scene, boat, str(case))
			if why != "":
				return why
		return "")


func test_an_answer_after_the_page_closed_frees_the_boat() -> String:
	return await _on_farm("down", func(scene: Node, boat: RiverBoat) -> String:
		var kept: Callable = FarmCommands.remote
		var held: Array[bool] = [true]
		var heard: Array[float] = []
		# A host whose answer stays away until this test lets it through.
		FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
			while held[0]:
				await World.new()._tree().process_frame
			heard.append(args[1])
			FarmCommands.guest = false
			var answer: Variant = FarmCommands.execute(HOST, action, args)
			FarmCommands.guest = true
			return answer
		var why: String = ""
		for case: Array in [["down", Q.START], ["up", Q.RICK_ROWS], ["done", Q.START], ["done", -Q.LAP - 240.0]]:
			if case[0] == "done":
				Offers._done(GameState, ID)
			_put(GameState.side_state[ID], case[0])
			await World.new()._stand(Q.STAND if case[1] == Q.RICK_ROWS else Q.LANDING)
			var hud: RiverHud = await _open(boat)
			if hud == null:
				why = "%s: E opened no page, but %s." % [case, scene.verb_target()]
				break
			FarmCommands.guest = true
			held[0] = true
			heard.clear()
			if case[1] <= -Q.LAP:
				GameState.side_state[ID].merge({"by": HOST, "wait_until": GameClock.elapsed_days - 40.0 / GameClock.seconds_per_day}, true)
				boat._process(STEP)
				hud._send(case[1], false)
			else:
				hud.press()
			hud.close()
			await World.new()._frames(3)
			if is_instance_valid(boat.hud) or not heard.is_empty():
				why = "%s: the page is still open, or the host has answered." % [case]
			boat._process(STEP)
			held[0] = false
			await World.new()._frames(3)
			if why == "" and GameState.side_state[ID].wait_until <= 0.0:
				why = "%s: the host's answer never came." % [case]
			boat._process(RiverBoat.AGAIN_S)
			if why == "":
				why = await _handed_back(scene, boat, str(case))
			if why == "" and heard != [case[1], Q.LEFT]:
				why = "%s: the host heard %s." % [case, heard]
			FarmCommands.guest = false
			if why != "":
				break
			_later(1.0)
			# The farm forgets where everybody stands when a guest becomes the host again.
			await World.new()._frames(3)
			boat._process(RiverBoat.AGAIN_S)
		FarmCommands.remote = kept
		return why)


func test_a_friend_who_is_out_keeps_the_seat() -> String:
	return await _on_farm("done", func(scene: Node, boat: RiverBoat) -> String:
		GameState.side_state[ID].merge({"by": "player_2", "wait_until": GameClock.elapsed_days}, true)
		var hud: RiverHud = await _open(boat)
		if hud == null or hud.watches:
			return "The page of the boat should open."
		_run(boat, 5.0)
		await World.new()._frames(3)
		if boat.aboard != "player_2" or not scene._walkers._own.model.visible or absf(boat.m - Q.at_m("done", boat.gone)) > 0.5:
			return "%s sits in the friend's boat, at %.1f m." % [boat.aboard, boat.m]
		GameState.side_state[ID].wait_until = 0.0
		_run(boat, 0.1)
		return "" if boat.aboard == HOST else "The friend is back, and %s has the boat." % boat.aboard)


func test_rick_rows_and_the_player_has_the_watch() -> String:
	return await _on_farm("down", func(scene: Node, boat: RiverBoat) -> String:
		await World.new()._stand(Q.STAND)
		var hud: RiverHud = await _open(boat)
		if hud == null or not hud.watches or Q.line("ask_rick") not in hud.main_key.text or boat.followed != null:
			return "E at the stopwatch should give it to the player."
		for stage: String in ["down", "up"]:
			hud.press()
			_run(boat, 0.1)
			_run(boat, 0.5)
			if boat.aboard != "rick" or scene._river_pump_site.rill.visible or boat.followed != boat._hull:
				return "Rick is not in the boat, or he is there twice: %s." % boat.aboard
			var posts: Array = [20.0, 50.0] if stage == "down" else [50.0, 20.0]
			_run(boat, Q.run_s(stage), func() -> void:
				var way: float = 1.0 if stage == "down" else -1.0
				if (not hud.running and hud.seconds == 0.0 and (boat.m - posts[0]) * way >= 0.0) or (hud.running and (boat.m - posts[1]) * way >= 0.0):
					hud.press())
			if absf(hud.seconds - Q.post_s(stage)) > 0.3 or _stage() == stage:
				return "%s: the watch says %.2f s, and the quest is at %s." % [stage, hud.seconds, _stage()]
			_run(boat, 1.0)
		boat._process(STEP)
		return "" if scene._river_pump_site.rill.visible and _stage() == "sums" else "Rick is not back at the pump.")


## Starting the watch after the first post would only give a wrong time.
func test_a_watch_started_late_is_refused() -> String:
	return await _on_farm("down", func(_scene: Node, boat: RiverBoat) -> String:
		await World.new()._stand(Q.STAND)
		var hud: RiverHud = await _open(boat)
		hud.press()
		_run(boat, 0.1)
		_run(boat, Q.first_post_s("down") + 1.5)
		hud.press()
		_run(boat, 0.1)
		return "" if hud.main_key.disabled and not hud.running and hud._caption.text == PlayerText.glue(Q.line("watch_late")) else "It says %s." % hud._caption.text)


## A friend is at the oars: their name is shown, Rick's key is gone, and the friend may leave.
func test_the_watch_follows_a_friends_boat() -> String:
	return await _on_farm("down", func(_scene: Node, boat: RiverBoat) -> String:
		GameState.side_state[ID].merge({"by": "player_2", "wait_until": GameClock.elapsed_days}, true)
		await World.new()._stand(Q.STAND)
		var hud: RiverHud = await _open(boat)
		if boat.aboard != "player_2" or CoopUI.player_name("player_2") not in hud._caption.text or Q.line("watch_start") not in hud.main_key.text:
			return "%s rows, and it says %s." % [boat.aboard, hud._caption.text]
		_run(boat, 5.0)
		hud.press()
		_run(boat, 1.0)
		GameState.side_state[ID].wait_until = 0.0
		_run(boat, 0.1)
		if hud.running or boat.gone != INF:
			return "The friend left, and the watch still runs."
		# In the next run the friend's watch, or Rick's, was the one that counted.
		GameState.side_state[ID].wait_until = GameClock.elapsed_days
		_run(boat, 3.0)
		_put(GameState.side_state[ID], "up")
		_run(boat, 0.1)
		return "" if hud._caption.text == Q.line("friend_timed") and hud._stage == "up" else "It says " + hud._caption.text)


func test_short_pulls_hold_the_boat() -> String:
	return await _on_farm("hold", func(_scene: Node, boat: RiverBoat) -> String:
		var hud: RiverHud = await _open(boat)
		hud.press()
		_run(boat, 5.0)
		if hud._held_s > 0.0 or hud.m < 21.0 or hud._caption.text != Q.line("hold_out"):
			return "Without a pull the river should take the boat, and it is at %.1f m." % hud.m
		var hold: Callable = func() -> void:
			if hud.m > 20.1 and hud.since_pull_s > 0.5:
				hud.press()
		_run(boat, 9.0, hold)
		if _stage() != "hold":
			return "That was less than ten seconds between the floats."
		_run(boat, 9.0, hold)
		return "" if _stage() == "told" else "%.1f s, and it isn't enough." % hud._held_s)


func test_a_ride_goes_on_the_board() -> String:
	return await _on_farm("done", func(_scene: Node, boat: RiverBoat) -> String:
		var hud: RiverHud = await _open(boat)
		if not boat._board.get_parent().visible or "26.0" not in boat._board.text or "Rick" not in boat._board.text:
			return "The board should start with Rick: " + boat._board.text
		hud.press()
		_run(boat, 0.1)
		var turned: Array[bool] = [false]
		_run(boat, 60.0, func() -> void:
			if not turned[0] and hud.m >= 50.0:
				turned[0] = true
				hud.turn_around()
			if hud.since_pull_s >= 0.9 and hud._turning_s <= 0.0 and Q.best(GameState.side_state[ID]).who == "":
				hud.press())
		var best: Dictionary = Q.best(GameState.side_state[ID])
		if best.who != HOST or best.s < 18.0 or best.s > 25.9:
			return "Good rowing gives %s, and the board should be worth a few tries. The boat is at %.1f m, and the clock at %.1f s: %s" % [best, hud.m, hud._lap_s, hud._caption.text]
		boat._process(STEP)
		return "" if Q.seconds_text(best.s) in boat._board.text and boat.gone != INF else "The board says " + boat._board.text)


## With the mini-games switched off one press is enough for each part.
func test_with_the_games_off_the_boat_rows_itself() -> String:
	return await _on_farm("down", func(_scene: Node, boat: RiverBoat) -> String:
		_mode(MinigameSettings.Mode.OFF)
		await World.new()._stand(Q.STAND)
		var hud: RiverHud = await _open(boat)
		hud.press()
		_run(boat, 22.0)
		if _stage() != "up":
			return "The watch didn't stop itself: %.1f s." % hud.seconds
		hud.close()
		await World.new()._stand(Q.LANDING)
		hud = await _open(boat)
		hud.press()
		_run(boat, 34.0)
		if _stage() != "sums":
			return "The boat didn't row itself, %d missed." % hud._bad
		await World.new()._frames(3)
		for stage: String in ["hold", "done"]:
			_put(GameState.side_state[ID], stage)
			if stage == "done":
				Offers._done(GameState, ID)
			hud = await _open(boat)
			hud.press()
			_run(boat, 50.0)
			await World.new()._frames(3)
			if stage == "hold" and _stage() != "told":
				return "The boat didn't hold itself."
		return "" if Q.best(GameState.side_state[ID]).who == HOST else "No time on the board.")


func test_the_speeds_are_tried_out_on_ricks_page() -> String:
	return await _on_farm("sums", func(_scene: Node, _boat: RiverBoat) -> String:
		var world: World = World.new()
		var root: Window = world._tree().root
		var was: Vector2i = root.size
		Q.tried = Vector2i(30, 0)
		await world._stand(RICK)
		root.push_input(world._press(KEY_E))
		await world._frames(4)
		var page: Node = null
		for node: Node in root.find_children("*", "", true, false):
			if node.get_script() == preload("res://scripts/ui/river_page.gd"):
				page = node
		if page == null:
			return "Rick should open his page."
		var why := ""
		for nudge: Array in [["boat_down", 5], ["river_up", 5], ["boat_up", 1], ["boat_down", 1]]:
			for i: int in nudge[1]:
				var key: Button = _key(page, Q.line(nudge[0]))
				if key == null:
					return "No key for %s." % nudge[0]
				key.grab_focus()
				key.pressed.emit()
				await world._frames(1)
				if root.gui_get_focus_owner() == null or root.gui_get_focus_owner().text != Q.line(nudge[0]):
					why = "The focus leaves %s." % nudge[0]
		if Q.tried != Vector2i(25, 5):
			why = "The keys lead to %s." % Q.tried
		for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
			root.size = size
			var late: String = await PhonePages._until_the_phone_looks([page])
			if late != "":
				why = "%s: %s" % [size, late]
				break
			for key: Button in page.find_children("*", "Button", true, false):
				if size.y == 390 and key.is_visible_in_tree() and key.get_global_rect().size.y * root.get_stretch_transform().get_scale().y < 47.9:
					why = "%s is too small." % key.text
				for word: String in key.text.split(" "):
					var room: float = key.size.x - key.get_theme_stylebox(&"normal").get_minimum_size().x
					if key.is_visible_in_tree() and key.get_theme_font(&"font").get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, key.get_theme_font_size(&"font_size")).x > room:
						why = "%s breaks inside a word at %s." % [key.text, size]
			for section: Node in page._lines.get_parent().get_children():
				if section.has_method(&"show_speeds") and not page._scroll.get_global_rect().grow(1.0).encloses((section as Control).get_global_rect()):
					why = "Only one of the two ways is in view at %s." % size
		root.size = was
		await world._frames(2)
		_key(page, Q.line("answer_sums")).pressed.emit()
		await world._frames(3)
		return why if why != "" or _stage() == "why" else "The right speeds lead to %s." % _stage())


static func _key(page: Node, words: String) -> Button:
	for key: Button in page.find_children("*", "Button", true, false):
		if key.text == words and not key.is_queued_for_deletion():
			return key
	return null


func test_the_keys_fit_a_phone() -> String:
	return await _on_farm("down", func(_scene: Node, boat: RiverBoat) -> String:
		var world: World = World.new()
		var root: Window = world._tree().root
		var was: Vector2i = root.size
		var why := ""
		for case: Array in [["down", Q.LANDING], ["hold", Q.LANDING], ["up", Q.STAND], ["done", Q.LANDING]]:
			if case[0] == "done":
				Offers._done(GameState, ID)
			for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
				root.size = size
				await world._frames(3)
				_put(GameState.side_state[ID], case[0])
				await world._stand(case[1])
				var hud: RiverHud = await _open(boat)
				if hud == null:
					return "%s doesn't open at %s." % [case, size]
				hud.press()
				_run(boat, 3.5)
				await world._frames(2)
				# The camera glides after the boat in real time, and a few quick frames don't get it there.
				var camera := boat.get_viewport().get_camera_3d() as IsoCamera
				camera.global_position = camera._desired_position()
				var plate: Rect2 = (hud.get_child(0) as Control).get_global_rect()
				if not root.get_visible_rect().encloses(plate):
					why = "%s takes %s at %s." % [case[0], plate, size]
				if plate.has_point(camera.unproject_position(boat._hull.global_position)):
					why = "The plate hides the boat in %s at %s." % [case[0], size]
				for key: Node in hud.find_children("*", "Button", true, false):
					if size.y == 390 and (key as Button).visible and (key as Button).size.y * root.get_stretch_transform().get_scale().y < 47.9:
						why = "A key is too small in %s." % case[0]
				hud.close()
				await world._frames(3)
				boat._process(STEP)
		root.size = was
		await world._frames(2)
		return why)


## Nothing else on the bank stands in the way of the boat, the watch and the board.
func test_the_other_games_keep_off_the_landing() -> String:
	var mine: Array[Vector2] = [Q.LANDING, Q.STAND, Q.BOARD]
	for world_seed: int in [1, 357, 2026, 90210]:
		for day: int in 6:
			for spot: Vector2 in FarmSpots.fixed(world_seed, day):
				for at: Vector2 in mine:
					if spot not in mine and spot.distance_to(at) < 1.5:
						return "%s stands %.1f m from %s on day %d." % [spot, spot.distance_to(at), at, day]
	return ""
