extends RefCounted

const DOME: PackedScene = preload("res://scenes/dome_interior.tscn")


func test_console_gate_and_robot_panel() -> String:
	var saved_xp: int = GameState.lab_xp
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var dome: Node = DOME.instantiate()
	tree.root.add_child(dome)
	var console: LoomConsole = dome.get_node("LoomConsole") as LoomConsole
	var loom: LoomUI = dome.get_node("UI/LoomUI") as LoomUI
	var robots: RobotsUI = dome.get_node("UI/LoomRobotsUI") as RobotsUI
	var hint: Label = dome.get_node("%HintLabel") as Label
	var problem: String = ""
	GameState.lab_xp = GameState.xp_for_level(39)
	console.click.clicked.emit()
	if loom.visible or not hint.text.contains("needs lab level 40"):
		problem = "The console should show the gate note and stay closed at level 39."
	GameState.lab_xp = GameState.xp_for_level(40)
	console.click.clicked.emit()
	if problem == "" and not loom.visible:
		problem = "The console should open at level 40."
	loom._robots_button.pressed.emit()
	if problem == "" and (loom.visible or not robots.visible or not robots.cards_only):
		problem = "Program Robots should hand off to the RobotsUI card editor."
	dome.free()
	GameState.lab_xp = saved_xp
	return problem


func test_roster_shows_and_blocks_unavailable_rovers() -> String:
	var saved_zone: String = GameState.rover_zone
	var saved_guest: bool = FarmCommands.guest
	var saved_player: String = GameState.local_player_id
	var saved_time: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.5
	var own: String = GameState.rover_for(GameState.local_player_id)
	var field: String = GameState.TUNNEL_ROVER
	var saved_drivers: Dictionary = CoopRovers._drivers.duplicate()
	var saved_owners: Dictionary = GameState.rover_owners.duplicate()
	var loom := LoomUI.new()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(loom)
	FarmCommands.guest = false
	CoopRovers._drivers.clear()
	GameState.rover_zone = ""
	loom.open()
	var problem: String = ""
	if loom._rover_ids() != [own, field]:
		problem = "The roster should list the player's own rover and the field rover."
	elif loom._drive_buttons[own].disabled:
		problem = "The available farm rover should be drivable."
	elif not loom._drive_buttons[field].disabled or not loom._status_labels[field].text.contains("Rover is away."):
		problem = "The away field rover should have a disabled Drive button and a reason."
	GameState.rover_zone = GameState.TUNNELS_ZONE
	loom._refresh()
	if problem == "" and loom._drive_buttons[field].disabled:
		problem = "The field rover should be drivable once present."
	CoopRovers._drivers[field] = ["other_player", Time.get_ticks_msec() + CoopRovers.HOLD_MS]
	loom._refresh()
	if problem == "" and (not loom._drive_buttons[field].disabled or not loom._status_labels[field].text.contains("%s is driving." % CoopUI.player_name("other_player"))):
		problem = "A rover driven by another player should have a disabled Drive button and a reason."
	FarmCommands.guest = true
	GameState.local_player_id = "loom_guest"
	if problem == "" and not GameState.can_drive_rover("loom_guest", field):
		problem = "Precondition: the guest may drive the field rover, so only the guest flag hides it."
	loom.open()
	if problem == "" and loom._drive_buttons.keys() != [GameState.rover_for("loom_guest")]:
		problem = "The guest console should only list their own rover."
	loom.free()
	GameState.rover_owners = saved_owners
	FarmCommands.guest = saved_guest
	GameState.local_player_id = saved_player
	GameClock.elapsed_days = saved_time
	GameState.rover_zone = saved_zone
	CoopRovers._drivers = saved_drivers
	return problem


