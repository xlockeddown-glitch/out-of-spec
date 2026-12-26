extends RefCounted

const Solo := preload("res://tests/test_nana_in_tune.gd")
const Q := Solo.Q
const Case := Solo.Case
var net := preload("res://tests/test_burrow_coop.gd").new()

func _book(farm: Node) -> Array:
	return [farm.side_state.duplicate(true), farm.quest_state.duplicate(true), GameClock.elapsed_days,
		farm.lab_xp, farm.credits, QuestEngine.points_of(farm, farm.local_player_id)]

func _free(farm: Node, end: Node, act: StringName, arg: Variant) -> bool:
	var before: Array = _book(farm)
	var reply: Variant = net._ask(end, act, [Q.ID, arg])
	return reply is Dictionary and not reply.ok and _book(farm) == before

func test_guest_host_and_split() -> String:
	for mode: int in 3:
		var why: String = net._play(_play.bind(mode))
		if why != "":
			return why
	return ""

func _play(farm: Node, guest: Node, mode: int) -> String:
	var host: Node = net._host_end
	var end: Node = host if mode == 1 else guest
	Solo.offer(farm, net._id(end))
	var start: Array = _book(farm)
	if not net._ask(end, &"side_step", [Q.ID, "talk"]).ok or not _free(farm, end, &"side_read", 0):
		return "Bad chair or read from farm."
	for player: Node in [host, guest]:
		Case.stand(farm, net._id(player), "radio")
		if not _free(farm, player, &"side_read", 0):
			return "Read from wrong area."
		Case.stand(farm, net._id(player), "C")
		if not _free(farm, player, &"side_read", 0):
			return "Read from too far."
		Case.stand(farm, net._id(player), "tubes")
	for bit: int in 4:
		if mode == 2:
			end = host if bit % 2 else guest
			Q._last_ms -= GalleryQuests.TOGETHER_MS # Time to walk over and listen.
		var answer: float = Solo.answer(farm, bit)
		if not _free(farm, end, &"side_answer", answer) or not net._ask(end, &"side_read", [Q.ID, bit]).ok:
			return "Missing reading guard at %d." % bit
		for bad: float in ([-1.0, 999999.0, 1e10] if bit == 0 else [0.0, 1.5, 3.0]):
			if not _free(farm, end, &"side_answer", bad):
				return "Charged for %s." % bad
		for bad: float in [NAN, INF, -INF]:
			if CoopSession.plain_arguments([Q.ID, bad]) or not _free(farm, host, &"side_answer", bad):
				return "Nonfinite answer."
		if not net._ask(end, &"side_answer", [Q.ID, answer]).ok:
			return "Failed answer %d." % bit
	if not net._ask(end, &"side_step", [Q.ID, "play"]).ok or not _free(farm, guest, &"side_step", "play"):
		return "Played twice or never played."
	if _book(farm).slice(2) != [start[2], start[3] + 80, start[4], start[5] + 1]:
		return "Wrong clock or payout."
	net._host_sync.send_farm()
	var copy: Node = guest.commands.state
	if not net._both(func() -> bool: return QuestEngine.is_done(copy, Q.ID) and copy.side_state == farm.side_state):
		return "Missing guest ending."
	return _late(farm, false)

func _late(farm: Node, miss: bool) -> String:
	var late: Node = net._join()
	if late == null:
		return "Join failed."
	var copy: Node = late.commands.state
	if copy.side_state != farm.side_state or not Case.G.is_open(copy):
		return "Lost the gallery or book."
	for pair: int in 3:
		if Q.low(farm, pair) != Q.low(copy, pair):
			return "Twins differ."
	var held: Array = [GameState.side_state, GameState.world_seed, WalkAreaScene.area_id, WalkAreaScene.arrive_cell, CoopWalkers.in_area.duplicate(true)]
	GameState.side_state = copy.side_state
	GameState.world_seed = copy.world_seed
	var hall: WalkAreaScene = Solo.Yard.new()._scene(Case.G.ID, Case.G.CELLS.tubes)
	var room: LowerGalleryRoom = hall._root.get_node("LowerGalleryRoom")
	room.use("tubes")
	var ok: bool = room.tubes.index == 1 and QuestEngine.is_done(copy, Q.ID)
	if miss:
		var page: SideCardUI = room.tubes.get_child(-1) as SideCardUI
		ok = page != null and Q.line("slow" if Q.low(copy, 0) else "fast") in page._said
		if page != null:
			page.free()
	hall.get_parent().remove_child(hall)
	hall.call_deferred("free") # Let the ledges finish their deferred paint first.
	GameState.side_state = held[0]
	GameState.world_seed = held[1]
	WalkAreaScene.area_id = held[2]
	WalkAreaScene.arrive_cell = held[3]
	CoopWalkers.in_area = held[4]
	return "" if ok else "Lost hint or tune in late guest's hall."

func test_two_answers_in_one_second() -> String:
	for first: bool in [false, true]:
		for second: bool in [false, true]:
			var why: String = net._play(_race.bind(first, second))
			if why != "":
				return why
	return ""

func _race(farm: Node, guest: Node, first: bool, second: bool) -> String:
	var host: Node = net._host_end
	Solo.offer(farm, net._id(host))
	for player: Node in [host, guest]:
		Case.stand(farm, net._id(player), "tubes")
	farm.side_state[Q.ID].merge({"stage": "apart", "found": 3}, true)
	var right: float = Solo.answer(farm, 1)
	var start: Array = _book(farm)
	# The guest's answer is in flight when the host presses and picks up the spoon.
	FarmCommands.guest = true
	var later: Array = net._send(guest, &"side_answer", [Q.ID, right if second else 3.0 - right])
	FarmCommands.guest = false
	var early: Array = net._send(host, &"side_answer", [Q.ID, right if first else 3.0 - right])
	if first and not farm.side_read(Q.ID, 2).ok:
		return "No next spoon."
	var before: Array = _book(farm)
	if not net._both(func() -> bool: return not later.is_empty() and not early.is_empty()):
		return "No second reply."
	if early[0].ok != first or later[0].ok or later[0].line != Q.line("together") or _book(farm) != before:
		return "A late answer counted for the next pair or cost another hour."
	if farm.side_state[Q.ID].stage != ("one" if first else "apart") or before.slice(3) != start.slice(3):
		return "Extra stage or reward."
	if absf(GameClock.elapsed_days - start[2] - (0.0 if first else 1.0 / 24)) > 1e-9:
		return "Wrong cost."
	return "" if first else _late(farm, true)
