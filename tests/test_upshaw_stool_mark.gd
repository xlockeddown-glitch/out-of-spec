extends RefCounted

const Run := preload("res://tests/helpers/upshaw_run.gd")
const Q := preload("res://scripts/quest/upshaw_stool_mark_quest.gd")
var run := Run.new(Q.new(), Run.Offers._before_stool_mark, [
	[&"side_step", "talk", "views"], [&"side_read", 0, "views"], [&"side_read", 1, "strip"],
	[&"side_step", "open", "lean"], [&"side_answer", 20.0, "aligned"], [&"side_answer", 8.0, "stool"],
	[&"side_answer", 20.0, "straight"]])


func test_one_mark_and_one_reflection() -> String:
	for eye: int in [-1, 0, 1]:
		if Q.reading(eye) - Q.reading(-eye) != -2 * eye:
			return "The image should be as far behind the mirror as the needle is ahead."
	return "" if Q.reading(-1) == 9 and Q.reading(0) == 8 else "Wrong reading."


func test_move_for_free_and_pay_for_wrong_numbers() -> String:
	return run.solo({"aligned": [7.0, 9.0]}, {"lean": [19.0, 21.0], "stool": [21.0, 19.0]})


func test_two_people_share_the_readings() -> String:
	return run.split_readings()


func test_guest_moves_the_seat() -> String:
	return run.guest()


func test_merritt_in_the_lobby() -> String:
	return await run.conversation("Merritt")


func test_no_gauge_upstairs() -> String:
	return run.keys._solo(func(farm: Node) -> String:
		Run.Offers._before_stool_mark(farm)
		farm.side_quests()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(6, 9.0)
		var at := ElevatorTalk.talk_spot(ElevatorTalk.TOP_PLACE)
		farm._walkers().in_area[Run.HOST] = {"area": "elevator_top", "pose": [at.x, at.y, at.z, 0.0, 0.0]}
		var reply: Dictionary = farm.side_step(Q.ID, "talk")
		return "" if not reply.ok and reply.line == run.job.line("away") else "The gauge is downstairs.")


func test_the_stool_is_there_before_the_job() -> String:
	return run.keys._solo(func(farm: Node) -> String:
		farm.side_quests()
		var props := UpshawHotelProps.new()
		props.lobby()
		props.show_book(farm)
		var why := "" if props.stool.visible and not props.strip.visible else "The stool is missing or the mirror is already there."
		props.free()
		return why)
