extends RefCounted
## The clean water plant's panel (slice 390): it opens on the page for the spot you stand at,
## sends each job by its literal name, locks what the rules say no to (and says why), answers a
## guest ahead of the farm, and never shows a hidden value.

const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")
const SEED: int = 390
const WD1: String = "reference_gauge"
## A known plant: blocked filter with a stuck gauge, panel set to 80, sensor 13.7 % high. The odd
## digits are there so a leak would show in the screen's text.
const SECRET: Dictionary = {"clog": 0.613, "stuck": true, "urv": 80.0, "gain": 0.137, "tank": 93.7, "dir": 1}
const HIDDEN_NUMBERS: Array[String] = ["0.613", "0.137", "93.7"]

var _tree: SceneTree
var _holder: Button
var _screen: WaterPlantUI
var _problems: Array[String] = []
var _helper := StateHelper.new()


func _run(body: Callable) -> String:
	_tree = Engine.get_main_loop() as SceneTree
	var old_out: Dictionary = CoopWalkers.out.duplicate(true)
	var old_guest: bool = FarmCommands.guest
	var old_block: bool = RoverController.input_blocked
	var was_guest: bool = CoopWalkers._was_guest
	var old_remote: Callable = FarmCommands.remote
	var waits: bool = GameClock.morning_waits
	var elapsed: float = GameClock.elapsed_days
	CoopWalkers._was_guest = false
	_holder = Button.new()
	_tree.root.add_child(_holder)
	_holder.grab_focus()
	_problems.clear()
	# Moving the clock must not age the live farm: its signals stay blocked for the test.
	var quiet: bool = GameClock.is_blocking_signals()
	GameClock.set_block_signals(true)
	var result: String = await _helper._with_state(func() -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)  # [PLACEHOLDER] test clock
		GameClock.morning_waits = false
		GameState.world_seed = SEED
		GameState.river_secret = {}
		GameState.river_state = {}
		RiverPump.wake(GameState)
		GameState.river_secret["plant"] = SECRET.duplicate(true)
		WaterPlant._settle(GameState)
		GameState.owned_standards.erase(WD1)
		_stand(WaterPlant.PANEL_AT)
		await body.call()
		if is_instance_valid(_screen):
			_screen.free()
		_screen = null
		return "\n".join(_problems))
	GameClock.set_block_signals(quiet)
	_holder.free()
	CoopWalkers.out = old_out
	CoopWalkers._was_guest = was_guest
	FarmCommands.guest = old_guest
	FarmCommands.remote = old_remote
	RoverController.input_blocked = old_block
	GameClock.morning_waits = waits
	GameClock.elapsed_days = elapsed
	return result


func _stand(at: Vector2) -> void:
	CoopWalkers.stand(GameState.local_player_id, Vector3(at.x, 0.0, at.y))


## A pump that RiverPump.ready() trusts, as a finished 389 job leaves it.
func _ready_pump() -> void:
	var test: Dictionary = {"ref": [62.5, 125.0, 187.5], "dial": [62.5, 125.0, 187.5], "ok": true}
	var state: Dictionary = GameState.river_state
	state.on = true
	state.speed = 15
	state.tests = {"before": test.duplicate(true), "after": test.duplicate(true)}
	state.proof = {"seconds": 180.0, "tare_kg": 20.0, "gross_kg": 110.0, "meter_l": 90.0, "spilled": false, "ok": true, "error_pct": 0.0}
	RiverPump._settle(GameState)
	state.flowing = "steady"


func _plant() -> Dictionary:
	return GameState.river_state.plant


func _open(at: Vector2) -> void:
	if is_instance_valid(_screen):
		_screen.free()
		_screen = null
	_stand(at)
	if not WaterPlantUI.open_for(_holder):
		_problems.append("Couldn't open: '%s'" % WaterPlantUI.reach_problem())
	_screen = _tree.get_first_node_in_group(WaterPlantUI.GROUP) as WaterPlantUI
	if _screen == null:
		_problems.append("Opened but no screen in the group.")


