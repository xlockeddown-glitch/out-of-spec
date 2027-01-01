extends RefCounted

const Net := preload("res://tests/test_claim_coop.gd")
const Solo := preload("res://tests/test_geralds_thirty.gd")
const ID: String = PeasQuest.ID
var net: Net = Net.new()

func _state(farm: Node) -> Array:
	return [farm.side_state.duplicate(true), GameClock.elapsed_days, farm.credits, farm.lab_xp, farm.quest_points.duplicate(true)]

func _free(farm: Node, guest: Node, act: StringName, arg: Variant) -> String:
	var before: Array = _state(farm)
	var reply: Variant = net._ask(guest, act, [ID, arg])
	if not reply is Dictionary or reply.ok or before != _state(farm):
		return "Not a free refusal: %s %s gave %s" % [act, arg, reply]
	return ""

func _late(farm: Node) -> String:
	var late: Node = net._join()
	if late == null or late.commands.state.side_state != farm.side_state:
		return "A new guest missed the book."
	var held: Array = [GameState.side_state, GameState.groundfall_state, GameState.quest_state, GameClock.elapsed_days]
	GameState.side_state = late.commands.state.side_state
	GameState.groundfall_state = late.commands.state.groundfall_state
	GameState.quest_state = late.commands.state.quest_state
	GameClock.elapsed_days = net._days[late]
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var camp: GroundfallCamp = GroundfallCamp.build()
	root.add_child(camp)
	var room := AiringCupboardRoom.new()
	root.add_child(room)
	room.build(WalkArea.get_area(AiringCupboard.ID))
	var row: Dictionary = farm.side_state[ID]
	var why: String = ""
	if camp._tray.get_node("Ten").is_visible_in_tree() != (row.stage != "sown") \
			or camp._tray.get_node("Tails").is_visible_in_tree() != (row.stage == "sprouted"):
		why = "Wrong tray for a new guest."
	if row.stage == "sprouted" and PeasQuest.line("cloth") not in PeasQuest.card(GameState.side_state[ID]).lines:
		why = "No hint for the new guest."
	if row.stage == "sown" and (not camp._photo.is_visible_in_tree() or room.find_child("PeaPlants", true, false).mesh.get_aabb().size.y < 1):
		why = "No supper or grown peas for the new guest."
	room.free()
	camp.free()
	GameState.side_state = held[0]
	GameState.groundfall_state = held[1]
	GameState.quest_state = held[2]
	GameClock.elapsed_days = held[3]
	return why

func test_alone_then_shared() -> String:
	for split: bool in [false, true]:
		var why: String = net._play(_complete.bind(split))
		if why != "":
			return why
	return ""

