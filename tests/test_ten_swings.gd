extends RefCounted
## "Ten Swings" (slice 1031): the readings and the sums, alone and with a guest, saves, the daily
## warm-up, and the stopwatch in the room.

const Q := preload("res://scripts/quest/ten_swings_quest.gd")
const ID: String = "ten_swings"
const HOST: String = GameState.HOST_PLAYER_ID
const First := preload("res://tests/test_barrel_case.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const Net := preload("res://tests/test_mind_the_net.gd")
const DEEDS: Array = [["step", "talk", "asked"], ["answer", -8.3, "asked"], ["answer", -7.8, "asked"], ["answer", -8.1, "ones"],
	["answer", 0.0, "ten"], ["answer", -80.4, "divide"], ["answer", 8.04, "why"], ["answer", 0.0, "heavy"], ["answer", -79.9, "both"],
	["answer", 0.0, "told"], ["step", "serve", "done"]]
var net := preload("res://tests/test_claim_coop.gd").new()
var room_tests := Net.new()


static func _put(row: Dictionary, stage: String, value: float = 0.0, found: int = 0) -> void:
	row.merge({"stage": stage, "value": value, "found": found}, true)


# --- The sums --------------------------------------------------------------------

func test_the_swing_takes_what_the_story_says() -> String:
	if absf(Q.swing_s() - 8.0) > 0.05:
		return "A gentle swing takes %.3f s." % Q.swing_s()
	var earth: float = TAU * sqrt(CatchAct.tune().swing_m / 9.81)
	if absf(earth - 4.9) > 0.05 or "4.9" not in Q.line("earth"):
		return "On Earth it is %.3f s." % earth
	# The hand is as far off as before, but that is shared by ten swings.
	for off: float in [-0.3, 0.3]:
		if absf((10.0 * Q.swing_s() + off) / 10.0 - Q.swing_s()) > 0.031:
			return "Ten swings don't help."
	return ""


func test_every_reading_ends_in_a_right_answer() -> String:
	for tenths: int in range(ceili((10 * Q.swing_s() - Q.tune().ten_off_s) * 10), floori((10 * Q.swing_s() + Q.tune().ten_off_s) * 10) + 1):
		var row: Dictionary = SideCase.EMPTY.duplicate()
		_put(row, "ten", 50000.0)
		var got: Dictionary = Q._reading(row, tenths / 10.0)
		if got.stage != "divide":
			return "%.1f s is not taken: %s" % [tenths / 10.0, got]
		_put(row, got.stage, got.value)
		if roundi(Q.ten_s(row, false) * 10) != tenths or not is_equal_approx(Q.apart_s(row), 0.5):
			return "%.1f s was written down as %.1f." % [tenths / 10.0, Q.ten_s(row, false)]
		for answer: float in [tenths / 100.0, roundi(tenths / 10.0) / 10.0]:
			if Q._slip(row, answer) != -1:
				return "%.2f is wrong after %.1f s." % [answer, tenths / 10.0]
		if Q._slip(row, tenths / 10.0) != 0 or Q._slip(row, 9.0) != 1:
			return "The wrong hint for %.1f." % (tenths / 10.0)
		_put(row, "heavy", got.value)
		var both: Dictionary = Q._reading(row, 79.9)
		_put(row, both.stage, both.value)
		if not is_equal_approx(Q.ten_s(row, true), 79.9) or roundi(Q.ten_s(row, false) * 10) != tenths:
			return "Bruno's time spoils Dell's %.1f." % (tenths / 10.0)
		if absf(row.value) > 1e6:
			return "Too large to save."
	return ""


# --- The quest -------------------------------------------------------------------

func _with_quest(body: Callable) -> String:
	return First.new()._with_farm(func(farm: Node, w: Node) -> String:
		Offers._before_ten_swings(farm)
		farm.side_quests()
		Net.stand(farm, HOST)
		return body.call(farm, w))


func test_alone_from_the_call_to_the_end() -> String:
	return First.new()._with_farm(func(farm: Node, w: Node) -> String:
		Offers._before_circus(farm)
		farm.lab_xp = farm.xp_for_level(14)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before the net is tested."
		Offers._before_ten_swings(farm)
		farm.lab_xp = farm.xp_for_level(13)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before lab 14."
		farm.lab_xp = farm.xp_for_level(14)
		farm.side_quests()
		if not Q.offered(farm):
			return "Not offered at lab 14."
		var xp: int = farm.lab_xp
		var start: float = GameClock.elapsed_days
		for deed: Array in DEEDS:
			w.in_area.erase(HOST)
			w.stand(HOST, ClaimPatch.ground(CircusFront.FRONT))
			if farm.call("side_" + deed[0], ID, deed[1]).ok:
				return "%s worked from outside." % [deed]
			# Across the ring from Zaza, where the page can come up after a reading.
			Net.stand(farm, HOST, CircusTank.IN + Vector2i.UP)
			if deed[1] is String or deed[1] >= 0.0:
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
		return "" if QuestEngine.is_done(farm, ID) and farm.lab_xp == xp + 90 else "Wrong pay: %d." % (farm.lab_xp - xp))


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
			why = "An older farm has no Ten Swings."
		copy.free()
		return why)


