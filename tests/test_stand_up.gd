extends RefCounted
## "Stand Up" (slice 1032): the readings, the winch and the sums, alone and with a guest, saves, the
## tune for every day, and the stopwatch and the winch in the room.

const Q := preload("res://scripts/quest/stand_up_quest.gd")
const ID: String = "stand_up"
const HOST: String = GameState.HOST_PLAYER_ID
const First := preload("res://tests/test_barrel_case.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const Net := preload("res://tests/test_mind_the_net.gd")
const DEEDS: Array = [["step", "talk", "asked"], ["answer", -6.8, "asked"], ["answer", -34.0, "why"], ["answer", 0.0, "rope"],
	["answer", -100006.0, "rope"], ["answer", -5.7, "rope"], ["answer", -100009.0, "rope"], ["answer", -12.0, "rule"],
	["answer", 0.0, "dream"], ["answer", 24.0, "told"], ["step", "serve", "done"]]
var net := preload("res://tests/test_claim_coop.gd").new()
var room_tests := Net.new()


static func _put(row: Dictionary, stage: String, value: float = 0.0, found: int = 0) -> void:
	row.merge({"stage": stage, "value": value, "found": found}, true)


static func _said(label: Label) -> String:
	return label.text.replace("\u00a0", " ")


# --- The sums --------------------------------------------------------------------

func test_the_lengths_take_what_the_story_says() -> String:
	for case: Array in [[6.0, "8.0"], [Q.standing_m(), "6.8"], [3.0, "5.7"], [1.5, "4.0"], [Q.dream_m(), "16"]]:
		var s: float = Q.period_s(case[0])
		if absf(s - float(case[1])) > 0.05:
			return "%.1f m takes %.2f s, not %s." % [case[0], s, case[1]]
	if not is_equal_approx(Q.length_m(Q.half_place()), 1.5) or not is_equal_approx(Q.length_m(Q.LENGTHS - 1), 1.0) or not is_equal_approx(Q.dream_m(), 24.0):
		return "The winch stops at the wrong places."
	if Q.dream_m() < CircusTankProps.TOP_M:
		return "The slowest swing would fit after all."
	return "" if Q.LENGTHS <= Q.BASE else "Two lengths are saved as one."


func test_a_careful_reading_counts_at_every_length() -> String:
	for place: int in Q.LENGTHS:
		var one: float = Q.period_s(Q.length_m(place))
		for swings: int in range(2, 9):
			for off: float in [-0.25, 0.0, 0.25]:
				var row: Dictionary = SideCase.EMPTY.duplicate()
				_put(row, "rope", 16.0 + place)
				var out: Dictionary = Q._reading(row, snappedf(one * swings + off, 0.1))
				if not int(out.value) / Q.BASE & (1 << place):
					return "%.1f m, %d swings, %.2f s off: %s" % [Q.length_m(place), swings, off, out.line]
				if (out.stage == "rule") != (place == Q.half_place()):
					return "%.1f m ends at %s." % [Q.length_m(place), out.stage]
	return ""


func test_the_book_holds_every_length_and_every_day() -> String:
	var row: Dictionary = SideCase.EMPTY.duplicate()
	_put(row, "rope", 16.0)
	for place: int in Q.LENGTHS:
		row.value = Q.new().judge(null, row, -(Q.TURN + place)).value
		if Q.place_of(row) != place or not Q.was_timed(row, 0):
			return "Turning to %d spoils the book." % place
		row.value = Q._reading(row, 4.0 * Q.period_s(Q.length_m(place))).value
		for other: int in Q.LENGTHS:
			if Q.was_timed(row, other) != (other <= place):
				return "After %d, %d is wrong." % [place, other]
	return "" if row.value < 1e6 else "Too large to save."


## What the reply calls too slow or too fast never looks like the time that is wanted.
func test_the_reply_fits_the_time_it_shows() -> String:
	for day: int in Q.tune().tunes.size() + 1:
		var row: Dictionary = SideCase.EMPTY.duplicate()
		for place: int in Q.LENGTHS:
			_put(row, "done" if day else "rope", 16.0 + place)
			GameClock.elapsed_days += 1.0 if day and place == 0 else 0.0
			var wanted: String = SP811.number(Q.period_s(Q.length_m(Q.wanted_place(row))), 1)
			for tenths: int in range(10, 500):
				var got: Dictionary = Q._reading(row, tenths / 10.0)
				var swings: int = roundi(tenths / 10.0 / Q.period_s(Q.length_m(place)))
				if swings < 1:
					continue
				var with: Dictionary = {"s": SP811.number(tenths / 10.0, 1), "n": SP811.integer(swings), "one": SP811.number(tenths / 10.0 / swings, 1), "m": SP811.number(Q.length_m(place), 1), "t": wanted}
				for key: String in ["slow", "quick"]:
					if got.line == Q.line(key, with) and with.one == wanted:
						return got.line
				for key: String in ["found", "in_tune"]:
					if got.line == Q.line(key, with) and with.one != wanted:
						return got.line
	return ""


func test_the_page_and_the_judge_see_the_same_tenths() -> String:
	for place: int in Q.LENGTHS:
		for tenths: int in range(20, 200):
			var lines: Array[String] = []
			for more: float in [-0.049, 0.0, 0.049]:
				var row: Dictionary = SideCase.EMPTY.duplicate()
				_put(row, "rope", 16.0 + place)
				lines.append(Q.new().judge(null, row, -(tenths / 10.0 + more)).line)
			if lines[0] != lines[1] or lines[2] != lines[1]:
				return "%.1f s gets %s." % [tenths / 10.0, lines]
	return ""


func test_zaza_can_time_all_of_it() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		farm.side_step(ID, "talk")
		farm.side_answer(ID, -Q.zaza_s(farm.side_state[ID]))
		if farm.side_state[ID].stage != "why":
			return "Flip's time doesn't count: %s" % farm.side_state[ID]
		for place: int in Q.LENGTHS:
			_put(farm.side_state[ID], "rope", 16.0 + place)
			farm.side_answer(ID, -Q.zaza_s(farm.side_state[ID]))
			if farm.side_state[ID].stage != ("rule" if place == Q.half_place() else "rope") or not int(farm.side_state[ID].value) & (16 << place):
				return "%.1f m doesn't count: %s" % [Q.length_m(place), farm.side_state[ID]]
		_put(farm.side_state[ID], "done", float(Q.tune_place()))
		var xp: int = farm.lab_xp
		farm.side_answer(ID, -Q.zaza_s(farm.side_state[ID]))
		return "" if farm.lab_xp == xp + Q.tune().tune_xp else "Her time for the tune doesn't count.")


