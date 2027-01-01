extends RefCounted
## "Fifteen Swings" (slice 1034): the ropes as arithmetic, cutting, the run with three lanterns, the signs
## for all fifteen, alone and with a guest, saves, and the lanterns in the room.

const Q := preload("res://scripts/quest/fifteen_swings_quest.gd")
const ID: String = "fifteen_swings"
const HOST: String = GameState.HOST_PLAYER_ID
const First := preload("res://tests/test_barrel_case.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const Net := preload("res://tests/test_mind_the_net.gd")
## The whole way, with a first pair of ropes that is wrong.
const DEEDS: Array = [["step", "talk", "asked"], ["answer", 4.14, "cut"], ["answer", -115161.0, "cut"], ["answer", -108381.0, "cut"],
	["step", "play", "swing"], ["step", "talk", "cut"], ["answer", -108280.0, "cut"], ["step", "play", "swing"],
	["step", "open", "all"], ["answer", -300000.0, "all"], ["answer", -45.0, "all"], ["answer", -30.4, "all"], ["answer", -59.3, "all"],
	["answer", -300000.0, "all"], ["answer", -120.9, "all"], ["answer", -90.0, "why"], ["answer", 0.0, "told"], ["step", "serve", "done"]]
var net := preload("res://tests/test_claim_coop.gd").new()
var room_tests := Net.new()


static func _put(row: Dictionary, stage: String, value: float = 0.0, found: int = 0) -> void:
	row.merge({"stage": stage, "value": value, "found": found}, true)


static func _said(label: Label) -> String:
	return label.text.replace(PlayerText.NO_BREAK_SPACE, " ")


# --- The sums --------------------------------------------------------------------

func test_the_ropes_make_15_to_29_swings() -> String:
	if Q.swings(1) != 15 or Q.swings(8) != 22 or Q.swings(15) != 29:
		return "The lanterns make other numbers of swings."
	if absf(Q.rope_m(1) - 5.98) > 0.01 or absf(Q.rope_m(8) - 2.78) > 0.01 or absf(Q.rope_m(15) - 1.60) > 0.01:
		return "The ropes are %.2f, %.2f and %.2f m." % [Q.rope_m(1), Q.rope_m(8), Q.rope_m(15)]
	# What the page teaches leads to ropes that fit, also when it is rounded on the way.
	for lantern: int in Q.TO_CUT:
		var one: float = snappedf(120.0 / Q.swings(lantern), 0.01)
		if not Q.fits(lantern, snappedf(6.0 * pow(one / 8.0, 2), 0.01)):
			return "Lantern %d doesn't fit by the rule on the page." % lantern
	# Halfway between the two ropes, and halfway by the swings' time, both don't.
	for trap: float in [3.81, 3.0, 3.11, 2.7, 2.9]:
		if Q.fits(Q.MIDDLE, trap):
			return "%.2f m passes for the middle lantern." % trap
	return "" if not Q.fits(Q.LAST, 1.55) and not Q.fits(Q.LAST, 1.67) else "The last rope may be anything."


## At every sign all lanterns are at an end or in the middle, and never in between.
func test_the_lanterns_stand_in_lines_only_at_the_signs() -> String:
	var all: Dictionary = Q.tune()
	for tenth: int in range(1, 1201):
		var t: float = tenth / 10.0
		var places: Array[float] = []
		for lantern: int in range(1, Q.LANTERNS + 1):
			places.append(cos(TAU * t / Q.swing_s(lantern)))
		# Straight lines: everybody is at an end or in the middle.
		var straight: bool = places.all(func(x: float) -> bool: return absf(x) < 0.1 or absf(x) > 0.995)
		var near: bool = all.signs.any(func(at: float) -> bool: return absf(at - t) < 0.15)
		if straight and not near:
			return "They look straight after %.1f s." % t
		if t in all.signs and not straight:
			return "They aren't straight after %.1f s: %s" % [t, places]
	for lantern: int in range(1, Q.LANTERNS + 1):
		var red: bool = Q.swings(lantern) % 2 == 1
		if (cos(TAU * 60.0 / Q.swing_s(lantern)) < 0.0) != red or (LanternRow.PAPER[Q.swings(lantern) % 4] == CatchStage.RED) != red:
			return "Lantern %d has the wrong color for its side." % lantern
	return ""


func test_each_sign_is_heard_as_what_it_was() -> String:
	for case: Array in [[30.0, 0, "sign_three", 1], [60.9, 0, "sign_two", 2], [91.0, 0, "sign_three", 4], [119.0, 0, "sign_line", 8],
			[28.0, 0, "early", 0], [32.5, 0, "late", 0], [45.0, 0, "not_now", 0], [2.0, 0, "not_now", 0], [60.0, 2, "had_it", 2], [123.0, 0, "late", 0]]:
		var row: Dictionary = SideCase.EMPTY.duplicate()
		_put(row, "all", 3.0, case[1] * Q.SIGN)
		var out: Dictionary = Q.new().judge(null, row, -case[0])
		if out.line != Q.line(case[2]) or out.found != case[3] * Q.SIGN or out.stage != "all" or out.value != 3.0:
			return "%.1f s: %s" % [case[0], out]
	return ""


## The lanterns also stand in lines at other times, with some of them partway. Gus says what is missing then, not
## that there are no lines.
func test_other_lines_are_not_called_crooked() -> String:
	for case: Array in [[24.0, 3], [40.0, 2], [72.0, 3], [80.0, 2]]:
		var lines: Array[float] = []
		for lantern: int in range(1, Q.LANTERNS + 1):
			var place: float = snappedf(cos(TAU * case[0] / Q.swing_s(lantern)), 0.01)
			if not place in lines:
				lines.append(place)
		if lines.size() != case[1] or lines.all(func(x: float) -> bool: return absf(x) < 0.1 or absf(x) > 0.995):
			return "After %.0f s they hang at %s." % [case[0], lines]
		var row: Dictionary = SideCase.EMPTY.duplicate()
		_put(row, "all", 3.0)
		var said: String = Q.new().judge(null, row, -case[0]).line
		if said != Q.line("not_now") or not said.contains("at an end or in the middle") or said.contains("aren't in straight lines"):
			return "After %.0f s Gus says: %s" % [case[0], said]
	return ""


## The next try begins shortly before the first sign that was missed.
func test_the_next_try_starts_near_the_missed_sign() -> String:
	for case: Array in [[0, 0.0, 123.0], [1, 45.0, 123.0], [3, 75.0, 123.0], [7, 105.0, 123.0], [11, 75.0, 93.0], [14, 15.0, 33.0]]:
		var row: Dictionary = SideCase.EMPTY.duplicate()
		_put(row, "all", 1.0, case[0] * Q.SIGN)
		if Q.run_of(row) != Vector2(case[1], case[2]):
			return "With %d: %s" % [case[0], Q.run_of(row)]
	return ""


# --- The quest -------------------------------------------------------------------

func _with_quest(body: Callable) -> String:
	return First.new()._with_farm(func(farm: Node, w: Node) -> String:
		Offers._before_fifteen_swings(farm)
		farm.side_quests()
		Net.stand(farm, HOST, CircusTank.WINCH)
		return body.call(farm, w))


func test_alone_from_the_call_to_the_end() -> String:
	return First.new()._with_farm(func(farm: Node, w: Node) -> String:
		Offers._before_gus_waits(farm)
		farm.lab_xp = farm.xp_for_level(30)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before Gus has learned to wait."
		Offers._before_fifteen_swings(farm)
		farm.lab_xp = farm.xp_for_level(29)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before lab 30."
		farm.lab_xp = farm.xp_for_level(30)
		farm.side_quests()
		if not Q.offered(farm):
			return "Not offered at lab 30."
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
			why = "An older farm has no lanterns."
		copy.free()
		return why)


func test_what_does_not_belong_is_refused() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		for case: Array in [["cut", 0.0, "answer", -108280.0], ["cut", 0.0, "answer", -115049.0], ["cut", 0.0, "answer", -115801.0], ["cut", 0.0, "answer", -115161.5],
				["cut", 161000.0, "answer", -115161.0], ["cut", 161000.0, "answer", -101200.0], ["cut", 161280.0, "answer", -108280.0], ["cut", 161000.0, "step", "play"],
				["cut", 161280.0, "answer", -100500.0], ["cut", 0.0, "answer", -100500.0], ["cut", 0.0, "answer", 4.14], ["cut", 0.0, "answer", -30.0], ["cut", 0.0, "answer", -300000.0], ["swing", 161280.0, "step", "talk"],
				["swing", 161381.0, "step", "open"], ["swing", 161280.0, "answer", -115161.0], ["asked", 0.0, "answer", -30.0], ["asked", 0.0, "answer", -300000.0],
				["why", 0.0, "answer", 3.0], ["why", 0.0, "answer", 0.5], ["all", 0.0, "answer", 30.0], ["all", 0.0, "step", "open"], ["told", 0.0, "answer", 0.0]]:
			_put(farm.side_state[ID], case[0], case[1])
			var before: Dictionary = farm.side_state[ID].duplicate()
			if farm.call("side_" + case[2], ID, case[3]).ok or farm.side_state[ID] != before:
				return "%s was taken." % [case]
		return "")


