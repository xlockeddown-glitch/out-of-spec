extends RefCounted
## Slice 980: The Wrong Green Stone.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const WhichWinter := preload("res://scripts/quest/which_winter_quest.gd")
const ID := WrongStoneQuest.ID
const HOST: String = GameState.HOST_PLAYER_ID
const TRUE_STONES: Array[String] = ["tidestone", "watermelon_tourmaline", "duskglass", "peridot"]
## Answer, the stage it leads to.
const TASKS: Array = [[100.0, "read"], [11.0, "checked"], [1002.0, "checked"], [2003.0, "checked"], [3001.0, "fixed"]]

var net := preload("res://tests/test_burrow_coop.gd").new()


func test_the_numbers_fit_the_gem_data() -> String:
	var gems: Dictionary = Gems.data().gems
	if int(Gems.data().refractometer.glass) != 1517 or WrongStoneQuest.block_numbers() != {
			"glass": "1.517", "shown": "1.547", "off": "0.030"}:
		return "The glass block moved: %s" % WrongStoneQuest.block_numbers()
	var shown: Array = [1677, 1660, 1555, 1686]
	for sale: int in 4:
		if WrongStoneQuest.chet_read(sale) != shown[sale]:
			return "Chet's reading %d changed." % sale
		var value: float = WrongStoneQuest.true_read(sale) / 1000.0
		var fits: Array = WrongStoneQuest.names().filter(func(gem: String) -> bool:
			return value >= gems[gem].index_low - 1e-6 and value <= gems[gem].index_high + 1e-6)
		if fits != [TRUE_STONES[sale]]:
			return "Reading %s fits %s." % [value, fits]
	var price: Callable = func(gem: String) -> float: return float(gems[gem].named_per_carat)
	var sold: Array = WrongStoneQuest.tune("sales").map(func(entry: Dictionary) -> String: return entry.sold)
	if price.call(TRUE_STONES[0]) >= price.call(sold[0]) or price.call(TRUE_STONES[1]) <= price.call(sold[1]):
		return "Lin should have paid too much and Bram too little."
	if TRUE_STONES[2] == sold[2] or absf(price.call(TRUE_STONES[2]) - price.call(sold[2])) > 2.0:
		return "Rick's stone should be another name at nearly the same price."
	return "" if TRUE_STONES[3] == sold[3] else "Roz's sale should have been right."


func _held(body: Callable) -> String:
	var held: Array = [GameClock.elapsed_days, GameClock.morning_waits, FarmCommands.guest]
	GameClock.elapsed_days = 5.25
	GameClock.morning_waits = true
	FarmCommands.guest = false
	var out: Variant = body.call()
	GameClock.elapsed_days = held[0]
	GameClock.morning_waits = held[1]
	FarmCommands.guest = held[2]
	return out if out is String else "Test stopped early."


func _offered() -> Node:
	var farm: Node = GameStateScript.new()
	farm._set_up_farm(77)
	Offers._before_wrong_stone(farm)
	farm.side_quests()
	return farm


func _stage(farm: Node) -> String:
	return farm.side_state[ID].stage


func _go_to_radio(farm: Node, who: String) -> void:
	farm.player_places[who] = [ZonePresence.DOME, 0]


## Talks to Dr. Lin and gives the first `count` right answers.
func _reach(farm: Node, count: int) -> bool:
	if not farm.side_step(ID, "talk").ok:
		return false
	for i: int in count:
		if i == 1:
			_go_to_radio(farm, HOST)
		if not farm.side_answer(ID, TASKS[i][0]).ok or _stage(farm) != TASKS[i][1]:
			return false
	return true


func test_each_ending() -> String:
	return _held(func() -> String:
		for pick: String in WrongStoneQuest.PICKS:
			var farm: Node = _offered()
			var credits: int = farm.credits
			var gems: Dictionary = farm.gem_state.duplicate(true)
			var xp: int = farm.lab_xp
			var why: String = ""
			if not farm.quest_state.has(ID) or not _reach(farm, TASKS.size()):
				why = "%s: stopped at '%s'." % [pick, _stage(farm)]
			else:
				var reply: Dictionary = farm.side_choose(ID, pick)
				if not reply.ok or reply.line != WrongStoneQuest.line("told_" + pick):
					why = "%s: wrong ending %s." % [pick, reply]
				elif not QuestEngine.is_done(farm, ID) or farm.lab_xp != xp + 80:
					why = "%s: not paid." % pick
				elif farm.credits != credits or farm.gem_state != gems:
					why = "%s: a gem or a credit moved." % pick
				elif farm.side_choose(ID, "swap").ok or farm.lab_xp != xp + 80:
					why = "%s: chosen twice." % pick
				elif GameClock.elapsed_days != 5.25:
					why = "%s: right answers cost time." % pick
			farm.free()
			if why != "":
				return why
		return "")


