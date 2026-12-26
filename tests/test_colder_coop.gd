extends RefCounted

const Case := preload("res://tests/test_colder.gd")
const Q := Case.Q
const G := Case.G
var net := preload("res://tests/test_burrow_coop.gd").new()

func test_guest_and_host_play_every_hide() -> String:
	for nook: int in range(2, 10):
		for host: bool in [false, true]:
			var why: String = net._play(_play.bind(nook, host))
			if why != "":
				return why
	return ""

func _play(farm: Node, guest: Node, nook: int, host: bool) -> String:
	Case.offer(farm, nook)
	var end: Node = net._host_end if host else guest
	for task: Array in Case.tasks(nook):
		Case.stand(farm, net._id(end), task[0])
		var answer: Variant = net._ask(end, task[1], [Q.ID, task[2]])
		if not answer is Dictionary or not answer.ok:
			return "Failed %s with %s." % [task, answer]
	net._host_sync.send_farm()
	var copy: Node = guest.commands.state
	if not net._both(func() -> bool: return QuestEngine.is_done(copy, Q.ID) and copy.side_state == farm.side_state):
		return "Guest missed the ending."
	if Q.daily_nook(copy, 7) != Q.daily_nook(farm, 7):
		return "Today’s hiding place differs."
	return "" if Q.second(copy) == nook else "Different nook after sync."

func test_both_find_the_last_nook() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Case.offer(farm, 3)
		farm.side_state[Q.ID].merge({"stage": "bolted", "found": 127}, true)
		for end: Node in [net._host_end, guest]:
			Case.stand(farm, net._id(end), "3")
		var xp: int = farm.lab_xp
		var pending: Array = net._send(guest, &"side_answer", [Q.ID, 3.0])
		var first: Dictionary = farm.side_answer(Q.ID, 3.0)
		if not net._both(func() -> bool: return not pending.is_empty()):
			return "Lost a finder's reply."
		var late: Dictionary = pending[0]
		if not first.ok or late.ok or late.line != Q.line("together") or farm.lab_xp != xp + 80:
			return "Two finders got %s and %s." % [first, late]
		return "")

## A friend's right answer on the factor round or the first nook round: the other's late answer,
## right or wrong, is told a friend did it, and nothing is spent or learned from the wrong one.
func test_late_answers_on_the_early_rounds() -> String:
	for leg: Array in [["agreed", 3, "A", 2.0, 2.0, 7.0], ["halved", 31, "1", 1.0, 1.0, 4.0]]:
		for late_value: float in [leg[4], leg[5]]:
			var why: String = net._play(func(farm: Node, guest: Node) -> String:
				Case.offer(farm, 3)
				farm.side_state[Q.ID].merge({"stage": leg[0], "found": leg[1]}, true)
				for end: Node in [net._host_end, guest]:
					Case.stand(farm, net._id(end), leg[2])
				var xp: int = farm.lab_xp
				var pending: Array = net._send(guest, &"side_answer", [Q.ID, late_value])
				var first: Dictionary = farm.side_answer(Q.ID, leg[3])
				var days: float = GameClock.elapsed_days
				if not net._both(func() -> bool: return not pending.is_empty()):
					return "Lost a late reply at %s." % leg[0]
				var late: Dictionary = pending[0]
				if not first.ok or late.ok or late.line != Q.line("together") or GameClock.elapsed_days != days or farm.lab_xp != xp:
					return "Late %s at %s got %s after %s." % [late_value, leg[0], late, first]
				return "")
			if why != "":
				return why
	return ""

func test_shared_rings_and_same_second() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Case.offer(farm, 3)
		farm.side_state[Q.ID].merge({"stage": "halved", "found": 3}, true)
		var host: Node = net._host_end
		Case.stand(farm, net._id(host), "A")
		Case.stand(farm, net._id(guest), "B")
		if net._ask(guest, &"side_read", [Q.ID, 2]).ok or not net._ask(host, &"side_read", [Q.ID, 2]).ok or not net._ask(guest, &"side_read", [Q.ID, 3]).ok:
			return "Host used the wrong walker."
		var late: Node = net._join()
		if late == null:
			return "Late join failed."
		var copy: Node = late.commands.state
		if not Q.pim_in_gallery(copy) or not G.is_open(copy) or Q.readings(copy.side_state[Q.ID], copy) != {"A": 5, "B": 4}:
			return "Missing board, door or rings."
		var plan := LowerGalleryRoom.Plan.new()
		plan.update_rings(copy)
		var radii: Dictionary = plan.radii
		plan.free()
		if radii != {"A": 160.0, "B": 128.0}:
			return "A late guest drew the wrong radii."
		var now: float = GameClock.elapsed_days
		Case.stand(farm, net._id(host), "4")
		Case.stand(farm, net._id(guest), "1")
		if net._ask(guest, &"side_answer", [Q.ID, 4.0]).ok or GameClock.elapsed_days != now:
			return "A guest opened another nook from nook 1."
		var miss: Dictionary = net._ask(host, &"side_answer", [Q.ID, 4.0])
		Case.stand(farm, net._id(guest), "C")
		if not net._ask(guest, &"side_read", [Q.ID, 4]).ok:
			return "Lost the third reading."
		Case.stand(farm, net._id(guest), "1")
		var next: Dictionary = net._ask(guest, &"side_answer", [Q.ID, 1.0])
		if miss.ok or next.line != Q.line("together") or absf(GameClock.elapsed_days - now - 1.0 / 24) > 1e-9:
			return "Two charges or two answers."
		return "")