## Only the rope that doesn't fit has to be cut again.
func test_a_rope_that_fits_stays_up() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		for case: Array in [[161381.0, 161000.0, 8], [240280.0, 280.0, 15], [240381.0, 0.0, 15]]:
			_put(farm.side_state[ID], "swing", case[0])
			farm.side_step(ID, "talk")
			if farm.side_state[ID].value != case[1] or Q.next_cut(farm.side_state[ID]) != case[2]:
				return "%d leaves %s." % [int(case[0]), farm.side_state[ID]]
		return "")


func test_the_photo_page_says_what_is_wrong() -> String:
	var row: Dictionary = SideCase.EMPTY.duplicate()
	for case: Array in [[161280.0, "last_fits", "middle_fits"], [240280.0, "last_long", "middle_fits"], [120200.0, "last_short", "middle_short"],
			[161381.0, "last_fits", "middle_halfway"], [161330.0, "last_fits", "middle_long"]]:
		_put(row, "swing", case[0])
		var page: Dictionary = Q.card(row)
		for i: int in 2:
			var lantern: int = Q.TO_CUT[i]
			var meters: float = Q.cut_m(row, lantern)
			var says: String = Q.line(case[i + 1], {"m": SP811.number(meters, 2), "n": SP811.number(Q.made(meters), 1), "all": SP811.integer(Q.swings(lantern))})
			if says not in page.lines:
				return "%s misses: %s" % [page.lines, says]
			# Nobody reads that 29.0 swings are wrong.
			if (SP811.number(Q.made(meters), 1) == "%d.0" % Q.swings(lantern)) and not Q.fits(lantern, meters):
				return "%.2f m looks right." % meters
		if page.choices.has("open") != (case[0] == 161280.0):
			return "%s offers %s." % [case, page.choices]
	return ""


