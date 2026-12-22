extends RefCounted
## Call It a Day: every panel can be used with a pad alone. Each one is opened as the
## game opens it, on the player's own farm. Something in it must have the focus, and
## the D-pad must reach every button that can be pressed.
## The minigames are not here: they are played with one button and have no rows. The
## on-screen keyboard keeps its own cursor (test_pad_keyboard.gd).

const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _focus() -> Control:
	return _tree().root.gui_get_focus_owner()


func _pad(index: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = index
		event.pressed = pressed
		# Through Input, as a real pad: the engine's tab bar asks Input too.
		Input.parse_input_event(event)
		Input.flush_buffered_events()


## Every button in `panel` that a player could press now.
func _wanted(panel: Node) -> Array[Control]:
	var found: Array[Control] = []
	for node: Node in panel.find_children("*", "BaseButton", true, false):
		var button := node as BaseButton
		if button.is_visible_in_tree() and not button.is_queued_for_deletion() and not button.disabled:
			found.append(button)
	return found


static func _scrolls(control: Control) -> bool:
	var node: Node = control
	while node != null:
		if node is ScrollContainer:
			return true
		node = node.get_parent()
	return false


## "" if the D-pad reaches everything in `panel` from where the focus is now.
func _reaches_all(panel: Node, what: String) -> String:
	for i: int in 2:
		await _tree().process_frame
	var start: Control = _focus()
	if start == null or not panel.is_ancestor_of(start):
		return "%s: nothing in it has the focus after it opens." % what
	var seen: Array[Control] = [start]
	var at: int = 0
	while at < seen.size():
		var from: Control = seen[at]
		at += 1
		if not is_instance_valid(from) or not from.is_visible_in_tree():
			continue
		from.grab_focus()
		if _scrolls(from):
			await _tree().process_frame  # the list scrolls to it first
		for side: Side in [SIDE_TOP, SIDE_BOTTOM, SIDE_LEFT, SIDE_RIGHT]:
			var to: Control = from.find_valid_focus_neighbor(side)
			if to == null or to in seen:
				continue
			if not panel.is_ancestor_of(to):
				return "%s: the D-pad leaves the panel for %s." % [what, to]
			seen.append(to)
	var missed: PackedStringArray = []
	for control: Control in _wanted(panel):
		if not control in seen:
			missed.append(str(control.get(&"text")))
	return "" if missed.is_empty() else "%s: the D-pad can't reach %s." % [what, ", ".join(missed)]


## The job sites move the focus themselves, around a ring: `presses` of D-pad down go all the way.
func _ring_reaches_all(panel: Node, what: String) -> String:
	await _tree().process_frame
	var start: Control = _focus()
	if start == null or not panel.is_ancestor_of(start):
		return "%s: nothing in it has the focus after it opens." % what
	var wanted: Array[Control] = _wanted(panel)
	var seen: Array[Control] = []
	for i: int in wanted.size() + 2:
		if not _focus() in seen:
			seen.append(_focus())
		_pad(JOY_BUTTON_DPAD_DOWN)
	for control: Control in wanted:
		if not control in seen:
			return "%s: the D-pad can't reach %s." % [what, control.get(&"text")]
	return ""


## Runs `body` with the farm, the walkers and the rover's block put back after. `body` gets a holder node.
func _on_a_farm(body: Callable) -> String:
	# A press an earlier test never let go of would hide ours from the tab bar.
	for action: StringName in [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept"]:
		Input.action_release(action)
	var held_out: Dictionary = CoopWalkers.out.duplicate(true)
	var held_block: bool = RoverController.input_blocked
	var holder := CanvasLayer.new()
	_tree().root.add_child(holder)
	var problem: String = await StateHelper.new()._with_state(func() -> String:
		GameState.credits = 5000
		GameState.crystal_ore = 50
		GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
		return await body.call(holder))
	holder.free()
	CoopWalkers.out = held_out
	RoverController.input_blocked = held_block
	return problem


## Opens `panel` with its own open() and walks it.
func _open_and_walk(panel: Control, what: String) -> String:
	return await _on_a_farm(func(holder: Node) -> String:
		holder.add_child(panel)
		panel.call(&"open")
		if not panel.is_visible_in_tree():
			return "%s did not open." % what
		return await _reaches_all(panel, what))


func test_the_trader() -> String:
	return await _open_and_walk(TraderUI.new(), "Trader")


func test_the_long_list() -> String:
	return await _open_and_walk(LongListUI.new(), "Long List")


## Its page with the jar: while the farm saves up, with a full jar, and once it is signed.
func test_the_long_lists_lots() -> String:
	for moon: Dictionary in [{ "jar": 2000 }, { "jar": OwnMoon.price() },
			{ "jar": 0, "rock": "potato", "name": "Crumb", "by": "player_1", "signed_day": 1, "arrives_day": 4 }]:
		var problem: String = await _on_a_farm(func(holder: Node) -> String:
			GameState.shuttle_licensed = true
			GameState.own_moon = moon
			var list := LongListUI.new()
			holder.add_child(list)
			list.open()
			list.turn_to(1 + list._pages.find_custom(func(page: LongListPage) -> bool: return page is LotsPage))
			return await _reaches_all(list, "Lots, %s" % moon))
		if problem != "":
			return problem
	return ""


func test_the_fabrication_bench() -> String:
	return await _open_and_walk(FabBenchUI.new(), "Fabrication bench")


func test_the_plan_board() -> String:
	return await _open_and_walk(PlanBoardUI.new(), "Plan board")


func test_the_robots_panel() -> String:
	return await _open_and_walk(RobotsUI.new(), "Robots")


func test_the_house_panel() -> String:
	return await _open_and_walk(HouseUI.new(), "House")


func test_the_kitchen() -> String:
	return await _open_and_walk(CookingUI.new(), "Kitchen")


func test_the_loom() -> String:
	return await _open_and_walk(LoomUI.new(), "Loom")


func test_the_shuttle_terminal() -> String:
	return await _open_and_walk(ShuttleUI.new(), "Shuttle terminal")


func test_the_travel_console() -> String:
	return await _open_and_walk(FastTravelUI.new(), "Travel console")


func test_the_catch_cup() -> String:
	return await _open_and_walk(CatchCupUI.new(), "Catch cup")


func test_the_quests_view() -> String:
	return await _open_and_walk(QuestsUI.new(), "Quests")


func test_the_skills_view() -> String:
	return await _open_and_walk(SkillsUI.new(), "Skills")


func test_the_character_picker() -> String:
	return await _open_and_walk(PickerUI.new(), "Character and tractor")


func test_the_pause_panel() -> String:
	var problem: String = await _open_and_walk(PauseUI.new(), "Pause")
	_tree().paused = false
	return problem


func test_the_controls_guide() -> String:
	return await _open_and_walk(ControlsGuideUI.new(), "Controls guide")


func test_the_actions_menu() -> String:
	return await _open_and_walk(ActionsMenuUI.new(ActionsMenuUI.farm_actions()), "Actions menu")


func test_the_coop_panel() -> String:
	return await _open_and_walk(CoopUI.new(), "Co-op")


func test_the_tool_roll() -> String:
	return await _open_and_walk(ToolRollUI.new(), "Tool roll")


func test_the_xp_certificate_picker() -> String:
	return await _open_and_walk(XpCertificateUI.new(), "XP certificates")


func test_kestrels_case() -> String:
	return await _on_a_farm(func(holder: Node) -> String:
		var day: int = 1
		while not GameState.is_flare_day(day):
			day += 1
		GameClock.elapsed_days = GameState._flare_start(day) + 0.01
		var panel := KestrelUI.new()
		holder.add_child(panel)
		panel.open()
		if not panel.visible:
			return "Kestrel's case did not open."
		return await _reaches_all(panel, "Kestrel's case"))


func test_the_pets_panel() -> String:
	return await _on_a_farm(func(holder: Node) -> String:
		var panel := PetsUI.new()
		holder.add_child(panel)
		var event := InputEventAction.new()
		event.action = &"open_pets"
		event.pressed = true
		panel._input(event)
		if not panel.visible:
			return "The pets panel did not open."
		return await _reaches_all(panel, "Pets"))


func test_the_tank_substrate_panel() -> String:
	return await _on_a_farm(func(holder: Node) -> String:
		for row: Dictionary in Substrates.all():
			GameState.substrate_stock[row.id] = 2
		var panel := SubstratePanel.new()
		holder.add_child(panel)
		panel.inspect("main", "A tank.")
		if not panel.visible:
			return "The substrate panel did not open."
		return await _reaches_all(panel, "Tank substrate"))


func test_the_farm_fuel_pump() -> String:
	return await _on_a_farm(func(holder: Node) -> String:
		GameState.player_places.erase(GameState.local_player_id)
		CoopWalkers.stand(GameState.local_player_id, Vector3(FarmFuel.PUMP_SPOT.x, 0.0, FarmFuel.PUMP_SPOT.z))
		var panel := FarmPumpUI.new()
		holder.add_child(panel)
		if not panel.open():
			return "The pump screen did not open."
		return await _reaches_all(panel, "Farm fuel pump"))


func test_the_catch_log() -> String:
	return await _on_a_farm(func(holder: Node) -> String:
		return await _reaches_all(FishingUI.open_log(holder), "Catch log"))


func test_talking_to_someone() -> String:
	return await _on_a_farm(func(holder: Node) -> String:
		if not ConversationUI.open_for(holder, "lin"):
			return "Lin's conversation did not open."
		var screen: Node = _tree().get_first_node_in_group(ConversationUI.GROUP)
		var problem: String = await _ring_reaches_all(screen, "Conversation")
		screen.free()
		return problem)


func test_the_job_sites() -> String:
	var problems: PackedStringArray = []
	for path: String in ["barrel", "claim", "well", "river_pump", "water_plant", "maybe"]:
		var suite: Object = (load("res://tests/test_%s_ui.gd" % path) as GDScript).new()
		var out: Array[String] = [""]
		var opening: String = await suite._run(func(from: Variant = null) -> void:
			match path:
				"claim":
					suite._open("hook")
				"maybe":
					suite._open("board")
				"well":
					suite._open()
				"river_pump":
					suite._open(from)
				"water_plant":
					suite._ready_pump()
					suite._open(WaterPlant.PANEL_AT)
			out[0] = await _ring_reaches_all(suite._screen, path))
		for line: String in [opening, out[0]]:
			if line != "":
				problems.append(line)
	return "\n".join(problems)


func _press_action(target: Node, action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	target._unhandled_input(event)


## With real pad presses: the amount, a trade, and the focus back where it was.
func test_a_pad_trades_and_closes() -> String:
	return await _on_a_farm(func(holder: Node) -> String:
		var before := Button.new()
		holder.add_child(before)
		before.grab_focus()
		var trader := TraderUI.new()
		holder.add_child(trader)
		trader.open()
		await _tree().process_frame
		_pad(JOY_BUTTON_DPAD_DOWN)
		var step := _focus() as Button
		if step == null or not step.text in ["−10", "−1", "+1", "+10"]:
			return "Down from the goods must go to the amount's buttons, went to %s." % [_focus()]
		for i: int in 3:
			_pad(JOY_BUTTON_DPAD_RIGHT)
		if (_focus() as Button).text != "+10":
			return "Right must go along the amount's buttons to +10."
		_pad(JOY_BUTTON_A)
		if int(trader._units.value) != 11:
			return "A on +10 must make the amount 11, got %s." % trader._units.value
		_press_action(trader, &"ui_cancel")
		if trader.visible or not before.has_focus():
			return "B must close the trader and give the focus back."
		return "")


## The goods are a drop-down: A opens it, down and A pick from it, and the panel stays open.
func test_a_pad_picks_from_a_drop_down() -> String:
	return await _on_a_farm(func(holder: Node) -> String:
		var trader := TraderUI.new()
		holder.add_child(trader)
		trader.open()
		await _tree().process_frame
		_pad(JOY_BUTTON_A)
		await _tree().process_frame
		if not trader._lines.get_popup().visible:
			return "A on the goods must open the list."
		_pad(JOY_BUTTON_DPAD_DOWN)
		_pad(JOY_BUTTON_DPAD_DOWN)
		_pad(JOY_BUTTON_A)
		await _tree().process_frame
		if trader._lines.selected == 0 or trader._lines.get_popup().visible or not trader.visible:
			return "Down and A must pick another line, got line %d." % trader._lines.selected
		return "" if trader._lines.has_focus() else "The focus must come back to the goods.")


func test_a_pad_changes_the_bench_tab_and_closes() -> String:
	return await _on_a_farm(func(holder: Node) -> String:
		var before := Button.new()
		holder.add_child(before)
		before.grab_focus()
		var bench := FabBenchUI.new()
		holder.add_child(bench)
		bench.open()
		await _tree().process_frame
		_pad(JOY_BUTTON_DPAD_UP)
		_pad(JOY_BUTTON_DPAD_RIGHT)
		if bench._tabs.current_tab != 1:
			return "Up to the tabs, then right, must show Mechanics (focus on %s)." % [_focus()]
		var problem: String = await _reaches_all(bench, "Fabrication bench, Mechanics")
		_press_action(bench, &"ui_cancel")
		if problem == "" and (bench.visible or not before.has_focus()):
			problem = "B must close the bench and give the focus back."
		return problem)


## The ruin's keypad took typed digits only, so a pad could never open its door.
func test_a_pad_enters_a_keypad_code() -> String:
	return await _on_a_farm(func(holder: Node) -> String:
		var had_pad: bool = Controls.pad_present_override
		var device: Controls.Device = Controls.last_device
		Controls.pad_present_override = true
		Controls.last_device = Controls.Device.PAD
		var scene := WalkAreaScene.new()  # Not in the tree: only its keypad is built.
		scene._build_keypad_panel(holder)
		scene.open_keypad("kp_test")
		Controls.pad_present_override = had_pad
		Controls.last_device = device
		var problem: String = await _reaches_all(scene.keypad_panel, "Keypad")
		if problem == "":
			scene.keypad_digits[0].grab_focus()
			_pad(JOY_BUTTON_A)
			_pad(JOY_BUTTON_DPAD_RIGHT)
			_pad(JOY_BUTTON_A)
			_pad(JOY_BUTTON_DPAD_DOWN)
			_pad(JOY_BUTTON_A)
			if scene.keypad_entry.text != "127":
				problem = "A on 1, 2 and 7 must enter 127, got '%s'." % scene.keypad_entry.text
			for i: int in 3:
				_pad(JOY_BUTTON_A)
			if problem == "" and scene.keypad_entry.text != "1277":
				problem = "A code holds four digits, got '%s'." % scene.keypad_entry.text
		scene.close_keypad()
		scene.free()
		return problem)


## While a line is out A must only stop the marker, so no button may hold the focus.
func test_fishing_gives_the_focus_only_between_casts() -> String:
	return await _on_a_farm(func(holder: Node) -> String:
		var panel := FishingUI.open_fishing(holder, "no_such_water")
		await _tree().process_frame
		if panel._playing or not panel._close.has_focus():
			return "With no water to fish the focus goes to CLOSE."
		panel._again.show()
		panel._focus_next()
		if not panel._again.has_focus():
			return "After a catch the focus goes to CAST AGAIN."
		panel._cast()
		if _focus() != null and panel.is_ancestor_of(_focus()) and panel._playing:
			return "A line that is out must hold no focus."
		return "")