func test_each_wrong_answer() -> String:
	return _held(func() -> String:
		var farm: Node = _offered()
		var why: String = ""
		for group: Array in [[0, [101.0, 102.0, 103.0, 104.0]], [1, [12.0, 13.0]],
				[2, [1000.0, 1001.0]], [3, [2000.0, 2001.0]], [4, [3000.0, 3004.0]]]:
			farm.side_state = SideCase.clean()
			if not _reach(farm, group[0]):
				why = "Could not reach %d." % group[0]
				break
			if group[0] >= 1:
				_go_to_radio(farm, HOST)
			var stage: String = _stage(farm)
			for bad: float in group[1]:
				GameClock.elapsed_days = 5.25
				var reply: Dictionary = farm.side_answer(ID, bad)
				var said: String = WrongStoneQuest.why(stage, bad)
				if reply.ok or said == "" or said.contains("{") or not reply.line.contains(said) or _stage(farm) != stage \
						or absf(GameClock.elapsed_days - 5.25 - SideCase.WRONG_DAYS) > 1e-9:
					why = "%s %s: %s" % [stage, bad, reply]
				elif not WrongStoneQuest.card(farm.side_state[ID]).lines.has(said):
					why = "%s %s: the page does not say why." % [stage, bad]
				else:
					farm.side_answer(ID, bad)
					if absf(GameClock.elapsed_days - 5.25 - SideCase.WRONG_DAYS) > 1e-9:
						why = "%s %s: charged twice." % [stage, bad]
				if why != "":
					break
			if why == "" and not farm.side_answer(ID, TASKS[group[0]][0]).ok:
				why = "%s: the right answer failed after a miss." % stage
			if why != "":
				break
		farm.free()
		return why)


func test_answers_from_the_wrong_place_or_stage_cost_nothing() -> String:
	return _held(func() -> String:
		var farm: Node = _offered()
		var why: String = ""
		if farm.side_answer(ID, 100.0).ok or not _reach(farm, 1):
			why = "Answered before talking."
		elif farm.side_answer(ID, 11.0).line != WrongStoneQuest.line("at_radio"):
			why = "The radio stage was reached from the farm."
		else:
			_go_to_radio(farm, HOST)
			for bad: float in [100.0, 10.0, 14.0, 1001.0, 11.5]:
				if farm.side_answer(ID, bad).ok:
					why = "Took %s." % bad
			if farm.side_choose(ID, "swap").ok or GameClock.elapsed_days != 5.25:
				why = "A refusal had effects."
		farm.free()
		return why)


func test_save_and_load_in_the_middle_and_an_old_save() -> String:
	return _held(func() -> String:
		var farm: Node = _offered()
		if not _reach(farm, 3):
			farm.free()
			return "Could not reach the sales."
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var loaded: Node = GameStateScript.new()
		var why: String = loaded.farm_from_dict(saved.duplicate(true))
		if why == "" and loaded.side_state[ID] != farm.side_state[ID]:
			why = "The load changed the row."
		elif why == "":
			_go_to_radio(loaded, HOST)
			if not loaded.side_answer(ID, 2003.0).ok:
				why = "Could not carry on after the load."
		loaded.free()
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		var old: Node = GameStateScript.new()
		if why == "":
			why = old.farm_from_dict(saved)
		if why == "" and old.side_state[ID] != SideCase.clean()[ID]:
			why = "An old save did not get a clean row."
		old.free()
		farm.free()
		return why)


func test_a_guest_answers() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_wrong_stone(farm)
		farm.side_quests()
		var who: String = net._id(guest)
		var reply: Variant = net._ask(guest, &"side_step", [ID, "talk"])
		if not (reply is Dictionary and reply.ok) or _stage(farm) != "asked" or farm.side_state[ID].by != who:
			return "The guest could not start: %s" % [reply]
		for i: int in TASKS.size():
			if i == 1:
				_go_to_radio(farm, who)
			reply = net._ask(guest, &"side_answer", [ID, TASKS[i][0]])
			if not (reply is Dictionary and reply.ok) or _stage(farm) != TASKS[i][1]:
				return "Guest stopped at %s: %s" % [_stage(farm), reply]
		reply = net._ask(guest, &"side_choose", [ID, "refund"])
		if not (reply is Dictionary and reply.ok) or not QuestEngine.is_done(farm, ID):
			return "The guest could not finish: %s" % [reply]
		net._host_sync.send_farm()
		var copy: Node = guest.commands.state
		return "" if net._both(func() -> bool: return copy.side_state == farm.side_state and QuestEngine.is_done(copy, ID)) \
			else "The guest did not get the ending.")


