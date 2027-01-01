extends RefCounted

const Q := preload("res://scripts/quest/silver_bowl_quest.gd")
const Solo := preload("res://tests/test_loud_case.gd")
const ID := Q.ID
var net := preload("res://tests/test_burrow_coop.gd").new()
const PATH := [[&"side_step", "talk", "asked"], [&"side_read", Q.SPOON, "asked"], [&"side_read", Q.CUP, "asked"], [&"side_read", 0, "asked"],
	[&"side_read", Q.TEAPOT, "asked"], [&"side_read", Q.CROCK, "pointed"], [&"side_read", Q.HAND, "pointed"], [&"side_read", 1, "taped"],
	[&"side_read", 2, "dipped"], [&"side_answer", Q.REFLECT, "why"], [&"side_answer", 35.0, "off"], [&"side_choose", "note", "served"]]

func test_thermometers() -> String:
	var data: Dictionary = DataManager.get_value(&"side_quests", "silver_bowl")
	var readings := []
	for surface: String in ["silver", "tape"]:
		var e: float = data[surface]
		var rays: float = e * pow(data.soup_c + 273.15, 4) + (1 - e) * pow(data.room_c + 273.15, 4)
		var reading := roundi(sqrt(sqrt(rays)) - 273.15)
		if Q.pointed(e) != reading:
			return "Wrong reading on " + surface
		readings.append(reading)
	readings.append(roundi(data.soup_c))
	if readings != [27, 60, 62] or Q.gap() != readings[2] - readings[0] or data.tolerance_c != 1:
		return "Check the readings and tolerance."
	for i: int in 3:
		if SP811.integer(readings[i]) + " °C" not in Q.line(["steam", "strip", "soup"][i]):
			return "The reading is missing from the page."
	return ""

func test_both_people_and_the_watches() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		Solo.Offers._before_watches(farm)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before Seven Watches."
		Solo.Offers._before_silver(farm)
		var house: Dictionary = farm.quiet_state
		farm.quiet_state = {}
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered with the house closed."
		farm.quiet_state = house
		house.fed = false
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before meeting Bertram."
		house.fed = true
		farm.side_quests()
		return "" if Q.offered(farm) else "The soup should be here without a trip to the pole.")

func _offer(farm: Node, who: String) -> void:
	Solo.Offers._before_silver(farm)
	farm.side_quests()
	var at := WalkArea.get_area(QuietHouse.ID).cell_to_world(QuietHouse.CELLS.philippa)
	farm._walkers().in_area[who] = {"area": QuietHouse.ID, "pose": [at.x, at.y, at.z, 0.0, 0.0]}

func _reach(farm: Node, count: int) -> bool:
	for i: int in count:
		if not farm.call(PATH[i][0], ID, PATH[i][1]).ok or farm.side_state[ID].stage != PATH[i][2]:
			return false
	return true

func test_every_supper() -> String:
	for i: int in 3:
		var why := Solo.new()._with(func(farm: Node, who: String) -> String:
			_offer(farm, who)
			var expected := [farm.credits, farm.lab_xp + 80, QuestEngine.points_of(farm, who) + 1]
			if not _reach(farm, 10) or not farm.side_answer(ID, 34 + i).ok:
				return "Stopped at " + farm.side_state[ID].stage
			var pick: String = Q.PICKS[i]
			var result: Dictionary = farm.side_choose(ID, pick)
			var row: Dictionary = farm.side_state[ID]
			if not result.ok or row.pick != pick or Q.card(row).lines != [result.line, Q.line("reply_" + pick)]:
				return "Missing ending for " + pick
			if not QuestEngine.is_done(farm, ID) or farm.side_choose(ID, pick).ok or GameClock.elapsed_days != 5:
				return "The ending must happen once for free."
			return "" if expected == [farm.credits, farm.lab_xp, QuestEngine.points_of(farm, who)] else "Wrong payment.")
		if why != "":
			return why
	return ""

