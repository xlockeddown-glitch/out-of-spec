extends "res://tests/dew_trays.gd"

func test_00_placement() -> String:
	return await preload("res://tests/helpers/before_circus.gd").run(_placement.bind(range(26, 39) + [384]))
