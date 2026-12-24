extends RefCounted

const LEDGE := UmbraLedge.ID
const WAY := UmbraLedge.DOOR


func _trip(start: float = 0.0) -> Dictionary:
	return {"moon": Shuttle.PHOBOS, "ends_at": Shuttle.trip_end(start)}


func test_one_rope() -> String:
	var area := WalkArea.get_area(LEDGE)
	var door := SideRooms.door(WAY)
	if area == null or area.problem() != "" or SideRooms.problem(door) != "":
		return "The shelf and both ends must register"
	if area.allows_pets() or area.needs_suit() or area.has_exit() or SideRooms.way_to_farm(LEDGE) != "":
		return "No pets, hazards or farm exit"
	if area.cell_to_world(area.spawn_cell) != UmbraLedge.START or SideRooms.doors_of(LEDGE).size() != 1:
		return "The moon landing and area disagree"
	for bad: Variant in [null, Vector3.INF, Vector3(35, 0, 0), Vector3(0, 2, 0)]:
		var broken := door.duplicate(true)
		broken.ends[0].spot = bad
		if SideRooms.problem(broken) == "":
			return "Bad deck position accepted"
	return ""


func test_clock() -> String:
	for start: float in [0.0, 5.7, 824.845]:
		var row := _trip(start)
		var begin: float = row.ends_at - 4.0 / 24.0
		var end: float = row.ends_at - 1.0 / 24.0
		if not is_equal_approx((end - begin) * GameClock.DEFAULT_SECONDS_PER_DAY, 90.0):
			return "The chord takes 90 seconds"
		for at: float in [begin - 1e-7, begin, begin + 1e-7, (begin + end) * 0.5, end - 1e-7, end, end + 1e-7]:
			var light := UmbraRing.sample(row, at)
			var dark: bool = at >= begin and at < end
			if not light.active or light.dark != dark or not is_equal_approx(light.lux, 3.0 if dark else 55000.0):
				return "Wrong boundary at %.10f" % at
			if not is_equal_approx(light.phase, clampf((at - begin) * 8.0, 0.0, 1.0)):
				return "Phase at %.10f" % at
			if light.minutes != floori(clampf((at - begin) * 384.0, 0.0, 48.0) + 1e-7):
				return "Counter at %.10f" % at
	for row: Variant in [null, {}, {"moon": "deimos", "ends_at": 0.25}, {"moon": "phobos", "ends_at": 0.25, "expedition": true},
			_trip(2.0), _trip(-1.0), _trip(NAN), _trip(INF), {"moon": "phobos", "ends_at": "0.25"}]:
		if UmbraRing.sample(row, 0.125).active:
			return "Invalid trip %s" % [row]
	return ""
