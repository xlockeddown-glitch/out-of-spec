extends RefCounted

const Clock := preload("res://scripts/quest/frostline_clock_quest.gd")
const ID := Clock.ID
const HOST := GameState.HOST_PLAYER_ID
const Farm := preload("res://scripts/autoload/GameState.gd")
const Walkers := preload("res://scripts/autoload/CoopWalkers.gd")
const Offers := preload("res://tests/test_load_offers.gd")

var net := preload("res://tests/test_burrow_coop.gd").new()


func test_numbers_from_the_log() -> String:
	var sent: int = Clock.tune("sent_h") * 60 + Clock.tune("sent_m")
	var received: int = 10 * 60 + 28
	var delay: float = float(received - sent) / 2.0
	if sent != 9 * 60 + 12 or delay != 38 or Clock.one_way() != delay or Clock.slip() != 1:
		return "The log and the one-way delay disagree."
	if Clock.received_min() != received or Clock.true_min() != received + delay or Clock.nights() != 4:
		return "The clock correction or the trip length moved."
	if Clock.facts().sent != "09:12" or Clock.facts().shown != "10:28" or Clock.facts().packed != "11:06":
		return "The displayed times disagree with the log."
	return ""


func _solo(body: Callable) -> String:
	var held: Array = [GameClock.elapsed_days, GameClock.morning_waits, FarmCommands.guest]
	GameClock.elapsed_days = 5.25
	GameClock.morning_waits = true
	FarmCommands.guest = false
	var farm := Farm.new()
	farm._set_up_farm(77)
	farm.walkers_node = Walkers.new()
	Offers._before_frostline(farm)
	farm.side_quests()
	var why: String = body.call(farm)
	farm.walkers_node.free()
	farm.free()
	GameClock.elapsed_days = held[0]
	GameClock.morning_waits = held[1]
	FarmCommands.guest = held[2]
	return why


func _home(farm: Node, who: String) -> void:
	var at: Vector3 = WalkArea.get_area(BShift.ID).cell_to_world(BShift.CELLS.wendell)
	farm._walkers().in_area[who] = {"area": BShift.ID, "pose": [at.x, at.y, at.z, 0.0, 0.0]}


func _base(farm: Node, who: String, depth: int = 0, away: float = 0.0) -> void:
	var at: Vector3 = FrostlineClock.AT + Vector3(away, 0.0, 0.0)
	farm.player_places[who] = [Clock.ZONE, depth]
	farm._walkers().in_area.erase(who)
	farm._walkers().on_moon[who] = {"moon": CoopWalkers.moon_room(Clock.ZONE, depth),
		"pose": [at.x, at.y, at.z, 0.0, 0.0]}


func _reach_trip(farm: Node) -> bool:
	_home(farm, HOST)
	if not farm.side_step(ID, "talk").ok or farm.side_state[ID].stage != "asked":
		return false
	_base(farm, HOST)
	return farm.side_step(ID, "open").ok and farm.side_state[ID].stage == "read" \
		and farm.side_read(ID, 0).ok and farm.side_read(ID, 1).ok and farm.side_state[ID].stage == "trip"


func test_each_ending_pays_and_leaves_its_clock() -> String:
	for index: int in Clock.PICKS.size():
		var why := _solo(func(farm: Node) -> String:
			var pick: String = Clock.PICKS[index]
			var xp: int = farm.lab_xp
			var credits: int = farm.credits
			if not _reach_trip(farm) or not farm.side_answer(ID, 37.0 + index).ok \
					or farm.side_state[ID].stage != "offset" or not farm.side_answer(ID, Clock.SLOW).ok:
				return "Could not reach the choice for " + pick
			var kept: Array[String] = []
			farm.side_changed.connect(func() -> void: kept.append(FrostlineClock._pick(farm)))
			var reply: Dictionary = farm.side_choose(ID, pick)
			if not reply.ok or reply.line != Clock.line(Clock.ENDINGS[pick]).format(Clock.facts()) \
					or farm.side_state[ID].stage != pick or farm.side_state[ID].pick != pick:
				return "Wrong ending for " + pick
			if not QuestEngine.is_done(farm, ID) or farm.lab_xp != xp + 80 or farm.credits != credits \
					or int(farm.quest_points.get(HOST, {}).get(ID, 0)) != 1 or farm.side_choose(ID, pick).ok:
				return "Incorrect payment for " + pick
			var model := Node3D.new()
			FrostlineClock.show(model, kept[0] if not kept.is_empty() else "")
			var matches: bool = model.has_node("Note") and model.has_node("ClockB") == (pick == "pair")
			model.free()
			return "" if matches and GameClock.elapsed_days == 5.25 else "Wrong clock or elapsed time for " + pick)
		if why != "":
			return why
	return ""


