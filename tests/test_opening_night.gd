extends RefCounted
## "Opening Night" (slice 1035): air and seats, the plank, the bar, catching Zaza as arithmetic and in the
## room, the first show and the one every week, alone and with a guest, saves, and what friends see.

const Q := preload("res://scripts/quest/opening_night_quest.gd")
const ID: String = "opening_night"
const HOST: String = GameState.HOST_PLAYER_ID
const First := preload("res://tests/test_barrel_case.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const Net := preload("res://tests/test_mind_the_net.gd")
const STEP: float = 1.0 / 60.0
## The whole way, with a call that was too early and hands that were too late.
const DEEDS: Array = [["step", "talk", "asked"], ["answer", 16.0, "seats"], ["answer", -2.0, "seats"], ["answer", -1.0, "seats"],
	["answer", -4.0, "seats"], ["answer", -3.0, "plank"], ["answer", -83.0, "bar"], ["answer", 38.0, "try"], ["answer", -2.0, "try"],
	["answer", -1.0, "show"], ["answer", -6.0, "show"], ["answer", -5.0, "show"], ["answer", -1.0, "told"], ["step", "serve", "done"]]
var net := preload("res://tests/test_claim_coop.gd").new()
var room_tests := Net.new()


static func _put(row: Dictionary, stage: String, value: float = 0.0, found: int = 0) -> void:
	row.merge({"stage": stage, "value": value, "found": found}, true)


static func _said(label: Label) -> String:
	return label.text.replace(PlayerText.NO_BREAK_SPACE, " ")


# --- The sums --------------------------------------------------------------------

func test_the_sums_on_the_page_are_true() -> String:
	if Q.air_for() != 22 or Q.air_for() - Q.PERFORMERS != Q.GUESTS or Q.GUESTS != 16:
		return "The air is for %d people." % Q.air_for()
	var row: Dictionary = SideCase.EMPTY.duplicate()
	for measured: int in [80, 82, 84]:
		_put(row, "bar", measured)
		# What was measured on the plank leads to the right height, and the two lengths are named on the page.
		if Q.higher_cm(row) != measured - 45 or Q.bruno_cm() != 45:
			return "With %d cm the bar hangs %d cm higher." % [measured, Q.higher_cm(row)]
		if Q._slip(row, measured - 45) != -1 or Q._slip(row, measured) != 0 or Q._slip(row, measured + 45) != 1 or Q._slip(row, 10) != 2:
			return "The slips are mixed up at %d cm." % measured
	return ""


## The player calls, closes the hands, and everything that can go wrong has its own name.
func test_each_way_to_catch_or_miss() -> String:
	for short: bool in [false, true]:
		var on: Dictionary = CleanCatch.rig(short)
		for case: Array in [[0.0, 0.0, Q.CAUGHT], [0.5, 0.0, Q.CAUGHT], [-0.5, 0.3, Q.CAUGHT], [0.0, -0.3, Q.CAUGHT], [0.0, -0.4, Q.HANDS_EARLY],
				[0.0, 0.4, Q.HANDS_LATE], [0.0, INF, Q.HANDS_LATE], [-0.7, 0.0, Q.CALL_EARLY], [0.7, 0.0, Q.CALL_LATE]]:
			for swing: int in 3:
				var turn := CatcherTurn.new(on)
				turn.called_s = turn.ideal_s(swing) + case[0]
				# Zaza is there on a beat, if the call was good.
				if case[2] not in [Q.CALL_EARLY, Q.CALL_LATE]:
					turn.t = turn.meets_s() - 0.1
					if absf(turn.next_beat_s() - turn.meets_s()) > 0.02:
						return "They meet %.2f s from the beat." % (turn.next_beat_s() - turn.meets_s())
				if case[1] < INF:
					turn.closed_s = turn.meets_s() + case[1]
				turn.t = turn.meets_s() - 0.01
				if turn.kind() != Q.NOTHING:
					return "It is over before they meet."
				turn.t = turn.meets_s() + 1.0
				if turn.kind() != case[2]:
					return "%s in swing %d ends as %d." % [case, swing, turn.kind()]
				if turn.length_s() == INF or turn.lands_s() == INF or turn.lands_s() > turn.length_s():
					return "%s never ends." % [case]
	return ""


## Calling just when the player turns around at the far end is good enough, on long ropes and on short ones.
func test_a_call_at_the_far_turn_counts() -> String:
	for short: bool in [false, true]:
		var turn := CatcherTurn.new(CleanCatch.rig(short))
		var far: float = turn.ideal_s(0) - 1.0
		for i: int in 200:
			var at: float = turn.ideal_s(0) - 1.0 + i * 0.01
			if CleanCatch.swing_angle(turn.on, at - CleanCatch.FIRST_S) > CleanCatch.swing_angle(turn.on, far - CleanCatch.FIRST_S):
				far = at
		turn.called_s = far - 0.02
		turn.closed_s = turn.meets_s()
		turn.t = turn.meets_s() + 0.1
		if far <= turn.ideal_s(0) - 0.9 or turn.kind() != Q.CAUGHT:
			return "A call at the far turn, %.3f s off, ends as %d." % [turn.off_s(), turn.kind()]
	return ""


## A friend sees the same kind of turn that it was.
func test_a_replay_ends_as_it_did() -> String:
	for short: bool in [false, true]:
		for kind: int in range(Q.CAUGHT, Q.OPENING):
			var turn: CatcherTurn = CatcherTurn.replay(CleanCatch.rig(short), kind)
			var long: float = turn.whole_s()
			if turn.t != 0.0 or long < 4.0 or long > 30.0:
				return "Kind %d lasts %.1f s." % [kind, long]
			turn.t = long
			if turn.kind() != kind or not turn.over():
				return "Kind %d ends as %d." % [kind, turn.kind()]
	return ""


## Everything moves without a jump, from the first swing until she lies in the net.
func test_nobody_jumps_from_place_to_place() -> String:
	for kind: int in range(Q.CAUGHT, Q.OPENING):
		var turn: CatcherTurn = CatcherTurn.replay(CleanCatch.rig(false), kind)
		var long: float = turn.whole_s()
		var was: Dictionary = turn.now()
		while turn.t < long:
			turn.t += STEP
			var now: Dictionary = turn.now()
			for key: String in ["bruno", "bar", "at", "tilt"]:
				var far: float = 0.0
				if now[key] is float:
					far = absf(angle_difference(now[key], was[key])) if was[key] is float else 0.0
				elif now[key] is Vector3 and was[key] is Vector3:
					far = now[key].distance_to(was[key]) * 0.3
				if far > 0.14:
					return "%s jumps by %.2f after %.2f s of kind %d." % [key, far, turn.t, kind]
			was = now
	return ""


# --- The quest -------------------------------------------------------------------

func _with_quest(body: Callable) -> String:
	return First.new()._with_farm(func(farm: Node, w: Node) -> String:
		Offers._before_opening_night(farm)
		farm.side_quests()
		Net.stand(farm, HOST, CircusTank.WINCH)
		return body.call(farm, w))


func test_alone_from_the_call_to_the_end() -> String:
	return First.new()._with_farm(func(farm: Node, w: Node) -> String:
		Offers._before_fifteen_swings(farm)
		farm.lab_xp = farm.xp_for_level(34)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before the lanterns hang."
		Offers._before_opening_night(farm)
		farm.lab_xp = farm.xp_for_level(33)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before lab 34."
		farm.lab_xp = farm.xp_for_level(34)
		farm.side_quests()
		if not Q.offered(farm):
			return "Not offered at lab 34."
		var xp: int = farm.lab_xp
		var start: float = GameClock.elapsed_days
		for deed: Array in DEEDS:
			w.in_area.erase(HOST)
			w.stand(HOST, ClaimPatch.ground(CircusFront.FRONT))
			if farm.call("side_" + deed[0], ID, deed[1]).ok:
				return "%s worked from outside." % [deed]
			Net.stand(farm, HOST, CircusTank.WINCH)
			var reply: Dictionary = farm.call("side_" + deed[0], ID, deed[1])
			if not reply.ok or reply.line == "" or farm.side_state[ID].stage != deed[2]:
				return "%s got %s at %s." % [deed, reply, farm.side_state[ID].stage]
			var why: String = _reload(farm)
			if why != "":
				return "%s: %s" % [deed, why]
		if GameClock.elapsed_days != start:
			return "Right answers cost time."
		if Q.is_due(farm.side_state[ID]) or not Q.may_catch(farm.side_state[ID]):
			return "The week's show is still to come after the first one."
		return "" if QuestEngine.is_done(farm, ID) and farm.lab_xp == xp + 100 else "Wrong pay: %d." % (farm.lab_xp - xp))


func _reload(farm: Node) -> String:
	var copy: Node = Offers.new()._farm()
	var why: String = copy.farm_from_dict(Offers.new()._saved(farm))
	if copy.side_state[ID] != farm.side_state[ID] or Q.card(copy.side_state[ID]) != Q.card(farm.side_state[ID]):
		why += " Lost progress."
	copy.free()
	return why


func test_a_save_from_before_gets_the_quest() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		var saved: Dictionary = Offers.new()._saved(farm)
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		saved.quests_known.erase(ID)
		var copy: Node = Offers.new()._farm()
		var why: String = copy.farm_from_dict(saved)
		copy.side_quests()
		if why == "" and (copy.side_state[ID] != SideCase.EMPTY or not Q.offered(copy)):
			why = "An older farm has no opening night."
		copy.free()
		return why)


