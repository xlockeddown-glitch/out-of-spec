extends "res://tests/coop_net.gd"
## The Orange Seal (slice 436): the first silk crate can be closed with Bram's wax before the
## export launches. It opens only with ready silk and wax in hand, asks for the label that
## says only what a seal can say, never blocks or changes the launch, saves with larder_state,
## and shows as an orange dot on the rocket. Every node is freed.

const HOST: String = GameState.HOST_PLAYER_ID
const OTHER: String = "player_2"
const READY: Dictionary = {
	"stage": 6, "crate": "consumed", "crate_count": 6, "calibrated": ["gauge", "thermometer", "scale"],
	"released_day": 3, "harvests_taken": 1, "harvest_announced": true,
}
const TEMP_SETTINGS: String = "user://test_orange_seal_settings.cfg"


func _farm(wax: bool = true, stage: int = 6) -> GameStateScript:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.local_player_id = HOST
	farm.set_world_seed(646464)
	farm.reset_credibility()
	farm.larder_state = READY.duplicate(true)
	farm.larder_state["stage"] = stage
	if wax:
		farm.marmalade_state = { "sheet": MarmaladeRun.sheet_for(400.0, 400.0, 0.02) }
	return farm


func _with(body: Callable) -> String:
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var commands: Node = CommandsScript.new()
	var farm: GameStateScript = _farm()
	commands.state = farm
	var result: String = body.call(farm, commands)
	CoopWalkers.out.clear()
	commands.free()
	farm.free()
	FarmCommands.guest = held_guest
	return result


func _at_terminal(farm: GameStateScript, who: String = HOST) -> void:
	farm.park_rover(farm.rover_for(who), Transform3D(Basis.IDENTITY, Vector3(Shuttle.TERMINAL_AT.x, 0.05, Shuttle.TERMINAL_AT.y)))


func _lines_with(farm: GameStateScript, text: String) -> int:
	return farm.phone_log.filter(func(line: String) -> bool: return line.contains(text)).size()


func test_it_opens_only_with_ready_silk_and_wax_and_never_after_the_launch() -> String:
	return _with(func(farm: GameStateScript, commands: Node) -> String:
		if &"larder_seal" not in CommandsScript.ACTIONS:
			return "larder_seal must be a farm command."
		if not OrangeSeal.opens(farm):
			return "Ready silk and a sold drum must open it."
		var no_wax: GameStateScript = _farm(false)
		var early: GameStateScript = _farm(true, 5)
		var late: GameStateScript = _farm(true, 7)
		var shown: Array[bool] = [OrangeSeal.opens(no_wax), OrangeSeal.opens(early), OrangeSeal.opens(late)]
		no_wax.free()
		early.free()
		late.free()
		if true in shown:
			return "It must not open without wax, before the harvest, or after the launch: %s." % [shown]
		_at_terminal(farm)
		if commands.execute(HOST, &"larder_seal", ["clear", "untouched"]) != "" or not farm.larder_state.get("seal", "") in OrangeSeal.WAXES:
			return "It must seal when asked rightly."
		if OrangeSeal.opens(farm) or commands.execute(HOST, &"larder_seal", ["clear", "untouched"]) == "":
			return "A sealed crate must not be sealed twice."
		return ""
	)


func test_bram_tells_you_once_and_a_saved_waiting_farm_hears_too() -> String:
	return _with(func(farm: GameStateScript, _commands: Node) -> String:
		var told: String = OrangeSeal.line("told")
		OrangeSeal.announce(farm)
		OrangeSeal.announce(farm)
		if _lines_with(farm, told.substr(0, 40)) != 1:
			return "Bram's line must post exactly once, posted %d." % _lines_with(farm, told.substr(0, 40))
		var no_wax: GameStateScript = _farm(false)
		OrangeSeal.announce(no_wax)
		var silent: bool = no_wax.phone_log.is_empty()
		no_wax.free()
		return "" if silent else "No wax, no call."
	)