func test_every_tune_can_be_set() -> String:
	var all: Array = Q.tune().tunes.duplicate()
	for i: int in all.size():
		if int(all[i]) not in range(1, Q.LENGTHS) or all[i] == all[i - 1]:
			return "Tune %d is %s." % [i, all[i]]
	return ""


# --- The quest -------------------------------------------------------------------

func _with_quest(body: Callable) -> String:
	return First.new()._with_farm(func(farm: Node, w: Node) -> String:
		Offers._before_stand_up(farm)
		farm.side_quests()
		Net.stand(farm, HOST, CircusTank.WINCH)
		return body.call(farm, w))


func test_alone_from_the_call_to_the_end() -> String:
	return First.new()._with_farm(func(farm: Node, w: Node) -> String:
		Offers._before_ten_swings(farm)
		farm.lab_xp = farm.xp_for_level(18)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before Ten Swings."
		Offers._before_stand_up(farm)
		farm.lab_xp = farm.xp_for_level(17)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before lab 18."
		farm.lab_xp = farm.xp_for_level(18)
		farm.side_quests()
		if not Q.offered(farm):
			return "Not offered at lab 18."
		var xp: int = farm.lab_xp
		var start: float = GameClock.elapsed_days
		for deed: Array in DEEDS:
			w.in_area.erase(HOST)
			w.stand(HOST, ClaimPatch.ground(CircusFront.FRONT))
			if farm.call("side_" + deed[0], ID, deed[1]).ok:
				return "%s worked from outside." % [deed]
			var winds: bool = deed[1] is float and deed[1] <= -Q.TURN
			Net.stand(farm, HOST, CircusTank.CELLS.zaza)
			if winds and farm.side_answer(ID, deed[1]).ok:
				return "The winch was turned from Zaza's place."
			if farm.side_state[ID].stage not in Q.LOOSE:
				Net.stand(farm, HOST, CircusTank.WINCH)
				if farm.side_answer(ID, -(Q.TURN + 3)).ok:
					return "The winch turns at '%s'." % farm.side_state[ID].stage
			Net.stand(farm, HOST, CircusTank.WINCH if winds else CircusTank.CELLS.zaza)
			if winds and (farm.side_answer(ID, -(Q.TURN + Q.LENGTHS)).ok or farm.side_answer(ID, -(Q.TURN + 0.5)).ok):
				return "The winch goes where it can't."
			if farm.side_state[ID].stage not in Q.TIMING and farm.side_answer(ID, -8.0).ok:
				return "A late reading was taken at %s." % farm.side_state[ID].stage
			var reply: Dictionary = farm.call("side_" + deed[0], ID, deed[1])
			if not reply.ok or reply.line == "" or farm.side_state[ID].stage != deed[2]:
				return "%s got %s at %s." % [deed, reply, farm.side_state[ID].stage]
			var why: String = _reload(farm)
			if why != "":
				return "%s: %s" % [deed, why]
		if GameClock.elapsed_days != start:
			return "Right answers cost time."
		if Q.place_of(farm.side_state[ID]) != 9 or Q.tuned_today(farm.side_state[ID]):
			return "The end moves the bag."
		return "" if QuestEngine.is_done(farm, ID) and farm.lab_xp == xp + 95 else "Wrong pay: %d." % (farm.lab_xp - xp))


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
			why = "An older farm has no Stand Up."
		copy.free()
		return why)


