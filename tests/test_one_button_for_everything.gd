extends RefCounted
## "One Button for Everything" (slice 1133): four halving tests find any of 16 joints, what a test tells,
## the empty lamp, each wrong answer, each ending, saves, a guest at the right joint and away from it, all
## the inventions running at once, and both page sizes.

const PhonePages := preload("res://tests/test_phone_readable.gd")
const Q := preload("res://scripts/quest/button_quest.gd")
const ID: String = Q.ID
const Solo := preload("res://tests/test_loud_case.gd")
const Offers := Solo.Offers
const Ground := preload("res://tests/test_groundfall_ui.gd")
const Fit := preload("res://tests/test_which_winter.gd")
const Beetles := preload("res://tests/test_how_many_beetles.gd")
const Umbrellas := preload("res://tests/test_the_flapping_umbrellas.gd")
const Washer := preload("res://tests/test_four_times_the_boot_washer.gd")
var net := preload("res://tests/test_burrow_coop.gd").new()


static func _offer(farm: Node) -> void:
	Offers._before_button(farm)
	farm.update_quests()
	farm.side_quests()


static func _stand(farm: Node, who: String, at: Vector2) -> void:
	farm._walkers().stand(who, ClaimPatch.ground(at))


## The joint that halves what is left.
static func _middle(farm: Node) -> int:
	var now: Array[int] = Q.known(farm)
	@warning_ignore("integer_division")
	return (now[0] + now[1]) / 2


## What to do next, as [what, with what, from where].
static func _next(farm: Node) -> Array:
	match farm.side_state[ID].stage:
		"":
			return [&"side_step", "talk", TryoutCorner.NETTIE_AT]
		"walk":
			return [&"side_answer", float(_middle(farm)), Q.spot(_middle(farm))]
		"fix":
			return [&"side_answer", -float(Q.crossed(farm)), Q.spot(Q.crossed(farm))]
	return [&"side_answer", float(Q.right_answer()), TryoutCorner.NETTIE_AT]


## Walks the quest as far as `stage`, each step from its own place.
static func _reach(farm: Node, who: String, stage: String) -> String:
	_offer(farm)
	for i: int in 12:
		var now: String = farm.side_state[ID].stage
		if now == stage:
			if stage not in ["walk", "fix"]:
				_stand(farm, who, TryoutCorner.NETTIE_AT)
			return ""
		var job: Array = _next(farm)
		_stand(farm, who, job[2])
		var reply: Dictionary = farm.call(job[0], ID, job[1])
		if not reply.ok:
			return "Stuck at '%s' on the way to %s: %s" % [now, stage, reply]
	return "Never came to %s." % stage


# --- The sums ---------------------------------------------------------------------

## Any joint is found by halving, counted here by really doing it, and no lamp of four tests does better.
func test_four_tests_find_any_of_the_16_and_five_any_of_32() -> String:
	for line: Array in [[Q.joints(), int(Q.tune().tests)], [Q.joints() * 2, Q.right_answer()]]:
		var most: int = 0
		for crossed: int in range(1, line[0] + 1):
			var first: int = 1
			var last: int = line[0]
			var tests: int = 0
			while first < last:
				@warning_ignore("integer_division")
				var joint: int = (first + last) / 2
				tests += 1
				if joint < crossed:
					first = joint + 1
				else:
					last = joint
			if first != crossed:
				return "Halving found %d, not %d." % [first, crossed]
			most = maxi(most, tests)
		if most != line[1] or Q.tests_for(line[0]) != most or 2 ** (most - 1) >= line[0]:
			return "%d joints took %d tests, not %d." % [line[0], most, line[1]]
	return ""


func test_no_wrong_answer_is_right() -> String:
	var reasons: Array[String] = [Q.line("wrong_other")]
	for wrong: Array in Q.tune().wrong:
		if is_equal_approx(wrong[0], Q.right_answer()) or Q.line(wrong[1]) in reasons:
			return "%s needs a reason of its own." % [wrong]
		reasons.append(Q.line(wrong[1]))
	return ""


