extends RefCounted
## "Gus Learns to Wait" (slice 1033): the drum, the winch and the signs, alone and with a guest, saves,
## both ways to put it right, the catch as arithmetic and on the stage, and Gus in the room.

const Q := preload("res://scripts/quest/gus_quest.gd")
const ID: String = "gus_learns_to_wait"
const HOST: String = GameState.HOST_PLAYER_ID
const First := preload("res://tests/test_barrel_case.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const Net := preload("res://tests/test_mind_the_net.gd")
const ROPES: Array = [["step", "talk", "asked"], ["answer", -9.8, "asked"], ["answer", -24.5, "why"], ["answer", 0.0, "choose"],
	["step", "play", "beat"], ["step", "talk", "choose"], ["step", "open", "cut"], ["answer", -100003.0, "cut"], ["answer", -12.6, "cut"],
	["answer", -100009.0, "cut"], ["answer", -19.6, "ready"], ["step", "play", "caught"], ["step", "serve", "done"]]
const BEAT: Array = [["step", "talk", "asked"], ["answer", -29.4, "why"], ["answer", 0.0, "choose"], ["step", "open", "cut"],
	["step", "talk", "choose"], ["step", "play", "beat"], ["answer", -19.6, "beat"], ["answer", -32.0, "ready"],
	["step", "play", "caught"], ["step", "serve", "done"]]
var net := preload("res://tests/test_claim_coop.gd").new()
var room_tests := Net.new()


static func _put(row: Dictionary, stage: String, value: float = 0.0, found: int = 0) -> void:
	row.merge({"stage": stage, "value": value, "found": found}, true)


static func _said(label: Label) -> String:
	return label.text.replace(PlayerText.NO_BREAK_SPACE, " ")


# --- The sums --------------------------------------------------------------------

## The drum fits one rope on the winch and no other, and the old ropes need 8.0 s.
func test_the_beat_fits_one_rope() -> String:
	if Q.length_m(Q.drum_place()) != 2.25 or absf(TAU * sqrt(6.0 / 9.81) - Q.tune().drum_s) > 0.05:
		return "The drum is not the old ropes on Earth."
	for place: int in Q.LENGTHS:
		var fits: bool = absf(StandUpQuest.period_s(Q.length_m(place)) - Q.tune().drum_s) < 0.1
		if fits != (place == Q.drum_place()):
			return "%.2f m takes %.2f s." % [Q.length_m(place), StandUpQuest.period_s(Q.length_m(place))]
	var short: Dictionary = CleanCatch.rig(true)
	if not is_equal_approx(short.swing_m, Q.length_m(Q.drum_place())):
		return "The short rig is %.2f m." % short.swing_m
	# Half a swing is over by the second beat, and a whole one is far from done.
	var turn: float = Q.tune().drum_s / TenSwingsQuest.swing_s()
	return "" if turn > 0.55 and turn < 0.7 else "On the second beat Bruno is at %.2f of his swing." % turn


func test_a_reading_is_free_and_says_what_it_was() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		for case: Array in [["asked", 0.0, 2.4, "between"], ["asked", 0.0, 4.9, "only_one"], ["asked", 0.0, 9.8, "too_few"],
				["cut", 3.0, 6.3, "trap"], ["cut", 9.0, 5.2, "uneven_one"], ["cut", 9.0, 2.0, "between"], ["cut", 0.0, 13.8, "slow"], ["cut", 12.0, 8.0, "quick"],
				["beat", 0.0, 19.6, "too_fast"], ["beat", 0.0, 40.0, "too_slow"], ["done", 0.0, 24.0, "too_fast"]]:
			var row: Dictionary = farm.side_state[ID]
			_put(row, case[0], case[1])
			var clock: float = GameClock.elapsed_days
			var reply: Dictionary = farm.side_answer(ID, -case[2])
			var cut: bool = case[0] == "cut"
			var signs: bool = case[0] in Q.SIGNING
			var real: float = StandUpQuest.period_s(Q.length_m(int(case[1]))) if cut else Q.tune().drum_s
			var many: int = 4 if signs else maxi(roundi(case[2] / real), 1)
			var with: Dictionary = {"s": SP811.number(case[2], 1), "n": SP811.integer(many), "one": SP811.number(case[2] / many, 1),
				"m": SP811.number(Q.length_m(int(case[1])), 2), "t": "8.0" if signs else "4.9"}
			var says: String = TenSwingsQuest.line("between", with) if cut and case[3] == "between" \
				else StandUpQuest.line(case[3], with) if case[3] in ["slow", "quick", "uneven_one"] else Q.line(case[3], with)
			if not reply.ok or reply.line != says:
				return "%.1f s at %s %s: %s, not %s" % [case[2], case[0], case[1], reply, says]
			row = farm.side_state[ID]
			if row.stage != case[0] or Q.place_of(row) != (int(case[1]) if cut else 0) or GameClock.elapsed_days != clock:
				return "A reading changes something else."
			if cut and Q.was_timed(row, int(case[1])) != (case[3] in ["trap", "slow", "quick"]):
				return "%s is written down wrongly." % case[3]
		return "")


