extends RefCounted
## Slice 1211: Noor's nine green hats, sorted by her lamp, by the roof window, and then for both lights.

const PhonePages := preload("res://tests/test_phone_readable.gd")
const Q := preload("res://scripts/quest/green_hats_quest.gd")
const ID := Q.ID
const ZONE := PolarDepth.ZONE
const Solo := preload("res://tests/test_loud_case.gd")
const Offers := Solo.Offers
const Pim := preload("res://tests/test_pims_big_tunnel.gd")
## Which row each ball of wool goes in, on the shortest way through the quest.
const ROWS: Dictionary[String, Dictionary] = {"lamp": {"A": 0, "B": 0, "C": 1}, "day": {"A": 1, "B": 0, "C": 1}, "both": {"A": 1, "B": 0, "C": 2}}
var net := preload("res://tests/test_burrow_coop.gd").new()
var hands := preload("res://tests/test_eleven_hooks.gd").new()


static func _value(rows: Dictionary) -> float:
	var sum := 0.0
	var wools: String = Q.tune().hats
	for hat: int in wools.length():
		sum += rows[wools[hat]] * pow(3, hat)
	return sum


static func _right(stage: String) -> float:
	return Q.check_arg(_value(ROWS[stage]))


static func _row(stage: String, value: float = 0.0, found: int = 0, pick: String = "") -> Dictionary:
	return SideCase.EMPTY.merged({"stage": stage, "value": value, "found": found, "pick": pick}, true)


func _stand(farm: Node, who: String, light: String, off: float = 0.0) -> void:
	var at := Q.spot(light)
	farm.rover_zone = ZONE
	farm.rover_depth = 0
	farm.player_places[who] = [ZONE, 0]
	farm._walkers().out.erase(who)
	farm._walkers().in_zone.erase(who)
	farm._walkers().in_area[who] = {"area": PolarCrawl.ID, "pose": [at.x + off, at.y, at.z, 0.0, 0.0]}


func _offer(farm: Node, who: String) -> void:
	Offers._before_hats(farm)
	farm.side_quests()
	_stand(farm, who, "lamp")


func _reach(farm: Node, who: String, to: String) -> String:
	_offer(farm, who)
	for press: Array in [["lamp", &"side_step", "talk", "lamp"], ["day", &"side_answer", _right("lamp"), "lamp"],
			["both", &"side_answer", _right("day"), "day"], ["sorted", &"side_answer", _right("both"), "day"]]:
		if farm.side_state[ID].stage == to:
			return ""
		if ["", "lamp", "day", "both", "sorted"].find(farm.side_state[ID].stage) >= ["", "lamp", "day", "both", "sorted"].find(press[0]):
			continue  # Done on an earlier call.
		_stand(farm, who, press[3])
		if press[1] == &"side_answer":
			farm.side_state[ID].value = Q.CHECK - press[2]  # With company, a check is of the rows as they lie.
		var reply: Dictionary = farm.callv(press[1], [ID, press[2]])
		if not reply.ok or farm.side_state[ID].stage != press[0]:
			return "Stopped before %s: %s, %s" % [press[0], reply, farm.side_state[ID]]
	return "" if farm.side_state[ID].stage == to else "No such stage."


# --- The wool --------------------------------------------------------------------

## Works the matches out again from the data: two of the three wools look alike in each light, and not the same two.
func test_two_wools_match_in_each_light() -> String:
	var t := Q.tune()
	var hats: String = t.hats
	if hats.length() != 9 or not Q.line("title").contains("Nine"):
		return "It has to be nine hats."
	for wool: String in ["A", "B", "C"]:
		if hats.count(wool) != 3:
			return "Three hats of each wool."
	var pairs := {}
	for light: String in Q.LIGHTS:
		var same: Array[String] = []
		for pair: String in ["AB", "AC", "BC"]:
			if t.looks[light][pair[0]] == t.looks[light][pair[1]]:
				same.append(pair)
		if same.size() != 1:
			return "By %s these wools match: %s" % [light, same]
		pairs[light] = same[0]
		if HatView.MARKS[light][0] == HatView.MARKS[light][1] or HatView.GREENS[light][0] == HatView.GREENS[light][1]:
			return "Two wools need different specks, for everyone who can't tell the greens apart."
	if pairs.lamp == pairs.day:
		return "The same wools match in both lights."
	# What is right in one place is wrong in the other one. Which row a wool is in doesn't matter.
	for stage: String in ROWS:
		for other: String in ROWS:
			if Q.wrong_pair(_value(ROWS[stage]), other).is_empty() != (stage == other or stage == "both"):
				return "The rows of '%s' judged by '%s'." % [stage, other]
	for order: Array in [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]:
		if not Q.wrong_pair(_value({"A": order[0], "B": order[1], "C": order[2]}), "both").is_empty():
			return "The rows may be in any order."
	return ""