func _press(key: String) -> void:
	var button: Button = _screen.button_for(key) if is_instance_valid(_screen) else null
	if button == null or button.disabled:
		_problems.append("Missing or disabled: " + key)
		return
	button.pressed.emit()
	await _tree.process_frame
	await _tree.process_frame


func _locked(key: String, why: String) -> void:
	var button: Button = _screen.button_for(key)
	if button == null or not button.disabled:
		_problems.append("%s should be locked." % key)
	elif why != "" and (_screen.reason_for(key) != why or not _shows(why)):
		_problems.append("%s should say why it is locked: '%s', got '%s'." % [key, why, _screen.reason_for(key)])


func _open_button(key: String) -> void:
	var button: Button = _screen.button_for(key)
	if button == null or button.disabled:
		_problems.append("%s should be open to press." % key)


## Everything the screen says: labels, buttons and their tips.
static func _all_text(root: Node) -> String:
	var said: PackedStringArray = []
	for node: Node in root.find_children("*", "", true, false):
		if node.is_queued_for_deletion():
			continue
		if node is Label:
			said.append((node as Label).text)
		elif node is Button:
			said.append((node as Button).text)
		if node is Control:
			said.append((node as Control).tooltip_text)
	return "\n".join(said)


func _shows(text: String) -> bool:
	if not is_instance_valid(_screen):
		return false
	return PlayerText.glue(text) in _all_text(_screen)


func _leaks(text: String) -> String:
	for number: String in HIDDEN_NUMBERS:
		if RegEx.create_from_string("(?<![0-9.])" + number.replace(".", "\\.") + "(?![0-9])").search(text) != null:
			return number
	var word := RegEx.create_from_string("(?i)\\b(clog|gain|urv|stuck|secret)\\b")
	var found: RegExMatch = word.search(text)
	return found.get_string() if found != null else ""


func _key_leaks(value: Variant) -> String:
	if value is Dictionary:
		for key: Variant in value:
			if str(key) in ["clog", "stuck", "urv", "gain", "tank", "dir"]:
				return str(key)
			var deeper: String = _key_leaks(value[key])
			if deeper != "":
				return deeper
	elif value is Array:
		for item: Variant in value:
			var deeper: String = _key_leaks(item)
			if deeper != "":
				return deeper
	return ""


func test_nearer_spot_picks_the_nearest_in_reach() -> String:
	var cases: Array = [[WaterPlant.FILTER_AT, "filter"], [WaterPlant.PANEL_AT, "panel"], [WaterPlant.TANK_AT, "tank"],
		[(WaterPlant.FILTER_AT + WaterPlant.PANEL_AT) * 0.5, "filter"], [(WaterPlant.PANEL_AT + WaterPlant.TANK_AT) * 0.5, "panel"],
		[WaterPlant.TANK_AT + Vector2(WaterPlant.REACH_M - 0.1, 0.0), "tank"], [WaterPlant.TANK_AT + Vector2(WaterPlant.REACH_M + 0.1, 0.0), ""],
		[RiverPump.PUMP_AT, ""], [Vector2.INF, ""]]
	for each: Array in cases:
		var got: String = WaterPlantUI.nearer_spot(each[0])
		if got != each[1]:
			return "At %s the nearer spot should be '%s', got '%s'." % [each[0], each[1], got]
	return ""


