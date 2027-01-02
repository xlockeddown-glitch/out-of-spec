extends RefCounted

const Run := preload("res://tests/helpers/upshaw_run.gd")
const Q := PenhallowDoubleNine
const PERIOD := 40.0 / GameClock.DEFAULT_SECONDS_PER_DAY
var run := Run.new(Q.new(), Run.Offers._before_double_nine, [
	[&"side_step", "talk", "watch"], [&"side_step", "play", "counts", PERIOD],
	[&"side_read", 1, "counts"], [&"side_read", 0, "gain"], [&"side_answer", 36.0, "nut"],
	[&"side_step", "open", "check"], [&"side_step", "play", "together", PERIOD]])


func test_first_coincidence_and_daily_gain() -> String:
	var p: Dictionary = Q.tune().pendulums
	for second: int in range(1, 40):
		if is_equal_approx(Q.ticks(second, true, false), roundf(Q.ticks(second, true, false))):
			return "An earlier match at %d." % second
		if Q.ticks(second, true, true) != Q.ticks(second, false, true):
			return "The repair did not hold."
	if Q.ticks(40, false, false) != 40 or Q.ticks(40, true, false) != 41:
		return "The two counts are wrong."
	var seconds: float = 86400.0 * (p.dining / float(p.hall) - 1.0)
	return "" if is_equal_approx(seconds, 2160) and Q.gain() == 36 else "Wrong gain."


func test_both_counts_and_the_second_wait() -> String:
	return run.solo({"gain": [18.0, 72.0]})


func test_two_people_share_the_readings() -> String:
	return run.split_readings()


func test_guest_adjusts_the_nut() -> String:
	return run.guest()


func test_aurelia_at_the_desk() -> String:
	return await run.conversation("Aurelia")