## Farms differ, and every joint can be the one.
func test_each_farm_has_its_own_crossed_joint() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		var held: int = farm.world_seed
		var seen: Dictionary[int, bool] = {}
		for world: int in 400:
			farm.world_seed = world
			if Q.crossed(farm) != Q.crossed(farm):
				return "The joint changed by itself."
			seen[Q.crossed(farm)] = true
		farm.world_seed = held
		return "" if seen.size() == Q.joints() else "Only %s were ever crossed." % [seen.keys()])


# --- Alone ------------------------------------------------------------------------

func test_every_joint_can_be_found_and_put_right() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		var done: Dictionary[int, bool] = {}
		for world: int in 400:
			farm.world_seed = world
			if done.has(Q.crossed(farm)):
				continue
			done[Q.crossed(farm)] = true
			farm.side_state[ID] = SideCase.EMPTY.duplicate()
			var stuck: String = _reach(farm, who, "fix")
			if stuck != "" or Q.known(farm)[0] != Q.crossed(farm) or farm.side_state[ID].found != Q.tune().tests:
				return "Joint %d: %s %s." % [Q.crossed(farm), stuck, farm.side_state[ID]]
			if not Q.all_on(farm):
				return "Everything should run until the joint is put right."
			stuck = _reach(farm, who, "count")
			if stuck != "" or Q.all_on(farm):
				return "Joint %d was not put right. %s" % [Q.crossed(farm), stuck]
		return "" if done.size() == Q.joints() else "Tried only %s." % [done.keys()])


func test_every_ending() -> String:
	for pick: String in Q.PICKS:
		var why: String = Solo.new()._with(func(farm: Node, who: String) -> String:
			Offers._before_button(farm)
			var before: Array = [farm.credits, farm.lab_xp, farm.quest_point_total(who)]
			var stuck: String = _reach(farm, who, "home")
			if stuck != "":
				return stuck
			var reply: Dictionary = farm.side_choose(ID, pick)
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or row.pick != pick or reply.line.contains("{") or Q.card(row).lines != [reply.line] or not QuestEngine.is_done(farm, ID) or farm.side_choose(ID, "bell").ok:
				return "Lost the ending %s." % pick
			return "" if before == [farm.credits, farm.lab_xp - 60, farm.quest_point_total(who) - 1] else "Wrong pay for %s." % pick)
		if why != "":
			return why
	return ""


## A test that can tell nothing new is free. After four, the lamp needs an hour, and what is known stays.
func test_the_lamp_runs_empty_and_keeps_what_it_showed() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		while Q.crossed(farm) < 10:
			farm.world_seed += 1
		var stuck: String = _reach(farm, who, "walk")
		var clock: float = GameClock.elapsed_days
		for joint: int in range(1, int(Q.tune().tests) + 1):
			_stand(farm, who, Q.spot(joint))
			var reply: Dictionary = farm.side_answer(ID, float(joint))
			if not reply.ok or Q.known(farm) != ([joint + 1, Q.joints(), joint] as Array[int]) or Q.left(farm) != Q.tune().tests - joint:
				return "%s Joint %d: %s %s." % [stuck, joint, reply, Q.known(farm)]
			if joint == 2:
				for useless: int in [1, 2, Q.joints()]:
					_stand(farm, who, Q.spot(useless))
					reply = farm.side_answer(ID, float(useless))
					if reply.ok or reply.line != Q.line("known_good" if useless < 3 else "known_bad", Q._numbers(farm)) or Q.left(farm) != 2:
						return "Joint %d told nothing new: %s." % [useless, reply]
		_stand(farm, who, Q.spot(7))
		if farm.side_answer(ID, 7.0).line != Q.line("empty") or GameClock.elapsed_days != clock:
			return "The lamp should be empty, and no test costs time."
		_stand(farm, who, TryoutCorner.NETTIE_AT)
		if not farm.side_step(ID, "play").ok or not Q.is_charging(farm) or farm.side_step(ID, "play").ok or Q.known(farm)[0] != 5:
			return "Nettie should charge it once: %s." % [farm.side_state[ID]]
		var view: Dictionary = load(TryoutCorner.PICTURES[ID]).shown(farm)
		if view.left != 0 or view.lamp != 0 or view.joints.count(0) != 4:
			return "While it charges, no test is ready and the lamp is on no post: %s." % [view]
		_stand(farm, who, Q.spot(7))
		if farm.side_answer(ID, 7.0).ok:
			return "It can't be used while it is on the charger."
		GameClock.elapsed_days += Q.tune().charge_h / GameClock.HOURS_PER_DAY + 0.0001
		view = load(TryoutCorner.PICTURES[ID]).shown(farm)
		if view.left != Q.tune().tests or view.lamp != 0:
			return "The full lamp is in the player's hand: %s." % [view]
		if not farm.side_answer(ID, 7.0).ok or Q.known(farm)[0] != 8 or Q.left(farm) != Q.tune().tests - 1:
			return "After an hour it should work again: %s." % [farm.side_state[ID]]
		return _reach(farm, who, "count"))


