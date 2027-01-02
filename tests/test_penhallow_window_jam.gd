extends RefCounted

const Run := preload("res://tests/helpers/upshaw_run.gd")
const Q := preload("res://scripts/quest/penhallow_window_jam_quest.gd")
const Watch := preload("res://scripts/ui/penhallow_window_jam_section.gd")
var run := Run.new(Q.new(), Run.Offers._before_window_jam, [
	[&"side_step", "talk", "cold"], [&"side_read", 2, "cold"], [&"side_read", 0, "cold"],
	[&"side_read", 1, "bath"], [&"side_step", "open", "warm"], [&"side_read", 4, "warm", 2.0 / 24],
	[&"side_read", 3, "warm"], [&"side_read", 5, "recipe"], [&"side_answer", 0.0, "pouring"]])


func test_window_changes_places_and_the_lid_is_too_early() -> String:
	for warm: bool in [false, true]:
		for i: int in 3:
			var time := Q.duration(i, warm)
			var speed := Watch.SPAN / time
			if time <= 0 or not is_equal_approx(Watch.approach(time) * speed / 2, Watch.RUN_IN):
				return "The bead must speed up above the first mark."
	if Q.duration(0, false) <= Q.duration(1, false) or Q.duration(1, false) <= Q.duration(2, false):
		return "The window jar should take longest."
	if Q.duration(0, true) != Q.duration(2, true) or Q.duration(1, true) <= Q.duration(0, true):
		return "Warm apricot jam should be faster in both jars."
	return "" if Q.tune().jam.hours == 2 else "Wrong bath time."


func test_two_sets_and_one_recipe() -> String:
	return run.solo({"recipe": [1.0]})


func test_two_people_share_the_readings() -> String:
	return run.split_readings()


func test_guest_times_both_sets() -> String:
	return run.guest()


func test_leopold_at_aurelias_desk() -> String:
	return await run.conversation("Leopold")