func test_what_does_not_belong_is_refused() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		for case: Array in [["asked", 0.0, 0, "answer", -1.0], ["seats", 1.0, 0, "answer", -1.0], ["seats", 0.0, 0, "answer", -5.0], ["seats", 0.0, 0, "answer", -1.5],
				["seats", 0.0, 0, "answer", 16.0], ["plank", 0.0, 0, "answer", -79.0], ["plank", 0.0, 0, "answer", -85.0], ["plank", 0.0, 0, "answer", -82.5],
				["bar", 82.0, 0, "answer", -82.0], ["try", 0.0, 0, "answer", -6.0], ["try", 0.0, 0, "answer", -7.0], ["try", 0.0, 0, "step", "serve"],
				["show", 0.0, 0, "answer", -1.0], ["show", 0.0, 0, "answer", -2.0], ["show", 0.0, Q.OPENED, "answer", -6.0], ["show", 0.0, Q.OPENED, "answer", 1.0],
				["told", 0.0, 0, "answer", -1.0], ["told", 0.0, 0, "answer", -6.0]]:
			_put(farm.side_state[ID], case[0], case[1], case[2])
			var before: Dictionary = farm.side_state[ID].duplicate()
			if farm.call("side_" + case[3], ID, case[4]).ok or farm.side_state[ID] != before:
				return "%s was taken." % [case]
		return "")


