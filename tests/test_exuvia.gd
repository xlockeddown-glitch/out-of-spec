extends RefCounted
## Silk is webbing: taking a spool leaves no old skin and hides nobody. (Until 2026-12-22 every spool
## came out of a molt.) The true molt, and the skin it leaves, are in test_real_molts.gd.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")


func test_a_spool_leaves_no_old_skin() -> String:
	var saved: float = GameClock.elapsed_days
	var gs: GameStateScript = GameStateScript.new()
	GameClock.elapsed_days = 2.5
	var id: String = String(gs.dome_species_id)
	gs.molt_stage = GameStateScript.MoltStage.MOLTED
	var ready_skin: bool = Molts.skin_shows(gs, id)
	var took: bool = gs.collect_spool()
	var left: bool = Molts.skin_shows(gs, id) or gs.exuvia_until_day != 0
	GameClock.elapsed_days = saved
	gs.free()
	if not took:
		return "A finished web must give a spool."
	return "" if not ready_skin and not left else "Silk never comes with an old skin."


func test_the_ready_line_tells_the_player_to_take_it_from_the_tank() -> String:
	var line: String = GameStateScript._molt_line(1.0, GameStateScript.MoltStage.MOLTED, "")
	if not line.begins_with("SILK READY") or not line.contains("take it from the tank"):
		return "The ready line must tell the player to take it from the tank, got: " + line
	for progress: float in [0.0, 0.5, 0.9]:
		line = GameStateScript._molt_line(progress, GameStateScript._molt_stage_at(progress), "")
		if line.to_upper().contains("MOLT") or not line.begins_with("WEBBING"):
			return "At %.0f %% she webs, and doesn't molt: %s" % [progress * 100.0, line]
	return ""