func test_wrong_answers_cost_an_hour_once_and_say_why() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		for case: Array in [["asked", 0.24, 0], ["asked", 8.0, 1], ["asked", 5.0, 2], ["why", 1.0, 0], ["why", 2.0, 1]]:
			_put(farm.side_state[ID], case[0])
			var before: float = GameClock.elapsed_days
			var said: String = Q.line(Q._hint(case[0], case[2]))
			for press: int in 2:
				var reply: Dictionary = farm.side_answer(ID, case[1])
				if reply.ok or said not in reply.line:
					return "%s said %s." % [case, reply]
			if absf((GameClock.elapsed_days - before) * 24.0 - 1.0) > 1e-6:
				return "%s cost %.2f hours." % [case, (GameClock.elapsed_days - before) * 24.0]
			var page: Dictionary = Q.card(farm.side_state[ID])
			if said not in page.lines or page.choices.has(case[1]):
				return "The page forgot something after %s." % [case]
		return "")


func test_gus_practices_once_a_day() -> String:
	return _with_quest(func(farm: Node, _w: Node) -> String:
		_put(farm.side_state[ID], "done")
		for day: int in 3:
			var xp: int = farm.lab_xp
			for again: int in 5:
				var was: int = int(farm.side_state[ID].value) % Q.TIMES
				if not farm.side_answer(ID, -Q.LET_GO).ok or int(farm.side_state[ID].value) % Q.TIMES == was or Q.given(farm.side_state[ID]) != 0:
					return "The lanterns don't go: %s" % farm.side_state[ID]
				if Q.practiced_today(farm.side_state[ID]) != (again > 0):
					return "Letting go changes what was paid."
				farm.side_answer(ID, -90.0)
				farm.side_answer(ID, -30.0)
				farm.side_answer(ID, -30.0)
				if Q.given(farm.side_state[ID]) != 1 or (farm.lab_xp > xp) != (again > 0):
					return "One sign: %s" % farm.side_state[ID]
				var reply: Dictionary = farm.side_answer(ID, -60.0)
				if reply.line != Q.line("practice_done" if again == 0 else "sign_two") or farm.lab_xp != xp + Q.tune().day_xp:
					return "Both signs: %s, %d XP" % [reply, farm.lab_xp - xp]
			var why: String = _reload(farm)
			if why != "":
				return why
			GameClock.elapsed_days += 1.0
			if Q.given(farm.side_state[ID]) != 0 or Q.practiced_today(farm.side_state[ID]):
				return "Yesterday's signs count today."
		return "" if 30000.0 * Q.BASE < 1e6 else "Too large to save.")


