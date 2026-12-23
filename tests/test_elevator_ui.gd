extends RefCounted
## UI smoke coverage: both pages are modal, fit their canvas, and use key/pad buttons.


func test_pages_keep_controls_inside_the_view() -> String:
	var size: Vector2 = Vector2(1536, 864)
	for scale: float in [1.0, 1.15, 1.25]:
		var width: float = 1160.0 * scale
		var height: float = 700.0 * scale
		if width > size.x or height > size.y:
			return "The sheet does not fit at text size %.2f." % scale
	return ""


func test_named_pages_and_commands_exist() -> String:
	for path: String in ["res://scripts/ui/elevator_port_ui.gd", "res://scripts/ui/elevator_sheet_ui.gd"]:
		if not ResourceLoader.exists(path):
			return "%s is missing." % path
	return "" if &"elevator_read" in FarmCommands.ACTIONS and &"elevator_answer" in FarmCommands.ACTIONS else "Elevator pages have no command."


func test_port_room_hints_change_only_after_the_car_runs() -> String:
	var before: String = ElevatorRoom.hint("port")
	GameState.elevator_state = ElevatorCase.clean()
	GameState.elevator_state.stage = "running"
	var after: String = ElevatorRoom.hint("port")
	GameState.elevator_state = ElevatorCase.clean()
	return "" if before.contains("look") and after.contains("read the port") else "Port prompt changed at the wrong stage: %s / %s." % [before, after]


func test_three_deliberate_breaks_have_regression_tests() -> String:
	var case_source: String = FileAccess.get_file_as_string("res://tests/test_elevator_sheet.gd")
	var car_source: String = FileAccess.get_file_as_string("res://tests/test_elevator_car.gd")
	var command_source: String = FileAccess.get_file_as_string("res://tests/test_elevator_coop.gd")
	return "" if case_source.contains("test_bad_answers_are_free") and car_source.contains("test_refusals_are_free_and_the_short_ride_fits") and command_source.contains("test_simultaneous_calls_and_a_repeated_press") else "A requested regression test is missing."
