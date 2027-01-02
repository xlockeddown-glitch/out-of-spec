extends RefCounted
## "The Flapping Umbrellas" (slice 1131): the strip and its sums, every pair of marks, each ending, saves,
## a guest at the right place and away from it, the umbrellas on the farm, and both page sizes.

const PhonePages := preload("res://tests/test_phone_readable.gd")
const Q := preload("res://scripts/quest/umbrella_quest.gd")
const ID: String = Q.ID
const Solo := preload("res://tests/test_loud_case.gd")
const Offers := Solo.Offers
const Ground := preload("res://tests/test_groundfall_ui.gd")
const Fit := preload("res://tests/test_which_winter.gd")
const Beetles := preload("res://tests/test_how_many_beetles.gd")
const GOOD := Vector2i(50, 35)
var net := preload("res://tests/test_burrow_coop.gd").new()


static func _offer(farm: Node) -> void:
	Offers._before_umbrellas(farm)
	farm.update_quests()
	farm.side_quests()


static func _stand(farm: Node, who: String, at: Vector2 = TryoutCorner.NETTIE_AT) -> void:
	farm._walkers().stand(who, ClaimPatch.ground(at))


## Walks the quest as far as `stage`, each step from its own place.
static func _reach(farm: Node, who: String, stage: String) -> String:
	_offer(farm)
	for job: Array in [["side_step", "talk"], ["side_step", "open"], ["side_answer", float(Q.shake())], ["side_answer", Q.value_of(GOOD)], ["side_step", "play"]]:
		var now: String = farm.side_state[ID].stage
		if now == stage:
			_stand(farm, who)
			return ""
		_stand(farm, who, Q.METER if now in Q.AT_METER else TryoutCorner.NETTIE_AT)
		var reply: Dictionary = farm.call(job[0], ID, job[1])
		if not reply.ok:
			return "Stuck at '%s' on the way to %s: %s" % [now, stage, reply]
	_stand(farm, who)
	return "" if farm.side_state[ID].stage == stage else "Ended at %s, not %s." % [farm.side_state[ID].stage, stage]


# --- The sums ---------------------------------------------------------------------

func test_the_needle_shakes_in_still_air_and_one_mark_flaps() -> String:
	var t: Dictionary = Q.tune()
	for i: int in int(t.night_h) * 12:
		if Q.dust(Q.hour_of(i)) != Q.dust(0.0):
			return "The air changes in the night, at %.2f." % Q.hour_of(i)
	var night: Array = Array(Q.strip().slice(0, int(t.night_h) * 12))
	if Q.night() != Vector2i(night.min(), night.max()) or Q.shake() != t.shakes.max() - t.shakes.min():
		return "The night goes from %s to %s, and the quest says %s." % [night.min(), night.max(), Q.night()]
	for reading: int in Q.strip():
		if reading < 0 or reading >= Q.TOP:
			return "%d is off the strip." % reading
	# Counted here by hand: every time the reading passes the one mark from below.
	var times: int = 0
	for i: int in range(1, Q.READINGS):
		times += int(Q.strip()[i - 1] < t.one_mark and Q.strip()[i] >= t.one_mark)
	if times < 20 or Q.times_open(Q.marks_of(0.0)) != times:
		return "One mark opens them %d times, and the quest says %d." % [times, Q.times_open(Q.marks_of(0.0))]
	return ""


## The thing this quest teaches, for every pair of marks: closer together than the needle shakes never
## works, and with a gap wider than that they open once.
func test_marks_further_apart_than_the_shake_never_flap() -> String:
	var t: Dictionary = Q.tune()
	var rights: int = 0
	var seen: Dictionary[String, int] = {}
	for open: int in range(int(t.step), Q.TOP, int(t.step)):
		for shut: int in range(0, open + 1, int(t.step)):
			var marks := Vector2i(open, shut)
			var verdict: String = Q.verdict(marks)
			seen[verdict] = seen.get(verdict, 0) + 1
			if verdict == "right":
				rights += 1
				if open - shut <= Q.shake():
					return "%s works, and it is closer than the needle shakes." % marks
			if open - shut > Q.shake() and Q.times_open(marks) > 1:
				return "%s is further apart than the shake, and opens %d times." % [marks, Q.times_open(marks)]
			if Q.said_of(marks).contains("{"):
				return "%s: %s" % [marks, Q.said_of(marks)]
			if Q.marks_of(Q.value_of(marks)) != marks or not Q.can_set(marks):
				return "%s can't be set." % marks
	for verdict: String in ["right", "never", "flaps", "stuck", "early", "late"]:
		if not seen.has(verdict):
			return "No marks come out as %s: %s." % [verdict, seen]
	return "" if rights >= 4 else "Only %d pairs work." % rights


