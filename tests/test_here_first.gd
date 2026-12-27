extends RefCounted
## The button the player sees, through the window, with the real farm behind it.

const TRACTOR: String = GameState.ROVER
const HOST: String = GameState.HOST_PLAYER_ID
const Errand: GDScript = preload("res://tests/test_earn_tractor.gd")


func test_folded_choices_keep_the_plan_and_exclude_the_pump() -> String:
	return Errand.new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		GameState.rover_grades.clear()
		GameState.rover_fuel[TRACTOR] = 1.0
		GameState.rover_cans[TRACTOR] = RoverFuel.CAN_L
		GameState.wheel_meters = GameState.wheel_service_due_m()
		var choices: Array[Dictionary] = farm.here_actions()
		if choices.size() != 3 or choices[0].verb != "Pour fuel" or choices[1].action != &"wheel_service" or choices[2].verb != "Dip the tank":
			return "Wrong low tank choices %s" % str(choices)
		if choices[0].plan.args != [TRACTOR] or choices[0].plan.action != &"pour_fuel":
			return "The can lost its tank or changed verbs."
		for row: Dictionary in choices:
			if Controls.pad_label(row.action) != "" or row.action not in ActionsMenuUI.farm_actions():
				return "A dedicated button slipped into HERE."
		GameState.at_oirm[GameState.DIPSTICK_ID] = 5
		choices = farm.here_actions()
		return "" if choices.back().get("reason") == "The dipstick is at OIRM until day 5." else "Missing dip refusal.")