## What the reply calls too slow, too fast or right never looks like something else.
func test_the_reply_fits_the_time_it_shows() -> String:
	for found: int in [0, Q.SHORT]:
		var row: Dictionary = SideCase.EMPTY.duplicate()
		_put(row, "done", 0.0, found)
		var wanted: String = "4.9" if found else "8.0"
		for tenths: int in range(40, 600):
			var got: Dictionary = {"line": "", "stage": "done", "value": 0.0, "found": found}
			Q._signs(row, tenths / 10.0, got)
			var with: Dictionary = {"one": SP811.number(tenths / 40.0, 1), "t": wanted}
			var good: bool = got.line == Q.line("sign_good", with)
			if got.line not in [Q.line("sign_good", with), Q.line("too_slow", with), Q.line("too_fast", with)] or (not good and with.one == wanted):
				return "%s: %s" % [with, got.line]
			if got.has("lab_xp") != good or (got.value > 0.0) != good:
				return "%s is paid wrongly." % with
	return ""


func test_the_book_holds_every_length_and_every_day() -> String:
	var row: Dictionary = SideCase.EMPTY.duplicate()
	_put(row, "cut")
	for place: int in Q.LENGTHS:
		if place == Q.drum_place():
			continue
		row.value = Q.new().judge(null, row, -(Q.TURN + place)).value
		row.value = Q.new().judge(null, row, -4.0 * StandUpQuest.period_s(Q.length_m(place))).value
		for other: int in Q.LENGTHS:
			if Q.was_timed(row, other) != (other <= place and other != Q.drum_place()) or Q.place_of(row) != place:
				return "After %d, %d is wrong." % [place, other]
	return "" if row.value < 1e6 and 60000.0 * Q.BASE < 1e6 else "Too large to save."


func test_zaza_can_do_all_of_it() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		farm.side_step(ID, "talk")
		farm.side_answer(ID, -Q.zaza_s(farm.side_state[ID]))
		if farm.side_state[ID].stage != "why":
			return "Her time for the drum doesn't count."
		for place: int in Q.LENGTHS:
			_put(farm.side_state[ID], "cut", float(place))
			farm.side_answer(ID, -Q.zaza_s(farm.side_state[ID]))
			if farm.side_state[ID].stage != ("ready" if place == Q.drum_place() else "cut") or (place != Q.drum_place() and not Q.was_timed(farm.side_state[ID], place)):
				return "%.2f m doesn't count: %s" % [Q.length_m(place), farm.side_state[ID]]
		_put(farm.side_state[ID], "beat")
		farm.side_answer(ID, -Q.zaza_s(farm.side_state[ID]))
		if farm.side_state[ID].stage != "ready":
			return "Her signs don't count."
		for found: int in [0, Q.SHORT]:
			_put(farm.side_state[ID], "done", 0.0, found)
			farm.side_answer(ID, -Q.zaza_s(farm.side_state[ID]))
			if not Q.practiced_today(farm.side_state[ID]):
				return "Her signs for today don't count."
		return "")


# --- The quest -------------------------------------------------------------------

func _with_quest(body: Callable) -> String:
	return First.new()._with_farm(func(farm: Node, w: Node) -> String:
		Offers._before_gus_waits(farm)
		farm.side_quests()
		Net.stand(farm, HOST, CircusTank.WINCH)
		return body.call(farm, w))


func test_alone_from_the_call_to_the_end_on_shorter_ropes() -> String:
	return _alone(ROPES, 4.9)


func test_alone_from_the_call_to_the_end_with_a_slower_beat() -> String:
	return _alone(BEAT, 8.0)