func test_no_line_keeps_a_blank() -> String:
	var row: Dictionary = SideCase.EMPTY.duplicate()
	for stage: String in [""] + Q.new().stages():
		for value: float in [0.0, 161000.0, 161280.0, 161381.0]:
			for found: int in ([0, 14] if stage == "asked" else [0, 6] if stage == "why" else [0, 16, 112] if stage == "all" else [0]):
				_put(row, stage, value, found)
				var page: Dictionary = Q.card(row)
				for line: String in page.lines:
					if "{" in line or line == "":
						return "%s: %s" % [stage, line]
				for caption: String in page.choices.values():
					if caption.length() > 32:
						return "Too long: " + caption
	return ""


func test_a_guest_plays_it_through_the_host() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_fifteen_swings(farm)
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
		# The day's XP is for the farm, whoever gives the signs.
		var xp: int = farm.lab_xp
		for person: String in [who, HOST]:
			Net.stand(farm, person, CircusTank.WINCH)
			for deed: float in [-Q.LET_GO, -30.0, -60.0]:
				var reply: Variant = net._ask(guest, &"side_answer", [ID, deed]) if person == who else farm.side_answer(ID, deed)
				if not reply is Dictionary or not reply.ok:
					return "%s's sign got %s." % [person, reply]
			if farm.lab_xp != xp + Q.tune().day_xp:
				return "After %s: %d XP" % [person, farm.lab_xp - xp]
		net._host_sync.send_farm()
		if not net._both(func() -> bool: return copy.side_state == farm.side_state):
			return "The guest's book differs after the practice."
		var late: Node = net._join()
		return "" if late != null and late.commands.state.side_state[ID] == farm.side_state[ID] else "A late guest missed the end.")


# --- The room --------------------------------------------------------------------

func _in_room(stage: String, value: float, found: int, body: Callable) -> String:
	return await room_tests._in_room(func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		Offers._before_fifteen_swings(GameState)
		GameState.side_quests()
		if stage == "done":
			Offers._done(GameState, ID)
		_put(GameState.side_state[ID], stage, value, found)
		room._forget()
		_go(scene, CircusTank.WINCH)
		return await body.call(scene, room))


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
		room._process(1.0 / 60.0)


func test_the_rope_is_as_long_as_the_way_from_the_winch() -> String:
	return await _in_room("cut", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		room.use("winch")
		await _ready_watch(room)
		var watch := room.watch as RopeCutWatch
		if watch == null or RoverController.input_blocked:
			return "No rope, or the walker can't walk with it."
		for meters: float in [1.0, 3.0, 6.5]:
			scene.walker.position = CatchStage.WINCH + Vector3(meters, 0, 0)
			room._process(0.01)
			if absi(watch.length_cm() - roundi(meters * 100.0)) > 1 or SP811.number(meters, 2) not in _said(watch._clock):
				return "%.1f m away it reads %s." % [meters, _said(watch._clock)]
			var end: Vector3 = room._pulled.transform * Vector3.DOWN
			if not room._pulled.visible or end.distance_to(scene.walker.position + Vector3.UP * CircusTankRoom.PULLED_TO_M) > 0.02:
				return "The rope ends at %s." % end
		scene.walker.position = CatchStage.WINCH + Vector3(1.55, 0, 0)
		for i: int in 6:
			room_tests._press(&"setpoint_up")
		if watch.length_cm() != 161 or room.lanterns._lanterns[Q.LAST].visible:
			return "Six presses make %d cm." % watch.length_cm()
		room_tests._press(&"interact")
		await _frames(2)
		if Q.cut_m(GameState.side_state[ID], Q.LAST) != 1.61 or not room.lanterns._lanterns[Q.LAST].visible or watch.trim_cm != 0:
			return "The cut: %s" % GameState.side_state[ID]
		if absf(room.lanterns._lanterns[Q.LAST].get_node(^"Paper").position.y + 1.61) > 0.001:
			return "The lantern hangs somewhere else."
		watch.say("", 0.0)
		watch._show()
		if _said(watch._caption) != Q.line("job_cut_middle"):
			return "It asks for: %s" % _said(watch._caption)
		scene.walker.position = CatchStage.WINCH + Vector3(2.8, 0, 0)
		room_tests._press(&"interact")
		await _frames(2)
		room.watch.tick(0.1)
		room.watch.tick(SwingWatch.READ_S)
		await _frames(2)
		if room.watch != null or Q.line("go_to_pole") not in _said(scene._hint) or Q.line("pole") not in scene._interactions["circus:pole"][1].hint:
			return "After both ropes: %s" % _said(scene._hint)
		return "")