func test_a_reading_is_free_and_says_what_it_was() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		var flip: float = Q.standing_s()
		var three: float = Q.period_s(3.0)
		for case: Array in [["asked", 0.0, flip * 0.5, "between"], ["asked", 0.0, flip, "only_one"], ["asked", 0.0, flip * 4.0, "too_few"], ["asked", 0.0, flip * 5.0 + 0.9, "uneven"],
				["rope", 22.0, 0.3, "between"], ["rope", 22.0, three + 0.4, "uneven_one"], ["rope", 22.0, three * 2.0, "half_rope"],
				["rope", 18.0, 3.0 * Q.period_s(5.0), "slow"], ["rope", 26.0, 4.0 * Q.period_s(1.0), "quick"]]:
			var row: Dictionary = farm.side_state[ID]
			_put(row, case[0], case[1])
			var clock: float = GameClock.elapsed_days
			var seconds: float = snappedf(case[2], 0.1)
			var reply: Dictionary = farm.side_answer(ID, -seconds)
			var swings: int = 1
			var real: float = flip if case[0] == "asked" else Q.period_s(Q.length_m(int(case[1]) % 16))
			swings = maxi(1, roundi(seconds / real))
			var with: Dictionary = {"s": SP811.number(seconds, 1), "n": SP811.integer(swings), "one": SP811.number(seconds / swings, 1),
				"m": SP811.number(Q.length_m(int(case[1]) % 16), 1), "t": "4.0"}
			var says: String = TenSwingsQuest.line("between", with) if case[3] == "between" else Q.line(case[3], with)
			if not reply.ok or reply.line != says:
				return "%.1f s at %s %s: %s, not %s" % [seconds, case[0], case[1], reply, says]
			row = farm.side_state[ID]
			if row.stage != case[0] or Q.place_of(row) != int(case[1]) % 16 or GameClock.elapsed_days != clock:
				return "A reading changes something else."
			if case[0] == "rope" and Q.was_timed(row, int(case[1]) % 16) != (case[3] in ["half_rope", "slow", "quick"]):
				return "%s is written down wrongly." % case[3]
		return "")