func test_wall_and_wrong_order() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		_offer(farm, who)
		var pose: Array = farm._walkers().in_area[who].pose
		pose[0] += 8
		if farm.side_step(ID, "talk").ok:
			return "Asked from across the room."
		pose[0] -= 8
		GameClock.elapsed_days = GameClock.elapsed_at_hour(9, 14)
		var gone: Dictionary = farm.side_step(ID, "talk")
		if gone.ok or gone.line != WatchesQuest.line("away"):
			return "Say that Philippa is in the garden: %s" % gone
		GameClock.elapsed_days = 5
		if not _reach(farm, 5) or farm.side_read(ID, 1).ok or farm.side_read(ID, Q.HAND).ok or not farm.side_read(ID, Q.CROCK).ok:
			return "All five things come first."
		var reply: Dictionary = farm.side_read(ID, Q.WALL)
		if not reply.ok or "22 °C" not in reply.line or farm.side_state[ID].stage != "pointed":
			return "The wall should give room temperature without advancing."
		if farm.side_read(ID, 1).ok or not farm.side_read(ID, Q.HAND).ok:
			return "Feel the bowl before the tape."
		if not farm.side_read(ID, 1).ok or not farm.side_read(ID, 2).ok or farm.side_answer(ID, 35).ok:
			return "Skipped the explanation."
		if not farm.side_answer(ID, Q.REFLECT).ok or farm.side_answer(ID, Q.REFLECT).ok:
			return "Accepted a stale explanation."
		return "" if GameClock.elapsed_days == 5 else "Charged for a refusal.")

func test_wrong_answers() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		_offer(farm, who)
		if not _reach(farm, 9):
			return "No kitchen reading."
		for miss: float in [Q.COLD, Q.FAULT, 33.0, 37.0]:
			var key: String = {Q.COLD: "same", Q.FAULT: "works"}.get(miss, "subtract")
			var before: float = GameClock.elapsed_days
			for attempt: int in 2:
				var reply: Dictionary = farm.side_answer(ID, miss)
				var row: Dictionary = farm.side_state[ID]
				if reply.ok or reply.line != Q.line(key) or reply.line not in Q.card(row).lines:
					return "Missing explanation for %s." % miss
				if not is_equal_approx(GameClock.elapsed_days - before, SideCase.WRONG_DAYS):
					return "A repeat cost another hour."
			if miss == Q.FAULT:
				if not farm.side_answer(ID, Q.REFLECT).ok:
					return "Could not correct the explanation."
				before = GameClock.elapsed_days
				for typed: float in [Q.COLD, Q.REFLECT, Q.FAULT]:
					var reply: Dictionary = farm.side_answer(ID, typed)
					if reply.ok or reply.line != Q.line("subtract") or GameClock.elapsed_days != before:
						return "Typing %s needs the subtraction hint." % typed
		return "" if farm.side_answer(ID, 35).ok else "Could not correct the difference.")

## The readings are there to compare before anybody asks why, and nobody says the reason first.
func test_shiny_things_read_low() -> String:
	for thing: int in Q.THINGS:
		var key: String = "read_" + Q.THINGS[thing]
		var right := Q.pointed(Q.tune().silver if Q.shiny(thing) else Q.tune().tape)
		if SP811.integer(right) + " °C" not in Q.line(key):
			return "Wrong reading: " + Q.line(key)
	for key: String in ["cook", "try", "good", "feel", "warm", "strip", "soup"]:
		for word: String in ["reflect", "shiny", "ray"]:
			if word in Q.line(key).to_lower():
				return "%s gives the reason away." % key
	return ""