func test_offered_after_the_survey_and_a_visit_to_the_polar_caps() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		Offers._before_hats(farm)
		farm.zones_unlocked.erase(ZONE)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before anybody saw the Polar Caps."
		farm.zones_unlocked.append(ZONE)
		var survey: Dictionary = farm.quest_state.nine_out_of_ten
		farm.quest_state.erase("nine_out_of_ten")
		# The survey would be offered again and finish at once with its old answers.
		var answers: Dictionary = farm.side_state.nine_out_of_ten
		farm.side_state.nine_out_of_ten = SideCase.EMPTY.duplicate()
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before Nine out of Ten was done."
		farm.quest_state.nine_out_of_ten = survey
		farm.side_state.nine_out_of_ten = answers
		farm.side_quests()
		return "" if farm.quest_state.has(ID) else "Never offered.")


# --- Playing it ------------------------------------------------------------------

func test_every_ending_one_hat_at_a_time() -> String:
	for pick: String in Q.PICKS:
		var why := Solo.new()._with(func(farm: Node, who: String) -> String:
			_offer(farm, who)
			var before := [farm.lab_xp, farm.credits, farm.quest_point_total(who), GameClock.elapsed_days]
			if not farm.side_step(ID, "talk").ok:
				return "Noor didn't answer."
			for stage: String in ROWS:
				_stand(farm, who, "lamp" if stage == "lamp" else "day")
				for hat: int in Q.count():
					var to: int = ROWS[stage][Q.tune().hats[hat]]
					if Q.row_of(farm.side_state[ID].value, hat) != to and not farm.side_answer(ID, Q.MOVE - (hat * 3 + to)).ok:
						return "Hat %d doesn't move in %s." % [hat + 1, stage]
				var reply: Dictionary = farm.side_answer(ID, Q.check_arg(farm.side_state[ID].value))
				if not reply.ok or reply.line != Q.line("right_" + stage):
					return "Right rows in %s: %s" % [stage, reply]
			var last: Dictionary = farm.side_choose(ID, pick)
			var row: Dictionary = farm.side_state[ID]
			if not last.ok or last.line != Q.line("end_" + pick) or row.pick != pick or row.stage != "given" or not QuestEngine.is_done(farm, ID):
				return "Wrong ending for %s: %s" % [pick, last]
			if farm.side_choose(ID, pick).ok or farm.side_answer(ID, Q.MOVE).ok:
				return "The finished quest still takes answers."
			if before != [farm.lab_xp - 80, farm.credits, farm.quest_point_total(who) - 1, GameClock.elapsed_days]:
				return "Check the time or the pay for " + pick
			return "")
		if why != "":
			return why
	return ""