func test_wrong_answers_cost_an_hour_once_and_say_why() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		for case: Array in [["asked", 0.0, 22.0, 0], ["asked", 0.0, 220.0, 1], ["asked", 0.0, 4.0, 2], ["bar", 83.0, 83.0, 0], ["bar", 83.0, 128.0, 1], ["bar", 83.0, 20.0, 2]]:
			_put(farm.side_state[ID], case[0], case[1])
			var before: float = GameClock.elapsed_days
			var said: String = Q.line(Q._hint(case[0], case[3]))
			for press: int in 2:
				var reply: Dictionary = farm.side_answer(ID, case[2])
				if reply.ok or said not in reply.line:
					return "%s said %s." % [case, reply]
			if absf((GameClock.elapsed_days - before) * 24.0 - 1.0) > 1e-6:
				return "%s cost %.2f hours." % [case, (GameClock.elapsed_days - before) * 24.0]
			if said not in Q.card(farm.side_state[ID]).lines:
				return "The page forgot something after %s." % [case]
		return "")


## A missed catch costs nothing, and the next one may come right away.
func test_a_miss_costs_nothing() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		for stage: String in ["try", "show"]:
			_put(farm.side_state[ID], stage, 0.0, Q.OPENED if stage == "show" else 0)
			var before: Array = [GameClock.elapsed_days, farm.lab_xp]
			for kind: int in [Q.CALL_EARLY, Q.CALL_LATE, Q.HANDS_EARLY, Q.HANDS_LATE, Q.HANDS_LATE]:
				var was: Dictionary = farm.side_state[ID].duplicate()
				var reply: Dictionary = farm.side_answer(ID, -float(kind))
				if not reply.ok or reply.line != Q.line(Q.said(kind)) or Q.happened(farm.side_state[ID]) != kind:
					return "%d at %s: %s" % [kind, stage, reply]
				# A second miss of the same kind is still news for a friend.
				if farm.side_state[ID].value == was.value or farm.side_state[ID].stage != stage:
					return "A friend can't tell that something happened."
				if Q.line(Q.said(kind)) not in Q.card(farm.side_state[ID]).lines:
					return "The page doesn't say what went wrong."
			if [GameClock.elapsed_days, farm.lab_xp] != before:
				return "A miss costs something."
		return "")


func test_one_show_every_week() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		var row: Dictionary = farm.side_state[ID]
		GameClock.elapsed_days = 30.5
		_put(row, "told", 9.0)
		farm.side_step(ID, "serve")
		if Q.is_due(farm.side_state[ID]) or Q.has_guests(farm.side_state[ID]):
			return "There is a second show in the week of the first one."
		for week: int in 3:
			GameClock.elapsed_days += 7.0
			row = farm.side_state[ID]
			if not Q.is_due(row) or not Q.has_guests(row) or Q.opened(row) or Q.may_catch(row) or Q.line("tonight") not in Q.card(row).lines:
				return "Week %d has no show: %s" % [week, row]
			var xp: int = farm.lab_xp
			if farm.side_answer(ID, -1.0).ok or not farm.side_answer(ID, -6.0).ok or farm.side_answer(ID, -6.0).ok or not Q.opened(farm.side_state[ID]):
				return "The show doesn't begin: %s" % farm.side_state[ID]
			if not farm.side_answer(ID, -3.0).ok or not Q.opened(farm.side_state[ID]) or farm.lab_xp != xp:
				return "A miss ends the show."
			var reply: Dictionary = farm.side_answer(ID, -1.0)
			if reply.line != Q.line("show_done") or farm.lab_xp != xp + int(Q.tune().show_xp) or Q.is_due(farm.side_state[ID]):
				return "The show: %s, %d XP" % [reply, farm.lab_xp - xp]
			# After it everybody may practice, and nobody is paid for it.
			for again: int in 10:
				farm.side_answer(ID, -1.0)
			if farm.lab_xp != xp + int(Q.tune().show_xp) or Q.is_due(farm.side_state[ID]) or farm.side_answer(ID, -6.0).ok:
				return "Practice counts as a show."
			var why: String = _reload(farm)
			if why != "":
				return why
		# The number stays small enough to save, even after 20,000 days.
		return "" if (20000.0 / 7.0 + 2.0) * Q.WEEK * Q.SHOW < 1e6 else "Too large to save.")


## A show that began on the last evening of the week still counts when she is caught after midnight.
func test_a_show_goes_on_past_the_end_of_the_week() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		GameClock.elapsed_days = 30.5
		_put(farm.side_state[ID], "done", Q.SHOW * Q.WEEK * (Q.this_week() - 1))
		var week: int = Q.this_week()
		if not farm.side_answer(ID, -6.0).ok:
			return "The show doesn't begin."
		for hour: int in 200:
			if Q.this_week() == week:
				GameClock.elapsed_days += 1.0 / 24.0
		var row: Dictionary = farm.side_state[ID]
		if Q.this_week() != week + 1 or not Q.opened(row) or not Q.may_catch(row):
			return "Week %d ends the show: %s" % [week, row]
		var xp: int = farm.lab_xp
		if not farm.side_answer(ID, -3.0).ok or not farm.side_answer(ID, -1.0).ok or farm.lab_xp != xp + int(Q.tune().show_xp):
			return "The catch doesn't count: %s" % farm.side_state[ID]
		# The new week has its own show.
		row = farm.side_state[ID]
		if not Q.is_due(row) or Q.opened(row) or not farm.side_answer(ID, -6.0).ok or not farm.side_answer(ID, -1.0).ok or farm.lab_xp != xp + 2 * int(Q.tune().show_xp):
			return "The new week has no show: %s" % farm.side_state[ID]
		return "" if not Q.is_due(farm.side_state[ID]) else "There is a third show.")


