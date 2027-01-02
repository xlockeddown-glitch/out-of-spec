extends RefCounted

const Q := preload("res://scripts/quest/lake_overflow_quest.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const Solo := preload("res://tests/test_side_case.gd")


func test_the_one_float_with_spare_lift_and_the_short_tub() -> String:
	var specs: Array = Q.tune(Q.ID, "floats")
	var load: float = Q.tune(Q.ID, "load_kg")
	var lift: float = Q.tune(Q.ID, "kg_per_liter")
	var best: Array[int] = []
	for i: int in specs.size():
		var spare: float = float(specs[i].liters) * lift - float(specs[i].kg)
		if not is_equal_approx(Q.capacity(i), spare):
			return "The mass of float %d was counted incorrectly." % i
		if spare > load:
			best.append(i)
	if best != [0] or specs[2].liters <= specs[0].liters:
		return "The largest float should fail and the blue float should hold."
	return "" if is_equal_approx(Q.jug(0, false), float(specs[0].liters) - float(Q.tune(Q.ID, "short_liters"))) else "The low tub gave a full reading."


func _test_float(farm: Node, index: int) -> Dictionary:
	if not farm.side_answer(Q.ID, Q.SELECT + index).ok or not farm.side_read(Q.ID, Q.HOLD_READ).ok:
		return {"ok": false, "line": "The float could not be held under."}
	return farm.side_answer(Q.ID, Q.JUG)


func test_fill_hold_read_sink_recover_and_finish() -> String:
	return Solo.lake_solo(Offers._before_sunken_lamp, PuckerCase.ODILE_AT, func(farm: Node) -> String:
		var before: float = GameClock.elapsed_days
		var xp: int = farm.lab_xp
		var points: int = QuestEngine.points_of(farm, Solo.HOST)
		var credits: int = farm.credits
		if not farm.side_step(Q.ID, "talk").ok or farm.side_answer(Q.ID, Q.JUG).ok:
			return "The jug could be read before the water stopped."
		var short: Dictionary = _test_float(farm, 0)
		if not short.ok or not short.line.contains(Q.line("short")) or farm.side_state[Q.ID].found != 0:
			return "A low tub counted toward the measured floats."
		for index: int in Q.FLOATS.size():
			if not farm.side_answer(Q.ID, Q.FILL).ok or not _test_float(farm, index).ok:
				return "A brim-full measure failed."
			if farm.side_answer(Q.ID, Q.SELECT + index).ok:
				return "A measured float could be measured again."
		if SideCase.stage_of(farm, Q.ID) != "cast" or GameClock.elapsed_days != before:
			return "The three tries did not reach the choice free of charge."
		for index: int in [1, 2]:
			var miss: Dictionary = farm.side_answer(Q.ID, Q.THROW + index)
			before += SideCase.WRONG_DAYS
			if miss.ok or not miss.line.contains(Q.line("sink", {"float": Q.line(Q.FLOATS[index])})) \
					or not is_equal_approx(GameClock.elapsed_days, before):
				return "A sinking float needs one hour and a rope."
			if farm.side_answer(Q.ID, Q.THROW).ok or not farm.side_answer(Q.ID, Q.ROPE).ok:
				return "The lake accepted a throw before the lamp was pulled in."
		if not farm.side_answer(Q.ID, Q.THROW).ok or not QuestEngine.is_done(farm, Q.ID):
			return "The blue float should finish the quest."
		return "" if farm.lab_xp == xp + 80 and QuestEngine.points_of(farm, Solo.HOST) == points + 1 and farm.credits == credits else "Wrong reward.")


func test_a_saved_full_jug_can_be_read() -> String:
	return Solo.lake_solo(Offers._before_sunken_lamp, PuckerCase.ODILE_AT, func(farm: Node) -> String:
		farm.side_step(Q.ID, "talk")
		farm.side_answer(Q.ID, Q.FILL)
		farm.side_answer(Q.ID, Q.SELECT)
		farm.side_read(Q.ID, Q.HOLD_READ)
		return Solo.lake_reload(farm, Q.ID, func(copy: Node) -> String:
			var read: Dictionary = copy.side_answer(Q.ID, Q.JUG)
			return "" if read.ok and copy.side_state[Q.ID].found == 1 else "The jug did not survive the load."))
