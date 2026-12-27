extends RefCounted

const Tool = FarmTools.Tool


func test_new_farm_and_each_block_keep_the_same_numbers() -> String:
	var original: Dictionary[Vector2i, bool] = GameState.found_blocks
	GameState.found_blocks = {}
	var tools := FarmTools.new()
	var added: Array[Tool] = tools.refresh(true)
	var start: Array[Tool] = tools.slots
	GameState.found_blocks[LowExpansionBlocks.cells(Shuttle.PHOBOS)[0]] = true
	var first: Array[Tool] = tools.refresh(true)
	GameState.found_blocks[LowExpansionBlocks.cells(Shuttle.PHOBOS)[1]] = true
	var second: Array[Tool] = tools.refresh(true)
	var all: Array[Tool] = tools.slots
	tools.refresh(false)
	var walking: Array[Tool] = tools.slots
	var back: Array[Tool] = tools.refresh(true)
	GameState.found_blocks = original
	if start != [1, 2, 3, 6] or not added.is_empty() or walking != [1, 2]:
		return "Unexpected first tools: %s, on foot %s" % [start, walking]
	if all != [1, 2, 3, 4, 5, 6] or first != [Tool.CHECK] or second != [Tool.STACK] or not back.is_empty():
		return "Only a newly found tool should slide in."
	return ""


func test_two_players_and_two_seats_keep_their_picks() -> String:
	var one := FarmTools.for_player("first")
	var two := FarmTools.for_player("second")
	one.refresh(true)
	two.refresh(true)
	one.pick(Tool.SURVEY)
	one.refresh(false)
	one.pick(Tool.PROBE)
	if two.picked() != Tool.HANDS or one.picked() != Tool.PROBE or one.pick(Tool.SEEDS):
		return "One player's tools changed another's or seeds worked on foot."
	one.refresh(true)
	two.step(-1)
	two.step(1)
	if one.picked() != Tool.SURVEY or two.picked() != Tool.HANDS:
		return "Selections did not wrap or survive getting back in."
	return ""


func test_person_prompt_wins_over_picked_tool() -> String:
	var tools := FarmTools.new()
	tools.refresh(false)
	tools.pick(Tool.PROBE)
	var person: Dictionary = {"at": Vector3.ZERO, "verb": "Talk", "action": &"interact", "npc": "lin"}
	if tools.for_press(person) != Tool.HANDS or tools.for_press({}) != Tool.PROBE:
		return "The probe took the person's prompt."
	return ""


func test_picking_never_spends_or_sends() -> String:
	var tools := FarmTools.new()
	tools.refresh(true)
	var before: int = GameState.credits
	var sent: Array[StringName] = []
	var guest: bool = FarmCommands.guest
	var remote: Callable = FarmCommands.remote
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, _args: Array) -> String:
		sent.append(action)
		return ""
	for tool: Tool in tools.slots:
		tools.pick(tool)
		tools.step(1)
	FarmCommands.guest = guest
	FarmCommands.remote = remote
	if not sent.is_empty() or before != GameState.credits:
		return "Picking cost credits or sent %s." % [sent]
	return ""


func test_each_tool_knows_when_it_can_work() -> String:
	var cell := Vector3i.ZERO
	var tags: Array[String] = GameState.tagged_instruments
	var tilled: Dictionary = GameState.tilled_cells
	var planted: Dictionary = GameState.plantings
	GameState.tagged_instruments = []
	GameState.tilled_cells = {}
	GameState.plantings = {}
	var sensor: String = GameState.STEERING_ID
	var ok: bool = FarmTools.problem(Tool.SEEDS, cell, true, sensor) != ""
	GameState.tilled_cells[cell] = true
	for tool: Tool in FarmTools.NAMES:
		ok = ok and FarmTools.problem(tool, cell, true, sensor) == ""
	for tool: Tool in [Tool.CHECK, Tool.STACK, Tool.SURVEY]:
		ok = ok and FarmTools.problem(tool, cell, false, sensor) != ""
	GameState.plantings[cell] = {}
	GameState.tagged_instruments.append(GameState.SOIL_PROBE_ID)
	GameState.tagged_instruments.append(sensor)
	for tool: Tool in [Tool.PROBE, Tool.SEEDS, Tool.CHECK, Tool.SURVEY]:
		ok = ok and FarmTools.problem(tool, cell, true, sensor) != ""
	GameState.tagged_instruments = tags
	GameState.tilled_cells = tilled
	GameState.plantings = planted
	return "" if ok else "The toolbar promised an unavailable action or blocked a valid one."


func test_bar_hides_under_a_screen_and_forgets_a_loaded_farm() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var bar := FarmToolbar.new()
	root.add_child(bar)
	bar.sync(true)
	bar._process(0.0)
	var shown: bool = bar.visible
	var screen := Control.new()
	root.add_child(screen)
	screen.add_to_group(QuestsUI.MODAL_GROUP)
	bar._process(0.0)
	var covered: bool = bar.visible
	screen.free()
	bar._process(0.0)
	var back: bool = bar.visible
	bar.tools.pick(Tool.SEEDS)
	bar._reset()
	var cleared: bool = bar.tools == null and not bar.visible
	bar.free()
	return "" if shown and not covered and back and cleared else "The toolbar must hide under a screen and reset on load."