func test_wrong_numbers_say_why_and_cost_an_hour_once() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		var stuck: String = _reach(farm, who, "count")
		if stuck != "":
			return stuck
		# Tests are whole, so 4.5 and 5.5 are as wrong as 7.
		for case: Array in Q.tune().wrong + [[7.0, "wrong_other"], [4.5, "wrong_other"], [5.5, "wrong_other"]]:
			var clock: float = GameClock.elapsed_days
			var reply: Dictionary = farm.side_answer(ID, float(case[0]))
			if reply.ok or reply.line != Q.line(case[1], Q._numbers(farm)) or reply.line not in Q.card(farm.side_state[ID]).lines or farm.side_state[ID].stage != "count":
				return "%s: %s." % [case, reply]
			if farm.side_answer(ID, float(case[0])).ok or not is_equal_approx(GameClock.elapsed_days - clock, SideCase.WRONG_DAYS):
				return "%s should cost one hour, once." % [case]
		var held: Array = [farm.side_state[ID].duplicate(), GameClock.elapsed_days]
		for late: float in [-5.0, 0.0, -float(Q.crossed(farm))]:
			if farm.side_answer(ID, late).ok or [farm.side_state[ID], GameClock.elapsed_days] != held:
				return "%s is a friend's late press, and should change nothing." % late
		return "" if farm.side_answer(ID, Q.right_answer()).ok else "The right number was refused.")


func test_steps_only_in_their_turn() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		# Joint 3 is next to the one crossed here, and both are in reach in the stage "fix".
		while Q.crossed(farm) != 4:
			farm.world_seed += 1
		for stage: String in ["", "walk", "fix", "count", "home"]:
			farm.side_state[ID] = SideCase.EMPTY.duplicate()
			var stuck: String = _reach(farm, who, stage)
			if stuck != "":
				return stuck
			var clock: float = GameClock.elapsed_days
			for place: Vector2 in [TryoutCorner.NETTIE_AT, Q.spot(_middle(farm))]:
				_stand(farm, who, place)
				for arg: String in ["talk", "open", "serve", "play"]:
					if not (stage == "" and arg == "talk") and farm.side_step(ID, arg).ok:
						return "'%s' took the step %s." % [stage, arg]
				if stage != "home" and farm.side_choose(ID, "bell").ok:
					return "'%s' took a choice." % stage
				# 5.5 is no joint, and nobody stands at joint 1 or 16 here.
				for number: float in [5.5, 1.0, 16.0, 0.0, 17.0, -3.0]:
					if stage != "count" and farm.side_answer(ID, number).ok:
						return "'%s' took the number %s." % [stage, number]
			if farm.side_state[ID].stage != stage or GameClock.elapsed_days != clock:
				return "'%s' changed or cost time: %s." % [stage, farm.side_state[ID]]
		return "")


# --- Saves ------------------------------------------------------------------------