func test_no_line_keeps_a_blank() -> String:
	var row: Dictionary = SideCase.EMPTY.duplicate()
	var held: int = MinigameSettings.mode()
	for mode: int in [MinigameSettings.Mode.STANDARD, MinigameSettings.Mode.OFF]:
		MinigameSettings.set_mode(mode)
		for stage: String in [""] + Q.new().stages():
			for value: float in ([82.0] if stage == "bar" else [0.0, 2.0, 5.0, 9.0] if stage in Q.CATCHING else [0.0]):
				for found: int in ([0, 14] if stage in Q.ASKING else [0, Q.OPENED] if stage == "show" else [0]):
					_put(row, stage, value, found)
					var page: Dictionary = Q.card(row)
					for line: String in page.lines:
						if "{" in line or line == "":
							MinigameSettings.set_mode(held)
							return "%s: %s" % [stage, line]
	MinigameSettings.set_mode(held)
	return ""


func test_a_guest_plays_it_through_the_host() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_opening_night(farm)
		farm.side_quests()
		net._host_sync.send_farm()
		var copy: Node = guest.commands.state
		var who: String = copy.local_player_id
		if not net._both(func() -> bool: return copy.quest_state.has(ID)):
			return "The guest never heard of it."
		for deed: Array in DEEDS:
			farm._walkers().in_area.erase(who)
			net._park(who, CircusFront.FRONT)
			if net._ask(guest, StringName("side_" + deed[0]), [ID, deed[1]]).ok:
				return "%s worked from a rover." % [deed]
			Net.stand(farm, who, CircusTank.WINCH)
			var reply: Variant = net._ask(guest, StringName("side_" + deed[0]), [ID, deed[1]])
			if not reply is Dictionary or not reply.ok or farm.side_state[ID].stage != deed[2]:
				return "%s got %s." % [deed, reply]
			net._host_sync.send_farm()
			if not net._both(func() -> bool: return copy.side_state == farm.side_state):
				return "The guest's book differs after %s." % [deed]
			# What a friend is shown depends on who did it.
			if farm.side_state[ID].by != who:
				return "%s was written down for %s." % [deed, farm.side_state[ID].by]
		# The guest begins the week's show, and the host hangs from the bar.
		GameClock.elapsed_days += 7.0
		var xp: int = farm.lab_xp
		Net.stand(farm, HOST, CircusTank.WINCH)
		if not net._ask(guest, &"side_answer", [ID, -6.0]).ok or not farm.side_answer(ID, -1.0).ok or net._ask(guest, &"side_answer", [ID, -6.0]).ok:
			return "The two can't share a show."
		if farm.lab_xp != xp + int(Q.tune().show_xp):
			return "The show paid %d XP." % (farm.lab_xp - xp)
		net._host_sync.send_farm()
		if not net._both(func() -> bool: return copy.side_state == farm.side_state):
			return "The guest's book differs after the show."
		var late: Node = net._join()
		return "" if late != null and late.commands.state.side_state[ID] == farm.side_state[ID] else "A late guest missed the end.")


# --- The room --------------------------------------------------------------------

func _in_room(stage: String, value: float, found: int, body: Callable) -> String:
	var held: int = MinigameSettings.mode()
	MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
	var why: String = await room_tests._in_room(func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		Offers._before_opening_night(GameState)
		GameState.side_quests()
		if stage == "done":
			Offers._done(GameState, ID)
		_put(GameState.side_state[ID], stage, value, found)
		room._forget()
		_go(scene, CircusTank.WINCH)
		return await body.call(scene, room))
	MinigameSettings.set_mode(held)
	return why


func _go(scene: WalkAreaScene, cell: Vector2i) -> void:
	Net.stand(GameState, GameState.local_player_id, cell)
	scene.walker.position = scene.area.cell_to_world(cell)


func _frames(count: int) -> void:
	await room_tests._frames(count)


func _ready_watch(room: CircusTankRoom) -> void:
	await _frames(4)
	if room.watch != null:
		room.watch._held_until = 0


## Lets the room run for so many seconds in steps of a 60th.
func _run(room: CircusTankRoom, seconds: float) -> void:
	for i: int in roundi(seconds * 60.0):
		room._process(STEP)


func _click(scene: WalkAreaScene, spot: String) -> Clickable:
	return scene._interactions["circus:" + spot][1]


## Whether `spot` is what the player would use here.
func _uses(scene: WalkAreaScene, spot: String) -> bool:
	return scene.nearest_target().get("call", Callable()) == scene._interactions["circus:" + spot][0]


func test_four_benches_come_onto_four_marks() -> String:
	return await _in_room("seats", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		var seats: TankSeats = room.opening.seats
		for bench: int in Q.BENCHES:
			var spot: String = CircusTank.MARKS[bench]
			var at: Vector3 = TankSeats.AT[bench]
			if seats.has(bench) or not _click(scene, spot).enabled or not seats._solids[bench].disabled:
				return "Bench %d stands already." % bench
			_go(scene, CircusTank.LATER[spot])
			if not _uses(scene, spot):
				return "On %s the player can use %s." % [spot, scene.nearest_target()]
			if scene.walker.position.distance_to(at) > WalkArea.CELL_M:
				return "The mark isn't where its cell is."
			scene._interactions["circus:" + spot][0].call()
			await _frames(3)
			if not seats.has(bench) or _click(scene, spot).enabled or _click(scene, spot).collision_layer != 0 or seats._solids[bench].disabled:
				return "Bench %d isn't there." % bench
			var away: Vector3 = (scene.walker.position - at).abs()
			if away.x < TankSeats.SIZE.x * 0.5 + 0.3 and away.z < TankSeats.SIZE.z * 0.5 + 0.3:
				return "The player stands in bench %d." % bench
		if GameState.side_state[ID].stage != "plank" or not room.opening.plank.visible or room.opening._plank_solid.disabled or not _click(scene, "plank").enabled:
			return "No plank after the last bench."
		_go(scene, CircusTank.LATER.plank)
		if not _uses(scene, "plank"):
			return "At the plank the player can use %s." % scene.nearest_target()
		for spot: String in ["zaza", "winch", "pole"]:
			if not _click(scene, spot).enabled:
				return "%s can't be used any more." % spot
		return "")