func test_every_wrong_try_names_two_hats_and_the_light() -> String:
	# The rows, then the two hats and the light the page talks about.
	var tries := {"lamp": [[0.0, 1, 2, "lamp"], [_value(ROWS.day), 2, 1, ""]], "day": [[_value(ROWS.lamp), 1, 3, "day"]],
		"both": [[_value(ROWS.lamp), 1, 3, "day"], [_value(ROWS.day), 1, 2, "lamp"], [0.0, 1, 2, "lamp"]]}
	for stage: String in tries:
		var why := Solo.new()._with(func(farm: Node, who: String) -> String:
			var stop := _reach(farm, who, stage)
			_stand(farm, who, "lamp" if stage == "lamp" else "day")
			for t: Array in tries[stage]:
				var clock: float = GameClock.elapsed_days
				var reply: Dictionary = farm.side_answer(ID, Q.check_arg(t[0]))
				var row: Dictionary = farm.side_state[ID]
				if stop != "" or reply.ok or row.stage != stage or row.value != t[0] or not row.found & Q.SLIP:
					return "%s in %s: %s, %s. %s" % [t, stage, reply, row, stop]
				if t[3] != "" and reply.line != Q.line("mixed_" + t[3], {"a": str(t[1]), "b": str(t[2])}):
					return "%s in %s says: %s" % [t, stage, reply.line]
				var pair := Q.wrong_pair(t[0], stage)
				var hats: String = Q.tune().hats
				var light: String = t[3] if t[3] != "" else stage
				if Q.tune().looks[light][hats[pair[0]]] == Q.tune().looks[light][hats[pair[1]]] or Q.card(row, light).lines[0] != reply.line:
					return "Those two do match by %s: %s" % [light, pair]
				if not is_equal_approx(GameClock.elapsed_days - clock, SideCase.WRONG_DAYS):
					return "A wrong try has to cost an hour."
				clock = GameClock.elapsed_days
				if farm.side_answer(ID, Q.check_arg(t[0])).line != reply.line or clock != GameClock.elapsed_days:
					return "The same try again cost something."
				if not farm.side_answer(ID, Q.MOVE - 1).ok or farm.side_state[ID].found or clock != GameClock.elapsed_days:
					return "Moving a hat after %s: %s" % [t, farm.side_state[ID]]
			return "")
		if why != "":
			return why
	return ""


func test_odd_numbers_are_refused() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		var why := _reach(farm, who, "lamp")
		if why != "":
			return why
		var row: Dictionary = farm.side_state[ID].duplicate()
		var clock: float = GameClock.elapsed_days
		# The third row is only there once three kinds are asked for.
		for odd: float in [0.0, 1.0, Q.MOVE + 1, Q.MOVE - 2, Q.MOVE - 27, Q.MOVE - 0.5, Q.CHECK + 1, Q.CHECK - 2, Q.CHECK - 0.5, Q.CHECK - pow(3, 9), -1.0e12, INF, -INF, NAN]:
			if farm.side_answer(ID, odd).ok or farm.side_state[ID] != row or GameClock.elapsed_days != clock:
				return "%s was taken: %s" % [odd, farm.side_state[ID]]
		return "")


func test_save_in_the_middle_and_an_old_book() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		var why := _reach(farm, who, "both")
		_stand(farm, who, "day")
		if why != "" or farm.side_answer(ID, Q.check_arg(0.0)).ok or not farm.side_answer(ID, Q.MOVE - 5).ok:
			return "Could not leave a hat in the third row. " + why
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var before: Dictionary = farm.side_state[ID].duplicate()
		why = farm.farm_from_dict(saved.duplicate(true))
		_stand(farm, who, "lamp")
		if why != "" or farm.side_state[ID] != before or Q.row_of(before.value, 1) != 2:
			return "Lost the rows: %s, %s. %s" % [before, farm.side_state[ID], why]
		if not farm.side_answer(ID, _right("both")).ok:
			return "Could not go on after loading."
		saved.quest_state.erase(ID)
		saved.side_state.erase(ID)
		saved.quests_known.erase(ID)
		why = farm.farm_from_dict(saved)
		return why if farm.side_state.get(ID) == SideCase.EMPTY else "An older book needs an empty row.")