func test_drive_path_choice() -> String:
	var own: String = GameState.rover_for(GameState.local_player_id)
	if LoomUI.drive_path(own, "") != SceneSwitcher.FARM_SCENE or LoomUI.drive_path(own, GameState.TUNNELS_ZONE) != SceneSwitcher.FARM_SCENE:
		return "The player's own rover should always go to the farm scene."
	if LoomUI.drive_path(GameState.TUNNEL_ROVER, "") != "":
		return "The field rover with no zone should have no scene."
	if LoomUI.drive_path(GameState.TUNNEL_ROVER, MineDepth.ZONE) != SceneSwitcher.MINE_SCENE:
		return "The field rover should go to its zone's scene."
	return ""


func test_drive_refuses_without_switching() -> String:
	var saved_guest: bool = FarmCommands.guest
	var saved_zone: String = GameState.rover_zone
	var saved_time: float = GameClock.elapsed_days
	var saved_drivers: Dictionary = CoopRovers._drivers.duplicate()
	var saved_pending: bool = SceneSwitcher._airlock_pending
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var loom := LoomUI.new()
	tree.root.add_child(loom)
	FarmCommands.guest = true
	GameClock.elapsed_days = 0.5
	CoopRovers._drivers.clear()
	GameState.rover_zone = GameState.TUNNELS_ZONE
	loom.open()
	var problem: String = ""
	# Outside the guest's roster: refused before anything hides or switches.
	loom._drive(GameState.TUNNEL_ROVER)
	loom._drive("not_a_rover")
	if not loom.visible:
		problem = "A rover outside the roster should not close the console."
	# On the roster but disabled (a scene change is already pending).
	FarmCommands.guest = false
	SceneSwitcher._airlock_pending = true
	loom.open()
	loom._drive(GameState.rover_for(GameState.local_player_id))
	if problem == "" and (not loom.visible or not loom._drive_buttons[GameState.TUNNEL_ROVER].disabled):
		problem = "A disabled rover should not close the console."
	loom.free()
	SceneSwitcher._airlock_pending = saved_pending
	FarmCommands.guest = saved_guest
	GameState.rover_zone = saved_zone
	GameClock.elapsed_days = saved_time
	CoopRovers._drivers = saved_drivers
	return problem