func _alone(deeds: Array, beat: float) -> String:
	return First.new()._with_farm(func(farm: Node, w: Node) -> String:
		Offers._before_stand_up(farm)
		farm.lab_xp = farm.xp_for_level(24)
		farm.side_quests()
		if farm.quest_state.has(ID) or Q.here(farm):
			return "Offered before Stand Up."
		Offers._before_gus_waits(farm)
		farm.lab_xp = farm.xp_for_level(23)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before lab 24."
		farm.lab_xp = farm.xp_for_level(24)
		farm.side_quests()
		if not Q.offered(farm) or not Q.here(farm):
			return "Not offered at lab 24."
		var xp: int = farm.lab_xp
		var start: float = GameClock.elapsed_days
		for deed: Array in deeds:
			w.in_area.erase(HOST)
			w.stand(HOST, ClaimPatch.ground(CircusFront.FRONT))
			if farm.call("side_" + deed[0], ID, deed[1]).ok:
				return "%s worked from outside." % [deed]
			var winds: bool = deed[1] is float and deed[1] <= -Q.TURN
			Net.stand(farm, HOST, CircusTank.GUS + Vector2i.LEFT)
			if winds and farm.side_answer(ID, deed[1]).ok:
				return "The winch was turned from Gus's drum."
			if winds:
				Net.stand(farm, HOST, CircusTank.WINCH)
				if farm.side_answer(ID, -(Q.TURN + Q.LENGTHS)).ok or farm.side_answer(ID, -(Q.TURN + 0.5)).ok:
					return "The winch goes where it can't."
			if farm.side_state[ID].stage not in ["asked", "cut"] + Q.SIGNING and farm.side_answer(ID, -24.5).ok:
				return "A late reading was taken at %s." % farm.side_state[ID].stage
			var reply: Dictionary = farm.call("side_" + deed[0], ID, deed[1])
			if not reply.ok or reply.line == "" or farm.side_state[ID].stage != deed[2]:
				return "%s got %s at %s." % [deed, reply, farm.side_state[ID].stage]
			var why: String = _reload(farm)
			if why != "":
				return "%s: %s" % [deed, why]
		if GameClock.elapsed_days != start:
			return "Right answers cost time."
		if SP811.number(Q.beat_s(farm.side_state[ID]), 1) != SP811.number(beat, 1):
			return "The show goes to %.2f s." % Q.beat_s(farm.side_state[ID])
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
			why = "An older farm has no Gus."
		copy.free()
		return why)


func test_wrong_answers_cost_an_hour_once_and_say_why() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		_put(farm.side_state[ID], "why", 490.0)
		for i: int in 2:
			var before: float = GameClock.elapsed_days
			var said: String = Q.line(Q._hint(i))
			for press: int in 2:
				var reply: Dictionary = farm.side_answer(ID, i + 1.0)
				if reply.ok or said not in reply.line:
					return "%d said %s." % [i + 1, reply]
			if absf((GameClock.elapsed_days - before) * 24.0 - 1.0) > 1e-6:
				return "%d cost %.2f hours." % [i + 1, (GameClock.elapsed_days - before) * 24.0]
			var page: Dictionary = Q.card(farm.side_state[ID])
			if said not in page.lines or farm.side_state[ID].value != 490.0 or page.choices.has(i + 1.0):
				return "The page forgot something after %d." % (i + 1)
		return "" if farm.side_answer(ID, 0.0).ok else "The right answer is refused.")


func test_no_line_keeps_a_blank() -> String:
	var row: Dictionary = SideCase.EMPTY.duplicate()
	for stage: String in [""] + Q.new().stages():
		for found: int in 16:
			_put(row, stage, {"why": 490.0, "cut": 8191.0 * 16 + 9}.get(stage, 0.0), found)
			var page: Dictionary = Q.card(row)
			for line: String in page.lines + [Q.job(row), Q.rope_text(row)]:
				if "{" in line or "}" in line or (line == "" and stage in ["asked", "cut"] + Q.SIGNING):
					return "%s: %s" % [stage, line]
			for caption: String in page.choices.values():
				if caption.length() > 32:
					return "Too long: " + caption
	return ""


func test_signs_pay_once_a_day_and_somebody_flies_each_time() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		for found: int in [0, Q.SHORT]:
			_put(farm.side_state[ID], "done", 0.0, found)
			var seen: Dictionary = {}
			for day: int in 3:
				seen[Q.flyer()] = true
				if Q.practiced_today(farm.side_state[ID]):
					return "A new day starts with signs."
				var xp: int = farm.lab_xp
				farm.side_answer(ID, -24.0)
				if farm.lab_xp != xp or Q.practiced_today(farm.side_state[ID]):
					return "Paid for bad signs."
				var was: float = farm.side_state[ID].value
				# More often than the counter goes, so that it starts again.
				for again: int in 18:
					var reply: Dictionary = farm.side_answer(ID, -snappedf(4.0 * Q.beat_s(farm.side_state[ID]), 0.1))
					if not reply.ok or farm.side_state[ID].value == was or not Q.practiced_today(farm.side_state[ID]):
						return "Good signs: %s" % reply
					was = farm.side_state[ID].value
				if farm.lab_xp != xp + Q.tune().day_xp:
					return "Paid %d on one day." % (farm.lab_xp - xp)
				var why: String = _reload(farm)
				if why != "":
					return why
				GameClock.elapsed_days += 1.0
			if seen.size() != 3:
				return "Only %s fly." % [seen.keys()]
			GameClock.elapsed_days += 1.0
		return "")


