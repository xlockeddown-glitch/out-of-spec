extends RefCounted
## Slice 1025: what a farm has behind it must not be done again each time a page or a save asks.

const PATH := "user://test_long_farm.save"


## board() as it was: every note from before the first day, on each call.
static func _old_board(seed_value: int, day: int) -> Array[Dictionary]:
	var duration: int = int(GemOrders.data.duration)
	var offsets: Array = GemOrders.data.offsets
	var kinds: Array = GemOrders.data.orders.keys()
	var up: Array[Dictionary] = []
	up.resize(offsets.size())
	for start: int in range(-int(offsets.max()), day + 1):
		for slot: int in offsets.size():
			if posmod(start + int(offsets[slot]), duration) == 0:
				up[slot] = GemOrders._posted(seed_value, slot, kinds[slot], start, up)
	var orders: Array[Dictionary] = []
	for slot: int in up.size():
		var order: Dictionary = up[slot]
		orders.append(order.note.merged({
			"id": "%d/%d" % [slot, order.start], "kind": kinds[slot],
			"days": int(order.start) + duration - day, "bonus": float(GemOrders.data.bonus[kinds[slot]])
		}))
	return orders


func test_the_order_board_is_the_same_as_walking_from_the_first_day() -> String:
	# Forward, the same day again, back, a jump, and another farm in between.
	var days: Array = range(0, 140)
	days.append_array([139, 20, 21, 420, 5, 6])
	for seed_value: int in [1, 77, -913]:
		for day: int in days:
			if GemOrders.board(seed_value, day) != _old_board(seed_value, day):
				return "the board differs for seed %d on day %d" % [seed_value, day]
	for day: int in range(30, 60):
		for seed_value: int in [1, 77]:
			if GemOrders.board(seed_value, day) != _old_board(seed_value, day):
				return "the board differs for seed %d on day %d, taken in turns" % [seed_value, day]
	return ""


func test_the_order_board_does_one_day_of_work_for_a_new_day() -> String:
	GemOrders.board(4321, 900)
	var before: int = GemOrders.posted
	GemOrders.board(4321, 900)
	GemOrders.board(4321, 901)
	var done: int = GemOrders.posted - before
	return "" if done <= GemOrders.data.offsets.size() else "a new day on day 901 put up %d notes" % done


func test_a_second_save_does_not_unpack_the_first() -> String:
	GameState.new_farm()
	var problem: String = SaveGame.write(PATH)
	if problem != "":
		return problem
	var before: int = SaveGame.unpacked
	problem = SaveGame.write(PATH)
	if problem != "" or SaveGame.unpacked != before:
		return "the second save unpacked the farm again (%d) %s" % [SaveGame.unpacked - before, problem]
	if not SaveGame.read_file(PATH + ".bak").has("data"):
		return "the save before was not kept as the backup"
	# A file changed under the game is still read, and set aside when it can't be.
	var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("not a farm")
	file.close()
	DirAccess.remove_absolute(PATH + ".unreadable")
	problem = SaveGame.write(PATH)
	var kept: bool = FileAccess.file_exists(PATH + ".unreadable") and SaveGame.read_file(PATH + ".bak").has("data")
	for extra: String in ["", ".bak", ".unreadable"]:
		DirAccess.remove_absolute(PATH + extra)
	return "" if problem == "" and kept else "a damaged save was not set aside: " + problem


func test_the_reliability_page_counts_each_instrument_by_its_own_records() -> String:
	GameState.new_farm()
	var ids: Array = GameState.unit_ids()
	for i: int in 60:
		GameState.cal_log.append({ "instrument_id": str(ids[i % 3]), "mpe": 5.0, "as_found": float(i % 7), "as_found_in_tolerance": i % 7 <= 5,
			"days_in_service": 1 + i % 5, "day": i, "due_day": i + 5, "on_time": i % 4 != 0, "half_run": true, "interval_evidence": true,
			"interval_days": 7, "previous_interval_days": 5, "traceable": true, "result": CalUncertainty.PASS })
	var rows: Array = ReliabilityUI.page(GameState)["sections"][0]["rows"]
	var problem: String = "" if rows.size() == ids.size() else "a row for each instrument"
	var counted: int = 0
	for id: String in ids:
		var sensor: DriftingSensor = GameState.get_sensor(id)
		var want: Dictionary = Reliability.of(GameState.cal_log, id, sensor.cal_interval_days, sensor.due_by_distance)
		counted += int(want.count)
		for row: Dictionary in rows:
			if str(row["cells"][0]).trim_suffix(" *") == GameState.instrument_name(id):
				if row["cells"][2] != ReliabilityUI._count(want["passed"], want["count"]):
					problem = "%s reads %s, and its records say %d of %d" % [id, row["cells"][2], want["passed"], want["count"]]
	GameState.new_farm()
	return problem if counted > 0 else "no record was counted"