func test_a_bad_reading_is_free_and_says_what_it_was() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		var one: float = Q.swing_s()
		for case: Array in [["asked", 0.5, "half"], ["asked", 2.0, "other_count"], ["asked", 0.05, "between"], ["asked", 0.76, "near_one"], ["asked", 0.84, "near_one"], ["asked", 1.16, "near_one"], ["asked", 1.24, "near_one"], ["ten", 1.0, "just_one"], ["ten", 9.0, "one_short"],
				["ten", 11.0, "one_over"], ["ten", 9.86, "near_ten"], ["heavy", 10.2, "near_ten"], ["heavy", 9.5, "between"], ["heavy", 7.0, "other_count"]]:
			var row: Dictionary = farm.side_state[ID]
			_put(row, case[0], 52100.0 if case[0] == "heavy" else 0.0)
			var before: Dictionary = row.duplicate()
			var clock: float = GameClock.elapsed_days
			var seconds: float = snappedf(one * case[1], 0.1)
			var reply: Dictionary = farm.side_answer(ID, -seconds)
			var says: String = Q.line(case[2], {"s": Q.seconds_text(seconds), "n": SP811.integer(roundi(case[1]))})
			if not reply.ok or reply.line != says:
				return "%s swings at %s: %s, not %s" % [case[1], case[0], reply, says]
			row = farm.side_state[ID]
			if row.stage != before.stage or row.value != before.value or GameClock.elapsed_days != clock:
				return "A bad reading changes something."
			if bool(row.found & Q.HELP) != (case[0] != "asked" and case[2] != "near_ten"):
				return "Flip counts at the wrong time."
		return "")


## Dell's ten may be early at both ends and Bruno's late, or the other way round.
func test_the_two_times_always_look_alike() -> String:
	var ten: float = 10.0 * Q.swing_s()
	var low: float = ceilf((ten - Q.tune().ten_off_s) * 10.0) / 10.0
	var high: float = floorf((ten + Q.tune().ten_off_s) * 10.0) / 10.0
	for times: Array in [[low, high], [high, low], [low, low]]:
		for ones: float in [838178.0, 808080.0, 808180.0, 919070.0]:
			var row: Dictionary = SideCase.EMPTY.duplicate()
			_put(row, "ones", ones)
			var apart: float = Q.apart_s(row)
			for value: float in [0.0, -times[0], times[0] / 10.0, 0.0, -times[1]]:
				var out: Dictionary = Q.new().judge(null, row, value)
				_put(row, out.stage, out.value, out.found)
			if row.stage != "both":
				return "%s ends at %s." % [times, row.stage]
			var gap: float = Q.gap_s(row)
			if absf(gap - absf(times[0] - times[1]) / 10.0) > 0.001 or gap > 0.17:
				return "%s are %s s apart." % [times, gap]
			var says: String = Q.card(row).lines[1]
			var names_singles: bool = Q.seconds_text(apart) + " s apart" in says
			if names_singles != (gap > 0.0 and apart >= 2.0 * gap) or (gap == 0.0) != (says == Q.line("no_gap")):
				return "%s after singles %s s apart: %s" % [times, apart, says]
	return ""