## A held key goes on by itself, and nothing gets longer than the winch can give.
func test_a_held_key_gives_more_rope() -> String:
	return await _in_room("cut", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		room.use("winch")
		await _ready_watch(room)
		var watch := room.watch as RopeCutWatch
		scene.walker.position = CatchStage.WINCH + Vector3(7.9, 0, 0)
		Input.action_press(&"setpoint_up")
		watch.turn(1)
		for i: int in 30:
			watch.tick(0.05)
		Input.action_release(&"setpoint_up")
		var most: int = watch.length_cm()
		watch.tick(0.5)
		if most != 800 or watch.length_cm() != 800:
			return "It gives %d cm." % most
		watch.turn(-1)
		watch.tick(1.0)
		return "" if watch.length_cm() == 799 else "One less than the most is %d." % watch.length_cm())


func test_three_lanterns_swing_until_the_photo() -> String:
	return await _in_room("cut", 161381.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		_go(scene, CircusTank.CELLS.pole)
		room.use("pole")
		await _ready_watch(room)
		var row: LanternRow = room.lanterns
		if GameState.side_state[ID].stage != "swing" or not room.watch is LanternWatch or not row.running():
			return "They don't swing: %s" % GameState.side_state[ID]
		while row.time_s < 60.0:
			room._process(1.0 / 60.0)
			for lantern: int in [1, 8, 15]:
				var wanted: float = deg_to_rad(TenSwingsQuest.tune().gentle_deg) * cos(TAU * row.time_s / StandUpQuest.period_s(Q.hung(GameState.side_state[ID])[lantern]))
				if row.time_s > 0.0 and absf(row._lanterns[lantern].rotation.z - wanted) > 0.001:
					return "Lantern %d is somewhere else after %.1f s." % [lantern, row.time_s]
		room_tests._press(&"interact")
		if row.time_s != Q.tune().skip_s:
			return "The key goes to %.1f s." % row.time_s
		_run(room, 120.5 - row.time_s)
		var wide: float = deg_to_rad(TenSwingsQuest.tune().gentle_deg)
		if not row.in_photo() or absf(row.angle(15) - row.angle(1)) * 1.61 > 0.06 or row.angle(8) > wide * 0.6 or "120.0" not in _said(room.watch._clock):
			return "The photo shows %.3f and %.3f at %s." % [row.angle(15), row.angle(8), _said(room.watch._clock)]
		_run(room, 4.0)
		await _frames(4)
		var page: SideCardUI = room_tests._card(scene)
		if room.watch != null or page == null or page.quest != ID or row.running():
			return "The page doesn't come."
		page.free()
		return "")


## Nobody jumps when they are held, let go, photographed or come to rest.
func test_the_lanterns_move_smoothly() -> String:
	return await _in_room("all", 0.0, 0, func(_scene: WalkAreaScene, room: CircusTankRoom) -> String:
		var row: LanternRow = room.lanterns
		for run: Vector2 in [Vector2(0, 33), Vector2(75, 93)]:
			row.go(run.x, run.y, run.x > 0.0)
			var was: Dictionary[int, float] = {}
			for i: int in 60 * 45:
				row.tick(1.0 / 60.0)
				for lantern: int in row._lanterns:
					var now: float = row._lanterns[lantern].rotation.z
					if absf(now - was.get(lantern, 0.0)) > 0.012:
						return "Lantern %d jumps by %.3f in run %s, step %d." % [lantern, now - was.get(lantern, 0.0), run, i]
					was[lantern] = now
			if row.running() or was.values().any(func(turn: float) -> bool: return absf(turn) > 0.001):
				return "They never come to rest."
		return "")