## Older books stop after the bowl alone, or after the wall.
func test_books_from_before_the_shelf() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		for old: Array in [["asked", 0], ["asked", 1 << Q.WALL], ["pointed", 1], ["pointed", 1 | 1 << Q.WALL]]:
			_offer(farm, who)
			farm.side_state[ID].merge({"stage": old[0], "found": old[1]}, true)
			var chair: Dictionary = farm._walkers().in_area[who]
			var why: String = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
			farm._walkers().in_area[who] = chair
			var page := Q.card(farm.side_state[ID])
			if why != "" or page.choices.is_empty() or page.lines.any(func(said: String) -> bool: return said.contains("{")):
				return "Lost the old page %s. %s" % [old, why]
			for thing: int in ([0, 5, 6, 7, 8, Q.HAND, 1, 2] if old[0] == "asked" else [Q.HAND, 1, 2]):
				if not farm.side_read(ID, thing).ok:
					return "Stopped at %d from %s." % [thing, old]
			if farm.side_state[ID].stage != "dipped":
				return "Could not go on from %s." % [old]
		return "")

## The one with the thermometer asks for a hand, and a friend at the table can give one.
func test_a_friend_has_a_free_hand() -> String:
	return await _lounge(func(scene: Node) -> String:
		var me: String = GameState.local_player_id
		var at := WalkArea.get_area(QuietHouse.ID).cell_to_world(QuietHouse.CELLS.philippa)
		var said := []
		var held := CoopSession.players.duplicate()
		for case: Array in [[me, false], [me, true], ["pal", true]]:
			if case[1] and "pal" not in CoopSession.players:
				CoopSession.players.append("pal")
				GameState._walkers().in_area["pal"] = {"area": QuietHouse.ID, "pose": [at.x, at.y, at.z, 0.0, 0.0]}
			said.append(Q.card(SideCase.EMPTY.merged({"stage": "pointed", "found": 1, "by": case[0]}, true)).choices[Q.HAND])
		GameState._walkers().in_area.erase("pal")
		CoopSession.players.assign(held)
		return "" if said == [Q.line("ask_hand"), Q.line("ask_hand"), Q.line("hand")] else "Wrong hands: %s" % [said])

func test_resume_and_old_book() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		_offer(farm, who)
		if not _reach(farm, 9) or farm.side_answer(ID, Q.COLD).ok:
			return "No hint to save."
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var copy := Solo.State.new()
		copy._set_up_farm(431)
		copy.walkers_node = farm.walkers_node
		var why := copy.farm_from_dict(saved.duplicate(true))
		if why == "" and (copy.side_state[ID] != farm.side_state[ID] or not copy.side_answer(ID, Q.REFLECT).ok):
			why = "Could not resume at the explanation."
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		saved.quests_known.erase(ID)
		if why == "":
			why = copy.farm_from_dict(saved)
			if why == "" and copy.side_state.get(ID) != SideCase.EMPTY:
				why = "Old books need an empty row."
		copy.free()
		return why)

func test_guest_from_notebook_to_note() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		var who: String = net._id(guest)
		_offer(farm, who)
		var areas: Dictionary = farm._walkers().in_area
		var chair: Dictionary = areas[who]
		for i: int in PATH.size():
			var action: StringName = PATH[i][0]
			var args := [ID, PATH[i][1]]
			var before: Dictionary = farm.side_state[ID].duplicate()
			for away: String in ["home", "transit", "camp"]:
				match away:
					"home": areas.erase(who)
					"transit": farm._in_transit[who] = 1
					"camp":
						farm._campers[who] = true
						farm._beds().in_bed.append(who)
				var refused: Variant = farm.callv(action, args + [who]) if away == "camp" else net._ask(guest, action, args)
				areas[who] = chair
				farm._in_transit.erase(who)
				farm._campers.erase(who)
				farm._beds().in_bed.erase(who)
				if not refused is Dictionary or refused.ok or farm.side_state[ID] != before:
					return "Guest acted from %s at %s." % [away, before.stage]
			var reply: Variant = net._ask(guest, action, args)
			var row: Dictionary = farm.side_state[ID]
			if not (reply is Dictionary and reply.ok) or row.stage != PATH[i][2] or row.by != who:
				return "Guest stopped at %s with %s." % [row.stage, reply]
			if (action == &"side_answer" and row.value != args[1]) or (action == &"side_choose" and row.pick != args[1]):
				return "The host recorded a different answer."
			net._host_sync.send_farm()
			if not net._both(func() -> bool: return guest.commands.state.side_state[ID] == row):
				return "The guest missed " + row.stage
		return "" if QuestEngine.is_done(guest.commands.state, ID) else "The guest missed supper.")