func test_the_wrong_label_gets_lins_kind_line_and_the_right_one_seals() -> String:
	return _with(func(farm: GameStateScript, commands: Node) -> String:
		_at_terminal(farm)
		var credits: int = farm.credits
		var said: String = str(commands.execute(HOST, &"larder_seal", ["clear", "perfect"]))
		if said != OrangeSeal.line("wrong") or not said.contains("LIN"):
			return "The wrong label must get Lin's line, got '%s'." % said
		if str(farm.larder_state.get("seal", "")) != "" or not OrangeSeal.opens(farm):
			return "The wrong label must change nothing, so you can go again."
		if commands.execute(HOST, &"larder_seal", ["clear", "untouched"]) != "":
			return "The right label must seal it after a wrong one."
		if farm.larder_state["seal"] != "clear" or farm.credits != credits or int(farm.larder_state["stage"]) != 6:
			return "Sealing must cost and pay nothing and leave the stage."
		if _lines_with(farm, OrangeSeal.line("sealed_clear").substr(0, 30)) != 1:
			return "Lin must say it is sealed."
		return ""
	)


func test_both_waxes_are_offered_only_when_the_farm_has_known_both() -> String:
	return _with(func(farm: GameStateScript, commands: Node) -> String:
		if OrangeSeal.waxes(farm) != ["clear"]:
			return "A clear-only history must offer clear: %s." % [OrangeSeal.waxes(farm)]
		farm.door_state = { "step": 2, "wax": "cloudy", "before": {}, "after": {}, "done": false }
		if OrangeSeal.waxes(farm) != ["clear", "cloudy"]:
			return "A cloudy door and a clear jar must offer both: %s." % [OrangeSeal.waxes(farm)]
		_at_terminal(farm)
		farm.door_state = {}
		if commands.execute(HOST, &"larder_seal", ["cloudy", "untouched"]) == "":
			return "A wax the farm never had must be refused."
		return ""
	)


func test_the_launch_is_the_same_with_and_without_the_seal() -> String:
	return _with(func(farm: GameStateScript, commands: Node) -> String:
		var plain: GameStateScript = _farm()
		var sealed_farm: GameStateScript = _farm()
		var results: Array = []
		for one: GameStateScript in [plain, sealed_farm]:
			commands.state = one
			_at_terminal(one)
			if one == sealed_farm and commands.execute(HOST, &"larder_seal", ["clear", "untouched"]) != "":
				return "Setup: the seal must go on."
			var credits: int = one.credits
			var problem: String = str(commands.execute(HOST, &"larder_export", []))
			if problem != "":
				return "Launching must work, sealed or not: " + problem
			var export_line: String = one.phone_log.filter(func(line: String) -> bool: return line.contains("EXPORT:"))[-1]
			results.append([one.credits - credits, int(one.larder_state["stage"]), export_line])
		commands.state = farm
		plain.free()
		sealed_farm.free()
		if results[0][0] < GameState.LARDER_EXPORT_CREDITS or results[0][0] != results[1][0] or results[1][1] != 7 or results[0][1] != 7:
			return "Credits and stage must be the same: %s." % [results]
		if str(results[0][2]).contains("seal of"):
			return "An unsealed launch must have no keepsake."
		if not str(results[1][2]).begins_with(str(results[0][2]).trim_suffix(".")) or not str(results[1][2]).contains(OrangeSeal.line("keepsake").strip_edges().substr(0, 25)):
			return "A sealed launch must say the same plus the keepsake: %s." % [results]
		return ""
	)


func test_a_guest_seals_through_the_command_and_bad_asks_are_refused() -> String:
	return _with(func(farm: GameStateScript, commands: Node) -> String:
		_at_terminal(farm, HOST)
		var away: Variant = commands.execute(OTHER, &"larder_seal", ["clear", "untouched"])
		if away == "" or farm.larder_state.get("seal", "") != "":
			return "A guest away from the terminal must be refused."
		_at_terminal(farm, OTHER)
		for bad: Array in [[1, "untouched"], ["clear", 2], ["clear"], ["clear", "untouched", "x"], []]:
			if commands.execute(OTHER, &"larder_seal", bad) == "":
				return "Bad arguments %s must be refused." % [bad]
		if commands.execute(OTHER, &"larder_seal", ["clear", "made_up"]) == "" or commands.execute(OTHER, &"larder_seal", ["purple", "untouched"]) == "":
			return "A made-up label or wax must be refused."
		if commands.execute(OTHER, &"larder_seal", ["clear", "untouched"]) != "" or farm.larder_state["seal"] != "clear":
			return "A guest at the terminal must seal through the host."
		FarmCommands.guest = true
		var local: String = farm.larder_seal("clear", "untouched", OTHER)
		FarmCommands.guest = false
		return "" if local != "" else "A guest's own copy must refuse."
	)