func test_the_page_and_the_judge_see_the_same_tenths() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		for tenths: int in range(798, 808):
			for more: float in [-0.049, 0.0, 0.049]:
				_put(farm.side_state[ID], "done")
				var xp: int = farm.lab_xp
				var reply: Dictionary = farm.side_answer(ID, -(tenths / 10.0 + more))
				var shown: float = tenths / 100.0
				var good: bool = absf(shown - Q.swing_s()) <= Q.tune().warm_off_s
				var says: String = Q.line("warm_good" if good else "warm_more", {"s": Q.seconds_text(tenths / 10.0), "n": "10", "one": Q.seconds_text(shown, 2)})
				if reply.line != says or (farm.lab_xp > xp) != good:
					return "%s s: %s, not %s" % [tenths / 10.0 + more, reply, says]
		return "")


func test_zaza_can_time_all_of_it() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		farm.side_step(ID, "talk")
		for next: String in ["asked", "asked", "ones", "ten", "divide", "why", "heavy", "both"]:
			var row: Dictionary = farm.side_state[ID]
			var times_it: bool = Q.may_time(row)
			farm.side_answer(ID, -Q.zaza_s(row) if times_it else 8.03 if row.stage == "divide" else Q.RIGHT)
			if farm.side_state[ID].stage != next or (next == "ones" and Q.apart_s(farm.side_state[ID]) == 0.0):
				return "%s comes before %s." % [farm.side_state[ID], next]
		_put(farm.side_state[ID], "done")
		var xp: int = farm.lab_xp
		farm.side_answer(ID, -Q.zaza_s(farm.side_state[ID]))
		return "" if farm.lab_xp == xp + Q.tune().warm_xp else "Her warm-up doesn't count.")


func test_wrong_answers_cost_an_hour_once_and_say_why() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		for case: Array in [["ones", 838178.0, [1.0, 2.0]], ["divide", 52400.0, [80.4, 5.0]], ["why", 52400.0, [1.0, 2.0]], ["both", 52419.0, [1.0, 2.0]]]:
			_put(farm.side_state[ID], case[0], case[1])
			for i: int in 2:
				var before: float = GameClock.elapsed_days
				var said: String = Q._hint(farm.side_state[ID], i)
				for press: int in 2:
					var reply: Dictionary = farm.side_answer(ID, case[2][i])
					if reply.ok or said not in reply.line:
						return "%s at %s said %s." % [case[2][i], case[0], reply]
				if absf((GameClock.elapsed_days - before) * 24.0 - 1.0) > 1e-6:
					return "%s at %s cost %.2f hours." % [case[2][i], case[0], (GameClock.elapsed_days - before) * 24.0]
				var row: Dictionary = farm.side_state[ID]
				if said not in Q.card(row).lines or row.value != case[1]:
					return "The page forgot a reading, or why %s is wrong." % case[2][i]
				if case[0] != "divide" and Q.card(row).choices.has(case[2][i]):
					return "A wrong choice is still there."
			var right: Dictionary = farm.side_answer(ID, 8.04 if case[0] == "divide" else 0.0)
			if not right.ok:
				return "The right answer at %s got %s." % [case[0], right]
		return "")


func test_three_equal_readings_still_make_sense() -> String:
	var row: Dictionary = SideCase.EMPTY.duplicate()
	_put(row, "ones", 808080.0)
	return "" if Q.card(row).lines[0] == Q.line("all_same", {"a": "8.0"}) else Q.card(row).lines[0]


func test_no_line_keeps_a_blank() -> String:
	var row: Dictionary = SideCase.EMPTY.duplicate()
	for stage: String in [""] + Q.new().stages():
		for found: int in 8:
			_put(row, stage, {"": 0.0, "asked": 8.0 * 10, "ones": 838178.0, "ten": 50000.0, "done": 0.0}.get(stage, 52419.0), found)
			var page: Dictionary = Q.card(row)
			for line: String in page.lines:
				if "{" in line or "}" in line or line == "":
					return "%s: %s" % [stage, line]
			for caption: String in page.choices.values():
				if caption.length() > 32:
					return "Too long: " + caption
	return ""