## Gives a sign as somebody would who only looks at the lanterns: when they are all at an end or in the middle.
func _sign_by_eye(room: CircusTankRoom) -> void:
	var row: LanternRow = room.lanterns
	var wide: float = deg_to_rad(TenSwingsQuest.tune().gentle_deg)
	var last: float = -INF
	while row.running():
		room._process(1.0 / 60.0)
		var straight: bool = row._lanterns.values().all(func(one: Node3D) -> bool:
			var part: float = absf(one.rotation.z) / wide
			return part < 0.14 or part > 0.99)
		if straight and row.time_s > row.begins_s + 3.0 and row.time_s - last > 5.0:
			last = row.time_s
			room_tests._press(&"interact")
			await _frames(1)


func test_gus_gets_his_signs_by_eye() -> String:
	return await _in_room("all", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		room.use("pole")
		await _ready_watch(room)
		if not room.watch is LanternWatch or room.lanterns.running():
			return "No key for the signs."
		room_tests._press(&"interact")
		await _frames(2)
		if not room.lanterns.running() or GameState.side_state[ID].value != 1.0:
			return "The lanterns don't go."
		var beat: float = room.drummer.last_s
		await _sign_by_eye(room)
		if GameState.side_state[ID].stage != "why" or room.drummer.last_s == beat:
			return "After two minutes: %s" % GameState.side_state[ID]
		_run(room, 4.0)
		await _frames(6)
		var page: SideCardUI = room_tests._card(scene)
		if room.watch != null or page == null or page.quest != ID:
			return "The page doesn't come."
		page.free()
		return "")


func test_a_missed_sign_is_named_and_comes_again() -> String:
	return await _in_room("all", 1.0, Q.SIGN, func(_scene: WalkAreaScene, room: CircusTankRoom) -> String:
		room.use("pole")
		await _ready_watch(room)
		room_tests._press(&"interact")
		await _frames(2)
		var row: LanternRow = room.lanterns
		if row.begins_s != 45.0:
			return "It starts at %.1f s." % row.begins_s
		var heard: Array[String] = []
		while row.time_s < 64.0:
			room._process(1.0 / 60.0)
			var says: String = _said(room.watch._caption)
			if heard.is_empty() or heard[-1] != says:
				heard.append(says)
		if Q.line("ready") not in heard or Q.line("missed") not in heard or Q.line("job_two") not in heard:
			return "%s" % [heard]
		return "" if "1 of 4" in _said(room.watch._clock) else "It counts %s." % _said(room.watch._clock))


func test_one_press_is_enough_with_the_games_off() -> String:
	return await _in_room("all", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		var was: MinigameSettings.Mode = MinigameSettings.mode()
		MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
		var why := ""
		for stage: String in ["all", "done"]:
			if stage == "done":
				Offers._done(GameState, ID)
			_put(GameState.side_state[ID], stage)
			room._forget()
			room._hold_lanterns()
			await _ready_watch(room)
			var xp: int = GameState.lab_xp
			room_tests._press(&"interact")
			await _frames(8)
			var row: Dictionary = GameState.side_state[ID]
			if row.stage != ("why" if stage == "all" else "done") or (stage == "done" and (not Q.practiced_today(row) or GameState.lab_xp != xp + 5)):
				why = "One press at %s: %s, %d XP" % [stage, row, GameState.lab_xp - xp]
		MinigameSettings.set_mode(was)
		return why)


## A friend's run is seen and heard, and the pole lets this player join in.
func test_a_friends_lanterns_swing_here_too() -> String:
	return await _in_room("cut", 161280.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		var row: Dictionary = GameState.side_state[ID]
		row.by = "friend"
		_put(row, "swing", 161280.0)
		GameState.side_changed.emit()
		if not room.lanterns.running() or Q.line("friends") not in _said(scene._hint) or room.watch != null:
			return "A friend let them go: %s" % _said(scene._hint)
		room.use("pole")
		await _ready_watch(room)
		if not room.watch is LanternWatch:
			return "The pole doesn't join in."
		_put(row, "all")
		GameState.side_changed.emit()
		if room.lanterns.running() or not room.lanterns._lanterns[5].visible:
			return "All fifteen don't hang."
		room._put_away()
		row.value = 1.0
		GameState.side_changed.emit()
		if not room.lanterns.running():
			return "All fifteen don't go."
		_run(room, 32.0)
		var beat: float = room.drummer.last_s
		row.found = Q.SIGN
		GameState.side_changed.emit()
		_run(room, 0.5)
		return "" if room.drummer.last_s > beat else "Gus doesn't play for a friend's sign.")


