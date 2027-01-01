extends "res://tests/frost_zippers.gd"

func test_00_sites() -> String:
	return await preload("res://tests/helpers/before_circus.gd").run(_sites.bind(range(27, 39) + [384]))