func test_only_in_the_light_that_is_asked_for() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		_offer(farm, who)
		var row: Dictionary = farm.side_state[ID].duplicate()
		for away: Callable in [func() -> void: _stand(farm, who, "day"), func() -> void: _stand(farm, who, "lamp", -6.0),
				func() -> void: farm._walkers().in_area[who].area = LavaCrawl.ID, func() -> void: farm._walkers().in_area.erase(who),
				func() -> void: farm.player_places[who] = [ZonePresence.FARM, 0]]:
			away.call()
			if farm.side_step(ID, "talk").ok or farm.side_state[ID] != row:
				return "Noor was heard from somewhere else."
			_stand(farm, who, "lamp")
		for stage: String in ["lamp", "day"]:
			var why := _reach(farm, who, stage)
			_stand(farm, who, "day" if stage == "lamp" else "lamp")
			if why != "" or farm.side_answer(ID, _right(stage)).ok or farm.side_answer(ID, Q.MOVE - 1).ok:
				return "Sorted for %s in the wrong light. %s" % [stage, why]
		for light: String in Q.LIGHTS:
			var why := _reach(farm, who, "both")
			_stand(farm, who, light)
			if why != "" or not farm.side_answer(ID, Q.MOVE - 1).ok:
				return "In the last round both places count, also %s. %s" % [light, why]
		return "")


func test_a_guest_plays_all_of_it() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		var who: String = net._id(guest)
		_offer(farm, who)
		for task: Array in [[&"side_step", "talk", "lamp", "lamp"], [&"side_answer", Q.MOVE - 4, "lamp", "lamp"], [&"side_answer", _right("lamp"), "day", "lamp"],
				[&"side_answer", _right("day"), "both", "day"], [&"side_answer", Q.MOVE - 5, "both", "lamp"], [&"side_answer", _right("both"), "sorted", "day"],
				[&"side_choose", "lamp", "given", "lamp"]]:
			var args := [ID, task[1]]
			_stand(farm, who, task[3])
			if task[0] == &"side_answer" and Q._move(farm.side_state[ID], task[1]).x < 0:
				farm.side_state[ID].value = Q.CHECK - task[1]
			var before: Dictionary = farm.side_state[ID].duplicate()
			for away: String in ["home", "transit", "camp"]:
				if away == "home":
					farm.player_places[who] = [ZonePresence.FARM, 0]
				elif away == "transit":
					farm._in_transit[who] = 1
				else:
					farm._campers[who] = true
					farm._beds().in_bed.append(who)
				var bad: Variant = farm.callv(task[0], args + [who]) if away == "camp" else net._ask(guest, task[0], args)
				farm.player_places[who] = [ZONE, 0]
				farm._in_transit.erase(who)
				farm._campers.erase(who)
				farm._beds().in_bed.erase(who)
				if not bad is Dictionary or bad.ok or before != farm.side_state[ID]:
					return "A guest at %s got %s for %s." % [away, bad, args]
			_stand(farm, who, task[3])
			var reply: Variant = net._ask(guest, task[0], args)
			var row: Dictionary = farm.side_state[ID]
			if not (reply is Dictionary and reply.ok) or row.by != who or row.stage != task[2]:
				return "The host missed %s: %s, %s" % [task, reply, row]
			if not net._both(func() -> bool: return guest.commands.state.side_state[ID] == row):
				return "The guest missed " + str(task)
		return "" if QuestEngine.is_done(farm, ID) and farm.side_state[ID].pick == "lamp" else "The guest's choice was lost.")


## One player stands at the lamp and one at the window. They move the same hats.
func test_one_at_the_lamp_and_one_at_the_window() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		var who: String = net._id(guest)
		var why := _reach(farm, farm.local_player_id, "both")
		_stand(farm, farm.local_player_id, "lamp")
		_stand(farm, who, "day")
		# In play the host sends what changed every frame. Here it has to be told to.
		net._host_sync.send_farm()
		if not net._both(func() -> bool: return guest.commands.state.side_state[ID] == farm.side_state[ID]):
			return "The guest never saw the last round."
		var a: Variant = farm.side_answer(ID, Q.MOVE - 5)
		var b: Variant = net._ask(guest, &"side_answer", [ID, Q.MOVE - 11])
		if why != "" or not a.ok or not b is Dictionary or not b.ok:
			return "One of them can't move a hat. %s host %s guest %s" % [why, a, b]
		var value: float = farm.side_state[ID].value
		if Q.row_of(value, 1) != 2 or Q.row_of(value, 3) != 2:
			return "One move undid the other: %s" % farm.side_state[ID]
		farm.side_state[ID].value = Q.CHECK - _right("both")
		return "" if net._ask(guest, &"side_answer", [ID, _right("both")]).ok else "The guest can't check the rows.")


