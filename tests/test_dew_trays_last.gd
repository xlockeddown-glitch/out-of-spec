extends "res://tests/dew_trays.gd"

func test_00_placement() -> String:
	return _placement(range(26, 39) + [384])