func test_bar_fits_the_clear_view_and_lifts_the_pick() -> String:
	var bar := FarmToolbar.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(bar)
	var blocks: Dictionary[Vector2i, bool] = GameState.found_blocks
	GameState.found_blocks = {LowExpansionBlocks.cells(Shuttle.PHOBOS)[0]: true, LowExpansionBlocks.cells(Shuttle.PHOBOS)[1]: true}
	bar.sync(true)
	bar.tools.pick(Tool.STACK)
	var problem: String = ""
	for pixels: Vector2 in [Vector2(1280, 720), Vector2(1920, 1080)]:
		for zoom: float in [1.0, 1.25]:
			for share: float in [1.0, 0.5]:
				var screen: Vector2 = pixels / zoom
				var area := Rect2(0, 0, screen.x * share * 0.70, screen.y)
				bar.present(area, "Wring blocks", {})
				var box: Rect2 = bar.get_global_rect()
				var north := Rect2(area.end - Vector2(72, 190), Vector2(60, 60))
				if not area.grow(1).encloses(box) or box.intersects(north) or box.position.y < area.end.y - FarmToolbar.HEIGHT:
					problem = "Bar %s crosses the phone, compass or hint line at %s." % [box, area]
				if bar.slot_rect(4).position.y >= bar.slot_rect(3).position.y:
					problem = "The selected slot did not lift."
	GameState.found_blocks = blocks
	bar.free()
	return problem


func test_new_tools_only_move_with_effects() -> String:
	var bar := FarmToolbar.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(bar)
	var blocks: Dictionary[Vector2i, bool] = GameState.found_blocks
	var reduced: bool = GameSettings.reduced_effects()
	GameState.found_blocks = {}
	bar.sync(true)
	GameState.found_blocks[LowExpansionBlocks.cells(Shuttle.PHOBOS)[0]] = true
	bar.sync(true)
	bar.present(Rect2(0, 0, 960, 720), "", {})
	GameSettings.set_reduced_effects(false)
	var start: Rect2 = bar.slot_rect(3)
	GameSettings.set_reduced_effects(true)
	var still: Rect2 = bar.slot_rect(3)
	bar._process(0.25)
	var settled: Rect2 = bar.slot_rect(3)
	GameSettings.set_reduced_effects(reduced)
	GameState.found_blocks = blocks
	bar.free()
	return "" if start != still and still == settled else "A newly found block must slide once, unless motion is off."


func _key(code: Key) -> InputEventKey:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = true
	return key


func test_key_click_wheel_and_each_players_stick() -> String:
	var bar := FarmToolbar.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(bar)
	bar.sync(true)
	var world := Rect2(0, 0, 960, 720)
	bar.present(world, "", {})
	var problem: Dictionary[Tool, String] = {Tool.SEEDS: "Needs tilled soil"}
	bar.present(world, "Read soil probe", problem)
	var hint: String = bar._get_tooltip(bar.slot_rect(2).get_center())
	if not hint.contains("prepaid") or not hint.contains(problem[Tool.SEEDS]):
		bar.free()
		return "The seed slot must say what it counts and why it is off."
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = bar.get_global_transform() * bar.slot_rect(1).get_center()
	var ok: bool = bar.switch(_key(KEY_3), world, false) and bar.tools.picked() == Tool.SEEDS
	ok = ok and not bar.switch(_key(KEY_1), world, true)
	ok = ok and bar.switch(click, world, false) and bar.tools.picked() == Tool.PROBE
	click.button_index = MOUSE_BUTTON_WHEEL_UP
	ok = ok and bar.switch(click, world, false) and bar.tools.picked() == Tool.HANDS
	click.position.x = world.end.x + 1
	ok = ok and not bar.switch(click, world, false)
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_RIGHT_X
	stick.axis_value = 0.9
	var active: bool = Pads.active
	var claimed: int = Pads.claimed
	Pads.active = true
	Pads.claimed = 1
	stick.device = 2
	ok = ok and not bar.switch(stick, world, false)
	stick.device = 1
	ok = ok and bar.switch(stick, world, false) and not bar.switch(stick, world, false)
	ok = ok and bar.tools.picked() == Tool.PROBE
	stick.axis_value = 0.0
	bar.switch(stick, world, false)
	stick.axis_value = -0.9
	ok = ok and bar.switch(stick, world, false) and bar.tools.picked() == Tool.HANDS
	Pads.active = active
	Pads.claimed = claimed
	bar.free()
	return "" if ok else "A farm input picked the wrong slot or the other player's stick got through."