func test_a_check_of_rows_a_friend_has_just_moved_is_free() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		var who: String = net._id(guest)
		var why := _reach(farm, farm.local_player_id, "both")
		_stand(farm, farm.local_player_id, "lamp")
		_stand(farm, who, "day")
		farm.side_state[ID].value = Q.CHECK - _right("both")
		net._host_sync.send_farm()
		if why != "" or not net._both(func() -> bool: return guest.commands.state.side_state[ID] == farm.side_state[ID]):
			return "The guest never saw the sorted rows. " + why
		var seen: float = guest.commands.state.side_state[ID].value
		if not farm.side_answer(ID, Q.MOVE - (Q.row_of(seen, 0) + 1) % 3).ok:
			return "The host couldn't move a hat."
		var row: Dictionary = farm.side_state[ID].duplicate()
		var clock: float = GameClock.elapsed_days
		var reply: Variant = net._ask(guest, &"side_answer", [ID, Q.check_arg(seen)])
		if not reply is Dictionary or reply.ok or reply.line != Q.line("friend_moved"):
			return "The old rows got %s." % [reply]
		if farm.side_state[ID] != row or GameClock.elapsed_days != clock:
			return "The friend's move was undone or an hour charged: %s" % farm.side_state[ID]
		return "" if net._both(func() -> bool: return guest.commands.state.side_state[ID] == row) else "The guest's rows stayed old.")


func test_a_check_goes_after_this_players_own_moves() -> String:
	return await _on_page(_row("lamp"), "lamp", func() -> String:
		_page._next_row(1)
		_page._next_row(3)
		var rows: float = _page._seen().value
		_page._press(&"side_answer", Q.CHECK)
		await hands._frames(10)
		return "" if _sent.size() == 3 and _sent[2] == Q.check_arg(rows) else "Sent %s." % [_sent])


# --- The place -------------------------------------------------------------------

func _in_hut(body: Callable) -> String:
	return await Pim.StateHelper.new()._with_state(func() -> String:
		GameState.side_state = SideCase.clean()
		GameState.quest_state.erase(ID)
		var held := [WalkAreaScene.area_id, WalkAreaScene.arrive_cell, WalkAreaScene.parked_on_entry]
		var scene: WalkAreaScene = preload("res://tests/test_polar_crawl.gd").new()._scene()
		await scene.get_tree().process_frame
		var why: Variant = await body.call(scene, scene.find_child("GreenHats", false, false))
		scene.free()
		WalkAreaScene.area_id = held[0]
		WalkAreaScene.arrive_cell = held[1]
		WalkAreaScene.parked_on_entry = held[2]
		return why if why is String else "The test of the hut stopped early.")


static func _say(row: Dictionary) -> void:
	GameState.side_state[ID] = row
	GameState.side_changed.emit()
	GameState.quests_changed.emit()


func test_the_shelves_show_the_rows_and_noor_walks_over() -> String:
	return await _in_hut(func(scene: WalkAreaScene, hats: GreenHats) -> String:
		if hats.visible or hats.noor != null or not hats.target().is_empty():
			return "The shelves are there before Noor asks."
		Offers._before_hats(GameState)
		GameState.side_quests()
		_say(_row(""))
		for state: Array in [["", 0.0, ["lamp"], "lamp"], ["lamp", _value(ROWS.lamp), ["lamp"], "lamp"], ["day", _value(ROWS.day), ["day"], "day"],
				["both", _value(ROWS.both), ["lamp", "day"], "day"], ["sorted", _value(ROWS.both), ["lamp", "day"], "day"]]:
			_say(_row(state[0], state[1]))
			if not hats.visible or hats.noor.position.distance_to(scene.area.cell_to_world(Q.NOOR[state[3]])) > 1.0:
				return "In '%s' Noor should stand by the %s." % [state[0], state[3]]
			for light: String in Q.LIGHTS:
				var open: bool = light in state[2]
				scene.walker.global_position = Q.spot(light)
				if hats.target().is_empty() == open or (open and hats._clicks[Q.spot(light)].enabled != true):
					return "In '%s' the shelf by the %s: %s" % [state[0], light, hats.target()]
				for hat: int in Q.count():
					var piece: MeshInstance3D = hats._hats[light][hat]
					if piece.visible != open:
						return "In '%s' hat %d by the %s." % [state[0], hat + 1, light]
					if open and absf(piece.position.y - GreenHats.BOARDS[Q.row_of(state[1], hat)]) > 0.05:
						return "In '%s' hat %d is not in its row." % [state[0], hat + 1]
		if hats._card.visible:
			return "The card is put up at the end."
		Offers._done(GameState, ID)
		_say(_row("given", _value(ROWS.both), 0, "both"))
		if hats.noor != null or not hats._card.visible or not hats.visible or hats.target().is_empty():
			return "The shelves and the card stay when Noor leaves."
		return "")