## On shorter ropes the warm-up from "Ten Swings" takes less time, and the old time is wrong then.
func test_the_warm_up_follows_the_ropes() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		for case: Array in [["", 0, 8.0], ["cut", Q.SHORT, 8.0], ["ready", Q.SHORT, 4.9], ["done", 0, 8.0], ["done", Q.SHORT, 4.9]]:
			_put(farm.side_state[ID], case[0], 0.0, case[1])
			if absf(TenSwingsQuest.warm_s(farm) - case[2]) > 0.05:
				return "At '%s' one swing takes %.2f s." % [case[0], TenSwingsQuest.warm_s(farm)]
			for five: float in [40.1, 24.5]:
				farm.side_state[TenSwingsQuest.ID].merge({"stage": "done", "value": 0.0, "wait_until": 0.0}, true)
				var xp: int = farm.lab_xp
				farm.side_answer(TenSwingsQuest.ID, -five)
				if (farm.lab_xp > xp) != (absf(five - case[2] * 5.0) < 1.0):
					return "%.1f s at '%s' is judged wrongly." % [five, case[0]]
			farm.side_state[TenSwingsQuest.ID].merge({"stage": "done", "value": 0.0, "wait_until": 0.0}, true)
			var before: int = farm.lab_xp
			farm.side_answer(TenSwingsQuest.ID, -TenSwingsQuest.zaza_s(farm.side_state[TenSwingsQuest.ID], TenSwingsQuest.warm_s(farm)))
			if farm.lab_xp == before:
				return "Zaza's own time is wrong at '%s'." % case[0]
		return "")


func test_a_guest_plays_it_through_the_host() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_gus_waits(farm)
		farm.side_quests()
		net._host_sync.send_farm()
		var copy: Node = guest.commands.state
		var who: String = copy.local_player_id
		if not net._both(func() -> bool: return copy.quest_state.has(ID)):
			return "The guest never heard of it."
		for deed: Array in ROPES:
			farm._walkers().in_area.erase(who)
			net._park(who, CircusFront.FRONT)
			if net._ask(guest, StringName("side_" + deed[0]), [ID, deed[1]]).ok:
				return "%s worked from a rover." % [deed]
			var winds: bool = deed[1] is float and deed[1] <= -Q.TURN
			Net.stand(farm, who, CircusTank.GUS + Vector2i.LEFT)
			if winds and net._ask(guest, &"side_answer", [ID, deed[1]]).ok:
				return "A guest turned the winch from across the ring."
			if winds:
				Net.stand(farm, who, CircusTank.WINCH)
			var reply: Variant = net._ask(guest, StringName("side_" + deed[0]), [ID, deed[1]])
			if not reply is Dictionary or not reply.ok or farm.side_state[ID].stage != deed[2]:
				return "%s got %s." % [deed, reply]
			net._host_sync.send_farm()
			if not net._both(func() -> bool: return copy.side_state == farm.side_state):
				return "The guest's book differs after %s." % [deed]
		var xp: int = farm.lab_xp
		if not net._ask(guest, &"side_answer", [ID, -19.6]).ok or farm.lab_xp != xp + Q.tune().day_xp:
			return "A guest can't give the signs."
		var late: Node = net._join()
		return "" if late != null and late.commands.state.side_state[ID] == farm.side_state[ID] else "A late guest missed the end.")


# --- The catch -------------------------------------------------------------------

func test_the_catch_fits_the_drum_on_both_rigs() -> String:
	for short: bool in [false, true]:
		var on: Dictionary = CleanCatch.rig(short)
		var caught: float = CleanCatch.catch_s(on)
		if absf(caught - CleanCatch.FIRST_S - (5.02 if short else 8.17)) > 0.03:
			return "The beats are %.2f s apart." % (caught - CleanCatch.FIRST_S)
		var far: float = -deg_to_rad(CatchAct.tune().swing_deg)
		for beat: float in [CleanCatch.FIRST_S, caught]:
			if absf(CleanCatch.bruno_angle(on, beat) - far) > 0.001:
				return "Bruno is at %.2f on a beat." % CleanCatch.bruno_angle(on, beat)
		if CleanCatch.leaves_s(on) < 0.0 or CleanCatch.release_s(on) < CleanCatch.leaves_s(on):
			return "The flyer leaves at %.2f." % CleanCatch.leaves_s(on)
		# Bruno's hands and the flyer's are on one line with both bodies, so the gap is an arm and a bit.
		var hands: Vector3 = CleanCatch.bruno_palms(on, far)
		var middle: Vector3 = CleanCatch.fall(on, CatchAct.meet_s())
		if absf(hands.distance_to(middle) - CatchAct.BODY_M) > 0.35:
			return "On %s ropes the flyer is %.2f m from his hands." % ["short" if short else "long", hands.distance_to(middle)]
	return ""


