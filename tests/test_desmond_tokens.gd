extends RefCounted

const Q := DesmondTokensQuest
const Setup := preload("res://tests/test_rick_level.gd").MeasurementSetup
const HOST := GameState.HOST_PLAYER_ID
const FIRST_WEIGH := 715  # Tokens 1 to 3 on the left and 4 to 6 on the right.


static func _candidates(tilt: int) -> Array[int]:
	if tilt > 0:
		return [1, 2, 3]
	if tilt < 0:
		return [4, 5, 6]
	return [7, 8, 9]


static func _last_token(group: Array[int], tilt: int) -> int:
	return group[0] if tilt > 0 else group[1] if tilt < 0 else group[2]


static func _move(farm: Node, token: int, moves: int) -> bool:
	for step: int in moves:
		var row: Dictionary = farm.side_state[Q.ID]
		if not farm.side_answer(Q.ID, Q.move_arg(Q.layout(row), token)).ok:
			return false
	return true


static func _first(farm: Node) -> bool:
	for token: int in range(1, 7):
		if not _move(farm, token, 1 if token <= 3 else 2):
			return false
	return farm.side_answer(Q.ID, Q.WEIGH + FIRST_WEIGH).ok


static func _second(farm: Node) -> int:
	var row: Dictionary = farm.side_state[Q.ID]
	var group := _candidates(Q.result_of(row, false))
	if not farm.side_answer(Q.ID, Q.CLEAR).ok or not _move(farm, group[0], 1) or not _move(farm, group[1], 2):
		return 0
	if not farm.side_answer(Q.ID, Q.WEIGH + Q.layout(farm.side_state[Q.ID])).ok:
		return 0
	return _last_token(group, Q.result_of(farm.side_state[Q.ID], true))


func test_any_of_the_nine_takes_two_weighings() -> String:
	if Q.tune().minutes * 2 != 10 or Q.tune().normal_g <= Q.tune().lighter_by_g or Q.tune().lighter_by_g <= 0:
		return "The token masses or meeting times are wrong."
	for odd: int in range(1, 10):
		var group := _candidates(Q.lean(FIRST_WEIGH, odd))
		var positions: int = Q.PLACES[group[0] - 1] + 2 * Q.PLACES[group[1] - 1]
		if _last_token(group, Q.lean(positions, odd)) != odd:
			return "The two tilts did not identify token %d." % odd
	return ""


func test_a_failed_meeting_redraws_and_practice_keeps_the_tag() -> String:
	return Setup.solo(Setup.Offers._before_desmond_tokens, func(farm: Node) -> String:
		if farm.side_step(Q.ID, "talk").ok:
			return "Desmond took an answer from home."
		Setup.stand(farm, HOST, UmbraQuests.spot(UmbraQuests.DESMOND))
		var xp: int = farm.lab_xp
		var credits: int = farm.credits
		var before := GameClock.elapsed_days
		if not farm.side_step(Q.ID, "talk").ok or not _first(farm):
			return "The first weighing failed."
		var odd := _second(farm)
		if odd == 0 or GameClock.elapsed_days != before or farm.side_answer(Q.ID, Q.WEIGH).ok:
			return "Trying the pans charged time or allowed a third weighing."
		var wrong: int = odd % 9 + 1
		if not Setup.miss(farm, Q.ID, Q.GUESS + wrong, Q.line("miss", {"token": SP811.integer(odd)})):
			return "The meeting ended without a useful reply or the right cost."
		var row: Dictionary = farm.side_state[Q.ID]
		if row.stage != "weigh_one" or Q.layout(row) != 0 or Q.records(row) - Q.RETRY != odd or Q.light(farm, row) == odd or not _first(farm):
			return "The next set did not start clean with a different light token."
		odd = _second(farm)
		if odd == 0 or not farm.side_answer(Q.ID, Q.GUESS + odd).ok or Q.kept(farm.side_state[Q.ID]) != odd:
			return "The right token didn't reach the noticeboard."
		before = GameClock.elapsed_days
		if not farm.side_step(Q.ID, "play").ok or not _first(farm):
			return "The balance couldn't be played again."
		var practice_odd := _second(farm)
		if practice_odd == 0 or not farm.side_answer(Q.ID, Q.PRACTICE_GUESS + practice_odd).ok:
			return "The practice weighing failed."
		if GameClock.elapsed_days != before or Q.kept(farm.side_state[Q.ID]) != odd:
			return "Practice cost time or changed the tagged token."
		return "" if farm.lab_xp == xp + 90 and farm.credits == credits and QuestEngine.is_done(farm, Q.ID) else "Wrong reward.")