func test_nobody_else_swings_during_the_quest() -> String:
	return await _in_room("all", 0.0, 0, func(_scene: WalkAreaScene, room: CircusTankRoom) -> String:
		if not room._swingers().is_empty():
			return "%s swing beside the lanterns." % [room._swingers()]
		Offers._done(GameState, ID)
		_put(GameState.side_state[ID], "done")
		room._forget()
		return "" if not room._swingers().is_empty() else "Nobody swings again afterwards.")


## Bruno himself, and not only the list of who swings. He comes to rest without a jump.
func test_bruno_hangs_still_while_the_lanterns_swing() -> String:
	return await _in_room("all", 0.0, 0, func(_scene: WalkAreaScene, room: CircusTankRoom) -> String:
		room._hold_gus()
		_run(room, 6.0)
		room._put_away()
		var wide: float = deg_to_rad(TenSwingsQuest.tune().gentle_deg)
		var bar: Node3D = room.stage._bars[1]
		var was: float = bar.rotation.z
		for i: int in 60 * 12:
			if i == 240:
				room._let_lanterns_go()
			room._process(1.0 / 60.0)
			if absf(bar.rotation.z - was) > wide * 0.05:
				return "He jumps by %.3f." % (bar.rotation.z - was)
			was = bar.rotation.z
			if i > 60 * CircusTankRoom.WARM_S and absf(was) > 0.0001:
				return "He still swings by %.3f." % was
		Offers._done(GameState, ID)
		_put(GameState.side_state[ID], "done")
		room._forget()
		room._hold_lanterns()
		_run(room, 1.0)
		return "" if bar.rotation.z == 0.0 else "He swings in the daily practice.")


## The other two watches still have something to time while the quest is on offer or under way.
func test_the_older_watches_still_work() -> String:
	return await _in_room("", 0.0, 0, func(_scene: WalkAreaScene, room: CircusTankRoom) -> String:
		for stage: String in ["", "all"]:
			for quest: String in [StandUpQuest.ID, GusWaitsQuest.ID]:
				_put(GameState.side_state[ID], stage)
				_put(GameState.side_state[quest], "done")
				room._forget()
				if quest == StandUpQuest.ID:
					room._hold_watch(true)
				else:
					room._hold_gus()
				await _ready_watch(room)
				if not (room.watch is RopeWatch if quest == StandUpQuest.ID else room.watch is GusWatch):
					return "No watch for %s." % quest
				var moved: float = 0.0
				for i: int in 60 * 12:
					room._process(1.0 / 60.0)
					moved = maxf(moved, absf(room.stage._bag.rotation.z if quest == StandUpQuest.ID else (room.stage._bars[1] as Node3D).rotation.z))
				if absf(moved - deg_to_rad(TenSwingsQuest.tune().gentle_deg)) > 0.01:
					return "%s at \"%s\": it swings by %.3f." % [quest, stage, moved]
		return "")


## The second time on one day both signs are there early, and nobody calls one missed.
func test_a_second_practice_misses_nothing() -> String:
	return await _in_room("done", 0.0, 0, func(_scene: WalkAreaScene, room: CircusTankRoom) -> String:
		for deed: float in [-Q.LET_GO, -30.0, -60.0]:
			GameState.side_answer(ID, deed)
		if not Q.practiced_today(GameState.side_state[ID]):
			return "The first practice doesn't count."
		room._forget()
		GameClock.elapsed_days += 1.0 / 24.0
		room._hold_lanterns()
		await _ready_watch(room)
		room_tests._press(&"interact")
		await _frames(2)
		var row: LanternRow = room.lanterns
		var heard: Array[String] = []
		while row.running():
			room._process(1.0 / 60.0)
			for at: float in Q.tune().day_signs:
				if row.time_s >= at and row.time_s < at + 1.0 / 60.0:
					room_tests._press(&"interact")
					await _frames(1)
			heard.append(_said(room.watch._caption))
		if Q.given(GameState.side_state[ID]) != 3 or Q.line("sign_two") not in heard:
			return "The signs didn't arrive: %s" % GameState.side_state[ID]
		return "Gus says he missed one." if Q.line("missed") in heard else "")


