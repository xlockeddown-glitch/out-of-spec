extends "res://tests/coop_farm.gd"

const HOST: String = GameState.HOST_PLAYER_ID
const LEVELS: Array[int] = [9, 10, 29, 30, 59, 60]


func _levels(farm: GameStateScript, who: String, skill: String, level: int) -> void:
	farm.player_skill_xp = {HOST: {skill: farm.xp_for_level(69 - level)}, who: {skill: farm.xp_for_level(level)}}
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)


func test_vent_trail() -> String:
	return preload("res://tests/test_level_rewards.gd").new()._visit(func(scene: WalkAreaScene, who: String) -> String:
		for level: int in LEVELS:
			GameState.give_skill_xp("navigation", GameState.xp_for_level(level) - GameState.skill_xp("navigation", who), who)
			var scale: float = 2.0 if level >= 60 else 1.5 if level >= 30 else 1.0
			if not is_equal_approx(scene.vent_map.trail_radius(), VentMap.PX * 0.17 * scale):
				return "Wrong trail at %d." % level
		return "", VentMaze.ID)