func test_every_stage_is_saved() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		for case: Array in [["walk", 0], ["walk", 1], ["walk", 2], ["fix", 0], ["count", 0], ["count", 32], ["home", 0]]:
			farm.side_state[ID] = SideCase.EMPTY.duplicate()
			var stuck: String = _reach(farm, who, case[0])
			if case[0] == "walk":
				for i: int in case[1]:
					_stand(farm, who, Q.spot(_middle(farm)))
					farm.side_answer(ID, float(_middle(farm)))
			elif case[1]:
				farm.side_answer(ID, float(case[1]))
			var before: Dictionary = farm.side_state[ID].duplicate()
			var known: Array[int] = Q.known(farm)
			var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			var why: String = farm.farm_from_dict(saved)
			if stuck + why != "" or farm.side_state[ID] != before or farm.side_state[ID].stage != case[0] or Q.known(farm) != known:
				return "Lost %s by a reload: %s %s %s." % [case, stuck, why, farm.side_state[ID]]
			# The loaded farm plays on from there to the end.
			stuck = _reach(farm, who, "home")
			if stuck != "" or not farm.side_choose(ID, "bell").ok or not QuestEngine.is_done(farm, ID):
				return "%s can't be finished after a reload. %s" % [case, stuck]
			farm.quest_state.erase(ID)
			farm.quests_known.erase(ID)
		return "")


func test_an_older_save_gets_a_clean_row_and_no_line_before_the_offer() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		saved.quests_known.erase(ID)
		var why: String = farm.farm_from_dict(saved)
		if why != "" or farm.side_state.get(ID) != SideCase.EMPTY or Q.is_up(farm) or Q.all_on(farm):
			return "An older save needs a clean row and a quiet colony. " + why
		_offer(farm)
		return "" if Q.is_up(farm) and Q.all_on(farm) else "The offer brings the line, and everything runs.")


## The washer was finished on an earlier day, before this quest was in the game. It comes as soon as the save is open.
func test_a_save_with_the_washer_done_gets_the_offer() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		Offers._before_button(farm)
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		saved.quests_known.erase(ID)
		for today: int in [0, 1]:
			GameClock.elapsed_days = farm.quest_state[WasherQuest.ID].done - 1 + today + 0.5
			var why: String = farm.farm_from_dict(saved)
			farm.side_quests()
			if why != "" or farm.quest_state.has(ID) != (today == 1):
				return "%d days after the washer, the offer is wrong. %s" % [today, why]
		return "")


func test_it_comes_after_the_washer() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		var stuck: String = Washer._reach(farm, who, "home")
		if stuck != "" or farm.quest_state.has(ID):
			return stuck + " The button came too early."
		# Ten minutes before the new day starts at 06:00, and it comes all the same.
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0 - 10.0 / 60.0 / GameClock.HOURS_PER_DAY
		farm.side_choose(Washer.ID, "foam")
		farm.side_quests()
		if farm.quest_state.has(ID) or WasherQuest.foam(farm) != 0.0:
			return "The colony should be quiet on the day the washer is put right."
		GameClock.advance(0.25 / GameClock.HOURS_PER_DAY)
		farm.side_quests()
		if not farm.quest_state.has(ID):
			return "The button should come on the next day."
		farm.update_quests()
		return "" if farm.quest_state.has(ID) and TryoutCorner.page_for(farm) == ID else "The button should come after the washer.")


## Whatever was chosen for them, the three inventions all run until the joint is put right.
func test_everything_runs_until_the_joint_is_put_right() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		_offer(farm)
		var beetles: Dictionary = farm.side_state[BeetleQuest.ID]
		beetles.merge({"stage": "chosen", "pick": "rest"}, true)
		farm.side_state[WasherQuest.ID].merge({"stage": "chosen", "pick": "boots"}, true)
		for stage: String in ["", "walk", "fix", "count"]:
			var stuck: String = _reach(farm, who, stage)
			var loud: bool = stage != "count"
			if stuck != "" or (BeetleQuest.running(farm).size() == BeetleQuest.COUNT) != loud or (WasherQuest.foam(farm) == 1.0) != loud:
				return "'%s' has %d beetles and %s foam. %s" % [stage, BeetleQuest.running(farm).size(), WasherQuest.foam(farm), stuck]
			if BeetleQuest.can_catch(farm, 0):
				return "These beetles are not to be caught again."
		return "")


# --- A guest ----------------------------------------------------------------------