## Before the quest and after it none of the new spots answers.
func test_nothing_new_gets_in_the_way() -> String:
	return await _in_room("", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		for stage: String in ["", "asked", "bar", "try", "show", "told", "done"]:
			_put(GameState.side_state[ID], stage)
			room._forget()
			_run(room, 0.1)
			for spot: String in CircusTank.LATER:
				_go(scene, CircusTank.LATER[spot])
				if _click(scene, spot).enabled or _uses(scene, spot):
					return "%s answers at \"%s\"." % [spot, stage]
			if room.opening.plank.visible or not room.opening._plank_solid.disabled:
				return "The plank lies there at \"%s\"." % stage
			for bench: int in Q.BENCHES:
				if room.opening.seats.has(bench) != (stage not in ["", "asked"]) or room.opening.seats._solids[bench].disabled == room.opening.seats.has(bench):
					return "The benches are wrong at \"%s\"." % stage
			if room.opening.seats.seated() != (stage in ["show", "told"]) and stage != "done":
				return "The guests are wrong at \"%s\"." % stage
		return "")


func test_the_plank_tips_until_the_middle_is_found() -> String:
	return await _in_room("plank", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		room.opening.lie_down()
		await _ready_watch(room)
		if not room.watch is PlankWatch:
			return "Nobody lies down."
		var watch: PlankWatch = room.watch
		_run(room, 0.1)
		if scene.walker.model.visible or not room.opening._lying.visible or not RoverController.input_blocked:
			return "The player is in two places, or walks."
		# The head end is heavier, so it is lower. The body lies toward +x.
		if room.opening.plank.rotation.z > -0.05 or not is_equal_approx(room.opening._lying.position.x, -0.6):
			return "The plank tips the wrong way."
		watch.press()
		if GameState.side_state[ID].stage != "plank" or _said(watch._caption) != Q.line("head_low"):
			return "A tipped plank counts: %s" % _said(watch._caption)
		room_tests._press(&"setpoint_down")
		if watch.cm != PlankWatch.START_CM + 1:
			return "The key slides to %d cm." % watch.cm
		# A held key keeps sliding.
		Input.action_press(&"setpoint_down")
		watch.slide_by(1)
		for i: int in 60:
			watch.tick(0.1)
		Input.action_release(&"setpoint_down")
		if watch.cm != int(Q.tune().plank_to_cm):
			return "A held key slides to %d cm." % watch.cm
		_run(room, 1.5)
		watch.press()
		if room.opening.plank.rotation.z < 0.05 or _said(watch._caption) != Q.line("feet_low"):
			return "Too far: %s" % _said(watch._caption)
		while watch.cm > 83:
			room_tests._press(&"setpoint_up")
		_run(room, 1.5)
		if absf(rad_to_deg(room.opening.plank.rotation.z)) > 2.0:
			return "The plank isn't level at 83 cm."
		room_tests._press(&"interact")
		await _frames(2)
		if GameState.side_state[ID].stage != "bar" or GameState.side_state[ID].value != 83.0:
			return "The middle: %s" % GameState.side_state[ID]
		_run(room, SwingWatch.READ_S + 0.3)
		await _frames(3)
		if room.watch != null or not scene.walker.model.visible or RoverController.input_blocked and scene.find_children("*", "SideCardUI", false, false).is_empty():
			return "The player doesn't get up again."
		return "" if not scene.find_children("*", "SideCardUI", false, false).is_empty() else "The next page doesn't come.")


## Runs until `at` seconds of the turn, and then presses the key.
func _press_at(room: CircusTankRoom, at: float) -> void:
	var turn: CatcherTurn = room.opening.turn
	while turn.t < at:
		room._process(STEP)
	room_tests._press(&"interact")
	await _frames(2)


func _catch(room: CircusTankRoom) -> void:
	var turn: CatcherTurn = room.opening.turn
	await _press_at(room, turn.next_ideal_s())
	await _press_at(room, turn.meets_s())
	_run(room, 0.1)
	await _frames(2)


