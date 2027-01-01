extends RefCounted

const Tool = FarmTools.Tool


func test_new_farm_and_each_block_keep_the_same_numbers() -> String:
	if FarmTools.RIDES.keys() != [7, 8, 9, 10, 11, 13, 14] or FarmTools.NAMES[Tool.TRAIL] != "Trail board":
		return "Ride slots moved."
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
	var who: String = GameState.local_player_id
	var out: Dictionary = CoopWalkers.out.duplicate()
	CoopWalkers.out.erase(who)
	ok = ok and FarmTools.problem(Tool.SHOVEL, cell, true, sensor) != ""
	# The shovel works on foot, so stand there.
	CoopWalkers.out[who] = [0.0, 0.0, 0.0, 0.0, 0.0]
	for tool: Tool in FarmTools.NAMES:
		var why := FarmTools.problem(tool, cell, true, sensor)
		ok = ok and ("Abandoned Colony Mine" in why if tool == Tool.MINE_CART else why == "")
	CoopWalkers.out.assign(out)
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
	bar.present(Rect2(0, 0, 960, 720), "Plant", {Tool.SEEDS: "Needs tilled soil"})
	GameState.farm_loaded.emit()
	var cleared: bool = bar.tools == null and not bar.visible and bar._slots.is_empty() and bar._picked == Tool.HANDS
	cleared = cleared and bar._crop == "" and bar._count == 0 and bar._line == "" and bar._off.is_empty() and bar._area == Rect2()
	bar.free()
	return "" if shown and not covered and back and cleared else "The toolbar must hide under a screen and reset on a loaded farm."


func test_a_vanished_tool_is_forgotten() -> String:
	var held: Dictionary = GameState.elevator_state
	var seed: String = GameState.current_seed()
	var tools := FarmTools.new()
	tools.refresh(true)
	tools.pick(Tool.SEEDS)
	var had: bool = tools.picked() == Tool.SEEDS
	tools.slots = [Tool.HANDS, Tool.PROBE, Tool.SURVEY] as Array[Tool]
	var gone: bool = tools.picked() == Tool.HANDS
	tools.slots = [Tool.HANDS, Tool.PROBE, Tool.SEEDS, Tool.SURVEY] as Array[Tool]
	var back: bool = tools.picked() == Tool.HANDS
	# Seeds that run out stay on the bar, counting 0, and the selection stays.
	GameState.elevator_state = {"seeds": 0}
	var empty: int = FarmTools.seed_count(ElevatorLasts.CROP)
	GameState.elevator_state = held
	return "" if had and gone and back and empty == 0 and seed == GameState.current_seed() else "A tool that came back took the selection back."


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
	GameSettings.set_reduced_effects(false)
	GameState.found_blocks = {}
	bar.sync(true)
	GameState.found_blocks[LowExpansionBlocks.cells(Shuttle.PHOBOS)[0]] = true
	bar.sync(true)
	bar.present(Rect2(0, 0, 960, 720), "", {})
	var target: Rect2 = bar.slot_rect(3)
	var start: float = bar._offset(Tool.CHECK)
	bar._process(0.06)
	var moving: bool = bar._angle(Tool.CHECK) != 0 and bar.slot_rect(3) == target
	GameSettings.set_reduced_effects(true)
	var still: float = bar._offset(Tool.CHECK)
	bar._process(0.01)
	GameSettings.set_reduced_effects(false)
	var settled: float = bar._offset(Tool.CHECK)
	moving = moving and bar.slot_rect(3) == target and bar._angle(Tool.CHECK) == 0
	GameSettings.set_reduced_effects(reduced)
	GameState.found_blocks = blocks
	bar.free()
	return "" if moving and start > 0 and still == 0 and still == settled else "A newly found block must slide once, unless motion is off."


func _key(code: Key) -> InputEventKey:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = true
	return key