func test_a_guest_can_do_it_all_and_only_from_the_right_place() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_offer(farm)
		var who: String = net._id(guest)
		var wrong: bool = true
		for i: int in 12:
			var stage: String = farm.side_state[ID].stage
			if stage == "chosen":
				break
			var job: Array = _next(farm) if stage != "home" else [&"side_choose", "lights", TryoutCorner.NETTIE_AT]
			if stage == "count" and wrong:
				job[1] = 8.0
			var fault: String = Umbrellas._refused_elsewhere(net, farm, guest, ID, job, job[2])
			if fault != "":
				return fault
			net._walk(who, job[2])
			var reply: Variant = net._ask(guest, job[0], [ID, job[1]])
			var row: Dictionary = farm.side_state[ID]
			if not reply is Dictionary or reply.ok == (stage == "count" and wrong) or row.by != who:
				return "Host missed %s: %s" % [job, reply]
			wrong = wrong and stage != "count"
			if not net._both(func() -> bool: return guest.commands.state.side_state[ID] == row):
				return "The guest's copy missed %s." % [job]
			if Q.known(guest.commands.state) != Q.known(farm) or Q.crossed(guest.commands.state) != Q.crossed(farm):
				return "The guest sees another line than the host."
		return "" if farm.side_state[ID].pick == "lights" and QuestEngine.is_done(farm, ID) else "Lost the guest's choice.")


## Both are at the line. The host goes on before the guest's press arrives: a test with the lamp is then no
## answer in Nettie's book, not even at joint 5, which is the right number there, and it mends nothing.
func test_a_late_lamp_press_does_nothing() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		var who: String = net._id(guest)
		for case: Array in [["fix", Q.spot(5)], ["count", Q.spot(5)], ["count", TryoutCorner.NETTIE_AT]]:
			farm.side_state[ID] = SideCase.EMPTY.duplicate()
			var stuck: String = _reach(farm, farm.local_player_id, "walk")
			net._host_sync.send_farm()
			if stuck != "" or not net._both(func() -> bool: return guest.commands.state.side_state[ID] == farm.side_state[ID]):
				return stuck + " The guest doesn't see the line."
			stuck = _reach(farm, farm.local_player_id, case[0])
			var held: Array = [farm.side_state[ID].duplicate(), GameClock.elapsed_days]
			net._walk(who, case[1])
			var reply: Variant = net._ask(guest, &"side_answer", [ID, 5.0])
			if stuck != "" or not reply is Dictionary or reply.ok or reply.line != SideCase.words("moved_on") or [farm.side_state[ID], GameClock.elapsed_days] != held:
				return "%s took a late test with the lamp: %s %s %s." % [case, reply, farm.side_state[ID], stuck]
		return "")


# --- On the farm ------------------------------------------------------------------

## The quest's marker leads to a joint that the player can use: the first it can be, and the crossed one in the end.
func test_the_marker_leads_to_the_joint() -> String:
	var held: Dictionary = GameState.side_state[ID]
	var why: String = ""
	for joint: int in range(1, Q.joints() + 1):
		for stage: String in ["walk", "fix"]:
			GameState.side_state[ID] = SideCase.EMPTY.merged({"stage": stage, "found": 1, "value": Q.written(joint, joint if stage == "fix" else Q.joints(), 0)}, true)
			if StationLayout.site_at("helper_line").distance_to(Q.spot(joint)) > 0.01:
				why = "At '%s' the marker is not at joint %d." % [stage, joint]
	GameState.side_state[ID] = held
	return why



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
	var at_nettie: Vector2 = TryoutCorner.NETTIE_AT + Vector2(-0.6, 1.2)
	await world._stand(at_nettie)
	root.push_input(world._press(KEY_E))
	await world._frames(4)
	var page := farm.get_child(-1) as SideCardUI
	if page == null or page.quest != ID:
		return "E at Nettie should open the button's page."
	while Time.get_ticks_msec() < page._hold_until:
		await world._frames(1)
	pages._press(KEY_DOWN)
	pages._press(KEY_ENTER)
	await world._frames(3)
	page._close.pressed.emit()
	await world._frames(2)
	for i: int in int(Q.tune().tests) + 1:
		var fix: bool = GameState.side_state[ID].stage == "fix"
		var joint: int = _middle(GameState)
		await world._stand(Q.spot(joint) + Vector2(0.3, 0.7))
		var verb: String = Q.line("verb_fix" if fix else "verb_lamp", {"joint": str(joint)})
		if world._verb(farm) != verb:
			return "At joint %d the prompt is '%s'." % [joint, world._verb(farm)]
		root.push_input(world._press(KEY_E))
		await world._frames(4)
	if GameState.side_state[ID].stage != "count":
		return "E along the line came only to %s." % [GameState.side_state[ID]]
	await world._stand(Q.spot(3) + Vector2(0.3, 0.7))
	if world._verb(farm).contains("joint"):
		return "The line needs no lamp any more."
	await world._stand(at_nettie)
	root.push_input(world._press(KEY_E))
	await world._frames(4)
	page = farm.get_child(-1) as SideCardUI
	if page == null or page.quest != ID:
		return "E at Nettie should open the button's page again."
	while Time.get_ticks_msec() < page._hold_until:
		await world._frames(1)
	for key: String in [str(Q.right_answer()), SideCase.words("answer")]:
		for stop: Control in page._stops:
			if stop is Button and stop.text == key:
				stop.pressed.emit()
	await world._frames(4)
	return "" if GameState.side_state[ID].stage == "home" else "The number did not reach the farm."