func test_the_player_catches_zaza() -> String:
	return await _in_room("try", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		room.opening.climb()
		await _ready_watch(room)
		if not room.watch is CatchWatch or not RoverController.input_blocked:
			return "Nobody climbs up."
		var watch: CatchWatch = room.watch
		_run(room, 0.1)
		if scene.walker.model.visible or not room.opening._rider.visible or room._zaza.visible:
			return "Somebody is there twice."
		# Gus beats his drum once for each swing, and the player turns around on the beat.
		var turn: CatcherTurn = watch.turn
		var beats: Array[float] = []
		var last: float = room.drummer.last_s
		while turn.t < 18.0:
			room._process(STEP)
			if room.drummer.last_s != last:
				last = room.drummer.last_s
				beats.append(turn.t)
		if beats.size() != 3 or absf(beats[1] - beats[0] - CleanCatch.period_s(turn.on)) > 0.05 or absf(beats[0] - CleanCatch.FIRST_S) > 0.05:
			return "The beats come at %s." % [beats]
		# Much too early, while the player is still on the way there.
		await _press_at(room, turn.next_ideal_s() - 1.5)
		_run(room, 6.0)
		await _frames(2)
		if Q.happened(GameState.side_state[ID]) != Q.CALL_EARLY or _said(watch._caption) != Q.line("call_early"):
			return "Too early: %s, %s" % [GameState.side_state[ID], _said(watch._caption)]
		# It starts again by itself.
		_run(room, 8.0)
		if room.watch != watch or watch.turn == turn or watch.misses != 1 or watch.turn.called_s != CatcherTurn.NEVER:
			return "The next try doesn't start."
		# A good call and closed hands too soon.
		turn = watch.turn
		await _press_at(room, turn.next_ideal_s())
		await _press_at(room, turn.meets_s() - 1.0)
		_run(room, 1.2)
		await _frames(2)
		if Q.happened(GameState.side_state[ID]) != Q.HANDS_EARLY:
			return "Hands too early: %s" % GameState.side_state[ID]
		_run(room, 8.0)
		# After two misses Flip helps.
		turn = watch.turn
		while turn.t < turn.ideal_s(0) - 0.5:
			room._process(STEP)
		if _said(watch._caption) != Q.line("ready_call"):
			return "Flip doesn't help: %s" % _said(watch._caption)
		await _catch(room)
		if GameState.side_state[ID].stage != "show" or _said(watch._caption) != Q.line("caught"):
			return "The catch: %s, %s" % [GameState.side_state[ID], _said(watch._caption)]
		_run(room, 14.0)
		await _frames(3)
		if room.watch != null or not scene.walker.model.visible or not room._zaza.visible or room.opening.turn != null:
			return "The player doesn't come down."
		return "" if not scene.find_children("*", "SideCardUI", false, false).is_empty() else "The next page doesn't come.")


## The player's hands and Zaza's are in the same place when they meet.
func test_the_hands_meet() -> String:
	return await _in_room("try", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		for short: bool in [false, true]:
			_put(GameState.side_state[GusWaitsQuest.ID], "done", 0.0, GusWaitsQuest.SHORT if short else 0)
			room._put_away()
			room.opening.climb()
			await _ready_watch(room)
			await _catch(room)
			for i: int in 60:
				room._process(STEP)
				# Whatever moves by itself has to leave the arms alone.
				await _frames(2)
				for side: int in 2:
					var hers: Vector3 = room.stage.people["zaza"].transform * room.stage._poses["zaza"].palm(side)
					var near: float = minf(hers.distance_to(room.opening._rider.palm(0)), hers.distance_to(room.opening._rider.palm(1)))
					if near > 0.3:
						return "Her hand is %.2f m from the player's after %.1f s." % [near, room.opening.turn.t - room.opening.turn.meets_s()]
			room._put_away()
			await _frames(2)
		return "")


## On the plank both arms lie stretched out beside the head, and they stay there. At the sides the palms
## would be less than a meter from the soles.
func test_the_arms_are_stretched_out_on_the_plank() -> String:
	return await _in_room("plank", 0.0, 0, func(_scene: WalkAreaScene, room: CircusTankRoom) -> String:
		room.opening.lie_down()
		await _ready_watch(room)
		await _frames(5)
		var lying: PlayerFigure = room.opening._lying
		for side: int in 2:
			var from_soles: float = lying.palm(side).x - lying.position.x
			if from_soles < 1.35:
				return "A palm is %.2f m from the soles." % from_soles
		return "")


func test_one_press_is_enough_with_the_games_off() -> String:
	return await _in_room("try", 0.0, 0, func(_scene: WalkAreaScene, room: CircusTankRoom) -> String:
		MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
		if Q.line("no_hands") not in Q.card(GameState.side_state[ID]).lines:
			return "The page doesn't say that it's easier."
		room.opening.climb()
		await _ready_watch(room)
		_run(room, 3.0)
		room_tests._press(&"interact")
		_run(room, 14.0)
		await _frames(2)
		return "" if GameState.side_state[ID].stage == "show" else "It still needs timing: %s" % GameState.side_state[ID])


func test_leaving_with_a_watch_lets_the_player_walk() -> String:
	return await _in_room("plank", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		for watch: String in ["plank", "try"]:
			_put(GameState.side_state[ID], watch)
			room._forget()
			if watch == "plank":
				room.opening._hold_plank()
			else:
				room.opening.climb()
			await _ready_watch(room)
			_run(room, 0.2)
			room_tests._press(&"ui_cancel")
			await _frames(3)
			_run(room, 0.1)
			if room.watch != null or RoverController.input_blocked or not scene.walker.model.visible or room.opening.plank.rotation.z != 0.0:
				return "%s keeps the player." % watch
		room.opening.climb()
		await _ready_watch(room)
		var root: Node = scene.get_parent()
		root.remove_child(scene)
		var why: String = "The walker can't move after leaving from the bar." if RoverController.input_blocked else ""
		root.add_child(scene)
		return why)


# --- The show --------------------------------------------------------------------

func _by(who: String, what: int) -> void:
	var row: Dictionary = GameState.side_state[ID]
	var out: Dictionary = Q.new().judge(GameState, row, -float(what))
	_put(row, out.stage, out.value, out.found)
	row.by = who
	GameState.side_changed.emit()