var keys := preload("res://tests/test_flag_rope_scene.gd").new()
var rig := preload("res://tests/test_gem_orders_ui.gd").new()

func _lounge(body: Callable) -> String:
	var rooms := preload("res://tests/test_winter_garden.gd").new()
	var saved := SaveGame.snapshot()
	var why: String = await rooms.held(func() -> String:
		GameClock.elapsed_days = 5.0
		Solo.Offers._before_winter(GameState)
		GameState.side_quests()
		# The mail (slice 1198) has its own way to these pages, with its own test.
		GameState.quest_state[MailDropQuest.ID].done = 0
		GameState.side_state[MailDropQuest.ID].merge({"stage": "kept", "pick": "ring"}, true)
		var scene := rooms.yard._scene(QuietHouse.ID, QuietHouse.CELLS.philippa)
		CoopWalkers.area_moved(QuietHouse.ID, scene.walker.position, 0, 0)
		var problem: String = await body.call(scene)
		scene.free()
		return problem)
	return SaveGame.restore(saved) + why

func test_both_topics_in_either_order_and_daily_words() -> String:
	for soup_first: bool in [true, false]:
		var why := await _lounge(func(scene: Node) -> String:
			var winter := WhichWinterQuest.ID
			for topic: String in ([ID, winter] if soup_first else [winter, ID]):
				scene.use_nearest()
				var page := keys._card(scene)
				if page != null and topic == ID and page.quest == winter:
					if not await keys._press(page, Q.line("switch")):
						return "No way from the letter to the soup."
					page = keys._card(scene)
				if page == null or page.quest != topic:
					return "Missing topic " + topic
				var ask := Q.line("ask") if topic == ID else WhichWinterQuest.line("ask")
				if not await keys._press(page, ask) or GameState.side_state[topic].stage != "asked":
					return "Could not start " + topic
				page.free()
			scene.use_nearest()
			var soup := keys._card(scene)
			if soup == null or soup.quest != ID:
				return "Philippa lost the soup."
			soup._shell.note.text = "Please wait."
			GameState.side_state[winter].stage = "counted"
			GameState.side_changed.emit()
			if soup._shell.note.text != "Please wait." or not await keys._press(soup, Q.line("chat")):
				return "Lost the message or the way to daily talk."
			var chat := scene.get_tree().get_first_node_in_group(QuietUI.GROUP) as QuietUI
			scene.use_nearest()
			if chat == null or chat.station != "philippa" or keys._card(scene) != null:
				return "The ordinary conversation needs its own page."
			chat.free()
			scene.use_nearest()
			return "" if keys._card(scene) != null and keys._card(scene).quest == ID else "Could not return to the soup.")
		if why != "":
			return why
	return ""

func test_sideboard_clear_of_the_sign_and_path() -> String:
	return await _lounge(func(scene: Node) -> String:
		var board := scene.find_child("Sideboard", true, false) as Node3D
		if board == null or board.visible or not board.find_children("*", "CollisionObject3D", true, false).is_empty():
			return "The sideboard needs to be scenery and wait for the notebook."
		var mesh := board.get_node("Supper") as MeshInstance3D
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		if box.position.x < -9 or box.end.x > -8.15 or box.position.z < -4 or box.end.z > -2.05:
			return "The sideboard must fit against the wall before the shelter sign: %s" % box
		for stage: String in Q.STAGES:
			GameState.side_state[ID].stage = stage
			GameState.side_changed.emit()
			if not board.is_visible_in_tree() or board.get_node("Tape").visible != (stage not in ["asked", "pointed"]):
				return "Wrong tape at " + stage
		return "")

