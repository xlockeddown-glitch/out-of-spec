extends RefCounted

const Q := RickLevelQuest
const HOST := GameState.HOST_PLAYER_ID
const Setup := MeasurementSetup


func test_reversal_separates_shelf_and_level() -> String:
	var data := Q.tune()
	var forward := Q.reading(0, false)
	var reverse := Q.reading(0, true)
	if forward != 0 or reverse != -4 or (forward - reverse) / 2 != data.shelf_marks \
			or (forward + reverse) / 2 != data.tool_marks:
		return "The two readings do not separate the errors."
	return "" if Q.reading(-2, false) == -2 and Q.reading(-2, true) == -2 else "The corrected shelf has unequal readings."


func test_wrong_tries_and_each_tape() -> String:
	return Setup.solo(Setup.Offers._before_rick_level, func(farm: Node) -> String:
		if farm.side_step(Q.ID, "talk").ok:
			return "Rick took an answer from home."
		Setup.stand(farm, HOST, DownstreamCase.RILL_AT)
		farm._in_transit[HOST] = true
		if farm.side_step(Q.ID, "talk").ok:
			return "Rick took an answer in transit."
		farm._in_transit.erase(HOST)
		farm._campers[HOST] = true
		CoopBeds.in_bed.append(HOST)
		var camp_reply: Dictionary = farm.side_step(Q.ID, "talk")
		CoopBeds.in_bed.pop_back()
		farm._campers.erase(HOST)
		if camp_reply.ok:
			return "Rick took an answer from a camper."
		var started: Dictionary = farm.farm_to_dict()
		for pick: String in Q.TAPE:
			var error: String = farm.farm_from_dict(started.duplicate(true))
			if error != "":
				return error
			Setup.stand(farm, HOST, DownstreamCase.RILL_AT)
			var xp: int = farm.lab_xp
			var credits: int = farm.credits
			if not farm.side_step(Q.ID, "talk").ok or farm.side_read(Q.ID, 1).ok \
					or not farm.side_read(Q.ID, 0).ok or not farm.side_read(Q.ID, 1).ok:
				return "The readings can be skipped or can't be taken."
			for guess: float in [10.0, 11.0]:
				if not Setup.miss(farm, Q.ID, guess, Q.line("split_hint")):
					return "The diagnosis gave no hint or took the wrong time."
			if not farm.side_answer(Q.ID, 12.0).ok or not Setup.miss(farm, Q.ID, Q.CHECK, Q.line("slides")):
				return "The unadjusted shelf didn't tip."
			for turn: float in [-1.0, -2.0, -3.0, -4.0]:
				if not farm.side_answer(Q.ID, turn).ok:
					return "The screw wouldn't turn."
			if not Setup.miss(farm, Q.ID, Q.CHECK, Q.line("slides_back")):
				return "The shelf didn't tip the other way."
			for turn: float in [-3.0, -2.0]:
				if not farm.side_answer(Q.ID, turn).ok:
					return "The screw wouldn't turn back."
			if not farm.side_answer(Q.ID, Q.CHECK).ok or not farm.side_choose(Q.ID, pick).ok:
				return "The level shelf couldn't be labeled."
			if farm.side_state[Q.ID].pick != pick or farm.lab_xp != xp + 70 or farm.credits != credits \
					or not QuestEngine.is_done(farm, Q.ID) or farm.side_choose(Q.ID, pick).ok:
				return "The ending or payment didn't stick."
			GameClock.elapsed_days = 5.25
		return "")


func test_half_a_reading_survives_a_save() -> String:
	return Setup.solo(Setup.Offers._before_rick_level, func(farm: Node) -> String:
		Setup.stand(farm, HOST, DownstreamCase.RILL_AT)
		if not farm.side_step(Q.ID, "talk").ok or not farm.side_read(Q.ID, 0).ok:
			return "Couldn't take the first reading."
		return Setup.reload(farm, Q.ID, func(loaded: Node) -> bool:
			Setup.stand(loaded, HOST, DownstreamCase.RILL_AT)
			return loaded.side_read(Q.ID, 1).ok))


func test_a_guest_can_set_the_level_and_label_it() -> String:
	var net := Setup.Net.new()
	return net._play(func(farm: Node, guest: Node) -> String:
		Setup.Offers._before_rick_level(farm)
		farm.side_quests()
		Setup.stand(farm, net._id(guest), DownstreamCase.RILL_AT)
		return Setup.guest_steps(net, farm, guest, Q.ID, [
			[&"side_step", "talk"], [&"side_read", 0], [&"side_read", 1], [&"side_answer", 12.0],
			[&"side_answer", -1.0], [&"side_answer", -2.0], [&"side_answer", float(Q.CHECK)], [&"side_choose", "turn"]]))