## Nobody is shut in by the shelves, and every place to press can be walked to.
func test_there_is_room_to_walk() -> String:
	return await _in_hut(func(scene: WalkAreaScene, hats: GreenHats) -> String:
		Offers._before_hats(GameState)
		GameState.side_quests()
		for stage: String in ["lamp", "day"]:
			_say(_row(stage))
			scene.walker.global_position = scene.area.cell_to_world(Vector2i(7, 6))
			for i: int in 3:
				await scene.get_tree().physics_frame
			if hats._body.collision_layer != 1:
				return "Noor has to be solid when nobody stands next to her."
			var space := scene.get_world_3d().direct_space_state
			var person := PhysicsShapeQueryParameters3D.new()
			person.shape = CapsuleShape3D.new()
			person.shape.radius = 0.34
			person.shape.height = 1.5
			for cell: Vector2i in [Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3), Vector2i(3, 4), Vector2i(3, 5), Vector2i(4, 5), Vector2i(5, 5), Vector2i(5, 6), Vector2i(6, 6), Vector2i(7, 6), Vector2i(7, 5), Vector2i(8, 5), Vector2i(4, 1), Vector2i(2, 1)]:
				var at := scene.area.cell_to_world(cell)
				# The lower half of a cell with a shelf or Noor in it is free.
				for off: Vector3 in [Vector3.ZERO, Vector3(-0.4, 0, 0.5), Vector3(0.4, 0, 0.5)]:
					person.transform.origin = at + off + Vector3.UP * 1.0
					var hit := space.intersect_shape(person, 4).filter(func(one: Dictionary) -> bool: return hats.is_ancestor_of(one.collider) or one.collider.get_parent() == hats)
					if not hit.is_empty():
						return "%s blocks %s in '%s'." % [hit[0].collider, cell, stage]
		return "")


func test_fizz_shows_the_hats_in_the_sets_that_were_picked() -> String:
	var held := GameState.side_state
	var why := ""
	for pick: String in Q.PICKS:
		var sets := Q.sets(pick)
		if sets.size() != (3 if pick == "both" else 2) or sets.map(func(one: Array) -> int: return one.size()).reduce(func(a: int, b: int) -> int: return a + b) != 9:
			return "The sets for %s are %s." % [pick, sets]
		for one: Array in sets:
			for hat: int in one:
				if not Q.alike(one[0], hat, pick):
					return "Hats %d and %d don't match for %s." % [one[0] + 1, hat + 1, pick]
	var stand := FizzStand.new()
	stand.add_child(stand.wall)
	stand.green_sign = Label3D.new()
	stand.wall.add_child(stand.green_sign)
	for state: Array in [["sorted", ""], ["given", "day"], ["given", "both"], ["given", "lamp"], ["", ""]]:
		GameState.side_state = SideCase.clean()
		GameState.side_state[ID] = _row(state[0], 0.0, 0, state[1])
		stand.show_green_hats()
		var shown: bool = state[0] == "given"
		if stand.green_hats.visible != shown or (shown and (stand.green_sign.text != Q.line("hats_" + state[1]) or stand.green_hats.mesh.get_surface_count() == 0)):
			why = "The wall in Ta-Dah after %s." % [state]
			break
		if shown:
			for surface: int in stand.green_hats.mesh.get_surface_count():
				if not stand.green_hats.mesh.surface_get_material(surface) is ShaderMaterial:
					why = "The hats hide whoever walks behind the wall."
	for loose: Node in [stand.table, stand.photos, stand.counters]:
		loose.free()
	stand.free()
	GameState.side_state = held
	return why