func test_cross_and_slide() -> String:
	var doors := preload("res://tests/test_side_rooms_coop.gd").new()
	doors._open(true)
	var farm: Node = doors._hw.farm
	farm.second_state[NanaCase.KEY] = {"road": "park", "spots": [[1, 2], [32, 32]]}
	farm.quest_state[EchoCase.QUEST_ID] = {"done": 2}
	farm.side_state[Q.ID].stage = "agreed"
	doors._hw.open_cave_door(doors._gid)
	doors._walk(SingingCave.ID, G.PILLAR)
	doors._hw.area_moved(G.ID, G.build().cell_to_world(G.UP), 0, 0)
	doors._gw.leave_area(doors._gid)
	doors._hw.leave_area(doors.HOST_ID)
	doors._deliver()
	doors._hw.area_moved(SingingCave.ID, SingingCave.build().cell_to_world(G.PILLAR), 0, 0)
	doors._walk(G.ID, Vector2i(2, 3))
	doors._tell()
	if not doors._in(G.ID) or not doors._gw.is_in_area(doors.HOST_ID, SingingCave.ID):
		return doors._done("Lost a walker crossing.")
	doors._leave()
	doors._walk(SingingCave.ID, G.PILLAR)
	if not doors._in(SingingCave.ID):
		return doors._done("Guest could not come back up.")
	doors._leave()
	doors._walk(G.ID, Vector2i(2, 3))
	doors._walk(G.ID, G.OUT)
	var before: Vector3 = G.outside(farm)
	var cell := Terrain.cell_at(Vector2(before.x, before.z))
	for x: int in range(-1, 2):
		for z: int in range(-1, 2):
			farm.dug[cell + Vector2i(x, z)] = 1
	var landing := SingingCave.door_spot(farm.dug, EchoCase.mouth(farm.second_state))
	if landing.y >= before.y or SideRooms.farm_spot(G.SLIDE, farm) != landing:
		return doors._done("The slide missed the dug ground.")
	doors._leave()
	if not doors._hw.is_out_on_farm(doors._gid) or doors._hw.spot(doors._hw.out[doors._gid]) != landing:
		return doors._done("Slide missed the mouth.")
	doors._hw.open_side_door(doors._gid, G.SLIDE)
	return doors._done("Guest entered by slide." if doors._hw._side_passes.get(doors._gid, []).size() else "")

func test_a_friend_can_finish_after_the_finder_leaves() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Case.offer(farm, 9)
		for task: Array in Case.tasks(9).slice(0, 7):
			Case.stand(farm, net._id(guest), task[0])
			if not net._ask(guest, task[1], [Q.ID, task[2]]).ok:
				return "The first finder could not start the dash."
		var finder: String = net._id(guest)
		guest.leave()
		if not net._both(func() -> bool: return finder not in net._host_end.players):
			return "The finder did not leave."
		var late: Node = net._join()
		if late == null:
			return "Could not join during the dash."
		CoopSession.players.assign(net._host_end.players)
		var copy: Node = late.commands.state
		var row: Dictionary = copy.side_state[Q.ID]
		if row.stage != "bolted" or not Q.readings(row, copy).is_empty():
			return "A new finder inherited the wrong round."
		for task: Array in Case.tasks(9).slice(7):
			Case.stand(farm, net._id(late), task[0])
			var answer: Dictionary = net._ask(late, task[1], [Q.ID, task[2]])
			if not answer.ok:
				return "The new finder was stuck at %s with %s." % [task, answer]
		return "" if QuestEngine.is_done(farm, Q.ID) else "The new finder lost Pim.")