func test_main_button_and_shortcuts_on_the_farm() -> String:
	var fixture := preload("res://tests/test_earn_tractor.gd").new()
	return fixture._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		CoopWalkers.out.clear()
		var rover: RoverController = farm._rover
		var bar: FarmToolbar = farm._toolbar
		rover.global_position = rover.soil_grid.to_global(rover.soil_grid.map_to_local(Vector3i.ZERO))
		GameState.found_blocks = {LowExpansionBlocks.cells(Shuttle.PHOBOS)[0]: true, LowExpansionBlocks.cells(Shuttle.PHOBOS)[1]: true}
		GameState.tilled_cells.clear()
		GameState.plantings.clear()
		farm._show_tools({})
		var calls: Array[StringName] = []
		var remote: Callable = FarmCommands.remote
		var mode: int = MinigameSettings.mode()
		MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
			calls.append(action)
			return "" if action in [&"read_probe", &"plant_crop"] else {}
		var ok: bool = true
		for key: Key in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6]:
			farm._unhandled_input(_key(key))
			ok = ok and bar.tools.picked() == key - KEY_0
			farm._unhandled_input(_key(KEY_E))
		ok = ok and calls == [&"read_probe", &"check_with_block", &"build_block_stack", &"survey_ore"] and rover._commands.is_empty()
		# A tagged probe and a rolling tractor cannot start work.
		GameState.tagged_instruments.append(GameState.SOIL_PROBE_ID)
		rover._speed_mps = 1.0
		for key: Key in [KEY_2, KEY_4, KEY_5, KEY_6]:
			farm._unhandled_input(_key(key))
			farm._show_tools({})
			ok = ok and bar._off.has(bar.tools.picked())
			farm._unhandled_input(_key(KEY_E))
		ok = ok and calls.size() == 4
		GameState.tagged_instruments.erase(GameState.SOIL_PROBE_ID)
		rover._speed_mps = 0.0
		var seed: String = GameState.current_seed()
		farm._unhandled_input(_key(KEY_C))
		ok = ok and GameState.current_seed() != seed and bar.tools.picked() == Tool.SEEDS
		GameState.tilled_cells[rover.cell_under()] = true
		farm._unhandled_input(_key(KEY_E))
		if rover._commands.size() == 1:
			rover._execute(rover._commands.pop_front())
		else:
			ok = false
		ok = ok and calls.has(&"plant_crop")
		farm._unhandled_input(_key(KEY_E))
		var start: Vector3 = rover.global_position
		rover.global_position += Vector3.RIGHT * 5
		if rover._commands.size() == 1:
			rover._execute(rover._commands.pop_front())
		else:
			ok = false
		rover.global_position = start
		ok = ok and calls.count(&"plant_crop") == 1
		for key: Key in [KEY_Q, KEY_J, KEY_V]:
			farm._unhandled_input(_key(key))
			ok = ok and bar.tools.picked() == {KEY_Q: Tool.CHECK, KEY_J: Tool.STACK, KEY_V: Tool.SURVEY}[key]
		ok = ok and calls.slice(-3) == [&"check_with_block", &"build_block_stack", &"survey_ore"]
		rover._input(_key(KEY_SPACE))
		farm._unhandled_input(_key(KEY_SPACE))
		ok = ok and rover._till_presses.size() == 1 and bar.tools.picked() == Tool.SEEDS
		FarmCommands.guest = false
		FarmCommands.remote = remote
		MinigameSettings.set_mode(mode)
		return "" if ok else "Wrong tool or shortcut on the farm. Host received %s." % [calls])


func test_pad_talks_to_bram_with_probe_picked() -> String:
	var fixture := preload("res://tests/test_look_closer.gd").new()
	return await fixture._on_farm(func(farm: Node) -> String:
		var bar: FarmToolbar = farm._toolbar
		var area: Rect2 = bar.get_global_rect()
		for item: Node in bar.get_parent().get_children():
			if item is NorthMark or item is QuestGuide or item is VerbPrompt or item == farm._hud or item == farm._hover_hint:
				var control := item as Control
				if control.visible and control.get_global_rect().intersects(area):
					return "Toolbar covers %s on the farm." % control.name
		var bram: Vector3 = farm._npc_view.figure("bram").global_position
		farm._rover.global_position = bram + Vector3.LEFT * 14
		fixture._stand(fixture._flat(bram) + Vector2.RIGHT)
		await fixture._frames()
		fixture._tree().root.push_input(_key(KEY_2))
		await fixture._frames()
		if not bar.visible or bar.tools.picked() != Tool.PROBE or farm.verb_target().get("npc") != "bram":
			return "The probe and Bram should both be in reach."
		await fixture._press(&"interact", true)
		if fixture._tree().get_first_node_in_group(ConversationUI.GROUP) == null or bar.visible:
			return "A should open Bram's conversation and hide the tools."
		fixture._tree().root.push_input(_key(KEY_1))
		return "" if bar.tools.picked() == Tool.PROBE else "A conversation changed the selection.")


func test_seed_count_is_for_the_selected_crop() -> String:
	var held: Dictionary = GameState.elevator_state
	GameState.elevator_state = {"seeds": 7}
	var paid: int = FarmTools.seed_count(ElevatorLasts.CROP)
	var other: int = FarmTools.seed_count("dust_turnip")
	GameState.elevator_state = held
	return "" if paid == 7 and other == 0 else "The bag counted another crop's seeds."