# --- The page --------------------------------------------------------------------

var _page: HatUI
var _sent: Array = []


func _on_page(row: Dictionary, light: String, body: Callable, size: Vector2i = Vector2i(1280, 720)) -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	hands._root = root
	var held: Array = [root.size, root.content_scale_size, root.content_scale_aspect, root.content_scale_factor, FarmCommands.guest, FarmCommands.remote,
		GameState.side_state, Controls.last_device, RoverController.input_blocked]
	root.size = size
	GameSettings.fill(root)
	_sent.clear()
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Dictionary:
		_sent.append(args[1])
		await root.get_tree().process_frame
		var now: Dictionary = GameState.side_state[ID].duplicate()
		var rule := SideCase.rules(ID)
		var reply := {"ok": true, "line": ""}
		if action == &"side_answer":
			var judged: Dictionary = rule.judge(GameState, now, args[1])
			now.value = judged.value
			now.found = judged.found | judged.get("hint_bit", 0)
			if judged.right:
				now.stage = judged.stage
			reply = {"ok": judged.right, "line": judged.line if judged.right else judged.hint}
		elif action == &"side_step":
			now = rule.step(GameState, now, args[1]).row
		else:
			now.pick = args[1]
			now.stage = "given"
		GameState.side_state[ID] = now
		GameState.side_changed.emit()
		return reply
	GameState.side_state = SideCase.clean()
	GameState.side_state[ID] = row
	_page = HatUI.new()
	_page.light = light
	root.add_child(_page)
	await hands._frames(3)
	var result: Variant = await body.call()
	await hands._frames(4)  # An answer that is still on its way mustn't land in the next test.
	if is_instance_valid(_page):
		_page.free()
	root.size = held[0]
	root.content_scale_size = held[1]
	root.content_scale_aspect = held[2]
	root.content_scale_factor = held[3]
	FarmCommands.guest = held[4]
	FarmCommands.remote = held[5]
	GameState.side_state = held[6]
	Controls.last_device = held[7]
	RoverController.input_blocked = held[8]
	return result if result is String else "The page test stopped early."


## The whole round by the lamp: hats 2, 4 and 8 go down a row, and then the check.
func _by_buttons(next: Callable, go: Callable, down: Callable) -> String:
	for steps: int in [1, 2, 4]:
		for i: int in steps:
			await hands._tap(next)
		await hands._tap(go)
	if GameState.side_state[ID].value != _value(ROWS.lamp) or _sent.size() != 3:
		return "The hats are in %s after %s." % [GameState.side_state[ID], _sent]
	await hands._tap(down)
	await hands._tap(go)
	return "" if GameState.side_state[ID].stage == "day" else "The check gave %s." % GameState.side_state[ID]


func test_page_with_the_keyboard() -> String:
	return await _on_page(_row("lamp"), "lamp", func() -> String:
		return await _by_buttons(func(on: bool) -> void: hands._key(KEY_RIGHT, on), func(on: bool) -> void: hands._key(KEY_ENTER, on), func(on: bool) -> void: hands._key(KEY_DOWN, on)))


func test_page_with_the_controller() -> String:
	return await _on_page(_row("lamp"), "lamp", func() -> String:
		return await _by_buttons(func(on: bool) -> void: hands._pad(JOY_BUTTON_DPAD_RIGHT, on), func(on: bool) -> void: hands._pad(JOY_BUTTON_A, on),
			func(on: bool) -> void: hands._pad(JOY_BUTTON_DPAD_DOWN, on)))