func test_a_warm_up_pays_once_a_day() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		_put(farm.side_state[ID], "done")
		var seen: Array[String] = []
		for day: int in 3:
			seen.append(Q.warmer())
			var xp: int = farm.lab_xp
			farm.side_answer(ID, -8.6)
			farm.side_answer(ID, -12.0)
			if farm.lab_xp != xp or Q.timed_today(farm.side_state[ID]):
				return "Paid for a bad reading."
			var reply: Dictionary = farm.side_answer(ID, -40.2)
			if farm.lab_xp != xp + Q.tune().warm_xp or reply.line != Q.line("warm_good", {"s": "40.2", "n": "5", "one": "8.04"}):
				return "Five good swings: %s" % reply
			farm.side_answer(ID, -8.0)
			if farm.lab_xp != xp + Q.tune().warm_xp:
				return "Paid twice on one day."
			var why: String = _reload(farm)
			if why != "":
				return why
			GameClock.elapsed_days += 1.0
		seen.sort()
		return "" if seen == ["bruno", "dell", "flip"] else "Not everybody warms up: %s" % [seen])


func test_a_guest_plays_it_through_the_host() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_ten_swings(farm)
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
			Net.stand(farm, who)
			var reply: Variant = net._ask(guest, StringName("side_" + deed[0]), [ID, deed[1]])
			if not reply is Dictionary or not reply.ok or farm.side_state[ID].stage != deed[2]:
				return "%s got %s." % [deed, reply]
			net._host_sync.send_farm()
			if not net._both(func() -> bool: return copy.side_state == farm.side_state):
				return "The guest's book differs after %s." % [deed]
		var xp: int = farm.lab_xp
		if not net._ask(guest, &"side_answer", [ID, -80.1]).ok or farm.lab_xp != xp + Q.tune().warm_xp:
			return "A guest can't time the warm-up."
		var late: Node = net._join()
		return "" if late != null and late.commands.state.side_state[ID].stage == "done" else "A late guest missed the end.")


# --- The room --------------------------------------------------------------------

## Runs `body` in the circus tank with the quest at `stage`.
func _in_room(stage: String, value: float, body: Callable) -> String:
	return await room_tests._in_room(func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		Offers._before_ten_swings(GameState)
		GameState.side_quests()
		_put(GameState.side_state[ID], stage, value)
		room._forget()
		Net.stand(GameState, GameState.local_player_id)
		return await body.call(scene, room))


func _frames(count: int) -> void:
	await room_tests._frames(count)


## Takes the stopwatch from the page, as a player would.
func _take(scene: WalkAreaScene, room: CircusTankRoom) -> void:
	room.use("zaza")
	await _frames(2)
	var page: SideCardUI = room_tests._card(scene)
	for button: Node in page.find_children("*", "Button", true, false):
		if (button as Button).text in [Q.line("take"), Q.line("warm")]:
			(button as Button).pressed.emit()
	await _frames(4)
	if room.watch != null:
		room.watch._held_until = 0


## Dell's angle, as she is drawn.
static func _angle(room: CircusTankRoom, side: int = 0) -> float:
	return room.stage._bars[side].rotation.z


func test_the_watch_reads_what_the_swing_shows() -> String:
	return await _in_room("asked", 0.0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		await _take(scene, room)
		if room.watch == null or RoverController.input_blocked or scene._hint.visible:
			return "No stopwatch, or the walker can't walk with it."
		# Start when Dell turns round on the right, and stop when she does so again.
		var step: float = 1.0 / 60.0
		var last: float = INF
		var rising: bool = false
		var turns: int = 0
		for i: int in 4000:
			room._process(step)
			var now: float = _angle(room)
			if rising and now < last and now > 0.1:
				turns += 1
				room_tests._press(&"interact")
				if turns == 2:
					break
			rising = now > last
			last = now
		await _frames(2)
		var row: Dictionary = GameState.side_state[ID]
		if turns != 2 or Q.singles(row).size() != 1 or absf(Q.singles(row)[0] / 10.0 - Q.swing_s()) > 0.11:
			return "One swing was read as %s." % [Q.singles(row)]
		if room.watch == null or room.watch.running or "8" not in room.watch._caption.text:
			return "The watch is gone, or doesn't say what it read."
		return "")