func test_wrong_answers_explain_themselves() -> String:
	return _solo(func(farm: Node) -> String:
		if not _reach_trip(farm):
			return "Could not reach the log."
		for check: Array in [[76.0, "why_round"], [0.0, "why_zero"], [40.0, "why_gap"],
				[Clock.FAST, "why_fast"], [Clock.RIGHT, "why_right"]]:
			if check[1] == "why_fast" and not farm.side_answer(ID, 38.0).ok:
				return "Could not reach the offset."
			var stage: String = farm.side_state[ID].stage
			var hint: String = Clock.line(check[1]).format(Clock.facts())
			var reply: Dictionary = farm.side_answer(ID, check[0])
			if reply.ok or reply.line != hint or farm.side_state[ID].stage != stage \
					or not Clock.card(farm.side_state[ID], true).lines.has(hint):
				return "Wrong hint for " + str(check[0])
		return "")


func test_wrong_place_at_each_stage() -> String:
	return _solo(func(farm: Node) -> String:
		if farm.side_step(ID, "talk").ok:
			return "Wendell answered from the farm."
		_home(farm, HOST)
		if not farm.side_step(ID, "talk").ok or farm.side_step(ID, "open").ok:
			return "The base clock opened in B Shift."
		_base(farm, HOST, 1)
		if farm.side_step(ID, "open").ok:
			return "The wrong depth counted."
		_base(farm, HOST)
		if not farm.side_step(ID, "open").ok or farm.side_read(ID, 1).ok:
			return "The clock should be read before the log."
		_base(farm, HOST, 0, 50.0)
		if farm.side_read(ID, 0).ok:
			return "Read the clock from out of reach."
		_base(farm, HOST)
		if not farm.side_read(ID, 0).ok or not farm.side_read(ID, 1).ok:
			return "Could not read the log."
		for step: Array in [[38.0, "offset"], [Clock.SLOW, "set"]]:
			_base(farm, HOST, 0, 50.0)
			if farm.side_answer(ID, step[0]).ok:
				return "Answered from out of reach."
			_base(farm, HOST)
			if not farm.side_answer(ID, step[0]).ok or farm.side_state[ID].stage != step[1]:
				return "Could not answer at the clock."
		_base(farm, HOST, 0, 50.0)
		return "Chose from out of reach." if farm.side_choose(ID, "pair").ok else "")


func test_save_in_the_middle_and_load_an_old_save() -> String:
	return _solo(func(farm: Node) -> String:
		if not _reach_trip(farm) or not farm.side_answer(ID, 38.0).ok:
			return "Could not reach the offset."
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var loaded := Farm.new()
		loaded.walkers_node = Walkers.new()
		var why: String = loaded.farm_from_dict(saved.duplicate(true))
		if why == "":
			_base(loaded, HOST)
			if loaded.side_state[ID] != farm.side_state[ID] or not loaded.side_answer(ID, Clock.SLOW).ok:
				why = "Could not resume at the offset."
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		if why == "":
			why = loaded.farm_from_dict(saved)
		if why == "" and loaded.side_state[ID] != SideCase.EMPTY:
			why = "An old save did not get a clean row."
		loaded.walkers_node.free()
		loaded.free()
		return why)


func test_guest_answers_over_the_command_path() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_frostline(farm)
		farm.side_quests()
		var who: String = net._id(guest)
		_home(farm, who)
		var reply: Variant = net._ask(guest, &"side_step", [ID, "talk"])
		if not reply is Dictionary or not reply.ok:
			return "The guest could not speak to Wendell."
		_base(farm, who)
		for command: Array in [[&"side_step", "open", "read"], [&"side_read", 0, "read"],
				[&"side_read", 1, "trip"], [&"side_answer", 38.0, "offset"],
				[&"side_answer", Clock.SLOW, "set"], [&"side_choose", "pair", "pair"]]:
			reply = net._ask(guest, command[0], [ID, command[1]])
			if not reply is Dictionary or not reply.ok or farm.side_state[ID].stage != command[2] \
					or farm.side_state[ID].by != who:
				return "The guest could not reach %s: %s" % [command[2], reply]
		net._host_sync.send_farm()
		var copy: Node = guest.commands.state
		return "" if net._both(func() -> bool: return copy.side_state[ID] == farm.side_state[ID] \
			and QuestEngine.is_done(copy, ID)) else "The guest did not get the ending.")
