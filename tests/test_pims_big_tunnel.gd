extends RefCounted

const Q := preload("res://scripts/quest/pim_map_quest.gd")
const ID := Q.ID
const HOST := GameState.HOST_PLAYER_ID
const ZONE := OlympusDepth.ZONE
const Offers := preload("res://tests/test_load_offers.gd")
const Walkers := preload("res://scripts/autoload/CoopWalkers.gd")
var net := preload("res://tests/test_burrow_coop.gd").new()

func test_bearings_and_chalk() -> String:
	var data := Q.tune()
	if data.forward != [40.0, 95.0, 148.0] or data.back != [220.0, 283.0, 320.0]:
		return "The six sights changed."
	for i: int in 3:
		var error: int = data.back[i] - data.forward[i] - 180
		var leg := Q.stop(i + 1) - Q.stop(i)
		var angle := rad_to_deg(atan2(leg.x, -leg.z))
		if error != [0, 8, -8][i] or not is_equal_approx(angle, float([40, 95, 140][i])):
			return "Check the sights and chalk on leg " + str(i)
	return "" if Q.bearing() == data.back[2] - 180 and Q.bearing() == data.forward[2] - 8 else "Wrong correction."

func _farm(body: Callable) -> String:
	var held := [GameClock.elapsed_days, GameClock.morning_waits, FarmCommands.guest]
	GameClock.elapsed_days = GameClock.elapsed_at_hour(6, 7)
	GameClock.morning_waits = true
	FarmCommands.guest = false
	var farm: Node = Offers.GameStateScript.new()
	farm._set_up_farm(77)
	farm.walkers_node = Walkers.new()
	Offers._before_pim_map(farm)
	var result: Variant = body.call(farm)
	farm.walkers_node.free()
	farm.free()
	GameClock.elapsed_days = held[0]
	GameClock.morning_waits = held[1]
	FarmCommands.guest = held[2]
	return result if result is String else "Test stopped early."

func _borrow(farm: Node) -> bool:
	farm.side_quests()
	var at := SecondCase.spot("pim")
	farm._walkers().stand(HOST, Vector3(at.x, 0, at.y))
	return farm.side_step(ID, "talk").ok and farm.side_state[ID].stage == "asked"

func _stand(farm: Node, i: int, who: String = HOST) -> void:
	var at := Q.stop(i)
	farm.rover_zone = ZONE
	farm.player_places[who] = [ZONE, 0]
	farm._walkers().out.erase(who)
	farm._walkers().in_zone[who] = {"zone": ZONE, "depth": 0, "pose": [at.x, 0.0, at.z, 0.0, 0.0]}

func _sights(farm: Node, count: int = 4) -> bool:
	if not _borrow(farm):
		return false
	for i: int in count:
		_stand(farm, i)
		if not farm.side_read(ID, i).ok or farm.side_state[ID].stage != ("sighted" if i == 3 else "asked"):
			return false
	return true

func test_both_gates() -> String:
	return _farm(func(farm: Node) -> String:
		farm.zones_unlocked.erase(ZONE)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before Olympus."
		farm.zones_unlocked.append(ZONE)
		farm.quest_state[GalleryQuests.ID].done = -1
		farm.side_state[GalleryQuests.ID].stage = "halved"
		farm.side_quests()
		return "Offered before hide and seek." if farm.quest_state.has(ID) else "")

func test_three_endings() -> String:
	var endings := {"warning": "warned", "rock": "explained", "magnet": "drawn"}
	for pick: String in endings:
		var why := _farm(func(farm: Node) -> String:
			var before := [farm.lab_xp, farm.credits, farm.quest_point_total(HOST), GameClock.elapsed_days]
			var answer: float = {"warning": 139.5, "rock": 140.0, "magnet": 140.5}[pick]
			if not _sights(farm) or not farm.side_answer(ID, 1002).ok or not farm.side_answer(ID, answer).ok:
				return "Stopped at %s for %s" % [farm.side_state[ID], pick]
			var reply: Dictionary = farm.side_choose(ID, pick)
			if not reply.ok or reply.line != Q.line(endings[pick]) or farm.side_state[ID].pick != pick \
					or not QuestEngine.is_done(farm, ID) or farm.side_choose(ID, pick).ok:
				return "Check ending " + pick
			if [farm.lab_xp - 80, farm.credits, farm.quest_point_total(HOST) - 1, GameClock.elapsed_days] != before:
				return "Check reward " + pick
			return "")
		if why != "":
			return why
	return ""

