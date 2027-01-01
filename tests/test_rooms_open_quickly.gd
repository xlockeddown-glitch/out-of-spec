extends RefCounted
## Three rooms with a lot to draw the first time. Each must still open in step with the plain tunnels then.

const Pace := preload("res://tests/helpers/room_pace.gd")
const Yard := preload("res://tests/test_maybe_yard.gd")

## The circus tank and the Olympus crawl take 1.5 to 1.8 times the yardstick on a PC and 2.03 to 2.27 times
## on GitHub's machines, where the plain tunnels are quicker for their size. So these three get a little more.
const LIMIT: float = 2.4


func _pace(id: String) -> String:
	var yard := Yard.new()
	return await yard._held(func() -> String: return Pace.first(id, yard._load_us, LIMIT))


func test_the_quiet_house_opens_quickly() -> String:
	return await _pace(QuietHouse.ID)


func test_the_circus_tank_opens_quickly() -> String:
	return await _pace(CircusTank.ID)


func test_the_olympus_crawl_opens_quickly() -> String:
	return await _pace(OlympusCrawl.ID)