func test_rebound_bay_numbers_leave_the_toolbar_and_its_hints() -> String:
	var bindings := preload("res://tests/test_key_bindings.gd").new()
	return await bindings._safely(func() -> String:
		var bar := bindings._add(FarmToolbar.new()) as FarmToolbar
		bar.sync(true)
		var world := Rect2(0, 0, 960, 720)
		bar.present(world, "", {})
		if FarmToolbar._slot_number(Tool.PROBE) != "2" or not GameSettings.bus().keys_changed.is_connected(bar.queue_redraw):
			return "The probe should show 2 and follow changes to the keys."
		var changed: Array[String] = []
		GameSettings.bus().keys_changed.connect(func() -> void: changed.append(FarmToolbar._slot_number(Tool.PROBE)), CONNECT_ONE_SHOT)
		bindings._give(&"buy_2", _key(KEY_DELETE))
		bindings._give(&"buy_8", _key(KEY_INSERT))
		if changed != [""] or FarmToolbar._slot_number(Tool.SCOOTER) != "" \
				or FarmToolbar._slot_number(Tool.SEEDS) != "3" or FarmToolbar._slot_number(Tool.TRAIL) != "10":
			return "Only the rebound digits should disappear from the slots."
		if bar.switch(_key(KEY_2), world, false) or not bar.switch(_key(KEY_3), world, false):
			return "Only the unchanged digit should still pick a tool."
		var menu := bindings._add(ActionsMenuUI.new(ActionsMenuUI.farm_actions())) as ActionsMenuUI
		if not menu._hint.text.contains("1 3 4 5 6 or wheel"):
			return "The Actions hint still offers 2: " + menu._hint.text
		var guide := bindings._add(ControlsGuideUI.new()) as ControlsGuideUI
		guide.open()
		for cell: Dictionary in guide._cells:
			if (cell["keys"] as Label).text == FarmToolbar.ride_hint():
				return ""
		return "The board and scooter hint should match the toolbar.")


func test_key_click_wheel_and_each_players_stick() -> String:
	var bar := FarmToolbar.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(bar)
	bar.sync(true)
	var world := Rect2(0, 0, 960, 720)
	bar.present(world, "", {})
	var problem: Dictionary[Tool, String] = {Tool.SEEDS: "Needs tilled soil"}
	bar.present(world, "Read soil probe", problem)
	var hint: String = bar._get_tooltip(bar.slot_rect(2).get_center())
	if not hint.contains(FarmTools.seed_price_line(bar._crop)) or not hint.contains(problem[Tool.SEEDS]):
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
		if Tool.SHOVEL in bar.tools.slots or bar.tools.pick(Tool.SHOVEL):
			return "The tractor kept the shovel."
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


func test_space_to_harvest_cannot_buy_a_seed_in_the_next_cell() -> String:
	var fixture := preload("res://tests/test_earn_tractor.gd").new()
	return fixture._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		CoopWalkers.out.clear()
		var rover: RoverController = farm._rover
		var grid: FarmGrid = rover.soil_grid
		var ripe := Vector3i.ZERO
		var empty := Vector3i.RIGHT
		GameState.credits = 100
		GameState.till(ripe)
		GameState.till(empty)
		if GameState.plant_crop(ripe) != "" or grid.get_cell_item(empty) != FarmGrid.Tile.SOIL_TILLED:
			return "Need a crop beside empty tilled soil."
		GameState.plantings[ripe].days_grown = 100
		var credits := GameState.credits
		var refusals: Array[String] = []
		rover.till_rejected.connect(func(why: String) -> void: refusals.append(why))
		for before_tick: bool in [false, true]:
			rover.global_position = grid.to_global(grid.map_to_local(ripe))
			rover._input(_key(KEY_SPACE))
			if before_tick:
				rover.global_position = grid.to_global(grid.map_to_local(empty))
			rover._sample_local_input(0.0)
			rover.global_position = grid.to_global(grid.map_to_local(empty))
			rover._uplink_clock += 1.0 + rover.get_current_lag()
			rover._deliver_uplink()
			if GameState.credits != credits or GameState.plantings.has(empty) or not GameState.is_crop_ready(ripe):
				return "Space on the crop planted or harvested across a cell boundary."
		if refusals.size() != 2:
			return "Each moved harvest press should be refused."
		# Two presses on the same crop must not replant after the first one lands.
		rover.global_position = grid.to_global(grid.map_to_local(ripe))
		rover._input(_key(KEY_SPACE))
		rover._input(_key(KEY_SPACE))
		rover._sample_local_input(0.0)
		rover._uplink_clock += 1.0 + rover.get_current_lag()
		rover._deliver_uplink()
		if GameState.plantings.has(ripe) or GameState.credits != credits or refusals.size() != 3:
			return "The crop should be harvested once without buying another seed."
		return "")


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