func test_three_readings_bring_the_page_back() -> String:
	return await _in_room("asked", 0.0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		await _take(scene, room)
		for reading: int in 3:
			room.watch.start_stop.pressed.emit()
			if not room.watch.running:
				return "The button doesn't start it."
			room.watch.tick(8.0)
			room.watch.start_stop.pressed.emit()
			await _frames(1)
		if GameState.side_state[ID].stage != "ones" or Q.line("read_3", {"s": "8.0"}) != room.watch._caption.text.replace("\u00a0", " "):
			return "Three readings: %s, %s" % [GameState.side_state[ID], room.watch._caption.text]
		room.watch.tick(0.1)
		if room.watch._leaving_s <= 0.0 or not room.watch.start_stop.disabled:
			return "The watch asks for a fourth."
		room.watch.tick(SwingWatch.READ_S)
		await _frames(4)
		var page: SideCardUI = room_tests._card(scene)
		if room.watch != null or page == null or page.quest != ID:
			return "The page doesn't come back."
		page.free()
		room._turned = 0.01
		await _frames(3)
		return "" if scene.camera.current and scene.walker.camera == scene.camera and scene._hint.visible else "The view stays turned.")


## With the mini-games off nobody has to press at the right moment.
func test_one_press_is_enough_with_the_games_off() -> String:
	var kept: int = MinigameSettings.mode()
	MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
	var why: String = await _in_room("ten", 50000.0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		if Q.line("zaza_times") not in room.swing_page(GameState.side_state[ID]).lines:
			return "The page doesn't say that Zaza can do it."
		await _take(scene, room)
		if Q.line("watch_zaza") not in room.watch.start_stop.text:
			return "The button says %s." % room.watch.start_stop.text
		room_tests._press(&"interact")
		await _frames(2)
		return "" if GameState.side_state[ID].stage == "divide" and not room.watch.running else "One press leaves it at %s." % GameState.side_state[ID].stage)
	MinigameSettings.set_mode(kept)
	return why


func test_the_tries_can_still_be_watched_again() -> String:
	return await _in_room("", 0.0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		for stage: String in [""] + Q.new().stages():
			_put(GameState.side_state[ID], stage, {"": 0.0, "asked": 8081.0, "ones": 838178.0, "ten": 50000.0, "done": 0.0}.get(stage, 52419.0))
			if room.swing_page(GameState.side_state[ID]).get("extra", {}).has(MindTheNetQuest.line("again")) == (stage in Q.ASKING):
				return "Watching again is wrong at '%s'." % stage
		_put(GameState.side_state[ID], "asked")
		room.use("zaza")
		await _frames(2)
		room._watch_again(room_tests._card(scene))
		for i: int in 20:
			room._process(0.05)
			await _frames(1)
		return "" if room.act != null else "The tries don't start.")


func test_start_does_nothing_once_a_friend_has_finished_the_step() -> String:
	return await _in_room("ten", 50000.0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		await _take(scene, room)
		_put(GameState.side_state[ID], "divide", 52400.0)
		room.watch.press()  # Before the watch has looked at the quest again.
		return "" if not room.watch.running else "The watch starts for a step that is over.")


func test_a_friends_reading_puts_the_watch_away() -> String:
	return await _in_room("ten", 50000.0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		await _take(scene, room)
		room.watch.press()
		room.watch.tick(30.0)
		_put(GameState.side_state[ID], "divide", 52400.0)
		GameState.side_state[ID].by = "friend"
		GameState.side_changed.emit()
		room.watch.tick(0.1)
		if room.watch.running or room.watch._caption.text.replace("\u00a0", " ") != Q.line("friend_first"):
			return "The watch runs on, or says %s" % room.watch._caption.text
		room.watch.tick(SwingWatch.READ_S)
		await _frames(4)
		return "" if room.watch == null and room_tests._card(scene) == null else "The watch stays, or a page pops up.")


func test_keys_put_it_away_and_space_is_still_a_hop() -> String:
	return await _in_room("ten", 50000.0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		await _take(scene, room)
		room_tests._press(&"rover_till")
		if room.watch.running:
			return "A hop starts the watch."
		room_tests._press(&"interact")
		if not room.watch.running or room_tests._card(scene) != null:
			return "The key does something else."
		room_tests._press(&"ui_cancel")
		await _frames(2)
		if room.watch != null or GameState.side_state[ID].stage != "ten":
			return "It isn't put away, or a reading was sent."
		await _take(scene, room)
		room.use("zaza")
		await _frames(2)
		var page: SideCardUI = room_tests._card(scene)
		if room.watch != null or page == null:
			return "Zaza can't be asked while the watch is out."
		page.free()
		return "")