## Runs `body` over the real farm with the brooch quest on offer, then puts everything back.
func _on_the_farm(body: Callable) -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var held: Array = [GameState.side_state, GameState.quest_state, GameState.player_places,
		GameClock.elapsed_days, FarmCommands.guest]
	GameState.side_state = SideCase.clean()
	GameState.quest_state = {}
	Offers._before_wrong_stone(GameState)
	Offers._done(GameState, ID)
	GameState.quest_state[ID].done = -1
	GameState.player_places = {}
	GameClock.elapsed_days = 5.25
	FarmCommands.guest = false
	var from := Node3D.new()
	tree.root.add_child(from)
	var why: Variant = await body.call(from)
	WrongStoneQuest._lens = false
	from.free()
	for radio: Node in tree.get_nodes_in_group(ChetRadioUI.GROUP):
		radio.free()
	GameState.side_state = held[0]
	GameState.quest_state = held[1]
	GameState.player_places = held[2]
	GameClock.elapsed_days = held[3]
	FarmCommands.guest = held[4]
	return why if why is String else "Test stopped early."


func _frames() -> void:
	for i: int in 4:
		await (Engine.get_main_loop() as SceneTree).process_frame


func _page(from: Node) -> SideCardUI:
	for child: Node in from.get_children():
		if child is SideCardUI and not child.is_queued_for_deletion():
			return child
	return null


## The words on the page's own buttons, without Close and "Read from the top".
func _captions(page: SideCardUI) -> Array:
	return page._actions.get_children().filter(func(node: Node) -> bool: return node is Button).map(
		func(node: Node) -> String: return (node as Button).text)


func _click(page: SideCardUI, caption: String) -> bool:
	for node: Node in page._actions.get_children():
		if node is Button and (node as Button).text == PlayerText.glue(caption):
			page._hold_until = 0
			(node as Button).pressed.emit()
			return true
	return false


func test_dr_lins_page_never_becomes_the_radio() -> String:
	return await _on_the_farm(func(from: Node) -> String:
		if not WrongStoneQuest.open_lin(from):
			return "Dr. Lin had nothing to say."
		var page: SideCardUI = _page(from)
		var other: String = PlayerText.glue(WrongStoneQuest.line("other_lin"))
		for press: String in [WrongStoneQuest.line("ask"), WrongStoneQuest._range("tidestone")]:
			if not _click(page, press):
				return "No button '%s' in %s." % [press, _captions(page)]
			await _frames()
		if GameState.side_state[ID].stage != "read":
			return "Naming the brooch did not count."
		# A friend may go on at the radio while this page is still open.
		for stage: String in ["read", "checked", "fixed"]:
			GameState.side_state[ID].stage = stage
			GameState.side_changed.emit()
			await _frames()
			if _captions(page) != [other]:
				return "%s: Dr. Lin's page offers %s." % [stage, _captions(page)]
			for key: String in ["named", "at_radio"]:
				if not page._said.has(PlayerText.glue(WrongStoneQuest.line(key))):
					return "%s: the page does not say '%s'." % [stage, key]
		return "")


func test_the_radio_page_has_the_lens_and_the_way_back_to_chet() -> String:
	return await _on_the_farm(func(from: Node) -> String:
		GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
		if WrongStoneQuest.open_radio(from):
			return "The radio opened the quest before the brooch was named."
		GameState.side_state[ID].stage = "read"
		if not WrongStoneQuest.open_radio(from):
			return "The radio did not open the quest."
		var page: SideCardUI = _page(from)
		if not page._said.has(PlayerText.glue(WrongStoneQuest.line("named"))):
			return "The radio's page does not say what the brooch was."
		if not _click(page, WrongStoneQuest.line("high").format(WrongStoneQuest.block_numbers())):
			return "No answer for the block in %s." % [_captions(page)]
		await _frames()
		if GameState.side_state[ID].stage != "checked":
			return "The block's answer did not count."
		for shown: bool in [true, false]:
			if not _click(page, WrongStoneQuest.line("lens")) or (page._picture != null) != shown:
				return "The lens should be %s." % ("up" if shown else "down")
		if not _click(page, WrongStoneQuest.line("other_chet")):
			return "No way back to Chet's ordinary talk."
		await _frames()
		if _page(from) != null or from.get_tree().get_nodes_in_group(ChetRadioUI.GROUP).is_empty():
			return "Chet's ordinary page did not open."
		return "")