func _wheel(direction: MouseButton, at: Vector2) -> InputEventMouseButton:
	var wheel := InputEventMouseButton.new()
	wheel.button_index = direction
	wheel.pressed = true
	wheel.position = at
	return wheel


func test_switching_is_refused_behind_a_screen_while_typing_and_with_a_held_stick() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var bar := FarmToolbar.new()
	root.add_child(bar)
	bar.sync(true)
	var world := Rect2(0, 0, 960, 720)
	bar.present(world, "", {})
	var at := Vector2(10, 10)
	var problems: PackedStringArray = []
	if not bar.switch(_wheel(MOUSE_BUTTON_WHEEL_DOWN, at), world, false) or bar.tools.picked() != Tool.PROBE:
		problems.append("the wheel should switch when free")
	bar.tools.pick(Tool.HANDS)
	var screen := Control.new()
	root.add_child(screen)
	screen.add_to_group(QuestsUI.MODAL_GROUP)
	if bar.switch(_key(KEY_3), world, false) or bar.switch(_wheel(MOUSE_BUTTON_WHEEL_DOWN, at), world, false):
		problems.append("a screen is open")
	screen.free()
	RoverController.input_blocked = true
	if bar.switch(_key(KEY_3), world, false):
		problems.append("input is blocked")
	RoverController.input_blocked = false
	var closing: bool = PlaytestNotes._closing
	PlaytestNotes._closing = true
	if bar.switch(_key(KEY_3), world, false) or bar.switch(_wheel(MOUSE_BUTTON_WHEEL_DOWN, at), world, false):
		problems.append("the playtest note is being typed")
	PlaytestNotes._closing = closing
	var busy := Node.new()
	root.add_child(busy)
	busy.add_to_group(FarmToolbar.BUSY_GROUP)
	if bar.switch(_wheel(MOUSE_BUTTON_WHEEL_DOWN, at), world, false) or bar.free_to_use():
		problems.append("a stone throw is on")
	busy.free()
	var echo: InputEventKey = _key(KEY_3)
	echo.echo = true
	if bar.switch(echo, world, false) or bar.tools.picked() != Tool.HANDS:
		problems.append("a held key repeated")
	var changed: Dictionary = KeyBindings._changes[KeyBindings.Kind.KEY]
	changed[ActionsMenuUI.BUY_ACTIONS[2]] = true
	if FarmToolbar.pick_hint(1, 6) != "1 2 4 5 6 / wheel":
		problems.append("the guide kept the inactive digit")
	if bar.switch(_key(KEY_3), world, false) or not bar.switch(_key(KEY_2), world, false):
		problems.append("a rebound buy key still picked a slot")
	changed.erase(ActionsMenuUI.BUY_ACTIONS[2])
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_RIGHT_X
	stick.axis_value = 0.9
	stick.device = 1
	var active: bool = Pads.active
	var claimed: int = Pads.claimed
	Pads.active = true
	Pads.claimed = 1
	bar.tools.pick(Tool.HANDS)
	bar._held[1] = true
	if bar.switch(stick, world, false) or bar.tools.picked() != Tool.HANDS:
		problems.append("a stick already held stepped the bar")
	Pads.active = active
	Pads.claimed = claimed
	bar.free()
	return "; ".join(problems)


func _bar_on_the_farm_presses_e(farm: Node, key: Key, tool: Tool, calls: Array[StringName]) -> String:
	var bar: FarmToolbar = farm._toolbar
	farm._sync_tools()
	bar.tools.pick(tool)
	farm._hud._log_lines.clear()
	farm._hud._last_log_msec = 0
	farm._unhandled_input(_key(key))
	return "\n".join(farm._hud._log_lines)