func test_it_opens_on_each_page_turns_and_closes_out_of_reach() -> String:
	return await _run(func() -> void:
		var titles: Dictionary = {"filter": "ui_filter_title", "panel": "ui_panel_title", "tank": "ui_tank_title"}
		for spot: String in WaterPlantUI.SPOTS:
			_open(WaterPlantUI.spot_at(spot))
			if _screen == null:
				return
			if _screen._page != spot or not _shows(WaterPlant.line(titles[spot])):
				_problems.append("At the %s it should open on its own page." % spot)
			if not RoverController.input_blocked:
				_problems.append("The panel should block driving.")
			if not _shows(WaterPlant.line("ui_idle")):
				_problems.append("Every page should carry the plant's summary (%s)." % spot)
		# Walking from the tank to the panel turns the page.
		_stand(WaterPlant.PANEL_AT + Vector2(1.0, 0.0))
		await _tree.process_frame
		await _tree.process_frame
		if _screen._page != "panel" or not _shows(WaterPlant.line("ui_panel_title")):
			_problems.append("Walking up to the panel should turn to its page.")
		_stand(WaterPlant.PANEL_AT + Vector2(0.0, -(WaterPlant.REACH_M + WaterPlantUI.REACH_SLACK + 1.0)))
		await _tree.process_frame
		await _tree.process_frame
		if is_instance_valid(_screen) and not _screen.is_queued_for_deletion():
			_problems.append("Walking out of reach should close it.")
		_screen = null
		if WaterPlantUI.open_for(_holder):
			_problems.append("Too far away, the panel should not open.")
		_stand(RiverPump.PUMP_AT)
		if WaterPlantUI.open_for(_holder):
			_problems.append("At the river pump the plant's panel should not open."))


func test_filter_buttons_send_their_commands_and_lock_with_reasons() -> String:
	return await _run(func() -> void:
		_open(WaterPlant.FILTER_AT)
		_locked("filter_check", WaterPlant.line("no_wd1"))
		_locked("filter_service", WaterPlant.line("check_first"))
		GameState.owned_standards[WD1] = 0
		GameState.river_changed.emit()
		await _tree.process_frame
		_locked("filter_check", WaterPlant.line("no_flow"))
		_ready_pump()
		GameState.river_changed.emit()
		await _tree.process_frame
		if not _shows(WaterPlant.line("ui_kpa") % SP811.number(0.0, 1)):
			_problems.append("The filter's own gauge should show its (stuck) reading.")
		await _press("filter_check")
		var filter: Dictionary = _plant().filter
		if float(filter.ref) < 0.0 or bool(filter.ok) or not _shows(WaterPlant.line("ui_filter_ref") % SP811.number(float(filter.ref), 1)):
			_problems.append("A check should read WD-1 and find the filter bad: %s" % [filter])
		if not _shows(WaterPlant.line("ui_chip_bad")):
			_problems.append("A failed check should say so.")
		await _press("filter_service")
		filter = _plant().filter
		if int(filter.swaps) != 1 or float(filter.ref) >= 0.0 or not _shows(WaterPlant.line("ui_swaps") % "1"):
			_problems.append("Changing the cartridge should count a swap and clear the check: %s" % [filter])
		if not _shows(WaterPlant.line("filter_service")):
			_problems.append("The rules' line should show after a job.")
		await _press("filter_check")
		if not bool(_plant().filter.ok) or not _shows(WaterPlant.line("ui_chip_ok")):
			_problems.append("A fresh cartridge should check out: %s" % [_plant().filter])
		_locked("filter_service", WaterPlant.line("filter_fine")))