func test_page_with_a_finger() -> String:
	return await _on_page(_row("lamp"), "lamp", func() -> String:
		for hat: int in [1, 3, 7]:
			for down: bool in [true, false]:
				hands._mouse(_page.view.get_global_transform_with_canvas() * HatView.column(hat).get_center(), down)
			await hands._frames(4)
		if GameState.side_state[ID].value != _value(ROWS.lamp):
			return "The finger moved the hats to %s." % GameState.side_state[ID]
		var check := _page._stops[Q.count()] as Control
		for down: bool in [true, false]:
			hands._mouse(check.get_global_transform_with_canvas() * (check.size * 0.5), down)
		await hands._frames(4)
		return "" if GameState.side_state[ID].stage == "day" else "The finger couldn't check the rows.", Vector2i(844, 390))


func test_a_page_left_open_at_the_lamp_sends_the_player_to_the_window() -> String:
	return await _on_page(_row("day", _value(ROWS.lamp)), "lamp", func() -> String:
		if not _page._hats.is_empty() or _page._stops.size() != 1 or not _page.view.bare:
			return "The hats are at the window now."
		GameState.side_state[ID] = _row("both", _value(ROWS.day))
		GameState.side_changed.emit()
		_page._say(Q.line("right_day"))
		GameState.side_state[SorryBoltQuest.ID].stage = "asked"
		GameState.side_changed.emit()
		if _page._shell.note.text != Q.line("right_day"):
			return "News about another quest cleared the message."
		return "" if _page._hats.size() == 9 and _page.view.wool and not _page.view.bare else "The wool should lie by the lamp.")


## Afterwards everybody sorts the wool for fun, and nobody else's rows change.
func test_the_wool_can_be_sorted_again_afterwards() -> String:
	return await _on_page(_row("given", _value(ROWS.both), 0, "day"), "day", func() -> String:
		_page._hold_until = 0
		_page._next_row(0)
		await hands._frames(3)
		return "" if _sent.is_empty() and GameState.side_state[ID].value == _value(ROWS.both) and Q.row_of(_page.view.value, 0) == 2 else "Sorting for fun sent %s." % [_sent])


func test_every_page_fits() -> String:
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		for light: String in Q.LIGHTS:
			var why := await _on_page(_row(""), light, func() -> String:
				var root := hands._root
				var window := root.get_visible_rect().grow(0.5)
				for state: Array in _every_page():
					GameState.side_state[ID] = state[0]
					GameState.side_changed.emit()
					_page._say(state[1])
					var late: String = await PhonePages._until_the_phone_looks([_page])
					if late != "":
						return "%s %s: %s" % [size, state, late]
					var px := _page._host.get_global_transform_with_canvas().get_scale() * (Vector2(root.size) / root.get_visible_rect().size)
					for part: Control in _page._stops + [_page._shell.panel, _page._lines]:
						var area := part.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, part.size)
						if not window.encloses(area):
							return "%s %s is cut off in %s: %s window %s panel %s view %s lines %s actions %s" % [size, part, state, area, window, _page._shell.panel.get_global_rect(), _page.view.get_global_rect(), _page._lines.get_global_rect(), _page._actions.get_global_rect()]
						if part is Button and (part.size.y * px.y < 48 or part.size.x * px.x < 48):
							return "%s: a button of %s in %s." % [size, part.size * px, state]
					var all := _page._shell.body.get_global_rect().grow(1)
					if (_page._actions.visible and not all.encloses(_page._actions.get_global_rect())) or not all.encloses(_page._lines.get_global_rect()):
						return "%s: the text or the buttons run out of the page in %s." % [size, state]
				return "", size)
			if why != "":
				return why
	return ""


func _every_page() -> Array:
	var out := [[_row(""), SideCase.words("refused")]]
	for stage: String in ["lamp", "day", "both"]:
		for slip: int in 2:
			out.append([_row(stage, 0.0, slip), SideCase.words("moved_on")])
			out.append([_row(stage, _value(ROWS.lamp), slip), Q.line("right_lamp")])
	out.append([_row("sorted", _value(ROWS.both)), Q.line("right_both")])
	for pick: String in Q.PICKS:
		out.append([_row("given", _value(ROWS.both), 0, pick), Q.line("end_" + pick)])
	return out