func test_umbrellas_are_open_when_the_strip_says_so() -> String:
	for marks: Vector2i in [GOOD, Vector2i(50, 50)]:
		var is_open: bool = false
		var turns: int = 0
		for i: int in Q.READINGS:
			var reading: int = Q.strip()[i]
			var before: bool = is_open
			is_open = reading >= marks.x or (is_open and reading > marks.y)
			turns += int(before != is_open)
			if Q.is_open(marks, Q.hour_of(i) + 0.01) != is_open:
				return "%s at %.2f should be %s." % [marks, Q.hour_of(i), is_open]
		if turns != Q.replay(marks).size():
			return "%s turns %d times, and the quest says %d." % [marks, turns, Q.replay(marks).size()]
	return "" if Q.is_open(GOOD, Q.tune().lunch_h) and not Q.is_open(GOOD, 3.0) else "They should be open for lunch and shut at night."


# --- Alone ------------------------------------------------------------------------

func test_every_ending() -> String:
	for pick: String in Q.PICKS:
		var why: String = Solo.new()._with(func(farm: Node, who: String) -> String:
			Offers._before_umbrellas(farm)
			var before: Array = [farm.credits, farm.lab_xp, farm.quest_point_total(who)]
			var stuck: String = _reach(farm, who, "home")
			if stuck != "":
				return stuck
			if not Q.is_calm(farm) or Q.marks_now(farm) != GOOD:
				return "The marks should be on the meter."
			var reply: Dictionary = farm.side_choose(ID, pick)
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or row.pick != pick or Q.card(row).lines != [reply.line] or not QuestEngine.is_done(farm, ID) or farm.side_choose(ID, "square").ok:
				return "Lost the ending %s." % pick
			if before != [farm.credits, farm.lab_xp - 60, farm.quest_point_total(who) - 1]:
				return "Wrong pay for %s." % pick
			return "" if Q.marks_now(farm) == GOOD and (Q.spot(2, pick) == Q.MARKET_SPOT) == (pick == "market") else "Lost the marks or the place.")
		if why != "":
			return why
	return ""


func test_wrong_numbers_say_why() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		var stuck: String = _reach(farm, who, "shake")
		if stuck != "":
			return stuck
		var night: Vector2i = Q.night()
		for case: Array in [[float(night.y), "wrong_high"], [float(night.x), "wrong_low"], [float(night.x + night.y), "wrong_sum"],
				[(night.x + night.y) * 0.5, "wrong_middle"], [(night.y - night.x) * 0.5, "wrong_half"], [9.0, "wrong_other"]]:
			var clock: float = GameClock.elapsed_days
			var reply: Dictionary = farm.side_answer(ID, case[0])
			if reply.ok or reply.line != Q.line(case[1], Q._numbers()) or reply.line not in Q.card(farm.side_state[ID]).lines:
				return "%s: %s." % [case, reply]
			if farm.side_answer(ID, case[0]).ok or not is_equal_approx(GameClock.elapsed_days - clock, SideCase.WRONG_DAYS):
				return "%s should cost one hour, once." % [case]
		var held: Array = [farm.side_state[ID].duplicate(), GameClock.elapsed_days]
		for late: float in [5035.0, 0.0, -12.0]:
			if farm.side_answer(ID, late).ok or [farm.side_state[ID], GameClock.elapsed_days] != held:
				return "%s is no answer yet, and should change nothing." % late
		return "" if farm.side_answer(ID, 12.3).ok and farm.side_state[ID].stage == "marks" else "12 should be right.")


func test_replays_are_free_and_say_what_happened() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		var stuck: String = _reach(farm, who, "marks")
		if stuck != "":
			return stuck
		var clock: float = GameClock.elapsed_days
		for marks: Vector2i in [Vector2i(50, 50), Vector2i(50, 40), Vector2i(70, 30), Vector2i(50, 10), Vector2i(20, 0), Vector2i(60, 30)]:
			var reply: Dictionary = farm.side_answer(ID, Q.value_of(marks))
			if not reply.ok or reply.line != Q.said_of(marks) or reply.line not in Q.card(farm.side_state[ID]).lines or farm.side_state[ID].stage != "marks":
				return "%s: %s." % [marks, reply]
			if Q.marks_now(farm) != Vector2i(50, 50):
				return "A replay should not move the umbrellas outside."
		var late_row: Dictionary = farm.side_state[ID].duplicate()
		for value: float in [0.0, 12.0, 5036.0, 3550.0, 8035.0, -5035.0, 5035.5]:
			if farm.side_answer(ID, value).ok or farm.side_state[ID].stage != "marks":
				return "%s can't be set." % value
			if value == 12.0 and farm.side_state[ID] != late_row:
				return "A late answer about the needle changed something."
		if GameClock.elapsed_days != clock:
			return "Replays should be free."
		return "" if farm.side_answer(ID, Q.value_of(GOOD)).ok and farm.side_state[ID].stage == "fit" else "%s should be right." % GOOD)