func test_wrong_answers_cost_an_hour_once_and_say_why() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		for case: Array in [["why", 678.0, [1.0, 2.0], 0.0], ["rule", 25.0, [1.0, 2.0], 0.0], ["dream", 25.0, [12.0, 9.0], 24.4]]:
			_put(farm.side_state[ID], case[0], case[1])
			for i: int in 2:
				var before: float = GameClock.elapsed_days
				var said: String = Q.line(Q._hint(case[0], i))
				for press: int in 2:
					var reply: Dictionary = farm.side_answer(ID, case[2][i])
					if reply.ok or said not in reply.line:
						return "%s at %s said %s." % [case[2][i], case[0], reply]
				if absf((GameClock.elapsed_days - before) * 24.0 - 1.0) > 1e-6:
					return "%s at %s cost %.2f hours." % [case[2][i], case[0], (GameClock.elapsed_days - before) * 24.0]
				var row: Dictionary = farm.side_state[ID]
				if said not in Q.card(row).lines or row.value != case[1]:
					return "The page forgot a reading, or why %s is wrong." % case[2][i]
				if case[0] != "dream" and Q.card(row).choices.has(case[2][i]):
					return "A wrong choice is still there."
			var right: Dictionary = farm.side_answer(ID, case[3])
			if not right.ok:
				return "The right answer at %s got %s." % [case[0], right]
		return "")


func test_no_line_keeps_a_blank() -> String:
	var row: Dictionary = SideCase.EMPTY.duplicate()
	for stage: String in [""] + Q.new().stages():
		for found: int in 8:
			_put(row, stage, {"": 0.0, "asked": 0.0, "why": 678.0}.get(stage, 2047.0 * 16 + 9), found)
			var page: Dictionary = Q.card(row)
			for line: String in page.lines + [Q.job(row), Q.rope_text(row)]:
				if "{" in line or "}" in line or (line == "" and stage in Q.TIMING):
					return "%s: %s" % [stage, line]
			for caption: String in page.choices.values():
				if caption.length() > 32:
					return "Too long: " + caption
	return ""


func test_a_tune_pays_once_a_day() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		_put(farm.side_state[ID], "done", 9.0)
		var seen: Array[int] = []
		for day: int in 4:
			var place: int = Q.tune_place()
			seen.append(place)
			var xp: int = farm.lab_xp
			farm.side_answer(ID, -(Q.TURN + place - 1))
			farm.side_answer(ID, -2.0 * Q.period_s(Q.length_m(place - 1)))
			farm.side_answer(ID, -(Q.TURN + place))
			farm.side_answer(ID, -0.5)
			if farm.lab_xp != xp or Q.tuned_today(farm.side_state[ID]):
				return "Paid for the wrong length or a bad reading."
			var one: float = Q.period_s(Q.length_m(place))
			var reply: Dictionary = farm.side_answer(ID, -snappedf(one * 3.0, 0.1))
			if farm.lab_xp != xp + Q.tune().tune_xp or reply.line != Q.line("in_tune", {"one": SP811.number(snappedf(one * 3.0, 0.1) / 3.0, 1)}):
				return "Three good swings: %s" % reply
			farm.side_answer(ID, -(Q.TURN + place - 1))
			farm.side_answer(ID, -(Q.TURN + place))
			farm.side_answer(ID, -snappedf(one * 2.0, 0.1))
			if farm.lab_xp != xp + Q.tune().tune_xp or Q.place_of(farm.side_state[ID]) != place:
				return "Paid twice on one day, or the bag moved."
			var why: String = _reload(farm)
			if why != "":
				return why
			GameClock.elapsed_days += 1.0
		for i: int in range(1, seen.size()):
			if seen[i] == seen[i - 1]:
				return "The same tune twice: %s" % [seen]
		return "")


