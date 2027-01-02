extends "res://tests/cottage_farms.gd"

func test_homes_stay_put_on_recorded_farms() -> String:
	return _stay_put(range(20))