# --- Saves ------------------------------------------------------------------------

func test_marks_and_hints_are_saved() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		for case: Array in [["shake", 26.0], ["marks", 5040.0], ["fit", 0.0], ["home", 0.0]]:
			farm.side_state[ID] = SideCase.EMPTY.duplicate()
			var stuck: String = _reach(farm, who, case[0])
			if case[1] > 0.0:
				farm.side_answer(ID, case[1])
			var before: Dictionary = farm.side_state[ID].duplicate()
			var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			var why: String = farm.farm_from_dict(saved)
			if stuck + why != "" or farm.side_state[ID] != before or farm.side_state[ID].stage != case[0]:
				return "Lost %s by a reload: %s %s %s." % [case, stuck, why, farm.side_state[ID]]
		return "")


func test_an_older_save_gets_a_clean_row_and_no_umbrellas_before_the_offer() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		saved.quests_known.erase(ID)
		var why: String = farm.farm_from_dict(saved)
		if why != "" or farm.side_state.get(ID) != SideCase.EMPTY:
			return "An older save needs a clean row. " + why
		if Q.are_up(farm):
			return "The umbrellas were up before anybody asked."
		_offer(farm)
		return "" if Q.are_up(farm) and not Q.is_calm(farm) else "The offer brings the umbrellas.")


func test_it_comes_after_the_beetles() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		var stuck: String = Beetles._reach(farm, who, "home")
		if stuck != "" or farm.quest_state.has(ID):
			return stuck + " The umbrellas came too early."
		farm.side_choose(Beetles.ID, "rest")
		farm.update_quests()
		return "" if farm.quest_state.has(ID) and TryoutCorner.page_for(farm) == ID else "The umbrellas should come after the beetles.")


# --- A guest ----------------------------------------------------------------------

func test_a_guest_can_do_it_all_and_only_from_the_right_place() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_offer(farm)
		var who: String = net._id(guest)
		for job: Array in [[&"side_step", "talk", true], [&"side_step", "open", true], [&"side_answer", 26.0, false], [&"side_answer", 12.0, true],
				[&"side_answer", 5040.0, true], [&"side_answer", 5035.0, true], [&"side_step", "play", true], [&"side_choose", "market", true]]:
			var spot: Vector2 = Q.METER if farm.side_state[ID].stage in Q.AT_METER else TryoutCorner.NETTIE_AT
			var fault: String = _refused_elsewhere(net, farm, guest, ID, job, spot)
			if fault != "":
				return fault
			net._walk(who, spot)
			var reply: Variant = net._ask(guest, job[0], [ID, job[1]])
			var row: Dictionary = farm.side_state[ID]
			if not reply is Dictionary or reply.ok != job[2] or row.by != who:
				return "Host missed %s: %s" % [job, reply]
			if not net._both(func() -> bool: return guest.commands.state.side_state[ID] == row):
				return "The guest's copy missed %s." % [job]
		return "" if farm.side_state[ID].pick == "market" and QuestEngine.is_done(farm, ID) else "Lost the guest's choice.")


## The same job from home, on the way and in bed must change nothing.
static func _refused_elsewhere(net: RefCounted, farm: Node, guest: Node, id: String, job: Array, spot: Vector2) -> String:
	var who: String = net._id(guest)
	var args: Array = [id, job[1]]
	var before: Dictionary = farm.side_state[id].duplicate()
	for away: String in ["home", "transit", "camp"]:
		net._walk(who, Vector2.ZERO if away == "home" else spot)
		if away == "transit":
			farm._in_transit[who] = 1
		if away == "camp":
			farm._campers[who] = true
			farm._beds().in_bed.append(who)
		var bad: Variant = farm.callv(job[0], args + [who]) if away == "camp" else net._ask(guest, job[0], args)
		farm._in_transit.erase(who)
		farm._campers.erase(who)
		farm._beds().in_bed.erase(who)
		if not bad is Dictionary or bad.ok or farm.side_state[id] != before:
			return "Accepted %s from %s." % [job, away]
	return ""


