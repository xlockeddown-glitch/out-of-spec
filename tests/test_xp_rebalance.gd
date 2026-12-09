extends RefCounted
## Rebalanced quest XP rewards for cold_calibration and window_dressing.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")


func _rewards(quest_id: StringName) -> Dictionary:
	return DataManager._records[&"quests"]["quests"][quest_id]["rewards"]


func _level_step_xp(from_level: int, to_level: int) -> int:
	var gs: GameStateScript = GameStateScript.new()
	var step_xp: int = gs.xp_for_level(to_level) - gs.xp_for_level(from_level)
	gs.free()
	return step_xp


func test_rebalanced_quest_rewards() -> String:
	var cold_xp: int = int(_rewards(&"cold_calibration").get("xp_calibration", -1))
	if cold_xp != 400:
		return "cold_calibration xp_calibration expected 400, got %d." % cold_xp
	var window_xp: int = int(_rewards(&"window_dressing").get("lab_xp", -1))
	if window_xp != 200:
		return "window_dressing lab_xp expected 200, got %d." % window_xp
	return ""


func test_window_dressing_lab_xp_ratio_to_level_12_to_13() -> String:
	var xp: int = int(_rewards(&"window_dressing").get("lab_xp", 0))
	var step_xp: int = _level_step_xp(12, 13)
	if step_xp <= 0:
		return "window_dressing level 12->13 XP step must be positive, got %d." % step_xp
	var ratio: float = float(xp) / float(step_xp)
	if ratio < 1.0 or ratio > 1.5:
		return "window_dressing lab_xp ratio %.3f (%d / %d) is outside [1.0, 1.5]." % [ratio, xp, step_xp]
	return ""


func test_cold_calibration_xp_ratio_to_level_20_to_21() -> String:
	var xp: int = int(_rewards(&"cold_calibration").get("xp_calibration", 0))
	var step_xp: int = _level_step_xp(20, 21)
	if step_xp <= 0:
		return "cold_calibration level 20->21 XP step must be positive, got %d." % step_xp
	var ratio: float = float(xp) / float(step_xp)
	if ratio < 1.0 or ratio > 1.5:
		return "cold_calibration xp_calibration ratio %.3f (%d / %d) is outside [1.0, 1.5]." % [ratio, xp, step_xp]
	return ""
