extends RefCounted
## WATER card gauge gate (feat/water-card-gate): adding a WATER card requires
## Robotics 1 and an owned reference_gauge on the farm; existing WATER cards on
## old saves without the gauge still run at their hour; RobotsUI shows the gate
## text when blocked; host enforces the gate for guest commands. Every node is
## freed and GameClock.elapsed_days is restored.

const JobsTest: GDScript = preload("res://tests/test_robot_jobs.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const ROBOT: String = "TR-1"
const CELL: Vector3i = Vector3i(2, 0, 2)
const EPS: float = 0.006


func _run(body: Callable) -> String:
	return JobsTest.new()._run(func(gs: GameStateScript) -> String:
		for id: String in gs.robot_sensor_ids(ROBOT):
			gs.get_sensor(id).error = 0.0
		return body.call(gs))


func _target(gs: GameStateScript) -> float:
	return float(gs.crop("biscuit_reed")["soil_moisture_target"])


func test_no_reference_gauge_blocks_water_card_and_adds_nothing() -> String:
	return _run(func(gs: GameStateScript) -> String:
		gs.owned_standards.erase("reference_gauge")
		var expected: String = "The WATER card needs a %s to check the tank." % gs.instrument_name("reference_gauge", true)
		var problem: String = gs.add_robot_card(ROBOT, "clock", 6, 1)
		if problem != expected:
			return "Expected gate text '%s', got '%s'." % [expected, problem]
		if not gs.robot_cards(ROBOT).is_empty():
			return "Blocked WATER card must not be added."
		var soil_problem: String = gs.add_robot_card(ROBOT, "soil", 6, 1)
		if soil_problem != expected or not gs.robot_cards(ROBOT).is_empty():
			return "Soil-triggered WATER card must also be blocked without a reference gauge: '%s'" % soil_problem
		# Host command path also enforces the gate for guests.
		var commands: Node = CommandsScript.new()
		commands.state = gs
		var guest_err: Variant = commands.execute("player_2", &"add_robot_card", [ROBOT, "clock", 6, 1])
		commands.free()
		if str(guest_err) != expected or not gs.robot_cards(ROBOT).is_empty():
			return "Host command must block guest WATER card without a reference gauge: '%s'" % str(guest_err)
		return "")


func test_owned_reference_gauge_and_robotics_one_allows_water_card() -> String:
	return _run(func(gs: GameStateScript) -> String:
		if not gs.owned_standards.has("reference_gauge") or gs.skill_level("robotics") < 1:
			return "Fixture must own reference_gauge and have Robotics 1."
		if gs.robot_job_gate(gs.JOB_WATER) != "":
			return "Gate should be open with gauge and Robotics 1: '%s'" % gs.robot_job_gate(gs.JOB_WATER)
		var err: String = gs.add_robot_card(ROBOT, "clock", 12, 1)
		if err != "" or gs.robot_cards(ROBOT).size() != 1:
			return "Adding WATER card should succeed: '%s' (%d cards)" % [err, gs.robot_cards(ROBOT).size()]
		return "")


func test_existing_water_card_still_runs_without_reference_gauge() -> String:
	return _run(func(gs: GameStateScript) -> String:
		var err: String = gs.add_robot_card(ROBOT, "clock", 12, 1)
		if err != "":
			return "Setup failed to add WATER card: '%s'" % err
		# Simulate an old save where the robot already has a WATER card but no gauge is owned.
		gs.owned_standards.erase("reference_gauge")
		gs.get_sensor("soil_probe").error = 5.0
		var target: float = _target(gs)
		GameClock.elapsed_days = 7.26  # day 8, past 12:00
		gs._run_robot_cards()
		if absf(float(gs.plantings[CELL]["setpoint"]) - (target + 0.05)) >= EPS:
			return "Existing WATER card must keep running without a reference gauge: setpoint=%f" % float(gs.plantings[CELL]["setpoint"])
		return "")


func test_robots_ui_shows_water_gate_reason_when_gauge_missing() -> String:
	var held_robots: Dictionary = GameState.robots.duplicate(true)
	var held_owned: Dictionary = GameState.owned_standards.duplicate(true)
	var held_xp: Dictionary = GameState.player_skill_xp.duplicate(true)
	GameState.robots = {
		ROBOT: {
			"id": ROBOT, "frame": "trellis", "name": "TR-1", "state": "released",
			"done_day": 1, "ordered_by": GameState.local_player_id, "cards": [],
		},
	}
	GameState._sync_robot_sensors(GameState.robots)
	GameState.owned_standards.erase("reference_gauge")
	var expected: String = GameState.robot_job_gate(GameState.JOB_WATER)

	var ui := RobotsUI.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ui)
	ui.open()
	var found_reason: bool = false
	var found_water_button: bool = false
	for child: Node in ui._rows.find_children("*", "", true, false):
		if child is Label and (child as Label).text.contains(expected):
			found_reason = true
		if child is Button and (child as Button).text.contains("ADD CARD: WATER"):
			found_water_button = true
	ui._close()
	(Engine.get_main_loop() as SceneTree).root.remove_child(ui)
	ui.free()
	GameState.robots = held_robots
	GameState._sync_robot_sensors(GameState.robots)
	GameState.owned_standards = held_owned
	GameState.player_skill_xp = held_xp

	if expected == "" or not found_reason or found_water_button:
		return "RobotsUI must show the WATER gate reason ('%s') and hide WATER add buttons (found_reason=%s, found_btn=%s)." % [
			expected, found_reason, found_water_button]
	return ""