# --- On the farm ------------------------------------------------------------------

func _start() -> void:
	GameState.side_state = SideCase.clean()
	_offer(GameState)


func test_the_real_way_through_it_with_e() -> String:
	# The test window is tiny without a screen, so the mouse needs a real size to aim at.
	var root: Window = Engine.get_main_loop().root
	var held: Array = [root.size, root.content_scale_size]
	root.size = Vector2i(1280, 720)
	root.content_scale_size = GameSettings.units_for(root.size)
	var why: String = await Ground.new()._on_the_farm(_by_hand, _start)
	root.size = held[0]
	root.content_scale_size = held[1]
	return why


func _by_hand(world: RefCounted, farm: Node) -> String:
	var root: Window = world._tree().root
	var pages := preload("res://tests/test_side_card_ui.gd").new()
	pages.root = root
	var page: SideCardUI = await _open_page(world, farm)
	if page == null or page.quest != ID:
		return "E at Nettie should open the umbrellas."
	pages._press(KEY_DOWN)
	pages._press(KEY_ENTER)
	await world._frames(3)
	page._close.pressed.emit()
	await world._frames(2)
	if GameState.side_state[ID].stage != "strip":
		return "Her page did not start the quest."
	var why: String = await _at_meter(world, farm, "Take the paper strip", "shake")
	if why != "":
		return why
	GameState.side_state[ID].merge({"stage": "marks"}, true)
	page = await _open_page(world, farm)
	# Two holes down with the keyboard, then one more with the mouse, then the day again.
	var section: Control = page._drawn
	for i: int in 2:
		section.stops()[2].grab_focus()
		pages._press(KEY_ENTER)
	await world._frames(3)
	pages._click(section.stops()[2])
	await world._frames(2)
	if section.marks != GOOD:
		return "The keys and the mouse put the marks at %s, with the key at %s." % [section.marks, section.stops()[2].get_global_rect()]
	for stop: Control in page._stops:
		if stop is Button and stop.text == PlayerText.glue(Q.line("replay")):
			pages._click(stop)
			break
	await world._frames(3)
	if GameState.side_state[ID].stage != "fit":
		return "The replay did not reach the farm: %s." % [GameState.side_state[ID]]
	page._close.pressed.emit()
	await world._frames(2)
	return await _at_meter(world, farm, "Set the two marks", "home")


func _open_page(world: RefCounted, farm: Node) -> SideCardUI:
	await world._stand(TryoutCorner.NETTIE_AT + Vector2(-0.6, 1.2))
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames(4)
	var page := farm.get_child(-1) as SideCardUI
	while page != null and Time.get_ticks_msec() < page._hold_until:
		await world._frames(1)
	return page


func _at_meter(world: RefCounted, farm: Node, verb: String, stage: String) -> String:
	await world._stand(Q.METER + Vector2(0, 1.0))
	if world._verb(farm) != verb:
		return "At the dust meter the prompt is '%s'." % world._verb(farm)
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames(3)
	return "" if GameState.side_state[ID].stage == stage else "'%s' did nothing." % verb


func test_they_flap_until_the_marks_are_set() -> String:
	return await Ground.new()._on_the_farm(_flaps, _start)


func _flaps(_world: RefCounted, farm: Node) -> String:
	var all := farm.find_child("SquareUmbrellas", true, false) as SquareUmbrellas
	if all == null or not all.visible or all._tidy[0].visible or not all._spilled[0].visible:
		return "The umbrellas should be up, with lunch on the ground."
	var held: float = GameClock.elapsed_days
	var turns: Dictionary[String, int] = {}
	for stage: String in ["", "chosen"]:
		GameState.side_state[ID].merge({"stage": stage, "value": Q.value_of(GOOD) if stage != "" else 0.0, "pick": "market" if stage != "" else ""}, true)
		GameState.side_changed.emit()
		var was: bool = false
		for i: int in Q.READINGS:
			GameClock.elapsed_days = 3.0 + (i + 0.5) / Q.READINGS
			for part: int in 12:
				all._process(0.1)
			var now: bool = all.open[0] == 1.0
			if (not now and all.open[0] != 0.0) or all.open.any(func(far: float) -> bool: return far != all.open[0]):
				GameClock.elapsed_days = held
				return "The umbrellas are halfway at %d: %s." % [i, all.open]
			turns[stage] = turns.get(stage, 0) + int(now and not was)
			was = now
	GameClock.elapsed_days = held
	if turns != ({"": Q.times_open(Q.marks_of(0.0)), "chosen": 1} as Dictionary[String, int]):
		return "They opened %s times." % turns
	if not all._tidy[0].visible or all._spilled[0].visible or not all.umbrellas[2].position.is_equal_approx(ClaimPatch.ground(Q.MARKET_SPOT)):
		return "Lunch should be on the table, and one umbrella at Market Square."
	return ""