func test_wrong_answers() -> String:
	return _farm(func(farm: Node) -> String:
		if not _sights(farm):
			return "Missing sights."
		for guess: float in [1000, 1001, 1003, 1002, 150, 148, 139.49, 140.51]:
			var stage: String = farm.side_state[ID].stage
			var time: float = GameClock.elapsed_days
			var reply: Dictionary = farm.side_answer(ID, guess)
			if guess == 1002:
				if not reply.ok or farm.side_state[ID].stage != "found":
					return "Whale failed after a miss."
				continue
			var hint := Q.words("why" if stage == "found" else ("lunch" if guess == 1003 else "ends"))
			if Q.card(farm.side_state[ID], 3).hint != hint or reply.ok or reply.line != hint or hint.contains("{") or farm.side_state[ID].stage != stage \
					or farm.side_answer(ID, guess).ok or not is_equal_approx(GameClock.elapsed_days, time + SideCase.WRONG_DAYS):
				return "Check feedback or time for %s: %s" % [guess, reply]
		return "" if farm.side_answer(ID, 140).ok else "Correct answer refused.")

func test_wrong_place() -> String:
	return _farm(func(farm: Node) -> String:
		farm.side_quests()
		if farm.side_step(ID, "talk").ok or not _borrow(farm) or farm.side_read(ID, 0).ok:
			return "Check the ship."
		_stand(farm, 0)
		farm.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, Q.stop(1))
		if farm.side_read(ID, 1).ok:
			return "Used the parked rover instead of the walker."
		farm.player_places[HOST] = [ZONE, 1]
		if farm.side_read(ID, 0).ok:
			return "Read from below."
		_stand(farm, 0)
		farm._walkers().in_area[HOST] = {"area": OlympusCrawl.ID}
		if farm.side_read(ID, 0).ok:
			return "Read from a crawl."
		farm._walkers().in_area.clear()
		for i: int in 4:
			_stand(farm, i)
			if not farm.side_read(ID, i).ok:
				return "Missing stop."
		for task: Array in [["side_answer", 1002.0], ["side_answer", 140.0], ["side_choose", "rock"]]:
			farm.player_places[HOST] = [ZonePresence.FARM, 0]
			if farm.call(task[0], ID, task[1]).ok:
				return "Answered from home."
			_stand(farm, 3)
			if not farm.call(task[0], ID, task[1]).ok:
				return "Could not answer at Lunch."
		return "")

func test_old_and_midway_saves() -> String:
	return _farm(func(farm: Node) -> String:
		if not _sights(farm, 2):
			return "Could not reach Boot."
		var save: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var why: String = farm.farm_from_dict(save.duplicate(true))
		if why != "" or farm.side_state[ID].found != 3:
			return "Lost the first two stops. " + why
		_stand(farm, 2)
		if not farm.side_read(ID, 2).ok:
			return "Could not resume."
		save.quest_state.erase(ID)
		save.side_state.erase(ID)
		save.quests_known.erase(ID)
		why = farm.farm_from_dict(save)
		return why if farm.side_state[ID] == SideCase.EMPTY else "Old book had progress.")

func test_guest_answers_at_whale() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(6, 7)
		Offers._before_pim_map(farm)
		farm.side_quests()
		var who: String = net._id(guest)
		net._walk(who, SecondCase.spot("pim"))
		for i: int in [-1, 0, 1, 3, 2]:
			if i >= 0:
				_stand(farm, i, who)
			var page := Q.card(farm.side_state[ID], i)
			var done: Variant = net._ask(guest, page.action, [ID, page.choices.keys()[0]])
			if not (done is Dictionary and done.ok):
				return "Guest stopped at %d: %s" % [i, done]
		var question := Q.card(farm.side_state[ID], 2)
		var reply: Variant = net._ask(guest, question.action, [ID, question.choices.find_key("Whale")])
		if not (reply is Dictionary and reply.ok) or farm.side_state[ID].stage != "found" or farm.side_state[ID].by != who:
			return "Guest could not identify Whale: %s" % [reply]
		net._host_sync.send_farm()
		return "" if net._both(func() -> bool: return guest.commands.state.side_state[ID] == farm.side_state[ID]) else "Guest lost the answer.")