## The keys are large enough for a finger, and neither the watch nor the edge of the screen hides a swing.
func test_the_watch_fits_a_phone() -> String:
	var kept: int = MinigameSettings.mode()
	var why: String = ""
	for mode: int in [MinigameSettings.Mode.OFF, MinigameSettings.Mode.STANDARD]:
		MinigameSettings.set_mode(mode)
		why += await _fits()
	MinigameSettings.set_mode(kept)
	return why


func _fits() -> String:
	return await _in_room("heavy", 52400.0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		var root: Window = scene.get_tree().root
		var was: Vector2i = root.size
		var why := ""
		for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
			root.size = size
			await _frames(3)
			await _take(scene, room)
			room._turned = 1.0
			for i: int in 60:
				room._process(0.05)
			room.watch.say(Q.line("near_ten", {"s": "88.8"}))
			await _frames(3)
			var plate: Rect2 = room.watch.away.get_parent().get_parent().get_parent().get_global_rect()
			var pixels: float = root.get_stretch_transform().get_scale().y
			if not root.get_visible_rect().encloses(plate) or plate.size.y * pixels > size.y * 0.3:
				why = "The stopwatch takes %s of %s." % [plate, root.get_visible_rect()]
			for key: Button in [room.watch.start_stop, room.watch.away]:
				if key.size.y * pixels < (48.0 if size.y < 700 else 42.0):
					why = "%s is %.0f pixels high at %s." % [key.text, key.size.y * pixels, size]
			for i: int in 160:
				room._process(0.05)
				for bar: Node3D in room.stage._bars:
					var at: Vector2 = room.view.unproject_position(bar.to_global(Vector3.DOWN * CatchAct.tune().swing_m))
					if plate.has_point(at) or not root.get_visible_rect().has_point(at):
						why = "A swing goes out of sight at %s, %s." % [size, at]
			room._put_away()
			await _frames(3)
		root.size = was
		await _frames(2)
		return why)


func test_somebody_swings_only_when_they_are_timed() -> String:
	return await _in_room("", 0.0, func(_scene: WalkAreaScene, room: CircusTankRoom) -> String:
		for case: Array in [["", 0.0, false, true], ["ten", 0.0, true, false], ["both", 52419.0, true, true]]:
			_put(GameState.side_state[ID], case[0], case[1])
			room._forget()
			var most: Array[float] = [0.0, 0.0]
			var gap: float = 0.0
			for i: int in 170:
				room._process(0.05)
				for side: int in 2:
					most[side] = maxf(most[side], absf(_angle(room, side)))
				gap = maxf(gap, absf(_angle(room, 0) - _angle(room, 1)))
			for side: int in 2:
				if (most[side] > 0.01) != case[2 + side]:
					return "At '%s' the swings go %s." % [case[0], most]
			if case[0] == "both" and (gap > 1e-4 or absf(rad_to_deg(most[0]) - Q.tune().gentle_deg) > 0.2):
				return "They don't swing side by side: %.3f, %s" % [gap, most]
		return "")


func test_flip_counts_after_a_miscount() -> String:
	return await _in_room("ten", 50000.0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		await _take(scene, room)
		room.watch.press()
		room.watch.tick(12.5)
		if room.watch._caption.text.replace("\u00a0", " ") != Q.line("chat_ten_0"):
			return "Nobody talks: %s" % room.watch._caption.text
		room.watch.tick(9.0 * Q.swing_s() - 12.5)
		room.watch.press()
		await _frames(2)
		if not GameState.side_state[ID].found & Q.HELP:
			return "Nine swings were taken for ten."
		room.watch.press()
		for swing: int in range(1, 11):
			room.watch.tick(Q.swing_s() + 0.001)
			if room.watch._caption.text.replace("\u00a0", " ") != Q.line("aloud", {"n": str(swing)}):
				return "Flip says %s at %d." % [room.watch._caption.text, swing]
		room.watch.press()
		await _frames(2)
		return "" if GameState.side_state[ID].stage == "divide" else "Counting along doesn't get to ten.")
