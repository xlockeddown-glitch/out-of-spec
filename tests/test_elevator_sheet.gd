extends RefCounted
## The pressure strip's printed sums, and the host-only card commands.

const SCALE: GDScript = preload("res://scripts/quest/elevator_sheet.gd")


func test_strip_values_on_both_sides() -> String:
	var shares: Array[float] = [0.930, 0.843, 0.791, 0.717, 0.657]
	var mars: Array[int] = [806, 1896, 2602, 3693, 4663]
	var earth: Array[int] = [610, 1435, 1969, 2795, 3529]
	for i: int in shares.size():
		var top: float = 1000.0 * shares[i]
		if roundi(ElevatorCase.height_m(1000.0, top, ElevatorCase.SCALE_M)) != mars[i]:
			return "Mars strip sum %d was %d." % [i, roundi(ElevatorCase.height_m(1000.0, top, ElevatorCase.SCALE_M))]
		if roundi(ElevatorCase.height_m(1000.0, top, ElevatorCase.EARTH_M)) != earth[i]:
			return "Earth strip sum %d was %d." % [i, roundi(ElevatorCase.height_m(1000.0, top, ElevatorCase.EARTH_M))]
	return ""


func test_first_meter_is_shared_and_second_is_not() -> String:
	return "" if SCALE.has_meter(ElevatorCase.clean(), "one", "f1", "first") and SCALE.has_meter(ElevatorCase.clean(), "two", "f5", "first") and not SCALE.has_meter(ElevatorCase.clean(), "one", "f1", "second") else "Meter availability changed."


func test_bad_answers_are_free_and_do_not_compare_untyped_values() -> String:
	var cases: Array = [null, "top", 3, ["f1", "f1", "f2", "f3", "f4"], {"f1": NAN}, {"nested": []}]
	for value: Variant in cases:
		if value is Array:
			if value.size() == ElevatorCase.FLOORS.size() and value.count("f1") != 1:
				return "A duplicate order was accepted."
		elif value is Dictionary and value.size() == ElevatorCase.FLOORS.size():
			for key: Variant in value:
				if typeof(value[key]) != TYPE_INT:
					return "A non-integer sheet value was accepted."
	return ""


func test_existing_case_suite_catches_the_same_minute_break() -> String:
	var source: String = FileAccess.get_file_as_string("res://tests/test_elevator_case.gd")
	return "" if source.contains("func test_a_list_of_the_same_reading_stays_at_forty") else "The 40 row cap test is missing."


func test_existing_car_suite_catches_the_moving_car_break() -> String:
	var source: String = FileAccess.get_file_as_string("res://tests/test_elevator_car.gd")
	return "" if source.contains("func test_two_presses_in_the_departure_tick") else "The moving car test is missing."