func test_a_guest_plays_it_through_the_host() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_stand_up(farm)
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
			var winds: bool = deed[1] is float and deed[1] <= -Q.TURN
			Net.stand(farm, who)
			if winds and net._ask(guest, &"side_answer", [ID, deed[1]]).ok:
				return "A guest turned the winch from across the ring."
			Net.stand(farm, who, CircusTank.WINCH if winds else CircusTank.CELLS.zaza)
			var reply: Variant = net._ask(guest, StringName("side_" + deed[0]), [ID, deed[1]])
			if not reply is Dictionary or not reply.ok or farm.side_state[ID].stage != deed[2]:
				return "%s got %s." % [deed, reply]
			net._host_sync.send_farm()
			if not net._both(func() -> bool: return copy.side_state == farm.side_state):
				return "The guest's book differs after %s." % [deed]
		var xp: int = farm.lab_xp
		Net.stand(farm, who, CircusTank.WINCH)
		if not net._ask(guest, &"side_answer", [ID, -(Q.TURN + Q.tune_place())]).ok:
			return "A guest can't turn the winch for the tune."
		if not net._ask(guest, &"side_answer", [ID, -snappedf(3.0 * Q.period_s(Q.length_m(Q.tune_place())), 0.1)]).ok or farm.lab_xp != xp + Q.tune().tune_xp:
			return "A guest can't set the tune."
		var late: Node = net._join()
		return "" if late != null and late.commands.state.side_state[ID] == farm.side_state[ID] else "A late guest missed the end.")


# --- The room --------------------------------------------------------------------

## Runs `body` in the circus tank with the quest at `stage`.
func _in_room(stage: String, value: float, body: Callable) -> String:
	return await room_tests._in_room(func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		Offers._before_stand_up(GameState)
		GameState.side_quests()
		_put(GameState.side_state[ID], stage, value)
		room._forget()
		_go(scene, CircusTank.WINCH)
		return await body.call(scene, room))


func _go(scene: WalkAreaScene, cell: Vector2i) -> void:
	Net.stand(GameState, GameState.local_player_id, cell)
	scene.walker.position = scene.area.cell_to_world(cell)


func _frames(count: int) -> void:
	await room_tests._frames(count)


## Takes the stopwatch from the page, as a player would.
func _take(scene: WalkAreaScene, room: CircusTankRoom) -> void:
	room.use("zaza")
	await _frames(2)
	var page: SideCardUI = room_tests._card(scene)
	for button: Node in page.find_children("*", "Button", true, false):
		if (button as Button).text == Q.line("take"):
			(button as Button).pressed.emit()
	await _frames(4)
	if room.watch != null:
		room.watch._held_until = 0


func _settle(room: CircusTankRoom) -> void:
	for i: int in 100:
		room._process(0.05)
	await _frames(1)


func test_flip_stands_on_the_bar_and_holds_the_ropes() -> String:
	return await _in_room("asked", 0.0, func(_scene: WalkAreaScene, room: CircusTankRoom) -> String:
		var most: float = 0.0
		for i: int in 160:
			room._process(0.05)
			var bar: Node3D = room.stage._bars[0]
			most = maxf(most, absf(bar.rotation.z))
			var pose: TrapezePoses = room.stage._poses["flip"]
			var feet: Vector3 = bar.transform.affine_inverse() * pose.figure.transform.origin
			if feet.distance_to(Vector3.DOWN * CatchAct.tune().bar_m) > 0.05:
				return "His feet are at %s." % feet
			for hand: int in 2:
				var palm: Vector3 = bar.transform.affine_inverse() * (pose.figure.transform * pose.palm(hand))
				if absf(palm.x) > 0.06 or absf(absf(palm.z) - CatchStage.ROPE_Z) > 0.06:
					return "A hand is at %s." % palm
			if absf(room.stage._bars[1].rotation.z) > 0.001:
				return "Bruno swings too."
		return "" if absf(rad_to_deg(most) - TenSwingsQuest.tune().gentle_deg) < 0.2 else "He swings %.1f degrees." % rad_to_deg(most))