func test_panel_feeds_range_and_balance() -> String:
	return await _run(func() -> void:
		_open(WaterPlant.PANEL_AT)
		for ma: int in WaterPlant.MAS:
			await _press("feed_%d" % ma)
		var panel: Dictionary = _plant().panel
		if (panel.points as Dictionary).size() != 5 or bool(panel.ok):
			_problems.append("Five feeds should fill the table and fail at the wrong range: %s" % [panel])
		if not _shows(WaterPlant.line("ui_lpm") % SP811.number(80.0, 1)) or not _shows(WaterPlant.line("ui_lpm") % SP811.number(60.0, 1)):
			_problems.append("At 20 mA the table should show what the panel showed next to the nameplate's 60.")
		if not _shows(WaterPlant.line("ui_range") % "60"):
			_problems.append("The range stepper should start at the nameplate's 60.")
		await _press("range_down")
		if not _shows(WaterPlant.line("ui_range") % "55"):
			_problems.append("- should step the range down by its step.")
		await _press("range_up")
		await _press("set_range")
		if not is_equal_approx(float(GameState.river_secret.plant.urv), 60.0) or not (_plant().panel.points as Dictionary).is_empty():
			_problems.append("Set range should send 60 and clear the points.")
		for ma: int in WaterPlant.MAS:
			await _press("feed_%d" % ma)
		if not bool(_plant().panel.ok) or not _shows(WaterPlant.line("ui_chip_ok")):
			_problems.append("At the right range all five points should check out: %s" % [_plant().panel])
		_locked("balance", WaterPlant.line("not_ready"))
		_ready_pump()
		GameState.river_changed.emit()
		await _tree.process_frame
		await _press("balance")
		var run: Dictionary = _plant().balance
		if run.is_empty() or not _shows(WaterPlant.line("ui_bal_in") % SP811.number(float(run["in"]), 1)):
			_problems.append("A balance run should show in, clean, waste and gap: %s" % [run])
		if not _shows(WaterPlant.line("ui_bal_ok") if bool(run.get("ok", false)) else WaterPlant.line("ui_bal_bad")):
			_problems.append("The balance should say whether it holds.")
		for i: int in 20:
			_screen._step_range(1)
		_locked("range_up", WaterPlant.line("ui_range_end"))
		if not _shows(WaterPlant.line("ui_range") % "100"):
			_problems.append("The range should stop at its top."))


func test_tank_dip_zero_and_delivery() -> String:
	return await _run(func() -> void:
		_open(WaterPlant.TANK_AT)
		_locked("zero_level", WaterPlant.line("dip_first"))
		_locked("send_farm", WaterPlant.line("not_running"))
		_locked("sell_colony", WaterPlant.line("not_running"))
		await _press("dip")
		var level: Dictionary = _plant().level
		if float(level.dip) < 0.0 or bool(level.ok) or not _shows(WaterPlant.line("ui_dip") % SP811.number(float(level.dip), 0)):
			_problems.append("A dip should show the stick and find the sensor out: %s" % [level])
		await _press("zero_level")
		if float(_plant().level.dip) >= 0.0:
			_problems.append("Zeroing should clear the dip.")
		await _press("dip")
		if not bool(_plant().level.ok):
			_problems.append("After zeroing the dip should agree: %s" % [_plant().level])
		_locked("zero_level", WaterPlant.line("level_fine"))
		# The plant runs: every check passed.
		_ready_pump()
		_plant().filter.ok = true
		_plant().panel.ok = true
		_plant().balance = {"in": 100.0, "clean": 70.0, "waste": 30.0, "gap": 0.0, "ok": true}
		GameState.cistern_liters = 0.0
		GameState.river_secret.plant.tank = 250.0
		WaterPlant._settle(GameState)
		GameState.river_changed.emit()
		await _tree.process_frame
		if not _shows(WaterPlant.line("ui_running")):
			_problems.append("A running plant should say so.")
		await _press("liters_up")
		await _press("liters_down")
		await _press("liters_down")
		var liters: int = WaterPlantUI.LITERS_START - WaterPlantUI.LITERS_STEP
		if not _shows(WaterPlant.line("ui_liters") % str(liters)):
			_problems.append("The liters stepper should move by its step.")
		var price: float = WaterPlant.num("PRICE_CR_PER_L")
		if not _shows(WaterPlant.line("ui_price") % [SP811.number(price, 1), str(floori(liters * price)), str(liters)]):
			_problems.append("The colony's price should show for the liters chosen.")
		await _press("send_farm")
		if not is_equal_approx(float(GameState.cistern_liters), float(liters)) or not is_equal_approx(float(_plant().sent), float(liters)):
			_problems.append("Send should fill the cistern by the liters chosen: %s L, sent %s." % [GameState.cistern_liters, _plant().sent])
		var credits: int = GameState.credits
		await _press("sell_colony")
		if GameState.credits != credits + floori(liters * price) or not is_equal_approx(float(_plant().sold), float(liters)):
			_problems.append("Sell should pay for the liters chosen: %s -> %s, sold %s." % [credits, GameState.credits, _plant().sold])
		GameState.cistern_liters = GameState.CISTERN_CAPACITY_L + WaterPlant.top_up_l()
		GameState.river_changed.emit()
		await _tree.process_frame
		_locked("send_farm", WaterPlant.line("cistern_full")))