func _farm_rig(farm: Node, calls: Array[StringName]) -> Array:
	GameState.found_blocks = {LowExpansionBlocks.cells(Shuttle.PHOBOS)[0]: true, LowExpansionBlocks.cells(Shuttle.PHOBOS)[1]: true}
	var rover: RoverController = farm._rover
	rover.global_position = rover.soil_grid.to_global(rover.soil_grid.map_to_local(Vector3i.ZERO))
	FarmCommands.guest = true
	var remote: Callable = FarmCommands.remote
	FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
		calls.append(action)
		return "" if action in [&"read_probe", &"plant_crop"] else {}
	return [remote]


func test_e_is_not_swallowed_by_a_tool_at_the_tubes_with_the_mouth_closed() -> String:
	var fixture := preload("res://tests/test_earn_tractor.gd").new()
	return fixture._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		var calls: Array[StringName] = []
		var remote: Callable = _farm_rig(farm, calls)[0]
		var days: float = GameClock.elapsed_days
		GameClock.elapsed_days = TunnelRecall.at_hour(1, 3.0)
		var spot: Vector3 = GameState.TUNNEL_PAD
		CoopWalkers.out[GameState.local_player_id] = [spot.x, spot.y, spot.z, 0.0, 0.0]
		(farm.get(&"_walkers") as FarmWalkers)._physics_process(0.016)
		var said: String = _bar_on_the_farm_presses_e(farm, KEY_E, Tool.PROBE, calls)
		farm._show_tools(farm.verb_target())
		var line: String = farm._toolbar._line
		GameClock.elapsed_days = days
		CoopWalkers.out.clear()
		FarmCommands.guest = false
		FarmCommands.remote = remote
		if not calls.has(&"walk_tubes") or calls.has(&"read_probe") or farm._toolbar.tools.picked() != Tool.PROBE:
			return "The probe took E at the closed tubes: %s %s" % [said, calls]
		return "" if line.ends_with("Go to the rover") else "The bar promised %s where E rejoins the rover." % line)


func test_e_is_not_swallowed_by_a_tool_with_the_rover_away() -> String:
	var fixture := preload("res://tests/test_earn_tractor.gd").new()
	return fixture._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		CoopWalkers.out.clear()
		var calls: Array[StringName] = []
		var remote: Callable = _farm_rig(farm, calls)[0]
		var days: float = GameClock.elapsed_days
		GameClock.elapsed_days = TunnelRecall.at_hour(1, 3.0)
		GameState.rover_in_tunnels = true
		var said: String = _bar_on_the_farm_presses_e(farm, KEY_E, Tool.PROBE, calls)
		farm._show_tools(farm.verb_target())
		var line: String = farm._toolbar._line
		GameState.rover_in_tunnels = false
		GameClock.elapsed_days = days
		FarmCommands.guest = false
		FarmCommands.remote = remote
		if not said.contains("TUNNEL MOUTH") or calls.has(&"read_probe"):
			return "A tool took E while the rover was away: %s %s" % [said, calls]
		return "" if line.ends_with("Go to the rover") else "The bar said %s where E joins the rover." % line)


func test_e_on_a_refusing_pad_says_so_with_a_driving_tool_picked() -> String:
	var fixture := preload("res://tests/test_earn_tractor.gd").new()
	return fixture._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		CoopWalkers.out.clear()
		var calls: Array[StringName] = []
		var remote: Callable = _farm_rig(farm, calls)[0]
		var rover: RoverController = farm._rover
		var gate: bool = GameState.mine_gate_open
		GameState.mine_gate_open = false
		farm._mine_pad.rover_inside = true
		var mine: String = _bar_on_the_farm_presses_e(farm, KEY_E, Tool.SURVEY, calls)
		farm._show_tools(farm.verb_target())
		var line: String = farm._toolbar._line
		farm._mine_pad.rover_inside = false
		farm._maybe_pad.rover_inside = true
		rover._speed_mps = 1.0
		var maybe: String = _bar_on_the_farm_presses_e(farm, KEY_E, Tool.SEEDS, calls)
		farm._maybe_pad.rover_inside = false
		rover._speed_mps = 0.0
		GameState.mine_gate_open = gate
		FarmCommands.guest = false
		FarmCommands.remote = remote
		if not mine.contains("MINE GATE") or not maybe.contains("Stop the rover on the pad first") or not calls.is_empty():
			return "A tool swallowed a pad's answer: '%s' '%s' %s" % [mine, maybe, calls]
		return "" if line == "" else "The bar promised '%s' on a refusing pad." % line)


