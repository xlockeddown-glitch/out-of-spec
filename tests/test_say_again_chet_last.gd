extends "res://tests/say_again_chet.gd"

func test_00_ground() -> String:
	return _ground(range(26, 39) + [384])
