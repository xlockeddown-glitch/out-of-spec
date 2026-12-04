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
	if problem == "" and (not loom._drive_buttons[field].disabled or not loom._status_labels[field].text.contains("OTHER PLAYER is driving.")):
		problem = "A rover driven by another player should have a disabled Drive button and a reason."
	FarmCommands.guest = true
	GameState.local_player_id = "loom_guest"
	loom.open()
	if problem == "" and loom._drive_buttons.keys() != [GameState.rover_for("loom_guest")]:
		problem = "The guest console should only list their own rover."
	loom.free()
	FarmCommands.guest = saved_guest
	GameState.local_player_id = saved_player
	GameClock.elapsed_days = saved_time
	GameState.rover_zone = saved_zone
	CoopRovers._drivers = saved_drivers
	return problem