class MeasurementSetup:
	const Offers := preload("res://tests/test_load_offers.gd")
	const Net := preload("res://tests/test_burrow_coop.gd")
	const Walkers := preload("res://scripts/autoload/CoopWalkers.gd")
	const HOST := GameState.HOST_PLAYER_ID

	static func solo(prepare: Callable, body: Callable) -> String:
		var held := [GameClock.elapsed_days, GameClock.morning_waits, FarmCommands.guest]
		GameClock.elapsed_days = 5.25
		GameClock.morning_waits = true
		FarmCommands.guest = false
		var farm: Node = Offers.new()._farm()
		var walkers := Walkers.new()
		farm.walkers_node = walkers
		walkers.farm = farm
		prepare.call(farm)
		farm.side_quests()
		var why: String = body.call(farm)
		walkers.free()
		farm.free()
		GameClock.elapsed_days = held[0]
		GameClock.morning_waits = held[1]
		FarmCommands.guest = held[2]
		return why

	static func stand(farm: Node, who: String, at: Vector2) -> void:
		farm._walkers().stand(who, Vector3(at.x, 0, at.y))

	static func miss(farm: Node, id: String, amount: float, text: String) -> bool:
		var before := GameClock.elapsed_days
		var reply: Dictionary = farm.side_answer(id, amount)
		return not reply.ok and reply.line == text and is_equal_approx(GameClock.elapsed_days - before, SideCase.WRONG_DAYS)

	static func reload(farm: Node, id: String, resume: Callable) -> String:
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var copy: Node = Offers.new()._farm()
		var walkers := Walkers.new()
		walkers.farm = copy
		copy.walkers_node = walkers
		var why: String = copy.farm_from_dict(saved.duplicate(true))
		if why == "" and (copy.side_state[id] != farm.side_state[id] or not resume.call(copy)):
			why = "The saved activity changed or couldn't continue."
		if why == "":
			saved.side_state.erase(id)
			saved.quest_state.erase(id)
			why = copy.farm_from_dict(saved)
			if why == "" and copy.side_state[id] != SideCase.EMPTY:
				why = "An old save lost its clean row."
		walkers.free()
		copy.free()
		return why

	static func guest_steps(net: RefCounted, farm: Node, guest: Node, id: String, tasks: Array) -> String:
		for task: Array in tasks:
			if not net._see([guest]):
				return "The guest doesn't see the current card."
			var reply: Variant = net._ask(guest, task[0], [id, task[1]])
			if not reply is Dictionary or not reply.ok or farm.side_state[id].by != net._id(guest):
				return "Guest command %s failed: %s." % [task, reply]
		net._host_sync.send_farm()
		return "" if net._both(func() -> bool: return guest.commands.state.side_state[id] == farm.side_state[id] \
			and QuestEngine.is_done(guest.commands.state, id)) else "The guest didn't get the ending."


func test_talking_to_rick_keeps_the_river_quest_reachable() -> String:
	var world := preload("res://tests/test_claim_world.gd").new()
	var saved := world._saved()
	GameState.side_state = SideCase.clean()
	GameState.quest_state.erase(Q.ID)
	GameState.quest_state.erase(RiverSpeedQuest.ID)
	Setup.Offers._before_rick_level(GameState)
	Setup.Offers._before_river_speed(GameState)
	GameState.side_quests()
	var farm: Node = await world._open_farm()
	await world._stand(DownstreamCase.RILL_AT)
	var why: String = ""
	if farm._npc_target().get("npc", "") != Q.NPC:
		why = "Rick isn't at the pump house."
	else:
		farm._talk_to_npc(Q.NPC)
		await world._frames()
		var shelf := _live_card(farm, Q.ID)
		if shelf == null:
			why = "Talking to Rick didn't open the shelf card."
		else:
			shelf._hold_until = 0
			shelf._again.pressed.emit()
			await world._frames()
			var river := _live_card(farm, RiverSpeedQuest.ID)
			if river == null:
				why = "Rick's river quest disappeared."
			else:
				river.free()
				farm._talk_to_npc(Q.NPC)
				if _live_card(farm, Q.ID) == null:
					why = "The shelf couldn't be reached after the river."
	world._end_farm(farm)
	world._put_back(saved)
	return why


func _live_card(parent: Node, id: String) -> SideCardUI:
	for child: Node in parent.get_children():
		if child is SideCardUI and child.quest == id and not child.is_queued_for_deletion():
			return child
	return null