## Nobody jumps from one place to another, and everybody ends in the net.
func test_the_catch_moves_smoothly_into_the_net() -> String:
	for short: bool in [false, true]:
		var on: Dictionary = CleanCatch.rig(short)
		var was: Dictionary = CleanCatch.at(on, 0.0)
		var parts: Array[String] = [was.part]
		var t: float = 0.0
		while t < CleanCatch.length_s(on):
			t += 1.0 / 120.0
			var now: Dictionary = CleanCatch.at(on, t)
			# Two bodies become one weight while they take hold, which the hands make up for.
			var most: float = 0.55 if was.part == "fly" and now.part == "caught" else 0.12
			if was.at.distance_to(now.at) > most:
				return "%s ropes, %.2f s: %.2f m in one step from %s to %s." % ["Short" if short else "Long", t, was.at.distance_to(now.at), was.part, now.part]
			if absf(was.bruno - now.bruno) > 0.02:
				return "Bruno jumps at %.2f s." % t
			if now.part != parts[-1]:
				parts.append(now.part)
			was = now
		if parts != ["stand", "swing", "fly", "caught", "drop", "net"]:
			return "%s" % [parts]
		var lengths: Dictionary = CatchAct.tune()
		if absf(was.at.x) > lengths.net_x_m - 1.0 or was.at.y > CleanCatch._net_y() or was.at.y < CleanCatch._net_y() - 0.3:
			return "The flyer ends at %s." % was.at
	return ""


# --- The room --------------------------------------------------------------------

## Runs `body` in the circus tank with the quest at `stage`.
func _in_room(stage: String, value: float, found: int, body: Callable) -> String:
	return await room_tests._in_room(func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		Offers._before_gus_waits(GameState)
		GameState.side_quests()
		_put(GameState.side_state[ID], stage, value, found)
		room._forget()
		_go(scene, CircusTank.GUS + Vector2i.LEFT)
		return await body.call(scene, room))


func _go(scene: WalkAreaScene, cell: Vector2i) -> void:
	Net.stand(GameState, GameState.local_player_id, cell)
	scene.walker.position = scene.area.cell_to_world(cell)


func _frames(count: int) -> void:
	await room_tests._frames(count)


## Presses the page's key with these words.
func _choose(scene: WalkAreaScene, room: CircusTankRoom, words: String) -> void:
	room.use("gus")
	await _frames(2)
	for button: Node in room_tests._card(scene).find_children("*", "Button", true, false):
		if (button as Button).text == words:
			(button as Button).pressed.emit()
	await _frames(4)
	if room.watch != null:
		room.watch._held_until = 0


func test_gus_comes_with_his_quest() -> String:
	return await _in_room("", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		GameState.quest_state.erase(ID)
		room._forget()
		if room.drummer.figure.visible or CircusTank.line("drum") not in scene._interactions["circus:gus"][1].hint:
			return "He is here before his quest."
		room.use("gus")
		await _frames(2)
		if room_tests._card(scene) != null or CircusTank.line("drum_idle") not in _said(scene._hint):
			return "The drum alone says: %s" % _said(scene._hint)
		GameState.side_quests()
		GameState.side_changed.emit()
		await _frames(2)
		if not room.drummer.figure.visible or CircusTank.line("gus") not in scene._interactions["circus:gus"][1].hint:
			return "He doesn't come."
		for spot: String in ["gus", "zaza"]:
			room.use(spot)
			await _frames(2)
			var page: SideCardUI = room_tests._card(scene)
			if page == null or page.quest != ID:
				return "%s doesn't talk about him." % spot
			page.free()
		return "")


## He hits the drum every 4.9 s, first when Bruno is nearest to the flyers, and it can be heard.
func test_the_drum_goes_as_it_did_on_earth() -> String:
	return await _in_room("asked", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		var heard: Array[StringName] = []
		var sounds := scene.get_node(^"PlaceSounds") as PlaceSounds
		sounds.played.connect(func(sound: StringName) -> void: heard.append(sound))
		sounds._hush_s = 0.0
		var beats: Array[float] = []
		var near: float = 0.0
		for i: int in 60 * 60:
			var last: float = room.drummer.last_s
			room._process(1.0 / 60.0)
			sounds._process(1.0 / 60.0)
			if room.drummer.last_s == last:
				continue
			if beats.is_empty():
				near = room.stage._bars[1].rotation.z
			beats.append(room._time)
			if room.drummer.lift > 0.15:
				return "The stick is at %.2f on a beat." % room.drummer.lift
		if beats.size() < 10 or absf(rad_to_deg(near) + TenSwingsQuest.tune().gentle_deg) > 0.3:
			return "%d beats, the first with Bruno at %.1f degrees." % [beats.size(), rad_to_deg(near)]
		for i: int in range(1, beats.size()):
			if absf(beats[i] - beats[i - 1] - Q.tune().drum_s) > 0.03:
				return "%.2f s between two beats." % (beats[i] - beats[i - 1])
		return "" if heard.count(&"drum") == beats.size() else "Heard %d of %d." % [heard.count(&"drum"), beats.size()])


