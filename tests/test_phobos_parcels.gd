extends RefCounted

const Q := preload("res://scripts/quest/phobos_parcels_quest.gd")
const ROUTE := [[&"side_step", "talk", "loose"], [&"side_step", "open", "rattle"], [&"side_step", "serve", "tight"],
	[&"side_step", "play", "count"], [&"side_step", "open", "light"], [&"side_step", "play", "heavy"],
	[&"side_step", "serve", "blue_test"], [&"side_step", "play", "gold_test"], [&"side_step", "open", "red"],
	[&"side_answer", 4.0, "blue"], [&"side_answer", 9.0, "gold"], [&"side_answer", 1.0, "sorted"]]
var run := preload("res://tests/helpers/far_bench_run.gd").new(Q.new(), ROUTE, 49)


func test_periods_and_all_three_labels() -> String:
	var d := Q.tune()
	var readings: Array[int] = []
	for mass: float in d.checks_kg + d.parcels_kg:
		var seconds: float = 10.0 * 2.0 * PI * sqrt((mass + d.tray_kg) / d.spring_n_m)
		if not is_equal_approx(seconds, Q.seconds(mass)):
			return "The watch disagrees with the springs."
		readings.append(roundi(seconds))
	return "" if readings == [10, 20, 20, 30, 10] else "The labels no longer match."


func test_strap_labels_and_borrowed_stones() -> String:
	return run.solo(90, func(farm: Node, who: String) -> String:
		var stones := [{"carat_tenths": 12}, {"carat_tenths": 24, "cut_tenths": 8}]
		farm.gem_state[who] = {"stones": stones.duplicate(true)}
		for tenths: int in [12, 8, 12]:
			if not farm.side_step(Q.ID, "play").ok or not is_equal_approx(farm.side_state[Q.ID].value, Q.seconds(tenths / 50000.0)):
				return "The tray did not use the current stone mass."
		return "" if Gems.pouch(farm, who) == stones else "The tray kept or changed a stone.")


func test_guest_times_and_labels() -> String:
	return run.guest_run()


func test_wait_for_phobos() -> String:
	return run.window()


func test_board_and_tray() -> String:
	return run.moon_board()


func test_parcel_pages() -> String:
	return await run.sizes()
