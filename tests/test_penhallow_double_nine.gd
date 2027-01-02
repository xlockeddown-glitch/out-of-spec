extends RefCounted

const Run := preload("res://tests/helpers/upshaw_run.gd")
const Q := preload("res://scripts/quest/penhallow_double_nine_quest.gd")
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


func test_a_press_counts_on_both_sides_of_a_match() -> String:
	var tap: float = Q.tune().pendulums.tap_seconds
	for right: float in [40.0 - tap, 40.0, 40.0 + tap, 80.0 - tap, 80.0 + tap]:
		if not Q.near_match(right):
			return "Refused at %s seconds." % right
	for wrong: float in [0.0, 1.0, tap, 20.0, 39.5 - tap, 40.5 + tap, 79.5 - tap]:
		if Q.near_match(wrong):
			return "Accepted at %s seconds." % wrong
	return ""


func test_the_hands_on_the_wall_agree_after_the_repair() -> String:
	return run.keys._solo(func(farm: Node) -> String:
		farm.side_quests()
		var props := UpshawHotelProps.new()
		props.hotel()
		var why := ""
		for stage: String in ["", "gain", "nut", "check", "together"]:
			farm.side_state[Q.ID].stage = stage
			props.show_book(farm)
			var due := 0.0 if stage in ["check", "together"] else 36.0
			var minute: float = angle_difference(props.hands[3].rotation.z, props.hands[1].rotation.z) / TAU * 60.0
			var hour: float = angle_difference(props.hands[2].rotation.z, props.hands[0].rotation.z) / TAU * 720.0
			if absf(wrapf(minute - due, -30.0, 30.0)) > 0.01 or absf(hour - due) > 0.01:
				why = "%s: the hands are %.1f and %.1f minutes apart." % [stage, minute, hour]
		props.free()
		return why)