## While the player thinks, every round starts with Bruno near, and the second beat finds him on the far side.
func test_the_drum_shows_where_bruno_is() -> String:
	return await _in_room("why", 490.0, 0, func(_scene: WalkAreaScene, room: CircusTankRoom) -> String:
		room._time = 600.0
		room._forget()
		var turns: Array[float] = []
		for i: int in 60 * 70:
			var last: float = room.drummer.last_s
			room._process(1.0 / 60.0)
			if room.drummer.last_s != last:
				turns.append(rad_to_deg(room.stage._bars[1].rotation.z) / TenSwingsQuest.tune().gentle_deg)
		if turns.size() < 8:
			return "%d beats." % turns.size()
		var first: int = 0 if turns[0] < -0.9 else 1
		for i: int in range(first, turns.size()):
			if (turns[i] > -0.98) if (i - first) % 2 == 0 else (turns[i] < 0.3):
				return "Beat %d: Bruno is at %.2f." % [i, turns[i]]
		return "")


func test_the_watch_reads_the_drum() -> String:
	return await _in_room("asked", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		await _choose(scene, room, Q.line("take"))
		if not room.watch is GusWatch or RoverController.input_blocked:
			return "No stopwatch, or the walker can't walk with it."
		var beats: int = 0
		for i: int in 60 * 60:
			var last: float = room.drummer.last_s
			room._process(1.0 / 60.0)
			if room.drummer.last_s != last:
				beats += 1
				if beats in [1, 6]:
					room_tests._press(&"interact")
				if beats == 6:
					break
		await _frames(2)
		var row: Dictionary = GameState.side_state[ID]
		if row.stage != "why" or absf(row.value - 490.0) > 5.0:
			return "Five beats: %s" % row
		room.watch.tick(0.1)
		room.watch.tick(SwingWatch.READ_S)
		await _frames(4)
		var page: SideCardUI = room_tests._card(scene)
		if room.watch != null or page == null or page.quest != ID:
			return "The page doesn't come back."
		page.free()
		return "")


## Gives signs as a player does, each time Bruno is nearest to the flyers.
func _sign_by_eye(room: CircusTankRoom, signs: int) -> bool:
	var last: float = -INF
	var falling: bool = false
	var given: int = 0
	var sounds := room._scene.get_node(^"PlaceSounds") as PlaceSounds
	for i: int in 60 * 60:
		room._process(1.0 / 60.0)
		sounds._process(1.0 / 60.0)
		var now: float = room.stage._bars[1].rotation.z
		if falling and now > last:
			room_tests._press(&"interact")
			given += 1
			if given == signs:
				return true
		falling = now < last
		last = now
	return false


func test_gus_learns_from_five_signs() -> String:
	return await _in_room("beat", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		var heard: Array[StringName] = []
		var sounds := scene.get_node(^"PlaceSounds") as PlaceSounds
		sounds.played.connect(func(sound: StringName) -> void: heard.append(sound))
		sounds._hush_s = 0.0
		await _choose(scene, room, Q.line("signs"))
		var watch := room.watch as GusWatch
		if watch == null or not watch.signing() or Q.line("sign") not in watch.start_stop.text:
			return "The key isn't for signs."
		for i: int in 600:
			room._process(1.0 / 60.0)
			sounds._process(1.0 / 60.0)
		if not heard.is_empty() or room.drummer.lift < 0.95:
			return "He doesn't wait for a sign."
		if not _sign_by_eye(room, 2) or _said(watch._clock) != Q.line("signs_given", {"n": "2", "all": "5"}):
			return "Two signs: %s" % _said(watch._clock)
		# A second press right after one is the same sign.
		watch.press()
		if watch.signs != 2:
			return "A double press counts twice."
		if not _sign_by_eye(room, 3):
			return "Bruno doesn't swing."
		for i: int in 30:
			room._process(1.0 / 60.0)
			sounds._process(1.0 / 60.0)
		await _frames(2)
		var row: Dictionary = GameState.side_state[ID]
		if row.stage != "ready" or row.found & Q.SHORT or heard.count(&"drum") != 5:
			return "%s, %d beats." % [row, heard.count(&"drum")]
		return "" if Q.line("sign_learned", {"one": "8.0"}) == _said(watch._caption) else _said(watch._caption))