func test_the_line_and_the_inventions_show_the_quest() -> String:
	return await Ground.new()._on_the_farm(_look, _start)


func _look(world: RefCounted, farm: Node) -> String:
	var line := farm.find_child("HelperLine", true, false) as HelperLine
	var beetles := farm.find_child("BrushBeetles", true, false) as BrushBeetles
	var umbrellas := farm.find_child("SquareUmbrellas", true, false) as SquareUmbrellas
	if line == null or beetles == null or umbrellas == null or not line.visible or line.posts.size() != Q.joints():
		return "The line should be up, with all its joints."
	var ribbons: Callable = func() -> int: return line.ribbons.filter(func(one: Node3D) -> bool: return one.visible).size()
	for case: Array in [["walk", Q.written(1, 16, 0), "", 0, true], ["walk", Q.written(9, 16, 8), "", 8, true], ["walk", Q.written(9, 12, 12), "", 8, true], ["walk", Q.written(9, 12, 12), "", 8, true, 0], ["count", 0.0, "", 0, false],
			["chosen", 0.0, "bell", 0, false], ["chosen", 0.0, "lights", 0, false], ["chosen", 0.0, "stop", 0, false]]:
		# A full lamp, like one that Nettie has just charged, hangs on no post.
		var used: bool = case[0] == "walk" and case[1] != Q.written(1, 16, 0) and case.size() == 5
		GameState.side_state[ID].merge({"stage": case[0], "value": case[1], "pick": case[2], "found": int(used)}, true)
		GameState.side_changed.emit()
		await world._frames(2)
		if ribbons.call() != case[3] or line.lamp.visible != used:
			return "%s shows %d ribbons." % [case, ribbons.call()]
		if line.lamp.visible and line._steady != (Q.known(GameState)[2] < Q.known(GameState)[0]):
			return "%s: the lamp should flicker only past the crossed joint." % [case]
		if beetles.modes.all(func(mode: String) -> bool: return mode == "run") != case[4]:
			return "%s: the beetles don't follow the button." % [case]
		if [line._bell.visible, line.lanterns[0].visible, line._red.visible] != [case[2] == "bell", case[2] == "lights", case[2] == "stop"]:
			return "%s shows the wrong thing on the line." % [case]
		var turns: Dictionary[bool, bool] = {}
		var held: float = GameClock.elapsed_days
		for i: int in 24:
			GameClock.elapsed_days = held + i * 0.5 / GameClock.DEFAULT_SECONDS_PER_DAY
			turns[umbrellas._should_open()] = true
		GameClock.elapsed_days = held
		if (turns.size() == 2) != case[4]:
			return "%s: the umbrellas don't follow the button." % [case]
	return ""


func test_nothing_is_in_anybodys_way() -> String:
	var things: Array = [["the button", Q.spot(0), 0.2]]
	for joint: int in range(1, Q.joints() + 1):
		things.append(["post %d" % joint, Q.spot(joint), 0.15])
	return Beetles.in_the_way(things)