## Somebody who comes in later sees the same lanterns at the same place, and doesn't start them again.
func test_who_comes_in_late_sees_the_run() -> String:
	return await _in_room("all", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		var spd: float = GameClock.seconds_per_day
		GameClock.elapsed_days = 40.25
		GameState.side_answer(ID, -Q.LET_GO)
		_run(room, 35.0)
		GameClock.elapsed_days += 30.0 / spd
		GameState.side_answer(ID, -30.0)
		GameClock.elapsed_days += 5.0 / spd
		var there: float = room.lanterns.time_s
		room._hold_lanterns()
		# Out through the door with the watch in hand, and in again.
		var root: Node = scene.get_parent()
		root.remove_child(scene)
		if RoverController.input_blocked:
			return "The walker can't move after leaving with a watch."
		CoopWalkers.leave_area(GameState.local_player_id)
		WalkAreaScene.begin(CircusTank.ID, Transform3D.IDENTITY)
		var second := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
		root.add_child(second)
		await _frames(3)
		var why: String = await _late(second, second._root.get_node("CircusTank"), there)
		second.free()
		return why)


func _late(scene: WalkAreaScene, room: CircusTankRoom, there: float) -> String:
	var row: LanternRow = room.lanterns
	if room.watch != null or not row.running() or absf(row.time_s - there) > 0.5:
		return "It shows %.1f s instead of %.1f s." % [row.time_s, there]
	var wide: float = deg_to_rad(TenSwingsQuest.tune().gentle_deg)
	room._process(0.01)
	if absf(row._lanterns[1].rotation.z - wide * cos(TAU * row.time_s / Q.swing_s(1))) > 0.01:
		return "They are held somewhere."
	_go(scene, CircusTank.CELLS.pole)
	room.use("pole")
	await _ready_watch(room)
	_run(room, 60.0 - row.time_s)
	room_tests._press(&"interact")
	await _frames(2)
	var book: Dictionary = GameState.side_state[ID]
	if book.value != 1.0 or Q.given(book) != 3:
		return "The newcomer's sign: %s" % book
	# After the end they hang still, also for who comes in then, and after an old save.
	for case: Array in [[GameClock.elapsed_days - 130.0 / GameClock.seconds_per_day, false], [0.0, false], [GameClock.elapsed_days, true]]:
		book.wait_until = case[0]
		room._forget()
		if row.running() != case[1]:
			return "With %s they %s." % [case, "swing" if row.running() else "hang still"]
	return ""


func test_the_plates_fit_a_phone() -> String:
	return await _in_room("cut", 0.0, 0, func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		var root: Window = scene.get_tree().root
		var was: Vector2i = root.size
		var why := ""
		for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
			root.size = size
			await _frames(3)
			for stage: String in ["cut", "all"]:
				_put(GameState.side_state[ID], stage)
				room._forget()
				room.use("winch" if stage == "cut" else "pole")
				await _ready_watch(room)
				room._turned = 1.0
				room._process(0.0)
				await _frames(3)
				var scale: float = root.get_stretch_transform().get_scale().y
				var plates: Array[Rect2] = []
				for plate: Node in room.watch.get_children():
					plates.append((plate as Control).get_global_rect())
					if not root.get_visible_rect().encloses(plates[-1]):
						why = "A plate takes %s at %s." % [plates[-1], size]
				if plates.size() > 1 and plates[0].intersects(plates[1]):
					why = "The plates lie on each other at %s." % size
				for key: Node in room.watch.find_children("*", "Button", true, false):
					if size.y == 390 and (key as Button).size.y * scale < 47.9:
						why = "A key is too small."
				if stage == "cut":
					continue
				room._let_lanterns_go()
				for i: int in 120:
					room._process(0.1)
					for lantern: int in range(1, Q.LANTERNS + 1):
						var at: Vector2 = room.view.unproject_position(room.lanterns.to_global(room.lanterns.middle(lantern)))
						if plates[0].has_point(at) or not root.get_visible_rect().has_point(at):
							why = "Lantern %d is out of sight at %s: %s, plate %s." % [lantern, size, at, plates[0]]
		root.size = was
		await _frames(2)
		return why)