func test_a_sign_out_of_time_starts_the_count_again() -> String:
	return await _in_room("beat", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		await _choose(scene, room, Q.line("signs"))
		var watch := room.watch as GusWatch
		for gap: float in [0.0, 8.0, 8.3, 4.0]:
			watch.tick(gap)
			watch.press()
		if watch.signs != 1 or _said(watch._caption) != Q.line("sign_again", {"s": "4.0"}):
			return "%d signs: %s" % [watch.signs, _said(watch._caption)]
		# Even signs that are too quick are told apart only at the end.
		for i: int in 4:
			watch.tick(5.0)
			watch.press()
		await _frames(2)
		if GameState.side_state[ID].stage != "beat" or _said(watch._caption) != Q.line("too_fast", {"one": "5.0", "t": "8.0"}):
			return _said(watch._caption)
		watch.press()
		return "" if watch.signs == 1 and watch.running else "He can't be given signs again.")


func test_the_winch_finds_the_rope_for_his_beat() -> String:
	return await _in_room("cut", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		_go(scene, CircusTank.WINCH)
		room.use("winch")
		await _frames(3)
		if not room.watch is CutWatch:
			return "The winch doesn't bring the stopwatch."
		room.watch._held_until = 0
		for i: int in Q.drum_place():
			room_tests._press(&"setpoint_down")
			await _frames(2)
			for step: int in 100:
				room._process(0.05)
		var row: Dictionary = GameState.side_state[ID]
		var bag: Node3D = room.stage._bag
		if Q.place_of(row) != Q.drum_place() or absf((bag.transform * Vector3(0, CatchStage.BAG_MIDDLE_M, 0)).distance_to(CatchStage.LIFT) - 2.25) > 0.01:
			return "The bag hangs wrong at %d." % Q.place_of(row)
		room.watch.press()
		room.watch.tick(19.6)
		room.watch.press()
		await _frames(2)
		row = GameState.side_state[ID]
		if row.stage != "ready" or not row.found & Q.SHORT:
			return "%s: %s" % [row, _said(room.watch._caption)]
		room._put_away()
		room._process(0.1)
		return "" if room.stage.ropes.short else "The short ropes don't hang yet.")


## Somebody still holds the winch for the tune from "Stand Up" when a friend chooses the ropes.
func test_the_winch_is_taken_over_for_gus() -> String:
	return await _in_room("choose", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		_go(scene, CircusTank.WINCH)
		room.use("winch")
		await _frames(3)
		if not room.watch is RopeWatch or room.watch is CutWatch:
			return "The tune can't be set at 'choose'."
		_put(GameState.side_state[ID], "cut")
		GameState.side_state[ID].by = "friend"
		GameState.side_changed.emit()
		await _frames(2)
		if room.watch != null:
			return "The old watch stays."
		room.use("winch")
		await _frames(3)
		if not room.watch is CutWatch or room._swingers() != ["bag"]:
			return "The winch isn't for Gus."
		_put(GameState.side_state[ID], "choose")
		GameState.side_changed.emit()
		room.watch.tick(0.1)
		return "" if _said(room.watch._caption) == Q.line("friend_back") else _said(room.watch._caption))


func test_one_press_is_enough_with_the_games_off() -> String:
	var kept: int = MinigameSettings.mode()
	MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
	var why: String = await _in_room("beat", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		if Q.line("no_hands") not in room.gus_page(GameState.side_state[ID]).lines:
			return "The page doesn't say that Zaza can do it."
		await _choose(scene, room, Q.line("signs"))
		if Q.line("zaza_signs") not in room.watch.start_stop.text:
			return "The button says %s." % room.watch.start_stop.text
		room_tests._press(&"interact")
		await _frames(2)
		return "" if GameState.side_state[ID].stage == "ready" and not room.watch.running else "One press leaves it at %s." % GameState.side_state[ID].stage)
	MinigameSettings.set_mode(kept)
	return why


