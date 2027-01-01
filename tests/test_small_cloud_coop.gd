extends RefCounted
## Slice 605: the small cloud with friends: the host judges, and every screen draws the same cloud.

const Case := preload("res://tests/test_small_cloud.gd")
const Net := preload("res://tests/test_burrow_coop.gd")
const Yard := preload("res://tests/test_maybe_yard.gd")
const ID: String = Case.ID
var net := Net.new()


func _synced(farm: Node, guest: Node) -> bool:
	net._host_sync.send_farm()
	return net._both(func() -> bool: return guest.commands.state.side_state == farm.side_state)


func test_a_guest_plays_it_alone() -> String:
	for pick: String in YardQuests.OPTIONS:
		var result: String = net._play(func(farm: Node, guest: Node) -> String:
			Case.offer(farm)
			var who: String = net._id(guest)
			var tasks: Array = Case.TASKS.duplicate(true)
			tasks.back()[1] = pick
			for task: Array in tasks:
				var book: Dictionary = farm.side_state.duplicate(true)
				# The host goes by its own pose of the guest, never by what the guest says.
				Case.stand(farm, who, task[2], WalkArea.REACH_M + 0.6)
				var far: Variant = net._ask(guest, task[0], [ID, task[1]])
				if not far is Dictionary or far.ok or farm.side_state != book:
					return "Too far at %s: %s" % [task, far]
				Case.stand(farm, who, task[2])
				var reply: Variant = net._ask(guest, task[0], [ID, task[1]])
				if not reply is Dictionary or not reply.ok or farm.side_state[ID].stage != task[3] or farm.side_state[ID].by != who:
					return "%s: %s" % [task, reply]
			if not _synced(farm, guest):
				return "The guest missed the book."
			var seen: Dictionary = guest.commands.state.side_state[ID]
			return "" if QuestEngine.is_done(guest.commands.state, ID) and seen.pick == pick else "The guest sees %s." % seen)
		if result != "":
			return "%s: %s" % [pick, result]
	return ""


func test_each_takes_a_reading() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Case.offer(farm)
		var me: String = farm.local_player_id
		var who: String = net._id(guest)
		Case.at_stage(farm, "loose", me)
		Case.stand(farm, me, "cloud_oven")
		Case.stand(farm, who, "dip_baths")
		if not farm.side_read(ID, YardQuests.PLATE, me).ok:
			return "The host could not read the plate."
		net._see([guest])
		var reply: Variant = net._ask(guest, &"side_read", [ID, YardQuests.DIP])
		if not reply is Dictionary or not reply.ok or farm.side_state[ID].stage != "timed":
			return "The two readings do not add up: %s, %s." % [reply, farm.side_state[ID]]
		return "" if _synced(farm, guest) else "The guest missed the readings.")


func test_two_answers_inside_one_second_cost_one_hour() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Case.offer(farm)
		var me: String = farm.local_player_id
		var who: String = net._id(guest)
		for player: String in [me, who]:
			Case.stand(farm, player, "cloud_oven")
		Case.at_stage(farm, "timed", me)
		OS.delay_msec(YardQuests.TOGETHER_MS + 20)
		var before: float = GameClock.elapsed_days
		farm.side_answer(ID, 60.0, me)
		var late: Variant = net._ask(guest, &"side_answer", [ID, 120.0])
		if not late is Dictionary or late.ok or late.line != YardQuests.line("together") or farm.side_state[ID].value != 60.0:
			return "The second answer was not refused: %s." % late
		if absf((GameClock.elapsed_days - before) * 1440.0 - 60.0) > 1e-6:
			return "Two answers cost %s min." % ((GameClock.elapsed_days - before) * 1440.0)
		# Right at once: the friend's late 30 must not be judged as the next question's answer.
		OS.delay_msec(YardQuests.TOGETHER_MS + 20)
		before = GameClock.elapsed_days
		if not net._ask(guest, &"side_answer", [ID, 30.0]).ok or farm.side_answer(ID, 30.0, me).ok:
			return "Two right answers together."
		if GameClock.elapsed_days != before or farm.side_state[ID].stage != "lagged":
			return "The late right answer was charged."
		# After the second the friend may try, and pays.
		OS.delay_msec(YardQuests.TOGETHER_MS + 20)
		farm.side_answer(ID, 180.0, me)
		return "" if GameClock.elapsed_days > before else "A later answer is still held back.")


## This screen, as the player `who` with the book of `state`.
func _as(state: Node, who: String, body: Callable) -> String:
	var held: Array = [GameState.side_state, GameState.local_player_id]
	GameState.side_state = state.side_state
	GameState.local_player_id = who
	GameState.side_changed.emit()
	var out: String = body.call()
	GameState.side_state = held[0]
	GameState.local_player_id = held[1]
	GameState.side_changed.emit()
	return out


func test_each_sees_the_cloud_behind_the_other() -> String:
	var yard := Yard.new()
	return await yard._held(func() -> String:
		return net._play(func(farm: Node, guest: Node) -> String:
			Case.offer(farm)
			var ids: Array[String] = [farm.local_player_id, net._id(guest)]
			var scene: WalkAreaScene = yard._scene(MaybeYard.ID, MaybeYard.DOOR_LAND)
			var friend := Node3D.new()
			scene.add_child(friend)
			friend.global_position = scene.walker.global_position + Vector3(0, 0, 9)
			var issue: String = ""
			for by: String in ids:
				Case.at_stage(farm, "timed", by)
				if not _synced(farm, guest):
					issue = "The guest missed the book."
				for end: int in 2:
					var state: Node = farm if end == 0 else guest.commands.state
					var people: Dictionary = {ids[end]: scene.walker, ids[1 - end]: friend}
					var why: String = _as(state, ids[end], func() -> String:
						StormCloud.in_room(scene, people, 0.1)
						return "" if Case.new()._beside(scene, people[by]) else "Screen %d: it should be beside %s." % [end, by])
					issue = why if why != "" else issue
			scene.free()
			return issue))


func test_the_choice_shows_for_both_and_for_a_late_friend() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Case.offer(farm)
		var me: String = farm.local_player_id
		var who: String = net._id(guest)
		for player: String in [me, who]:
			Case.stand(farm, player, "cloud_oven")
		Case.at_stage(farm, "baked", me)
		if not farm.side_choose(ID, "yard", me).ok or not net._see([guest]) or not net._ask(guest, &"side_choose", [ID, "dome"]).ok:
			return "The friend could not change the choice the same day."
		if not _synced(farm, guest):
			return "The guest missed the choice."
		var late: Node = net._join()
		if late == null:
			return "The late friend could not join."
		for state: Node in [farm, guest.commands.state, late.commands.state]:
			if _as(state, me, func() -> String: return "dome" if StormCloud.over_dome() else "") != "dome":
				return "A screen does not show the cloud over the dome."
		return "" if late.commands.state.side_state == farm.side_state else "The late friend has another book.")
