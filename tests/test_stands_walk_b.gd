extends "res://tests/stands_walk.gd"

func test_every_stand_on_recorded_farms() -> String:
	return await _walk(range(13, 26))