func test_send_follows_the_cistern_room_without_a_river_signal() -> String:
	return await _run(func() -> void:
		_ready_pump()
		_plant().filter.ok = true
		_plant().panel.ok = true
		_plant().level.ok = true
		_plant().balance = {"in": 100.0, "clean": 70.0, "waste": 30.0, "gap": 0.0, "ok": true}
		GameState.cistern_liters = 0.0
		GameState.river_secret.plant.tank = 250.0
		WaterPlant._settle(GameState)
		_open(WaterPlant.TANK_AT)
		await _tree.process_frame
		_open_button("send_farm")
		# The cistern fills (crops, the morning refill, another delivery) with no river_changed.
		GameState.cistern_liters = GameState.CISTERN_CAPACITY_L + WaterPlant.top_up_l()
		await _tree.process_frame
		_locked("send_farm", WaterPlant.line("cistern_full"))
		GameState.cistern_liters = 0.0
		await _tree.process_frame
		_open_button("send_farm"))


func test_busy_lock_and_pad() -> String:
	return await _run(func() -> void:
		_open(WaterPlant.TANK_AT)
		if not _screen._begin():
			_problems.append("The busy lock should take.")
		elif not _screen.button_for("dip").disabled or _screen.button_for("close").disabled or _screen._begin():
			_problems.append("While busy only Close should work, and only one job at a time.")
		if not _shows(WaterPlant.line("ui_busy")):
			_problems.append("While busy the panel should say it is waiting.")
		_screen._settle({"line": "done"})
		_open_button("dip")
		var before: Object = _tree.root.gui_get_focus_owner()
		var down := InputEventAction.new()
		down.action = &"ui_down"
		down.pressed = true
		_screen._input(down)
		if _tree.root.gui_get_focus_owner() == before:
			_problems.append("The pad should move the focus.")
		var right := InputEventAction.new()
		right.action = &"ui_right"
		right.pressed = true
		_screen._input(right)
		if _screen._liters != WaterPlantUI.LITERS_START + WaterPlantUI.LITERS_STEP:
			_problems.append("Right on the tank page should add liters.")
		var cancel := InputEventAction.new()
		cancel.action = &"ui_cancel"
		cancel.pressed = true
		_screen._input(cancel)
		if not _screen.is_queued_for_deletion():
			_problems.append("Cancel should close the panel.")
		_screen = null)