func test_the_first_weighing_and_seed_survive_a_save() -> String:
	return Setup.solo(Setup.Offers._before_desmond_tokens, func(farm: Node) -> String:
		Setup.stand(farm, HOST, UmbraQuests.spot(UmbraQuests.DESMOND))
		if not farm.side_step(Q.ID, "talk").ok or not _first(farm):
			return "Couldn't make the first weighing."
		return Setup.reload(farm, Q.ID, func(loaded: Node) -> bool:
			Setup.stand(loaded, HOST, UmbraQuests.spot(UmbraQuests.DESMOND))
			return _second(loaded) == Q.light(farm, farm.side_state[Q.ID])))


func test_guest_moves_tokens_and_finishes_over_the_command_path() -> String:
	var net := Setup.Net.new()
	return net._play(func(farm: Node, guest: Node) -> String:
		Setup.Offers._before_desmond_tokens(farm)
		farm.side_quests()
		Setup.stand(farm, net._id(guest), UmbraQuests.spot(UmbraQuests.DESMOND))
		# Lay out three against three. A token cycles from tray to left to right.
		var tasks: Array = [[&"side_step", "talk"]]
		for token: int in range(1, 7):
			tasks.append([&"side_answer", float(3 * token)])
			if token > 3:
				tasks.append([&"side_answer", float(3 * token + 1)])
		tasks.append([&"side_answer", float(Q.WEIGH + FIRST_WEIGH)])
		var first := Q.lean(FIRST_WEIGH, Q.light(farm, SideCase.EMPTY))
		var group := _candidates(first)
		var second: int = Q.PLACES[group[0] - 1] + 2 * Q.PLACES[group[1] - 1]
		var odd := _last_token(group, Q.lean(second, Q.light(farm, SideCase.EMPTY)))
		tasks.append_array([[&"side_answer", float(Q.CLEAR)], [&"side_answer", float(3 * group[0])],
			[&"side_answer", float(3 * group[1])], [&"side_answer", float(3 * group[1] + 1)],
			[&"side_answer", float(Q.WEIGH + second)], [&"side_answer", float(Q.GUESS + odd)]])
		return Setup.guest_steps(net, farm, guest, Q.ID, tasks))


func test_host_and_guest_can_move_different_tokens() -> String:
	var net := Setup.Net.new()
	return net._play(func(farm: Node, guest: Node) -> String:
		Setup.Offers._before_desmond_tokens(farm)
		farm.side_quests()
		for who: String in [HOST, net._id(guest)]:
			Setup.stand(farm, who, UmbraQuests.spot(UmbraQuests.DESMOND))
		if not farm.side_step(Q.ID, "talk").ok or not net._see([guest]) or not _move(farm, 1, 1):
			return "The host couldn't put token one on the pan."
		var reply: Variant = net._ask(guest, &"side_answer", [Q.ID, float(Q.move_arg(0, 2))])
		var positions := Q.layout(farm.side_state[Q.ID])
		return "" if reply is Dictionary and reply.ok and Q.pan(positions, 1) == 1 and Q.pan(positions, 2) == 1 \
			and net._see([guest]) else "A guest's move replaced the host's token.")


func test_desmonds_camp_interaction_opens_the_balance() -> String:
	var world := preload("res://tests/test_claim_world.gd").new()
	var saved := world._saved()
	GameState.side_state = SideCase.clean()
	GameState.quest_state.erase(Q.ID)
	Setup.Offers._before_desmond_tokens(GameState)
	GameState.side_quests()
	var farm: Node = await world._open_farm()
	for tick: int in UmbraCamp.SETTLE_FRAMES + 2:
		await world._tree().physics_frame
	await world._stand(UmbraQuests.spot(UmbraQuests.DESMOND))
	var why: String = ""
	if farm._umbra_target().get("umbra", -1) != UmbraQuests.DESMOND:
		why = "Desmond isn't reachable at the Umbra camp."
	else:
		farm._umbra_talk(UmbraQuests.DESMOND)
		var page: Node = null
		for child: Node in farm.get_children():
			if child is SideCardUI and child.quest == Q.ID:
				page = child
				break
		if page == null:
			why = "Talking to Desmond didn't open the balance card."
	world._end_farm(farm)
	world._put_back(saved)
	return why
