extends "res://tests/grit_sieve.gd"

func test_00_ground() -> String:
	return _ground(range(26, 39) + [384])