## Counts turns of `angle` with the keys, as a player does, and gives back what the watch sent.
func _time_by_eye(room: CircusTankRoom, angle: Callable, swings: int) -> bool:
	var last: float = INF
	var rising: bool = false
	var turns: int = 0
	for i: int in 6000:
		room._process(1.0 / 60.0)
		var now: float = angle.call()
		if rising and now < last and now > 0.1:
			turns += 1
			if turns in [1, swings + 1]:
				room_tests._press(&"interact")
			if turns > swings:
				return true
		rising = now > last
		last = now
	return false


func test_the_watch_reads_what_flip_shows() -> String:
	return await _in_room("asked", 0.0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		await _take(scene, room)
		if not room.watch is RopeWatch or RoverController.input_blocked:
			return "No stopwatch, or the walker can't walk with it."
		if (room.watch as RopeWatch)._plate.visible:
			return "The winch's keys are there too early."
		if not _time_by_eye(room, func() -> float: return room.stage._bars[0].rotation.z, 5):
			return "He doesn't swing."
		await _frames(2)
		var row: Dictionary = GameState.side_state[ID]
		if row.stage != "why" or absf(row.value / 100.0 - Q.standing_s()) > 0.05:
			return "Five swings: %s" % row
		room.watch.tick(0.1)
		room.watch.tick(SwingWatch.READ_S)
		await _frames(4)
		var page: SideCardUI = room_tests._card(scene)
		if room.watch != null or page == null or page.quest != ID:
			return "The page doesn't come back."
		page.free()
		return "")


func test_the_bag_hangs_and_swings_as_the_winch_says() -> String:
	return await _in_room("rope", 16.0, func(_scene: WalkAreaScene, room: CircusTankRoom) -> String:
		room.use("winch")
		await _frames(3)
		if not room.watch is RopeWatch:
			return "The winch doesn't bring the stopwatch."
		room.watch._held_until = 0
		for place: int in [0, 6, 9, 10]:
			GameState.side_state[ID].value = float(place)
			await _settle(room)
			var bag: Node3D = room.stage._bag
			var middle: Vector3 = bag.transform * Vector3(0, CatchStage.BAG_MIDDLE_M, 0)
			var end: Vector3 = room.stage._rope.transform * Vector3.DOWN
			if absf(middle.distance_to(CatchStage.LIFT) - Q.length_m(place)) > 0.01 or not bag.visible:
				return "At %.1f m the bag hangs %.2f m down." % [Q.length_m(place), middle.distance_to(CatchStage.LIFT)]
			if end.distance_to(bag.transform * Vector3(0, CatchStage.BAG_RING_M, 0)) > 0.02:
				return "The rope doesn't reach the bag."
			if not _time_by_eye(room, func() -> float: return room.stage._rope.rotation.z, 3):
				return "The bag doesn't swing."
			await _frames(1)
			if not Q.was_timed(GameState.side_state[ID], place) and GameState.side_state[ID].stage == "rope":
				return "%.1f m by eye: %s" % [Q.length_m(place), room.watch._caption.text]
			_put(GameState.side_state[ID], "rope", float(place))
			room.watch._leaving_s = 0.0
		return "")


func test_the_keys_turn_the_winch_and_spoil_a_timing() -> String:
	return await _in_room("rope", 16.0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		await _take(scene, room)
		var watch: RopeWatch = room.watch
		if not watch.longer.disabled or watch.shorter.disabled:
			return "The longest rope can get longer."
		watch.press()
		watch.tick(3.0)
		room_tests._press(&"setpoint_down")
		await _frames(2)
		if Q.place_of(GameState.side_state[ID]) != 1:
			return "The key doesn't turn the winch."
		if watch.running or _said(watch._caption) != Q.line("changed"):
			return "The watch runs on: %s" % _said(watch._caption)
		if not watch.start_stop.disabled or not watch.shorter.disabled:
			return "Keys work while the bag is still on its way."
		watch.press()
		if watch.running:
			return "The watch starts while the bag is still on its way."
		await _settle(room)
		if watch.start_stop.disabled or _said(watch._rope) != Q.line("length", {"m": "5.5"}):
			return "It never settles, or the plate says %s." % _said(watch._rope)
		room_tests._press(&"setpoint_up")
		await _frames(2)
		if Q.place_of(GameState.side_state[ID]) != 0 or _said(watch._caption) != Q.line("turned", {"m": "6.0"}):
			return "Longer doesn't work: %s" % _said(watch._caption)
		await _settle(room)
		room_tests._press(&"rover_till")
		if watch.running:
			return "A hop starts the watch."
		# Away from the winch there is only the way to it.
		_go(scene, CircusTank.CELLS.zaza)
		watch.tick(0.1)
		if watch.shorter.visible or Q.line("walk") not in _said(watch._rope):
			return "The winch can be turned from Zaza's place."
		room_tests._press(&"setpoint_down")
		await _frames(2)
		if Q.place_of(GameState.side_state[ID]) != 0:
			return "The key works from afar."
		room_tests._press(&"ui_cancel")
		await _frames(2)
		return "" if room.watch == null else "It isn't put away.")