## A guest's answer comes before the farm it changed, so the panel shows the answer until it does.
func test_a_guest_is_answered_ahead_then_settled() -> String:
	return await _run(func() -> void:
		GameState.owned_standards[WD1] = 0
		var host: Array[Dictionary] = [GameState.river_state.duplicate(true), GameState.river_secret.duplicate(true)]
		var guest_view: Dictionary = GameState.river_state.duplicate(true)
		GameState.river_secret = {}
		var calls: Array[String] = []
		FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
			await _tree.process_frame
			arguments = arguments.slice(0, LatePress.TAKES.get(action, arguments.size()))
			calls.append("%s%s" % [action, arguments])
			var seen: Dictionary = GameState.river_state
			var seen_secret: Dictionary = GameState.river_secret
			GameState.set_block_signals(true)
			FarmCommands.guest = false
			GameState.river_state = host[0]
			GameState.river_secret = host[1]
			var answer: Variant = GameState.callv(action, arguments)
			host[0] = GameState.river_state.duplicate(true)
			host[1] = GameState.river_secret.duplicate(true)
			GameState.river_state = seen
			GameState.river_secret = seen_secret
			FarmCommands.guest = true
			GameState.set_block_signals(false)
			return answer
		FarmCommands.guest = true
		GameState.river_state = guest_view
		_open(WaterPlant.PANEL_AT)
		await _press("feed_20")
		await _tree.process_frame
		var host_points: Dictionary = host[0].plant.panel.points
		if calls != ["plant_feed[20]"] or not host_points.has("20"):
			_problems.append("Feed should ask the host by name with the mA: %s" % [calls])
		if (_plant().panel.points as Dictionary).has("20"):
			_problems.append("The guest's farm should not change before the host's farm arrives.")
		if not (_screen.shown.plant.panel.points as Dictionary).has("20") or not _shows(WaterPlant.line("ui_lpm") % SP811.number(80.0, 1)):
			_problems.append("The panel should show the host's answer while the farm is on its way.")
		if _leaks(_all_text(_screen)) != "" or _key_leaks(_screen.shown) != "":
			_problems.append("Nothing hidden may reach a guest's panel.")
		# The farm arrives.
		GameState.river_state = host[0].duplicate(true)
		GameState.river_changed.emit()
		await _tree.process_frame
		if not _screen._ahead.is_empty() or _screen.shown.plant != _plant():
			_problems.append("Once the farm arrives the panel should show the farm.")
		# At the tank: a dip answered ahead opens the zero button before the farm comes.
		_stand(WaterPlant.TANK_AT)
		await _tree.process_frame
		await _tree.process_frame
		if _screen._page != "tank":
			_problems.append("Walking to the tank should turn to its page.")
			return
		_locked("zero_level", WaterPlant.line("dip_first"))
		await _press("dip")
		await _tree.process_frame
		_open_button("zero_level")
		await _press("zero_level")
		await _tree.process_frame
		if calls.size() != 3 or str(calls[2]) != "plant_zero_level[]" or float(host[0].plant.level.dip) >= 0.0:
			_problems.append("Zero should go to the host on the answer's say-so: %s" % [calls])
		GameState.river_state = host[0].duplicate(true)
		GameState.river_changed.emit()
		await _tree.process_frame
		if not _screen._ahead.is_empty():
			_problems.append("The farm's arrival should settle the panel."))


func test_nothing_hidden_on_any_page() -> String:
	return await _run(func() -> void:
		GameState.owned_standards[WD1] = 0
		_ready_pump()
		for spot: String in WaterPlantUI.SPOTS:
			_open(WaterPlantUI.spot_at(spot))
			match spot:
				"filter":
					await _press("filter_check")
				"panel":
					for ma: int in WaterPlant.MAS:
						await _press("feed_%d" % ma)
					await _press("balance")
				"tank":
					await _press("dip")
			var said: String = _all_text(_screen)
			var leak: String = _leaks(said)
			if leak != "":
				_problems.append("The %s page shows a hidden value or word: %s" % [spot, leak])
			var key: String = _key_leaks(_screen.shown)
			if key != "":
				_problems.append("The %s page's view carries a hidden key: %s" % [spot, key]))


