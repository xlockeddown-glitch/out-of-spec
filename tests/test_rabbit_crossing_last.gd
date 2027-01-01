extends "res://tests/rabbit_crossing.gd"

func test_00_ground() -> String:
	return await preload("res://tests/helpers/before_circus.gd").run(_ground.bind(range(26, 39) + [384]))