# --- The page ---------------------------------------------------------------------

func test_the_picture_shows_what_is_known() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		var section: GDScript = load(TryoutCorner.PICTURES[ID])
		if section.halves() != ([16, 8, 4, 2, 1] as Array[int]):
			return "Halving goes %s." % [section.halves()]
		var stuck: String = _reach(farm, who, "walk")
		for i: int in int(Q.tune().tests):
			var view: Dictionary = section.shown(farm)
			var now: Array[int] = Q.known(farm)
			if view.joints.count(1) != now[1] - now[0] + 1 or view.joints.count(0) != now[0] - 1 or view.left != Q.tune().tests - i or view.joints[Q.crossed(farm) - 1] != 1:
				return "%s Before test %d it shows %s." % [stuck, i + 1, view]
			_stand(farm, who, Q.spot(_middle(farm)))
			farm.side_answer(ID, float(_middle(farm)))
		_reach(farm, who, "home")
		return "" if section.shown(farm).joints.find(3) == Q.crossed(farm) - 1 else "The mended joint should stand out.")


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
	var touch := preload("res://tests/test_press_once.gd").new()
	var longest: float = 7.0
	for wrong: Array in Q.tune().wrong:
		if Q.hint(GameState, wrong[0]).length() > Q.hint(GameState, longest).length():
			longest = wrong[0]
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		root.size = size
		root.content_scale_size = GameSettings.units_for(size)
		SideCardUI.open_for(farm, ID, Q.card)
		var page := farm.get_child(-1) as SideCardUI
		var samples: Array = [["", 0.0, 0, ""], ["walk", Q.written(1, 16, 0), 0, ""], ["walk", Q.written(9, 12, 12), 2, ""], ["walk", Q.written(5, 16, 4), 4, ""], ["fix", Q.written(16, 16, 15), 4, ""],
			["count", 0.0, 0, ""], ["count", longest, 1, ""], ["home", 0.0, 0, ""]]
		for pick: String in Q.PICKS:
			samples.append(["chosen", 0.0, 0, pick])
		for sample: Array in samples + [["", 0.0, 0, ""]]:
			GameState.side_state[ID].merge({"stage": sample[0], "value": sample[1], "found": sample[2], "pick": sample[3]}, true)
			GameState.side_changed.emit()
			var late: String = await PhonePages._until_the_phone_looks([page])
			if late != "":
				return "%s %s: %s" % [size, sample, late]
			var why: String = Beetles.reason_in_view(page) if sample[0] == "count" and sample[2] != 0 else ""
			if why == "":
				why = await Fit.new()._fits(page, false)
			if "".join(Q.card(GameState.side_state[ID]).lines).contains("{"):
				why = "A number is missing in the words."
			if why != "":
				return "%s %s: %s" % [size, sample, why]
		while Time.get_ticks_msec() < page._hold_until:  # A page that has just changed takes no press yet.
			await world._frames(1)
		for stop: Control in page._stops:
			if stop is Button and stop.text == PlayerText.glue(Q.line("start")):
				page._scroll.ensure_control_visible(stop)  # The look at the lines scrolled the button away.
				await world._frames(3)
				touch._tap(stop)
				break
		await world._frames(4)
		if GameState.side_state[ID].stage != "walk":
			return "A tap at %s did not take the lamp." % size
		page.free()
	# An open page sees by itself that the lamp is full again.
	GameState.side_state[ID].merge({"stage": "walk", "value": Q.written(9, 12, 12), "found": 0, "pick": "", "wait_until": GameClock.elapsed_days + 1.0}, true)
	SideCardUI.open_for(farm, ID, Q.card)
	var waiting := farm.get_child(-1) as SideCardUI
	await world._frames(5)
	var before: Array = waiting._said.duplicate()
	GameState.side_state[ID].wait_until = 0.0
	var until: int = Time.get_ticks_msec() + 3000
	while waiting._said == before and Time.get_ticks_msec() < until:
		await world._frames(1)
	var stays: bool = waiting._said == before
	waiting.free()
	return "The open page still says that the lamp is charging." if stays else ""