func test_one_press_is_enough_with_the_games_off() -> String:
	var kept: int = MinigameSettings.mode()
	MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
	var why: String = await _in_room("rope", 25.0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		if TenSwingsQuest.line("zaza_times") not in room.stand_page(GameState.side_state[ID]).lines:
			return "The page doesn't say that Zaza can do it."
		await _take(scene, room)
		await _settle(room)
		if TenSwingsQuest.line("watch_zaza") not in room.watch.start_stop.text:
			return "The button says %s." % room.watch.start_stop.text
		room_tests._press(&"interact")
		await _frames(2)
		return "" if GameState.side_state[ID].stage == "rule" and not room.watch.running else "One press leaves it at %s." % GameState.side_state[ID].stage)
	MinigameSettings.set_mode(kept)
	return why


func test_the_tries_can_still_be_watched_again() -> String:
	return await _in_room("", 0.0, func(_scene: WalkAreaScene, room: CircusTankRoom) -> String:
		for stage: String in [""] + Q.new().stages():
			_put(GameState.side_state[ID], stage, {"": 0.0, "asked": 0.0, "why": 678.0, "done": 9.0}.get(stage, 25.0))
			if room.stand_page(GameState.side_state[ID]).extra.has(MindTheNetQuest.line("again")) == (stage in Q.ASKING):
				return "Watching again is wrong at '%s'." % stage
		return "")


## The warm-up goes on while Flip's quest does, and a friend who starts that quest doesn't stop it.
func test_the_warm_up_can_be_timed_all_the_while() -> String:
	return await _in_room("", 0.0, func(_scene: WalkAreaScene, room: CircusTankRoom) -> String:
		var warm: String = TenSwingsQuest.line("warm")
		var who: String = TenSwingsQuest.warmer()
		for stage: String in [""] + Q.new().stages():
			_put(GameState.side_state[ID], stage)
			if room.stand_page(GameState.side_state[ID]).extra.has(warm) == (stage in Q.ASKING):
				return "At '%s' the warm-up is on the wrong page." % stage
		_put(GameState.side_state[ID], "")
		room._hold_watch()
		room.watch._held_until = 0
		for i: int in 120:
			room._process(0.05)
		room.watch.press()
		for stage: String in ["asked", "rope", "told"]:
			_put(GameState.side_state[ID], stage)
			for i: int in 20:
				room._process(0.05)
			if not room.watch.running or room._swingers() != [who] or not room._since.has(who):
				return "At %s the warm-up stops." % stage
		room._put_away()
		return "" if room._swingers() == ["bag"] else "Afterwards the bag doesn't swing.")


func test_a_friend_at_the_winch_stops_the_watch() -> String:
	return await _in_room("rope", 16.0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		await _take(scene, room)
		_go(scene, CircusTank.CELLS.zaza)
		room.watch.press()
		room.watch.tick(5.0)
		GameState.side_state[ID].merge({"value": 18.0, "by": "friend"}, true)
		GameState.side_changed.emit()
		room._process(0.1)
		if room.watch.running or _said(room.watch._caption) != Q.line("changed") or room.rope_settled():
			return "The watch runs on, or the bag jumps."
		await _settle(room)
		_put(GameState.side_state[ID], "rule", 25.0)
		GameState.side_changed.emit()
		room.watch.tick(0.1)
		if _said(room.watch._caption) != TenSwingsQuest.line("friend_first"):
			return "It says %s" % _said(room.watch._caption)
		room.watch.tick(SwingWatch.READ_S)
		await _frames(4)
		return "" if room.watch == null and room_tests._card(scene) == null else "The watch stays, or a page pops up.")