func test_the_lanterns_open_the_show() -> String:
	return await _in_room("show", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		_run(room, 0.1)
		if not room.opening.seats.seated() or room.opening.seats.people.size() != Q.GUESTS:
			return "The seats are empty."
		if not room.opening._bruno_solid.disabled:
			return "Bruno is down already."
		await room.opening._begin_show()
		_run(room, 0.2)
		if room.act == null or room.act.shows[0] != CircusOpening.OPENING or _said(room.act.caption) != Q.line("lanterns_open"):
			return "The show doesn't begin."
		var beat: float = room.drummer.last_s
		var bruno: Node3D = room.stage.people["bruno"]
		if bruno.visible or not room.lanterns.running():
			return "Bruno comes before the lanterns."
		_run(room, CircusOpening.meets_s() - 2.0)
		if not bruno.visible or room.opening.seats.claps() or room.drummer.last_s != beat:
			return "Two seconds before the lanterns meet: Bruno %s." % bruno.visible
		_run(room, 2.0)
		# Halfway up the sides, in two lines: fifteen lanterns after 120 s.
		if absf(room.lanterns.time_s - FifteenSwingsQuest.tune().span_s) > 0.2 or not room.opening.seats.claps() or room.drummer.last_s == beat:
			return "They meet at %.1f s." % room.lanterns.time_s
		if Vector2(bruno.position.x - CircusOpening.BRUNO_AT.x, bruno.position.z - CircusOpening.BRUNO_AT.z).length() > 0.05:
			return "Bruno is at %s." % bruno.position
		_run(room, Q.tune().clap_s + 0.5)
		await _frames(3)
		_run(room, 0.1)
		if room.act != null or room.lanterns.running() or not bruno.visible or room.opening._bruno_solid.disabled:
			return "The opening doesn't end."
		var pages: Array[Node] = scene.find_children("*", "SideCardUI", false, false)
		if pages.is_empty() or Q.line("climb") not in room.opening.page(GameState.side_state[ID]).extra:
			return "Nobody says that it's the player's turn."
		# The guests see a miss and the catch.
		pages[0].queue_free()
		await _frames(2)
		room.opening.climb()
		await _ready_watch(room)
		await _catch(room)
		_run(room, 6.0)
		if GameState.side_state[ID].stage != "told" or not room.opening.seats.seated():
			return "After the catch: %s" % GameState.side_state[ID]
		return "")


## The opening can be skipped like every show.
func test_the_opening_can_be_skipped() -> String:
	return await _in_room("show", 0.0, 0, func(_scene: WalkAreaScene, room: CircusTankRoom) -> String:
		_by("friend", Q.OPENING)
		_run(room, 1.0)
		if room.act == null:
			return "A friend's opening isn't shown."
		room.act.skip.pressed.emit()
		await _frames(3)
		_run(room, 0.2)
		if room.act != null or room.lanterns.running() or not room.stage.people["bruno"].visible:
			return "Something keeps running."
		return "")


## A friend's turn is shown to everybody else: every one before the guests, and a catch in the rehearsal.
func test_friends_see_the_turn() -> String:
	return await _in_room("try", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		_by("friend", Q.HANDS_LATE)
		_run(room, 0.2)
		if room.act != null or Q.line("hands_late") not in _said(scene._hint):
			return "A missed rehearsal: %s" % _said(scene._hint)
		_by("friend", Q.CAUGHT)
		_run(room, 6.0)
		if room.act == null or room.act.shows[0] != CircusOpening.TURN + Q.CAUGHT or not room.opening._rider.visible or not room.opening._rider.model.is_visible_in_tree():
			return "The friend's catch isn't shown."
		if " is on the bar" not in _said(room.act.caption):
			return "It says %s." % _said(room.act.caption)
		_run(room, 25.0)
		if room.act != null or room.opening.turn != null or room.opening.seats.claps():
			return "It doesn't end."
		await _frames(2)
		_by("friend", Q.OPENING)
		_run(room, 25.0)
		await _frames(2)
		# Two quick misses: only the second one is worth the time.
		_by("friend", Q.CALL_EARLY)
		_by("friend", Q.CALL_LATE)
		if room._waiting.size() != 1 or room._waiting[0][0][0] != CircusOpening.TURN + Q.CALL_LATE:
			return "%d turns wait." % room._waiting.size()
		_run(room, 40.0)
		await _frames(2)
		_by("friend", Q.CAUGHT)
		_run(room, 8.0)
		if not room.opening.seats.seated():
			return "The guests leave before the catch."
		var clapped: bool = false
		for i: int in 1500:
			room._process(STEP)
			clapped = clapped or room.opening.seats.claps()
		if not clapped or room.act != null:
			return "Nobody claps for a friend."
		# The player's own turn comes only once.
		_put(GameState.side_state[ID], "try")
		room._forget()
		_by(GameState.local_player_id, Q.CAUGHT)
		_run(room, 0.5)
		return "" if room.act == null and room._waiting.is_empty() else "The player has to watch their own turn again.")


func _stands(scene: WalkAreaScene, who: String) -> bool:
	return scene.friends[who].visible


