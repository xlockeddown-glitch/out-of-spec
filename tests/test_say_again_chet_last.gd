extends "res://tests/say_again_chet.gd"

func test_00_ground() -> String:
	return await preload("res://tests/helpers/before_circus.gd").run(_ground.bind(range(26, 39) + [384]))