func test_the_winch_has_something_to_say_at_every_stage() -> String:
	return await _in_room("", 0.0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		for case: Array in [["", 0.0, "winch_idle"], ["asked", 0.0, "winch_idle"], ["told", 25.0, "winch_holds"]]:
			_put(GameState.side_state[ID], case[0], case[1])
			room._forget()
			room.use("winch")
			await _frames(3)
			if room.watch != null or CircusTank.line(case[2]).format({"m": "1.5"}) not in _said(scene._hint):
				return "At '%s' it says nothing." % case[0]
		_put(GameState.side_state[ID], "done", 9.0)
		room._forget()
		if room._swingers() == ["bag"]:
			return "The bag swings with nobody at the watch."
		room.use("winch")
		await _frames(3)
		return "" if room.watch is RopeWatch and room._swingers() == ["bag"] else "The winch can't be used for the tune.")


## The door, Zaza and the pole keep their own key prompts: the winch is the nearest only beside it.
func test_the_winch_takes_nobodys_place() -> String:
	return await _in_room("rope", 16.0, func(scene: WalkAreaScene, _room: CircusTankRoom) -> String:
		for case: Array in [[CircusTank.WINCH, "winch"], [CircusTank.CELLS.zaza, "zaza"], [CircusTank.CELLS.pole, "pole"]]:
			_go(scene, case[0])
			var hint: String = scene.nearest_target().get("hint", "")
			if CircusTank.line(case[1]) not in hint:
				return "At %s the key is for %s." % [case[1], hint]
		_go(scene, CircusTank.IN)
		return "" if CircusTank.line("winch") not in scene.nearest_target().get("hint", "") else "The winch is offered at the door.")


## The keys are large enough for a finger, and nothing hides the bag or the player at the winch.
func test_the_winch_fits_a_phone() -> String:
	return await _in_room("rope", 16.0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		var root: Window = scene.get_tree().root
		var was: Vector2i = root.size
		var why := ""
		for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
			root.size = size
			await _frames(3)
			for place: int in [0, 10]:
				_put(GameState.side_state[ID], "rope", 16.0 + place)
				room._forget()
				await _take(scene, room)
				room._turned = 1.0
				var watch: RopeWatch = room.watch
				watch.say(Q.line("uneven", {"s": "88.8", "n": "11", "one": "8.1"}))
				await _frames(3)
				var pixels: float = root.get_stretch_transform().get_scale().y
				var plates: Array[Rect2] = [watch.away.get_parent().get_parent().get_parent().get_global_rect(), watch._plate.get_global_rect()]
				for plate: Rect2 in plates:
					if not root.get_visible_rect().encloses(plate):
						why = "A plate takes %s of %s." % [plate, root.get_visible_rect()]
				for key: Button in [watch.shorter, watch.longer]:
					if key.size.y * pixels < (48.0 if size.y < 700 else 42.0):
						why = "%s is %.0f pixels high at %s." % [key.text, key.size.y * pixels, size]
				for i: int in 180:
					room._process(0.05)
					var points: Array[Vector3] = [room.stage._bag.transform * Vector3(0, CatchStage.BAG_MIDDLE_M, 0), scene.walker.global_position, scene.walker.global_position + Vector3.UP * 1.6]
					for point: Vector3 in points:
						var at: Vector2 = room.view.unproject_position(point)
						if plates[0].has_point(at) or plates[1].has_point(at) or not root.get_visible_rect().has_point(at):
							why = "%s is out of sight at %s, %.1f m." % [point, size, Q.length_m(place)]
				room._put_away()
				await _frames(3)
		root.size = was
		await _frames(2)
		return why)
