extends RefCounted

const Q := preload("res://scripts/quest/deimos_egg_quest.gd")
const ROUTE := [[&"side_step", "talk", "sand"], [&"side_step", "open", "watch"],
	[&"side_step", "play", "whole"], [&"side_answer", 105.0, "timer"], [&"side_answer", Q.WIND, "shelf"]]
var run := preload("res://tests/helpers/far_bench_run.gd").new(Q.new(), ROUTE, 47)


func test_two_marks_and_the_whole_glass() -> String:
	var d := Q.tune()
	var full: float = d.home_minutes * sqrt(d.mars_mps2 / d.deimos_mps2)
	var fall: float = d.height_mm - Q.height(d.watch_minutes)
	if roundi(full) != 105 or fall != 5 or d.height_mm * d.watch_minutes / fall != roundf(full):
		return "The two pencil marks must give the whole time."
	return "" if Q.height(d.home_minutes) == 102 and roundi(full * d.larger) == 210 else "Check both timers."


func test_breakfast_and_the_shelf() -> String:
	return run.solo(90, func(farm: Node, _who: String) -> String:
		var before := [farm.lab_xp, GameClock.elapsed_days]
		for key: String in ["play", "open", "play"]:
			var reply: Dictionary = farm.side_step(Q.ID, key)
			if not reply.ok or not reply.line.contains("102 mm" if key == "play" else "105 minutes"):
				return "Cannot compare the two timers again."
		return "" if before == [farm.lab_xp, GameClock.elapsed_days] else "A comparison changed time or XP.")


func test_guest_marks_and_chooses() -> String:
	return run.guest_run()


func test_wait_for_deimos() -> String:
	return run.window()


func test_board_and_timers() -> String:
	return run.moon_board()


func test_egg_pages() -> String:
	return await run.sizes()