func test_disable_reasons_and_focus() -> String:
	var saved_guest: bool = FarmCommands.guest
	var saved_zone: String = GameState.rover_zone
	var saved_time: float = GameClock.elapsed_days
	var saved_drivers: Dictionary = CoopRovers._drivers.duplicate()
	var saved_pending: bool = SceneSwitcher._airlock_pending
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var loom := LoomUI.new()
	tree.root.add_child(loom)
	FarmCommands.guest = false
	GameClock.elapsed_days = 0.5
	CoopRovers._drivers.clear()
	GameState.rover_zone = GameState.TUNNELS_ZONE
	var own: String = GameState.rover_for(GameState.local_player_id)
	var field: String = GameState.TUNNEL_ROVER
	var problem: String = ""
	loom.open()
	if not loom._drive_buttons[own].has_focus() or loom._drive_buttons[own].disabled:
		problem = "Focus should start on the first enabled Drive button."
	CoopRovers._drivers[own] = ["other_player", Time.get_ticks_msec() + CoopRovers.HOLD_MS]
	loom._refresh()
	if problem == "" and (not loom._drive_buttons[own].disabled or loom._drive_buttons[field].disabled):
		problem = "Only the driven own rover should be disabled."
	if problem == "" and not loom._drive_buttons[field].has_focus():
		problem = "Focus should hand off to the other enabled Drive when the focused Drive is disabled."
	var hygrometer_row: Button = loom._bench_buttons.get(GameState.HYGROMETER_ID)
	if problem == "" and (hygrometer_row == null or hygrometer_row.disabled):
		problem = "Precondition: the hygrometer bench row should be enabled."
	if problem == "":
		loom._drive_buttons[field].grab_focus()
		CoopRovers._drivers[field] = ["other_player", Time.get_ticks_msec() + CoopRovers.HOLD_MS]
		loom._refresh()
		if not hygrometer_row.has_focus() and not loom._bench_buttons.values().any(func(b: Button) -> bool: return b.has_focus()):
			problem = "With no Drive left, a disabled focused Drive should hand focus to a bench Calibrate."
		CoopRovers._drivers.erase(field)
		loom._refresh()
	CoopRovers._drivers.clear()
	var day_before_recall: float = GameClock.elapsed_days
	GameClock.elapsed_days = TunnelRecall.at_hour(1, 2.0) + 0.001
	loom._refresh()
	if problem == "" and (not loom._drive_buttons[field].disabled or not loom._status_labels[field].text.contains(TunnelRecall.text("closed_text"))):
		problem = "The field rover should be disabled with the recall-closed reason."
	GameClock.elapsed_days = day_before_recall
	SceneSwitcher._airlock_pending = true
	loom._refresh()
	if problem == "" and (not loom._drive_buttons[own].disabled or not loom._status_labels[own].text.contains("A scene change is in progress.")):
		problem = "A pending scene change should disable Drive with its reason."
	loom.get_viewport().gui_release_focus()
	if problem == "" and loom.get_viewport().gui_get_focus_owner() != null:
		problem = "Precondition: focus should be released before reopening."
	loom.open()
	# With no Drive enabled, focus falls to the first enabled bench Calibrate.
	var first_bench: Button = null
	for bench_btn: Button in loom._bench_buttons.values():
		if not bench_btn.disabled:
			first_bench = bench_btn
			break
	if problem == "" and (first_bench == null or not first_bench.has_focus()):
		problem = "Opening with every Drive disabled should focus the first enabled bench button."
	# With every bench disabled as well (past 06:00 with friends in), Program Robots.
	var saved_players: Array[String] = []
	saved_players.assign(CoopSession.players)
	var saved_waits: bool = GameClock.morning_waits
	CoopSession.players.assign([GameState.local_player_id, "loom_friend"])
	GameClock.morning_waits = true
	var day_before_all_off: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.99
	loom.get_viewport().gui_release_focus()
	loom.open()
	var listed: bool = not loom._bench_buttons.is_empty()
	var all_off: bool = loom._bench_buttons.values().all(func(b: Button) -> bool: return b.disabled)
	var robots_focused: bool = loom._robots_button.has_focus()
	CoopSession.players.assign(saved_players)
	GameClock.morning_waits = saved_waits
	GameClock.elapsed_days = day_before_all_off
	if problem == "" and not (listed and all_off and robots_focused):
		problem = "Opening with every Drive and bench disabled should focus Program Robots."
	SceneSwitcher._airlock_pending = false
	var saved_lent: bool = GameState.rover_lent
	var saved_from: String = GameState.rover_lent_from
	GameState.rover_lent = true
	GameState.rover_lent_from = ""
	loom._refresh()
	if problem == "" and (GameState.lent_rover() != own or not loom._drive_buttons[own].disabled or not loom._status_labels[own].text.contains("Rover is away.")):
		problem = "A lent own rover should have a disabled Drive button and a reason."
	GameState.rover_lent = saved_lent
	GameState.rover_lent_from = saved_from
	loom.free()
	SceneSwitcher._airlock_pending = saved_pending
	FarmCommands.guest = saved_guest
	GameState.rover_zone = saved_zone
	GameClock.elapsed_days = saved_time
	CoopRovers._drivers = saved_drivers
	return problem