func test_it_saves_and_old_or_bad_saves_behave() -> String:
	return _with(func(farm: GameStateScript, commands: Node) -> String:
		_at_terminal(farm)
		farm.marmalade_state = {}  # A bare sheet is not a whole run, and the seal does not need one to load.
		farm.larder_state["seal"] = "clear"
		farm.larder_state["seal_told"] = true
		var save: Dictionary = farm.farm_to_dict()
		var back: GameStateScript = GameStateScript.new()
		back.build_registry()
		back.local_player_id = HOST
		var problem: String = back.farm_from_dict(save)
		var kept: bool = back.larder_state.get("seal", "") == "clear"
		back.free()
		if problem != "" or not kept:
			return "A sealed farm must save and load: %s." % problem
		var old: Dictionary = save.duplicate(true)
		(old["larder_state"] as Dictionary).erase("seal")
		(old["larder_state"] as Dictionary).erase("seal_told")
		if farm.farm_dict_problem(old) != "":
			return "An old save without the keys must load: %s." % farm.farm_dict_problem(old)
		var bads: Array[Dictionary] = [{ "seal": 1 }, { "seal": "purple" }, { "seal_told": "yes" }, { "seal": "clear", "stage": 5, "harvests_taken": 0 }]
		for bad: Dictionary in bads:
			var worse: Dictionary = READY.duplicate(true)
			worse.merge({ "seal": "", "seal_told": false }, true)
			worse.merge(bad, true)
			if farm.larder_dict_problem(worse) == "":
				return "A bad value %s must be refused." % [bad]
		var extra: Dictionary = READY.duplicate(true)
		extra["seal_other"] = 1
		return "" if farm.larder_dict_problem(extra) != "" else "An unknown key must be refused."
	)


func _scene(sealed: bool, body: Callable) -> String:
	var held_settings: String = GameSettings.path
	GameSettings.path = TEMP_SETTINGS
	GameSettings.reset()
	var farm: GameStateScript = _farm()
	if sealed:
		farm.larder_state["seal"] = "clear"
	var launch := ExportLaunch.new()
	launch.farm = farm
	var said: Array[String] = []
	launch.said.connect(func(line: String) -> void: said.append(line))
	(Engine.get_main_loop() as SceneTree).root.add_child(launch)
	launch.set_process(false)
	var result: String = body.call(launch, said)
	launch.free()
	farm.free()
	GameSettings.path = held_settings
	GameSettings.reset()
	if FileAccess.file_exists(TEMP_SETTINGS):
		DirAccess.remove_absolute(TEMP_SETTINGS)
	return result


func _dots(launch: ExportLaunch) -> int:
	return launch.find_children("OrangeSeal", "Node3D", true, false).filter(func(node: Node) -> bool: return not node.is_queued_for_deletion() and not node.get_parent().is_queued_for_deletion()).size()