## With three players two friends can take their turns one right after the other. Each of them is gone from
## the floor only while their own turn is shown.
func test_two_friends_one_after_the_other() -> String:
	return await _in_room("show", 0.0, Q.OPENED, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		for who: String in ["ann", "bo"]:
			Net.stand(GameState, who, CircusTank.WINCH + (Vector2i.RIGHT if who == "bo" else Vector2i.LEFT))
		# Without a session nobody else is kept, so the scene mustn't look for them again.
		scene._show_friends(STEP)
		scene.set_process(false)
		_by("ann", Q.HANDS_LATE)
		_run(room, 6.0)
		if room.act == null or _stands(scene, "ann") or not _stands(scene, "bo"):
			return "Ann's turn isn't shown."
		_by("bo", Q.CAUGHT)
		_run(room, 0.5)
		if room.opening._who != "ann" or _stands(scene, "ann") or not _stands(scene, "bo"):
			return "Bo's catch changes Ann's turn."
		room.act.skip.pressed.emit()
		await _frames(3)
		if not _stands(scene, "ann"):
			return "Ann stays away."
		_run(room, 6.0)
		if room.act == null or room.opening._who != "bo" or _stands(scene, "bo") or not _stands(scene, "ann"):
			return "Bo's turn isn't shown."
		# A load in the middle of it.
		room._forget()
		await _frames(3)
		_run(room, 0.2)
		if room.act != null or not _stands(scene, "bo") or not _stands(scene, "ann") or not scene.walker.model.visible or not room._zaza.visible:
			return "Somebody stays away after a load."
		return "")


## The rehearsal has no guests. They come in when the turn is over, for the player and for a friend who sees it.
func test_guests_wait_until_the_rehearsal_is_over() -> String:
	return await _in_room("try", 0.0, 0, func(_scene: WalkAreaScene, room: CircusTankRoom) -> String:
		room.opening.climb()
		await _ready_watch(room)
		await _catch(room)
		if GameState.side_state[ID].stage != "show":
			return "No catch."
		for i: int in 1200:
			if room.watch == null:
				break
			if room.opening.seats.seated():
				return "The guests come in while the player holds her."
			room._process(STEP)
			await _frames(1)
		_run(room, 0.1)
		if room.watch != null or not room.opening.seats.seated():
			return "The guests don't come."
		_put(GameState.side_state[ID], "try")
		room._close_page(ID)
		room._forget()
		await _frames(3)
		_run(room, 0.1)
		if room.opening.seats.seated():
			return "The guests are here for a rehearsal."
		_by("friend", Q.CAUGHT)
		var seen: bool = false
		for i: int in 3000:
			room._process(STEP)
			seen = seen or room.act != null
			if seen and room.act == null:
				break
			if room.opening.seats.seated():
				return "The guests come in while the friend holds her."
		_run(room, 0.1)
		return "" if seen and room.opening.seats.seated() else "The guests don't come after a friend's catch.")


## In the last week's show the guests stay until the turn is over, although it is paid at the catch.
func test_guests_stay_for_the_weekly_show() -> String:
	return await _in_room("done", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		_run(room, 0.1)
		if not room.opening.seats.seated() or Q.line("begin") not in room.opening.page(GameState.side_state[ID]).extra:
			return "There is no show this week."
		_by("friend", Q.OPENING)
		_run(room, 25.0)
		await _frames(2)
		room.opening.climb()
		await _ready_watch(room)
		await _catch(room)
		if Q.is_due(GameState.side_state[ID]) or not room.opening.seats.seated():
			return "The guests are gone when the player has her."
		_run(room, 16.0)
		await _frames(3)
		_run(room, 0.1)
		if room.opening.seats.seated():
			return "The guests never go home."
		for page: Node in scene.find_children("*", "SideCardUI", false, false):
			page.queue_free()
		await _frames(2)
		var extra: Dictionary = room.opening.page(GameState.side_state[ID]).extra
		for key: String in [Q.line("practice"), TenSwingsQuest.line("warm"), MindTheNetQuest.line("again")]:
			if not extra.has(key):
				return "%s is missing." % key
		return "")


func test_the_plates_fit_a_phone() -> String:
	return await _in_room("plank", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		var root: Window = scene.get_tree().root
		var was: Vector2i = root.size
		var why := ""
		for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
			root.size = size
			await _frames(3)
			for stage: String in ["plank", "try"]:
				_put(GameState.side_state[ID], stage)
				room._forget()
				if stage == "plank":
					room.opening._hold_plank()
				else:
					room.opening.climb()
				await _ready_watch(room)
				room._turned = 1.0
				room._process(0.0)
				await _frames(3)
				var scale: float = root.get_stretch_transform().get_scale().y
				var plates: Array[Rect2] = []
				for plate: Node in room.watch.get_children():
					if plate is PanelContainer:
						plates.append((plate as Control).get_global_rect())
						if not root.get_visible_rect().encloses(plates[-1]):
							why = "A plate takes %s at %s." % [plates[-1], size]
				if plates.size() > 1 and plates[0].intersects(plates[1]):
					why = "The plates lie on each other at %s." % size
				for key: Node in room.watch.find_children("*", "Button", true, false):
					if size.y == 390 and (key as Button).size.y * scale < 47.9:
						why = "A key is too small."
				var points: Array[Vector3] = []
				if stage == "plank":
					for end: float in [-1.5, 0.0, 1.5]:
						points.append(room.opening.plank.to_global(Vector3(end, 0.2, 0)))
				else:
					for x: float in [-4.0, 4.0]:
						points.append(room.to_global(Vector3(x, 9.0, -2)))
						points.append(room.to_global(Vector3(x, 2.0, -2)))
				for point: Vector3 in points:
					var at: Vector2 = room.view.unproject_position(point)
					if not root.get_visible_rect().has_point(at) or plates.any(func(plate: Rect2) -> bool: return plate.has_point(at)):
						why = "%s is out of sight at %s: %s, plates %s." % [point, size, at, plates]
				room._put_away()
				await _frames(2)
		root.size = was
		await _frames(2)
		return why)