func test_cards_only_rows() -> String:
	var saved_robots: Dictionary = GameState.robots
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var robots := RobotsUI.new()
	robots.cards_only = true
	tree.root.add_child(robots)
	GameState.robots = {
		"loom_ready": {"frame": "trellis", "state": "released", "name": "Ready One", "cards": [
			{"job": GameState.JOB_WATER, "trigger": "clock", "hour": 6, "every_days": 1}]},
		"loom_new": {"frame": "trellis", "state": "commissioning", "name": "Unreleased Two", "cards": []},
	}
	GameState._sync_robot_sensors(GameState.robots)
	robots.open()
	var problem: String = ""
	var labels: Array[String] = []
	var ready_rows: int = 0
	for row: Node in robots._rows.find_children("*", "", true, false):
		if row is Label:
			labels.append((row as Label).text)
		elif row is Button:
			var id: String = str((row as Button).get_meta(PadPlace.KEY, ""))
			if id.begins_with("loom_new"):
				problem = "An unreleased robot should have no card rows."
			elif id.begins_with("loom_ready "):
				ready_rows += 1
			else:
				problem = "Cards-only mode should have only the released robot's card buttons, no order rows."
	if problem == "" and not labels.has("Ready One"):
		problem = "The released robot should be listed."
	if problem == "" and (labels.has("Unreleased Two") or labels.has("You have no released robots yet.")):
		problem = "Only released robots should be listed."
	if problem == "" and (ready_rows == 0 or robots._funds != null):
		problem = "The released robot should have card rows and there should be no funds label."
	if problem == "":
		var first: Control = null
		for row: Node in robots._rows.find_children("*", "", true, false):
			if row is Button and str((row as Button).get_meta(PadPlace.KEY, "")).begins_with("loom_ready "):
				first = row as Control
		first.grab_focus()
		if not first.has_focus():
			problem = "Precondition: the first card row should have focus."
		if problem == "":
			GameState.robots_changed.emit()
			var owner: Control = robots.get_viewport().gui_get_focus_owner()
			if first.is_inside_tree() and not first.is_queued_for_deletion():
				problem = "A robots change should rebuild the rows."
			elif not robots.visible or owner == null or not robots.is_ancestor_of(owner) or owner.is_queued_for_deletion() or owner == first:
				problem = "A robots change should restore focus to a live row inside the editor."
	robots.free()
	GameState.robots = saved_robots
	GameState._sync_robot_sensors(GameState.robots)
	GameState.robots_changed.emit()
	return problem


func test_close_returns_to_loom_only_on_user_close() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var dome: Node = DOME.instantiate()
	tree.root.add_child(dome)
	var loom: LoomUI = dome.get_node("UI/LoomUI") as LoomUI
	var robots: RobotsUI = dome.get_node("UI/LoomRobotsUI") as RobotsUI
	var problem: String = ""
	loom.open()
	loom._robots_button.pressed.emit()
	robots._close_button.pressed.emit()
	if not loom.visible or robots.visible or not (loom._drive_buttons.values().any(func(b: Button) -> bool: return b.has_focus()) or loom._robots_button.has_focus()):
		problem = "Closing the card editor should return to a visible, focused Loom."
	loom.hide()
	loom.open()
	loom._robots_button.pressed.emit()
	robots.hide()
	if problem == "" and loom.visible:
		problem = "Hiding the card editor another way should not reopen the Loom."
	robots.closed.emit()
	if problem == "" and loom.visible:
		problem = "A later close must not return after an unrelated hide."
	dome.free()
	return problem


func test_cancel_returns_to_loom() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var dome: Node = DOME.instantiate()
	tree.root.add_child(dome)
	var loom: LoomUI = dome.get_node("UI/LoomUI") as LoomUI
	var robots: RobotsUI = dome.get_node("UI/LoomRobotsUI") as RobotsUI
	loom.open()
	loom._robots_button.pressed.emit()
	var problem: String = ""
	if not robots.visible or loom.visible:
		problem = "Precondition: Program Robots should be visible and Loom hidden before cancel."
	if problem == "":
		var cancel := InputEventAction.new()
		cancel.action = &"ui_cancel"
		cancel.pressed = true
		tree.root.push_input(cancel)
		if robots.visible or not loom.visible:
			problem = "ui_cancel in the card editor should return to the Loom, which stays open."
	dome.free()
	return problem