func test_the_scene_shows_the_seal_only_when_sealed_and_says_its_line() -> String:
	var plain: String = _scene(false, func(launch: ExportLaunch, said: Array[String]) -> String:
		launch.play()
		while launch.playing():
			launch.step(0.1)
		if _dots(launch) != 0:
			return "Nothing seals the rocket of an unsealed crate."
		var keys: Array[String] = ["count", "hold", "lin", "kestrel"]
		return "" if said == keys.map(func(key: String) -> String: return ExportLaunch.line(key)) else "An unsealed launch says the four lines: %s." % [said])
	if plain != "":
		return plain
	return _scene(true, func(launch: ExportLaunch, said: Array[String]) -> String:
		launch.play()
		if _dots(launch) != 1:
			return "The sealed rocket must wear one orange dot, has %d." % _dots(launch)
		var mesh: Array[Node] = launch.find_children("*", "MeshInstance3D", true, false).filter(func(node: Node) -> bool: return node.get_parent().name == "OrangeSeal")
		if mesh.is_empty() or not launch.find_children("*", "CollisionObject3D", true, false).is_empty():
			return "The dot must be code-made meshes with no collision."
		while launch.playing():
			launch.step(0.1)
		var keys: Array[String] = ["count", "seal_read", "hold", "lin", "seal", "kestrel"]
		if said != keys.map(func(key: String) -> String: return ExportLaunch.line(key)) or ExportLaunch.line("seal") == "":
			return "A sealed launch says the two extra lines in order: %s." % [said]
		if _dots(launch) != 0:
			return "The launch must take the dot away."
		return "")


func test_reduced_effects_still_show_the_seal() -> String:
	return _scene(true, func(launch: ExportLaunch, _said: Array[String]) -> String:
		GameSettings.set_reduced_effects(true)
		launch.play()
		return "" if _dots(launch) == 1 else "Reduced effects must keep the seal.")


func test_the_terminal_screen_offers_the_labels_with_the_pad_focus() -> String:
	var held: Dictionary = { "larder": GameState.larder_state, "marm": GameState.marmalade_state, "door": GameState.door_state }
	GameState.larder_state = READY.duplicate(true)
	GameState.marmalade_state = { "sheet": MarmaladeRun.sheet_for(400.0, 400.0, 0.02) }
	GameState.door_state = { "step": 2, "wax": "cloudy", "before": {}, "after": {}, "done": false }
	var ui := ShuttleUI.new()
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	root.add_child(ui)
	ui.open()
	var seal: Button = ui.find_child("SealCrate", true, false)
	var problem: String = ""
	if seal == null or not seal.visible:
		problem = "The terminal must offer Seal the crate."
	else:
		seal.pressed.emit()
		var first: Button = ui.find_child("Wax_clear", true, false)
		if first == null or ui.find_child("Wax_cloudy", true, false) == null or not first.has_focus():
			problem = "With both waxes known the jar comes first, with focus on it."
		else:
			first.pressed.emit()
			var label: Button = ui.find_child("Label_untouched", true, false)
			if label == null or ui.find_child("Label_perfect", true, false) == null or not label.has_focus():
				problem = "The labels must follow, with focus on the first."
			else:
				for button: Node in ui.find_children("*", "Button", true, false):
					if (button as Button).visible and (button as Button).text.length() > 60:
						problem = "A button reads too long for 1280 x 720: %s." % (button as Button).text
				# A friend seals the crate while this screen is on the labels.
				label.grab_focus()
				GameState.larder_state["seal"] = "clear"
				ui._refresh()
				var held_by: Control = root.get_viewport().gui_get_focus_owner()
				if problem == "" and (ui._seal_box.visible or held_by != ui._close_button):
					problem = "When a friend seals the crate the pad focus must move to Close."
				if problem == "" and ui._status.text != PlayerText.clean(OrangeSeal.line("already")):
					problem = "The screen must say why the labels went away."
				# And a friend sends it off while the focus is on the launch button.
				ui._larder_export_button.grab_focus()
				GameState.larder_state["stage"] = 7
				ui._refresh()
				if problem == "" and root.get_viewport().gui_get_focus_owner() != ui._close_button:
					problem = "When a friend launches the crate the pad focus must move to Close."
				if problem == "" and OrangeSeal.problem(GameState, "clear", "untouched") != OrangeSeal.line("flown"):
					problem = "After the launch the answer is that it has flown, not that there is none yet."
	ui.hide()
	root.remove_child(ui)
	ui.free()
	GameState.larder_state = held["larder"]
	GameState.marmalade_state = held["marm"]
	GameState.door_state = held["door"]
	return problem