func test_every_page_builds_and_fits() -> String:
	return await _run(func() -> void:
		for spot: String in WaterPlantUI.SPOTS:
			var screen := WaterPlantUI.new()
			screen._page = spot
			_stand(WaterPlantUI.spot_at(spot))
			_tree.root.add_child(screen)
			var said: String = _all_text(screen)
			var shade: Control = screen.get_child(0) as Control
			var themed: bool = shade != null and shade.theme != null
			screen.free()
			if "%s" in said or "%d" in said:
				_problems.append("A line on the %s page was left unfilled." % spot)
			if not themed:
				_problems.append("The %s page should wear the house theme." % spot)
		# Laid out for real: the fullest page fits the screen at both sizes. The pages are opened again
		# after a settings reset, with other readings, so a label can clip or a number run long.
		var readings: Array[Dictionary] = [
			{ "points": {"4": 0.0, "8": 20.0, "12": 40.0, "16": 60.0, "20": 80.0}, "balance": {"in": 1000.0, "clean": 600.0, "waste": 300.0, "gap": 100.0, "ok": false} },
			{ "points": {"4": 0.0, "8": 120.5, "12": 340.25, "16": 560.75, "20": 880.5}, "balance": {"in": 12000.0, "clean": 9600.0, "waste": 2300.0, "gap": 100.0, "ok": true} },
		]
		for reading: Dictionary in readings:
			GameSettings.reset()
			GameState.river_state.plant.panel.points = reading["points"]
			GameState.river_state.plant.balance = reading["balance"]
			for spot: String in WaterPlantUI.SPOTS:
				for extent: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
					var viewport := SubViewport.new()
					viewport.size = extent
					viewport.size_2d_override = Vector2i(1920, 1080)
					viewport.size_2d_override_stretch = true
					viewport.disable_3d = true
					_tree.root.add_child(viewport)
					var screen := WaterPlantUI.new()
					screen._page = spot
					_stand(WaterPlantUI.spot_at(spot))
					viewport.add_child(screen)
					for i: int in 4:
						await _tree.process_frame
					var area := Rect2(Vector2.ZERO, Vector2(1920, 1080))
					var panel: Control = screen.get("_panel") as Control
					if not area.encloses(panel.get_global_rect()):
						_problems.append("%s page at %s: the panel stands outside the screen: %s." % [spot, extent, panel.get_global_rect()])
					for control: Control in panel.find_children("*", "Control", true, false):
						if control.is_visible_in_tree() and control.size.x > 0.0 and not panel.get_global_rect().grow(1.0).encloses(control.get_global_rect()):
							_problems.append("%s page at %s: %s spills out of the panel %s." % [spot, extent, control.name, control.get_global_rect()])
							break
					screen.free()
					viewport.free())


func test_every_ui_line_is_used_and_named() -> String:
	var source: String = FileAccess.get_file_as_string("res://scripts/ui/water_plant_ui.gd")
	for literal: String in ["plant_filter_check", "plant_filter_service", "plant_feed", "plant_set_range", "plant_dip",
			"plant_zero_level", "plant_balance", "plant_deliver"]:
		if not source.contains("FarmCommands.request(&\"%s\"" % literal):
			return "The panel should ask for %s by its literal name." % literal
		if StringName(literal) not in FarmCommands.ACTIONS or StringName(literal) not in CoopWalkers.ON_FOOT:
			return "%s should be a farm command done on foot." % literal
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/water_plant.json"))
	if not parsed is Dictionary:
		return "The plant's data should parse."
	for key: String in (parsed as Dictionary).keys():
		if key.begins_with("ui_") and not source.contains("\"%s\"" % key):
			return "The ui line %s is not used by the panel." % key
	var used := RegEx.create_from_string("line\\(\"([a-z0-9_]+)\"\\)")
	for found: RegExMatch in used.search_all(source):
		if WaterPlant.line(found.get_string(1)) == "":
			return "The panel asks for a line that is not in the data: %s." % found.get_string(1)
	var farm: String = FileAccess.get_file_as_string("res://scripts/main_farm.gd")
	if not farm.contains("WaterPlantUI.open_for(self)") or not farm.contains("RiverPumpUI.open_for(self)"):
		return "E at a river spot should open the plant's panel at the plant and the pump's elsewhere."
	var main: GDScript = load("res://scripts/main_farm.gd") as GDScript
	for spot: String in ["filter", "panel", "tank"]:
		if not bool(main.call(&"_plant_spot", spot)):
			return "E at the %s should open the plant's panel." % spot
	for spot: String in ["pump", "meter", ""]:
		if bool(main.call(&"_plant_spot", spot)):
			return "E at '%s' should not open the plant's panel." % spot
	return ""
