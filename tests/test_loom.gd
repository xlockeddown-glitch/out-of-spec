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
	if not loom._drive_buttons[own].has_focus():
		problem = "Focus should start on the first enabled Drive button."
	CoopRovers._drivers[own] = ["other_player", Time.get_ticks_msec() + CoopRovers.HOLD_MS]
	loom._refresh()
	if problem == "" and (not loom._drive_buttons[own].disabled or loom._drive_buttons[field].disabled):
		problem = "Only the driven own rover should be disabled."
	if problem == "" and not loom._drive_buttons[field].has_focus() and not loom._robots_button.has_focus():
		problem = "Focus should leave the Drive button that became disabled."
	CoopRovers._drivers.clear()
	GameClock.elapsed_days = TunnelRecall.at_hour(1, 2.0) + 0.001
	loom._refresh()
	if problem == "" and (not loom._drive_buttons[field].disabled or not loom._status_labels[field].text.contains(TunnelRecall.text("closed_text"))):
		problem = "The field rover should be disabled with the recall-closed reason."
	GameClock.elapsed_days = 0.5
	SceneSwitcher._airlock_pending = true
	loom._refresh()
	if problem == "" and (not loom._drive_buttons[own].disabled or not loom._status_labels[own].text.contains("A scene change is in progress.")):
		problem = "A pending scene change should disable Drive with its reason."
	if problem == "" and not loom._robots_button.has_focus():
		problem = "With every Drive disabled, focus should fall back to Program Robots."
	SceneSwitcher._airlock_pending = false
	loom.open()
	loom.free()
	SceneSwitcher._airlock_pending = saved_pending
	FarmCommands.guest = saved_guest
	GameState.rover_zone = saved_zone
	GameClock.elapsed_days = saved_time
	CoopRovers._drivers = saved_drivers
	return problem


func test_cards_only_rows() -> String:
	var saved_robots: Dictionary = GameState.robots.duplicate(true)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var robots := RobotsUI.new()
	robots.cards_only = true
	tree.root.add_child(robots)
	GameState.robots = {
		"loom_ready": {"state": "released", "name": "Ready One", "cards": []},
		"loom_new": {"state": "commissioning", "name": "Unreleased Two", "cards": []},
	}
	robots.open()
	var problem: String = ""
	var labels: Array[String] = []
	for row: Node in robots._rows.get_children():
		if row is Label:
			labels.append((row as Label).text)
		elif row is Button:
			if str((row as Button).get_meta(&"row", "")).begins_with("loom_new"):
				problem = "An unreleased robot should have no card rows."
	if problem == "" and not labels.has("Ready One"):
		problem = "The released robot should be listed."
	if problem == "" and (labels.has("Unreleased Two") or labels.has("No released robots.")):
		problem = "Only released robots should be listed."
	if problem == "" and robots._funds != null:
		problem = "Cards-only mode should have no funds label."
	if problem == "":
		for row: Node in robots._rows.get_children():
			if row is Button and str((row as Button).get_meta(&"row", "")).begins_with("loom_ready") == false:
				problem = "Card rows should all belong to the released robot (no order rows)."
	GameState.robots_changed.emit()
	if problem == "" and not robots.visible:
		problem = "A robots change should leave the editor open."
	robots.free()
	GameState.robots = saved_robots
	return problem