func test_pages_and_controls() -> String:
	var root := keys._tree.root
	var held := [root.size, root.content_scale_size, Controls.last_device, Input.emulate_mouse_from_touch]
	Input.emulate_mouse_from_touch = true
	var why := ""
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		root.size = size
		root.content_scale_size = GameSettings.units_for(size)
		why = await _lounge(_play_pages)
		if why != "":
			why = "%s: %s" % [size, why]
			break
	root.size = held[0]
	root.content_scale_size = held[1]
	Controls.last_device = held[2]
	Input.emulate_mouse_from_touch = held[3]
	return why

func _play_pages(scene: Node) -> String:
	var root := keys._tree.root
	scene.use_nearest()
	var letter := keys._card(scene)
	await keys._settle()
	if letter == null or letter._scroll.get_v_scroll_bar().visible:
		return "The letter page with three buttons is missing or clipped."
	var cramped := rig._bounds(root, letter)
	if cramped != "":
		return "The letter page: " + cramped
	if not await keys._press(letter, Q.line("switch")):
		return "No soup topic."
	var page := keys._card(scene)
	var input := preload("res://tests/test_side_card_ui.gd").new()
	input.root = root
	var actions := ["ask", "bare_wall", "spoon", "crock", "bowl", "cup", "teapot", "ask_hand", "tape", "dip", "cold", "reflect", "1", "Answer", "Clear", "3", "5", "Answer", "note", "Close"]
	for i: int in actions.size():
		if page == null or page._scroll.get_v_scroll_bar().visible:
			return "Page missing or clipped before " + actions[i]
		var problem := rig._bounds(root, page)
		if problem != "":
			return problem
		var text: String = Q.line(actions[i]) if i < 12 or i == 18 else actions[i]
		var key := keys._key(page, text)
		if key == null:
			return "Missing " + text
		if root.gui_get_focus_owner() == page._again:
			return "A second press would leave the soup before " + actions[i]
		page._hold_until = 0
		if i % 4 < 2:
			await rig._activate(root, key, "touch" if i % 4 == 0 else "mouse")
		else:
			var pad := i % 4 == 3
			for j: int in page._stops.size():
				if key.has_focus():
					break
				input._press(KEY_DOWN, JOY_BUTTON_DPAD_DOWN if pad else -1)
			input._press(KEY_ENTER, JOY_BUTTON_A if pad else -1)
		await keys._settle()
	if GameState.side_state[ID].pick != "note" or keys._card(scene) != null or RoverController.input_blocked:
		return "Could not finish and give the controls back."
	scene.use_nearest()
	var after := keys._card(scene)
	if after == null or after.quest != WhichWinterQuest.ID:
		return "After supper Philippa should ask about the winters."
	after.free()
	return await _other_words(root, scene)

## The pages the walk above does not reach: the other suppers and the broken thermometer.
func _other_words(root: Window, scene: Node) -> String:
	for change: Dictionary in [{"stage": "dipped", "found": Q.HINT, "value": Q.FAULT}, {"stage": "why", "found": Q.HINT, "value": 9.0},
			{"stage": "served", "pick": "sorry"}, {"stage": "served", "pick": "more"}]:
		GameState.side_state[ID] = SideCase.EMPTY.duplicate(true)
		GameState.side_state[ID].merge(change, true)
		SideCardUI.open_for(scene, ID, Q.card)
		await keys._settle()
		var page := keys._card(scene)
		if page == null or page._scroll.get_v_scroll_bar().visible:
			return "Page missing or clipped at %s" % change
		var problem := rig._bounds(root, page)
		page.free()
		if problem != "":
			return "%s at %s" % [problem, change]
	return ""
