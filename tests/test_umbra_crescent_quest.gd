extends RefCounted

const Q := preload("res://scripts/quest/umbra_crescent_quest.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const Solo := preload("res://tests/test_side_case.gd")


func test_like_card_gives_the_area_and_the_thick_card_underestimates() -> String:
	var side: float = Q.tune(Q.ID, "square_cm")
	var area: float = side * side
	var moon: float = Q.tune(Q.ID, "crescent_g")
	var thin: float = Q.tune(Q.ID, "thin_g")
	var thick: float = Q.tune(Q.ID, "thick_g")
	var pots: Array = Q.tune(Q.ID, "pots_cm2")
	if thick <= thin or Q.estimate(true) != moon / thick * area or Q.estimate(false) != moon / thin * area:
		return "The weights did not convert to an area."
	return "" if Q.estimate(true) in pots and Q.estimate(false) in pots and Q.estimate(true) < Q.estimate(false) else "The two sheets should point to different pots."


func test_wrong_sheet_runs_out_then_the_right_pot_finishes() -> String:
	return Solo.lake_solo(Offers._before_moon_paint, Q.spot(), func(farm: Node) -> String:
		var time: float = GameClock.elapsed_days
		var xp: int = farm.lab_xp
		var points: int = QuestEngine.points_of(farm, Solo.HOST)
		var credits: int = farm.credits
		if not ChanceTalk.busy(farm, "imogen") or not farm.side_step(Q.ID, "talk").ok or farm.side_answer(Q.ID, Q.CUT).ok:
			return "Imogen was missing or the crescent was cut before tracing."
		for action: float in [Q.THICK_SQUARE, Q.TRACE, Q.CUT]:
			if not farm.side_answer(Q.ID, action).ok:
				return "The shapes could not be cut in either order."
		for miss: Array in [[Q.estimate(true), "short"], [600.0, "too_much"], [Q.estimate(false), "different"]]:
			farm.side_state[Q.ID].found &= ~Q.HINT
			var reply: Dictionary = farm.side_answer(Q.ID, miss[0])
			time += SideCase.WRONG_DAYS
			if reply.ok or not reply.line.begins_with(Q.line(miss[1])) or not is_equal_approx(GameClock.elapsed_days, time):
				return "A paint miss needed a reason and one hour."
			if farm.side_answer(Q.ID, 600.0).ok or not is_equal_approx(GameClock.elapsed_days, time):
				return "A late pot cost another hour after the thick square was found out."
		if farm.side_answer(Q.ID, Q.THICK_SQUARE).ok or not farm.side_answer(Q.ID, Q.THIN_SQUARE).ok or farm.side_answer(Q.ID, Q.THIN_SQUARE).ok:
			return "Only the other square can be cut once the shapes are weighed."
		if not farm.side_answer(Q.ID, Q.estimate(false)).ok:
			return "The same-card cuts did not finish the paint job."
		return "" if QuestEngine.is_done(farm, Q.ID) and not ChanceTalk.busy(farm, "imogen") \
			and farm.lab_xp == xp + 80 and QuestEngine.points_of(farm, Solo.HOST) == points + 1 and credits == farm.credits else "The paint job was not paid once.")


func test_one_cut_shape_survives_a_save() -> String:
	return Solo.lake_solo(Offers._before_moon_paint, Q.spot(), func(farm: Node) -> String:
		farm.side_step(Q.ID, "talk")
		farm.side_answer(Q.ID, Q.TRACE)
		farm.side_answer(Q.ID, Q.CUT)
		return Solo.lake_reload(farm, Q.ID, func(copy: Node) -> String:
			return "" if copy.side_answer(Q.ID, Q.THIN_SQUARE).ok and SideCase.stage_of(copy, Q.ID) == "weigh" else "The crescent was lost on load."))