## Dell's catch and every later one is shown to everybody, and the page comes back to whoever did it.
func test_each_catch_is_shown_to_everybody() -> String:
	return await _in_room("ready", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		var me: String = GameState.local_player_id
		for case: Array in [["caught", 0.0, me], ["done", 0.0, me], ["done", 17.0, me], ["done", 18.0, "friend"]]:
			_put(GameState.side_state[ID], case[0], case[1], Q.SHORT)
			GameState.side_state[ID].by = case[2]
			GameState.side_changed.emit()
			await _frames(3)
			if case[0] == "done" and case[1] == 0.0:
				if room.act != null:
					return "Clapping starts another catch."
				continue
			var who: String = "dell" if case[0] == "caught" else Q.flyer()
			if room.act == null or room.act.shows != [CircusTankRoom.CATCH + CircusTankRoom.FLYERS.find(who)]:
				return "%s shows nothing." % [case]
			var beats: int = 0
			while room.act != null and room.act.t < CleanCatch.length_s(room.stage.ropes):
				var last: float = room.drummer.last_s
				room._process(0.02)
				beats += int(room.drummer.last_s != last)
			if beats != 2:
				return "%d beats in one catch." % beats
			if not room.stage.ropes.short:
				return "They fly on the long ropes."
			room.act.t = 99.0
			await _frames(4)
			var page: SideCardUI = room_tests._card(scene)
			if room.act != null or (page != null) != (case[2] == me) or (page != null and page.quest != ID):
				return "%s ends wrong." % [case]
			if page != null:
				page.free()
		await _choose(scene, room, Q.line("see_again"))
		return "" if room.act != null and room.act.shows[0] >= CircusTankRoom.CATCH else "It can't be seen again.")


## On both rigs the two hold each other's hands from the catch until Bruno lets go.
func test_bruno_has_her_by_the_hands() -> String:
	return await _in_room("caught", 0.0, 0, func(_scene: WalkAreaScene, room: CircusTankRoom) -> String:
		for short: bool in [false, true]:
			room.stage.hang_ropes(short)
			var on: Dictionary = room.stage.ropes
			for who: String in CircusTankRoom.FLYERS:
				for share: float in [0.1, 0.5, 0.95]:
					var t: float = lerpf(CleanCatch.catch_s(on) + CleanCatch.GRIP_S, CleanCatch.drop_s(on), share)
					room.stage.show_catch(who, t)
					for hand: int in 2:
						var nearest: float = INF
						for other: int in 2:
							nearest = minf(nearest, _palm(room, who, hand).distance_to(_palm(room, "bruno", other)))
						if nearest > 0.16:
							return "%s on %s ropes, %.1f: a hand is %.2f m off." % [who, "short" if short else "long", share, nearest]
				# Nobody jumps while the two take hold.
				var figure: Node3D = room.stage._poses[who].figure
				var was := Vector3.INF
				for i: int in 120:
					room.stage.show_catch(who, CleanCatch.catch_s(on) + (i - 60) / 120.0)
					if was != Vector3.INF and figure.position.distance_to(was) > 0.15:
						return "%s on %s ropes, step %d: %.2f m in one step." % [who, "short" if short else "long", i, figure.position.distance_to(was)]
					was = figure.position
		return "")


func _palm(room: CircusTankRoom, who: String, hand: int) -> Vector3:
	var pose: TrapezePoses = room.stage._poses[who]
	return pose.figure.global_transform * pose.palm(hand)


func test_gus_takes_nobodys_place() -> String:
	return await _in_room("asked", 0.0, 0, func(scene: WalkAreaScene, _room: CircusTankRoom) -> String:
		for case: Array in [[CircusTank.GUS + Vector2i.LEFT, "gus"], [CircusTank.WINCH, "winch"], [CircusTank.CELLS.zaza, "zaza"], [CircusTank.CELLS.pole, "pole"]]:
			_go(scene, case[0])
			var hint: String = scene.nearest_target().get("hint", "")
			if CircusTank.line(case[1]) not in hint:
				return "At %s the key is for %s." % [case[1], hint]
		_go(scene, CircusTank.IN)
		return "" if CircusTank.line("gus") not in scene.nearest_target().get("hint", "") else "Gus is offered at the door.")


## The key for the signs is large enough for a finger, and Bruno stays in sight on a phone.
func test_the_signs_fit_a_phone() -> String:
	return await _in_room("beat", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		var root: Window = scene.get_tree().root
		var was: Vector2i = root.size
		var why := ""
		for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
			root.size = size
			await _frames(3)
			await _choose(scene, room, Q.line("signs"))
			room._turned = 1.0
			room.watch.say(Q.line("sign_again", {"s": "88.8"}))
			await _frames(3)
			var plate: Rect2 = room.watch.away.get_parent().get_parent().get_parent().get_global_rect()
			if not root.get_visible_rect().encloses(plate):
				why = "The plate takes %s of %s." % [plate, root.get_visible_rect()]
			if size.y == 390 and room.watch.start_stop.size.y * root.get_stretch_transform().get_scale().y < 47.9:
				why = "The key is too small at %s." % size
			for i: int in 180:
				room._process(0.05)
				var at: Vector2 = room.view.unproject_position(room.stage.people.bruno.global_position)
				if plate.has_point(at) or not root.get_visible_rect().has_point(at):
					why = "Bruno is out of sight at %s." % size
			room._put_away()
			await _frames(3)
		root.size = was
		await _frames(2)
		return why)