func test_nothing_is_in_anybodys_way() -> String:
	var things: Array[Array] = [["the dust meter", Q.METER, 0.4], ["the umbrella at Market Square", Q.MARKET_SPOT, 0.8]]
	for nth: int in Q.SPOTS.size():
		things.append(["umbrella %d" % nth, Q.SPOTS[nth], 0.8])
	return Beetles.in_the_way(things)


func test_every_road_through_the_square_stays_open() -> String:
	return await Ground.new()._on_the_farm(func(world: RefCounted, farm: Node) -> String:
		var all := farm.find_child("SquareUmbrellas", true, false) as SquareUmbrellas
		for pick: String in ["", "market"]:
			GameState.side_state[ID].merge({"stage": "chosen" if pick != "" else "", "pick": pick}, true)
			GameState.side_changed.emit()
			for i: int in 4:
				await world._tree().physics_frame
			for solid: StaticBody3D in all._solids:
				if solid.collision_layer != 1:
					return "%s isn't solid." % solid.get_parent().name
			var why: String = Beetles.roads_open(all.get_world_3d().direct_space_state)
			if why != "":
				return why
		return "", _start)


# --- The page ---------------------------------------------------------------------

func test_pages_fit_at_both_sizes() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var held: Array = [root.size, root.content_scale_size, Input.emulate_mouse_from_touch]
	Input.emulate_mouse_from_touch = true
	var why: String = await Ground.new()._on_the_farm(_pages, _start)
	root.size = held[0]
	root.content_scale_size = held[1]
	Input.emulate_mouse_from_touch = held[2]
	return why


func _pages(world: RefCounted, farm: Node) -> String:
	var root: Window = world._tree().root
	await world._stand(TryoutCorner.NETTIE_AT + Vector2(-0.6, 1.2))
	var mouse := preload("res://tests/test_side_card_ui.gd").new()
	mouse.root = root
	var touch := preload("res://tests/test_press_once.gd").new()
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		root.size = size
		root.content_scale_size = GameSettings.units_for(size)
		SideCardUI.open_for(farm, ID, Q.card)
		var page := farm.get_child(-1) as SideCardUI
		for sample: Array in [["", 0.0, 0], ["strip", 0.0, 0], ["shake", 6.0, 1], ["fit", 5035.0, 0], ["home", 5035.0, 0], ["chosen", 5035.0, 0], ["marks", 0.0, 0], ["marks", 5040.0, 1]]:
			GameState.side_state[ID].merge({"stage": sample[0], "value": sample[1], "found": sample[2], "pick": "lamps" if sample[0] == "chosen" else ""}, true)
			GameState.side_changed.emit()
			var late: String = await PhonePages._until_the_phone_looks([page])
			if late != "":
				return "%s %s: %s" % [size, sample, late]
			var why: String = Beetles.reason_in_view(page) if sample[2] != 0 else ""
			if why == "":
				why = await Fit.new()._fits(page, false)
			if why != "":
				return "%s %s: %s" % [size, sample, why]
		while Time.get_ticks_msec() < page._hold_until:  # A page that has just changed takes no press yet.
			await world._frames(1)
		var section: Control = page._drawn
		section.marks = Vector2i(50, 50)
		for i: int in 3:
			if size.x == 844:
				touch._tap(section.stops()[2])
			else:
				mouse._click(section.stops()[2])
			await world._frames(2)
		if section.marks != GOOD:
			return "The keys at %s put the marks at %s." % [size, section.marks]
		# And by dragging: the upper mark from 50 to 65.
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.position = Vector2(120, section.height_of(50))
		section._on_paper(press)
		var drag := InputEventMouseMotion.new()
		drag.position = Vector2(120, section.height_of(64))
		section._on_paper(drag)
		press.pressed = false
		section._on_paper(press)
		if section.marks != Vector2i(65, 35) or section._held != -1:
			return "Dragging at %s put the marks at %s." % [size, section.marks]
		page.free()
	return ""