func _complete(farm: Node, guest: Node, split: bool) -> String:
	Solo.offer(farm, "down" if split else "stay")
	var who: String = guest.commands.state.local_player_id
	var w: Node = farm._walkers()
	var before: int = farm.lab_xp
	for deed: Array in [["posy", &"side_step", "talk"], ["tray", &"side_read", 0], ["tray", &"side_read", 1],
			["tray", &"side_answer", 24.0], ["tray", &"side_answer", 2.0], ["wall", &"side_choose", "some"]]:
		var why: String = ""
		Solo.stand(w, who, "tray" if deed[0] == "wall" else "wall")
		why += _free(farm, guest, deed[1], deed[2])
		Solo.stand(w, who, "ferro")
		if deed[0] == "wall":
			Solo.Hill._go(w, who, "room")
		why += _free(farm, guest, deed[1], deed[2])
		Solo.stand(w, who, deed[0])
		if farm.side_state[ID].stage == "soaking":
			why += _free(farm, guest, deed[1], deed[2])
			if not split:
				why += _late(farm)
			GameClock.elapsed_days += 1
		if farm.side_state[ID].stage == "sprouted":
			for bad: float in [-1.0, 1e20]:
				why += _free(farm, guest, deed[1], bad)
			for bad: float in [INF, -INF, NAN]:
				var old: Array = _state(farm)
				if CoopSession.plain_arguments([ID, bad]) or farm.side_answer(ID, bad, who).ok or old != _state(farm):
					return "Nonfinite number got through."
			if split:
				var miss: Variant = net._ask(guest, deed[1], [ID, 8.0])
				if not miss is Dictionary or miss.ok:
					return "Wrong answer accepted."
				why += _late(farm)
		if farm.side_state[ID].stage == "counted":
			for bad: float in [0.0, 1.1, 3.1, 4.0, 24.0]:
				why += _free(farm, guest, deed[1], bad)
		if why != "":
			return why
		var host: bool = split and deed[1] != &"side_answer"
		Solo.stand(w, Solo.HOST, deed[0])
		var result: Variant = net._host_end.commands.execute(Solo.HOST, deed[1], [ID, deed[2]]) if host else net._ask(guest, deed[1], [ID, deed[2]])
		if not result is Dictionary or not result.ok or farm.side_state[ID].by != (Solo.HOST if host else who):
			return "Lost %s: %s" % [deed, result]
		if host and deed[1] in [&"side_step", &"side_read"]:
			var held: Array = _state(farm)
			var repeat: Dictionary = net._ask(guest, deed[1], [ID, deed[2]])
			if repeat.ok or repeat.line != PeasQuest.line("together") or held != _state(farm):
				return "A second player at %s got %s." % [deed, repeat]
		farm.side_changed.emit()
		net._now += 1000000
		net._host_sync.tick(net._now)
		if not net._both(func() -> bool: return guest.commands.state.side_state == farm.side_state):
			return "Missed " + str(deed)
	if not QuestEngine.is_done(farm, ID) or farm.lab_xp != before + 60:
		return "Wrong reward."
	GameClock.elapsed_days += 40
	return _free(farm, guest, &"side_choose", "all") + _late(farm)

func test_races_across_both_questions_and_the_pot() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		var other: Node = net._join()
		if not other:
			return "Missing second player."
		CoopSession.players.assign(net._host_end.players)
		for pair: Array in [[8.0, 32.0], [8.0, 24.0], [24.0, 8.0], [2.0, 1.0], ["some", "all"]]:
			Solo.offer(farm, "stay")
			var choice: bool = pair[0] is String
			var act: StringName = &"side_choose" if choice else &"side_answer"
			var stage: String = "sure" if choice else "counted" if pair[0] == 2 else "sprouted"
			farm.side_state[ID].stage = stage
			PeasQuest._last_ms = -HillQuests.TOGETHER_MS
			for end: Node in [guest, other]:
				Solo.stand(farm._walkers(), end.commands.state.local_player_id, "wall" if choice else "tray")
			if not net._see([guest, other]):
				return "They don't see the question."
			for link: Dictionary in net._host_end._links.values():
				link.tokens = float(CoopSession.BURST)
			var old: Array = _state(farm)
			var a: Array = net._request(guest, act, [ID, pair[0]])
			var b: Array = net._request(other, act, [ID, pair[1]])
			if not net._both(func() -> bool: return a and b):
				return "Lost reply."
			var row: Dictionary = farm.side_state[ID]
			var first: int = 0 if row.by == guest.commands.state.local_player_id else 1
			var right: bool = choice or pair[first] in [24.0, 2.0]
			var next: String = {"sprouted": "counted", "counted": "sure", "sure": "sown"}[stage]
			if [a[0], b[0]][1 - first].line != PeasQuest.line("together") or row.stage != (next if right else stage) \
					or not is_equal_approx(GameClock.elapsed_days, old[1] + (0 if right else SideCase.WRONG_DAYS)) \
					or farm.lab_xp != old[3] + (60 if choice else 0) or (choice and row.pick != pair[first]):
				return "%s raced to %s: %s %s" % [pair, row, a, b]
		return "")
