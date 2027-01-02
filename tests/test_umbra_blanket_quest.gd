extends RefCounted

const Q := preload("res://scripts/quest/umbra_blanket_quest.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const Solo := preload("res://tests/test_side_case.gd")


func test_each_layer_halves_light_and_the_gap_sets_the_reading() -> String:
	var bare: float = Q.tune(Q.ID, "bare")
	var gap: float = Q.tune(Q.ID, "gap")
	var target: float = Q.tune(Q.ID, "target")
	for layer: int in 8:
		if not is_equal_approx(Q.reading(layer), maxf(gap, bare / pow(2.0, layer))):
			return "The reading at layer %d did not account for both paths of light." % layer
	var n: int = Q.layers_needed()
	return "" if n == 6 and Q.reading(n) == 4.0 and Q.reading(n, true) < target \
		and Q.reading(n - 1, true) >= target else "The sixth blanket should need the peg."


func test_predict_hang_find_the_gap_and_toggle_the_door() -> String:
	return Solo.lake_solo(Offers._before_noon_nap, UmbraQuests.spot(UmbraQuests.HESTER), func(farm: Node) -> String:
		var start: float = GameClock.elapsed_days
		var xp: int = farm.lab_xp
		var points: int = QuestEngine.points_of(farm, Solo.HOST)
		var credits: int = farm.credits
		if not farm.side_step(Q.ID, "talk").ok:
			return "Hester could not start."
		for i: int in 3:
			if not farm.side_answer(Q.ID, Q.HANG + i).ok:
				return "The first three blankets could not be hung."
			if farm.side_answer(Q.ID, Q.HANG + i).ok or farm.side_state[Q.ID].found & Q.COUNT != i + 1:
				return "One press hung two blankets."
		for guess: Array in [[5.0, 20.0, 10.0], [5.0, 7.0, 6.0]]:
			for i: int in 2:
				var miss: Dictionary = farm.side_answer(Q.ID, guess[i])
				start += SideCase.WRONG_DAYS
				if miss.ok or miss.line == "" or not is_equal_approx(GameClock.elapsed_days, start):
					return "A wrong prediction had no effect."
				farm.side_answer(Q.ID, guess[i])
				if not is_equal_approx(GameClock.elapsed_days, start):
					return "Repeating the same request charged another hour."
			if not farm.side_answer(Q.ID, guess[2]).ok:
				return "A correct prediction was refused."
		for i: int in 3:
			if not farm.side_answer(Q.ID, Q.HANG + 3 + i).ok:
				return "The last three blankets could not be hung."
		if farm.side_answer(Q.ID, Q.PEG).ok or not farm.side_answer(Q.ID, Q.LOOK).ok:
			return "The pole gap could be pegged before it was found."
		if not farm.side_answer(Q.ID, Q.PEG).ok or not QuestEngine.is_done(farm, Q.ID):
			return "Pegging the gap did not finish the job."
		var spot: Vector2 = Q.door_spot()
		farm.walkers_node.out[Solo.HOST] = [spot.x, 0.0, spot.y, 0.0, 0.0]
		if farm.side_answer(Q.ID, Q.CLOSE_DOOR).ok:
			return "A shut door was shut again."
		var opened: Dictionary = farm.side_answer(Q.ID, Q.OPEN_DOOR)
		if not opened.ok or not farm.side_state[Q.ID].found & Q.OPEN:
			return "The blanket door did not open."
		if farm.side_answer(Q.ID, Q.OPEN_DOOR).ok or not farm.side_answer(Q.ID, Q.CLOSE_DOOR).ok or farm.side_state[Q.ID].found & Q.OPEN:
			return "The blanket door did not close."
		return "" if farm.lab_xp == xp + 80 and QuestEngine.points_of(farm, Solo.HOST) == points + 1 \
			and farm.credits == credits and is_equal_approx(GameClock.elapsed_days, start) else "The reward or clock changed again.")


func test_a_save_keeps_the_number_of_blankets() -> String:
	return Solo.lake_solo(Offers._before_noon_nap, UmbraQuests.spot(UmbraQuests.HESTER), func(farm: Node) -> String:
		farm.side_step(Q.ID, "talk")
		for i: int in 3:
			farm.side_answer(Q.ID, Q.HANG + i)
		return Solo.lake_reload(farm, Q.ID, func(copy: Node) -> String:
			return "" if copy.side_answer(Q.ID, 10.0).ok and SideCase.stage_of(copy, Q.ID) == "count" else "Could not predict after loading."))