func test_digits_in_the_bay_shop_but_a_passenger_picks_tools() -> String:
	var fixture := preload("res://tests/test_earn_tractor.gd").new()
	return fixture._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		CoopWalkers.out.clear()
		var calls: Array[StringName] = []
		var remote: Callable = _farm_rig(farm, calls)[0]
		var bar: FarmToolbar = farm._toolbar
		farm._bram_bay.rover_inside = true
		farm._sync_tools()
		bar.tools.pick(Tool.HANDS)
		farm._unhandled_input(_key(KEY_3))
		var driving_picks: bool = bar.tools.picked() != Tool.HANDS
		CoopWalkers.riding[GameState.local_player_id] = "someone_else"
		farm._sync_tools()
		bar.tools.pick(Tool.HANDS)
		farm._unhandled_input(_key(KEY_2))
		var passenger: Tool = bar.tools.picked()
		CoopWalkers.riding.clear()
		farm._bram_bay.rover_inside = false
		FarmCommands.guest = false
		FarmCommands.remote = remote
		if driving_picks:
			return "1-6 must shop for Bram while this player's own rover is in his bay."
		return "" if passenger == Tool.PROBE else "A passenger's 2 did not pick the probe in the bay.")


func test_the_bar_is_synced_before_the_first_input_of_a_loaded_farm() -> String:
	var fixture := preload("res://tests/test_earn_tractor.gd").new()
	return fixture._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		var bar: FarmToolbar = farm._toolbar
		GameState.farm_loaded.emit()
		var cleared: bool = bar.tools == null
		var wheel: InputEventMouseButton = _wheel(MOUSE_BUTTON_WHEEL_DOWN, Vector2.ZERO)
		wheel.position = farm._world_view.clear_rect().get_center()
		farm._input(wheel)
		return "" if cleared and bar.tools != null and bar.tools.picked() == Tool.PROBE else "The first wheel turn after a load saw no tools.")


func test_the_bar_fits_beside_the_real_phone_compass_and_hint() -> String:
	var fixture := preload("res://tests/test_look_closer.gd").new()
	return await fixture._on_farm(func(farm: Node) -> String:
		var root: Window = fixture._tree().root
		var scale: float = root.content_scale_factor
		var window: Vector2i = root.size
		var problems: PackedStringArray = []
		root.size = Vector2i(1280, 720)
		root.content_scale_factor = 1.25
		await fixture._frames(3)
		var bar: FarmToolbar = farm._toolbar
		GameState.found_blocks = {LowExpansionBlocks.cells(Shuttle.PHOBOS)[0]: true, LowExpansionBlocks.cells(Shuttle.PHOBOS)[1]: true}
		farm._sync_tools()
		for on_foot: bool in [false, true]:
			for put_away: bool in [false, true]:
				if on_foot:
					fixture._stand(fixture._flat(farm._rover.global_position + Vector3.RIGHT * 3))
				else:
					CoopWalkers.out.clear()
				farm._hud.put_away = put_away
				bar._area = Rect2()
				await fixture._frames(3)
				var clear: Rect2 = farm._world_view.clear_rect()
				var box: Rect2 = bar.get_global_rect()
				if not clear.grow(1.0).encloses(box):
					problems.append("bar %s leaves the clear view %s" % [box, clear])
				for item: Node in bar.get_parent().get_children():
					if item is NorthMark or item == farm._hover_hint or item == farm._hud and not put_away:
						var control := item as Control
						if control.visible and control.get_global_rect().intersects(box):
							problems.append("bar covers %s" % control.name)
				var banner: Vector2 = bar.banner_fit("[E] Probe tagged out")
				if banner.x > bar.size.x or ScopeTheme.body_font().get_string_size("New tool: Check, Stack", HORIZONTAL_ALIGNMENT_LEFT, -1, int(bar.banner_fit("New tool: Check, Stack").y)).x + 28.0 > bar.size.x:
					problems.append("a banner is wider than the %s px bar" % bar.size.x)
		root.content_scale_factor = scale
		root.size = window
		return "; ".join(problems))