func test_chets_readings_fit_the_names_he_sold_under() -> String:
	for sale: int in 4:
		var row: Dictionary = Gems.data().gems[WrongStoneQuest.tune("sales")[sale].sold]
		var read: int = WrongStoneQuest.chet_read(sale)
		if read < roundi(row.index_low * 1000) or read > roundi(row.index_high * 1000):
			return "Sale %d: %d does not fit %s." % [sale, read, row.name]
	return ""


func test_a_wrong_answer_survives_a_save_and_is_not_charged_again() -> String:
	return _held(func() -> String:
		var farm: Node = _offered()
		var loaded: Node = GameStateScript.new()
		var why: String = "" if _reach(farm, 0) and not farm.side_answer(ID, 101.0).ok else "No wrong answer to save."
		if why == "":
			why = loaded.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
		if why == "":
			var said: String = WrongStoneQuest.why("asked", 101.0)
			var before: float = GameClock.elapsed_days
			if not WrongStoneQuest.card(loaded.side_state[ID]).lines.has(said):
				why = "The hint was lost in the save."
			elif loaded.side_answer(ID, 101.0).ok or GameClock.elapsed_days != before:
				why = "The same wrong answer was charged again."
			elif not loaded.side_answer(ID, 100.0).ok:
				why = "The right answer failed after the load."
		loaded.free()
		farm.free()
		return why)


## Each of these waits a frame before it paints or looks, and its node can be freed first.
func test_a_room_freed_before_its_paint_is_left_alone() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	await tree.process_frame  # anything earlier tests left waiting runs unheard
	var log := Failed.new()
	OS.add_logger(log)
	var blocks := MultiMeshInstance3D.new()
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = BoxMesh.new()
	multi.instance_count = 1
	blocks.multimesh = multi
	CaveLedge.add_to(blocks, [Transform3D.IDENTITY], [0], func(_i: int, _salt: int) -> float: return 0.5)
	blocks.free()
	var rock := TunnelRock.new()
	var stones := MultiMeshInstance3D.new()
	rock._paint_pebbles.call_deferred(stones)
	rock._cute_rock_means.call_deferred(stones, null)
	stones.free()
	var closeup := TankCloseup.new()
	var click := Clickable.new()
	closeup._look.call_deferred(click)
	click.free()
	await tree.process_frame
	await tree.process_frame
	OS.remove_logger(log)
	rock.free()
	closeup.free()
	return "" if log.calls.is_empty() else "A freed node was passed on: %s" % ", ".join(log.calls)


## The room can be gone by the time a closed page hands over to the next speaker.
func test_a_page_that_closes_with_its_room_opens_nothing() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	# A deferred call that cannot be made is an engine error, which the runner does not count.
	var log := Failed.new()
	OS.add_logger(log)
	for way: String in ["wrong stone", "winter", "umbra card", "umbra talk", "strip", "bench", "quest", "posy", "ferro", "soup"]:
		var room := Node.new()
		var page: Node = null
		if way.begins_with("umbra"):
			page = UmbraTalkUI.new()
		elif way == "strip":
			page = UmbraStripUI.new()
		elif way in ["posy", "ferro"]:
			page = GroundfallUI.new()
		elif way == "soup":
			page = SideCardUI.new()
			page._paper = {"title": "", "text": ""}
		tree.root.add_child(room)
		if way in ["bench", "quest"]:
			page = ConversationUI.new()
			page.npc_id = PuckerCase.NPC
			page._character = NpcMoods.definition(PuckerCase.NPC)
		elif page == null:
			page = Node.new()
		room.add_child(page)
		match way:
			"wrong stone": WrongStoneQuest._leave(page, room, true)
			"winter": WhichWinter._chat(page)
			"umbra card": page._to_card()
			"umbra talk": page._to_talk()
			"strip": page._now()
			"bench": page._to_pucker_bench()
			"quest": page._to_umbra_quest()
			"posy": page._ask_posy(PeaLampQuest.open_home)
			"ferro": page._open_card(TankQuest.ID, TankQuest.card)
			"soup":
				var house := QuietHouseRoom.new()
				house._scene = WalkAreaScene.new()
				house._soup(page)
				house._scene.free()
				house.free()
		room.free()
		await tree.process_frame
		await tree.process_frame
	OS.remove_logger(log)
	return "\n".join(log.calls)


class Failed extends Logger:
	var calls: PackedStringArray = []

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_notify: bool, _type: int, _traces: Array[ScriptBacktrace]) -> void:
		if "deferred method" in code + rationale or "Lambda capture" in code + rationale:
			calls.append(code + rationale)
