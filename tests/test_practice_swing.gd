extends RefCounted
## Tests for the un-scored practice swing before the first real mini-game
## (docs/design/quests_levels_story.md section 7.5).

const SETTINGS_PATH: String = "user://test_practice_swing.cfg"
const ZERO_SCENE: PackedScene = preload("res://ui/minigames/set_the_zero.tscn")
const FIXED_SCENE: PackedScene = preload("res://ui/minigames/fixed_points.tscn")
const TORQUE_SCENE: PackedScene = preload("res://ui/minigames/torque_to_spec.tscn")
const BENCH_SCENE: PackedScene = preload("res://ui/cal_bench_ui.tscn")


func _with_fresh_settings() -> String:
	var kept_path: String = MinigameSettings.path
	MinigameSettings.path = SETTINGS_PATH
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	MinigameSettings._file = null
	return kept_path


func _restore_settings(kept_path: String) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	MinigameSettings.path = kept_path
	MinigameSettings._file = null


func test_practiced_is_tracked_per_game_and_tolerates_garbage() -> String:
	var kept_path: String = _with_fresh_settings()
	var problem: String = ""
	if MinigameSettings.practiced(MinigameScore.SET_THE_ZERO) or MinigameSettings.practiced(MinigameScore.FIXED_POINTS):
		problem = "On a fresh file, no game is marked practiced."
	MinigameSettings.mark_practiced(MinigameScore.SET_THE_ZERO)
	# Reload from disk to verify persistence.
	MinigameSettings._file = null
	if problem == "" and not MinigameSettings.practiced(MinigameScore.SET_THE_ZERO):
		problem = "mark_practiced must persist for that game id."
	if problem == "" and (MinigameSettings.practiced(MinigameScore.FIXED_POINTS)
			or MinigameSettings.practiced(MinigameScore.TORQUE_TO_SPEC)):
		problem = "Marking one game practiced must leave the other games unpracticed."
	# Garbage under "practiced" must be treated as none practiced.
	var cfg := ConfigFile.new()
	cfg.set_value(MinigameSettings.SECTION, "practiced", 12345)
	cfg.save(SETTINGS_PATH)
	MinigameSettings._file = null
	if problem == "" and MinigameSettings.practiced(MinigameScore.SET_THE_ZERO):
		problem = "A wrong-typed practiced value must be read as none practiced."
	cfg.set_value(MinigameSettings.SECTION, "practiced", "not_a_list")
	cfg.save(SETTINGS_PATH)
	MinigameSettings._file = null
	if problem == "" and MinigameSettings.practiced(MinigameScore.SET_THE_ZERO):
		problem = "A string under practiced must be read as none practiced."
	MinigameSettings.mark_practiced(MinigameScore.TORQUE_TO_SPEC)
	MinigameSettings._file = null
	if problem == "" and not MinigameSettings.practiced(MinigameScore.TORQUE_TO_SPEC):
		problem = "mark_practiced must recover cleanly after a garbage value."
	_restore_settings(kept_path)
	return problem


func test_practice_mode_changes_text_only_for_set_the_zero() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var game: SetTheZero = ZERO_SCENE.instantiate()
	root.add_child(game)
	var scores: Array[int] = []
	game.finished.connect(func(s: int) -> void: scores.append(s))
	var problem: String = ""

	# Real run
	game.practice = false
	game.play(0.25, MinigameSettings.Mode.STANDARD, 777, "Steering")
	var real_title: String = (game.get_node("Panel/Content/TitleRow/Title") as Label).text
	game.advance(0.6)
	game.press()
	game.advance(SetTheZero.SETTLE_S + 0.05)
	game.advance(0.55)
	game.press()
	var real_result: String = (game.get_node("%HintLabel") as Label).text
	game.advance(SetTheZero.RESULT_S + 0.05)

	# Practice run with identical seed and inputs
	game.practice = true
	game.play(0.25, MinigameSettings.Mode.STANDARD, 777, "Steering")
	var practice_title: String = (game.get_node("Panel/Content/TitleRow/Title") as Label).text
	if game._subject_label.text != "":
		problem = "The instrument's name is squeezed in beside the long practice title."
	var practice_hint: String = (game.get_node("%HintLabel") as Label).text
	game.advance(0.6)
	game.press()
	game.advance(SetTheZero.SETTLE_S + 0.05)
	game.advance(0.55)
	game.press()
	var practice_result: String = (game.get_node("%HintLabel") as Label).text
	game.advance(SetTheZero.RESULT_S + 0.05)

	if scores.size() != 2 or scores[0] != scores[1]:
		problem = "SetTheZero practice score (%s) must equal real score (%s)." % [scores, scores]
	elif real_title.contains("PRACTICE") or not practice_title.begins_with("PRACTICE: "):
		problem = "SetTheZero title mismatch: real=%s practice=%s" % [real_title, practice_title]
	elif not practice_hint.to_lower().contains("no score"):
		problem = "SetTheZero practice hint must mention no score: %s" % practice_hint
	elif real_result.contains("practice") or not practice_result.to_upper().contains("PRACTICE") or not practice_result.contains("(practice, no score)"):
		problem = "SetTheZero practice result mismatch: %s" % practice_result

	root.remove_child(game)
	game.free()
	return problem


func test_practice_mode_changes_text_only_for_fixed_points() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var game: FixedPoints = FIXED_SCENE.instantiate()
	root.add_child(game)
	var scores: Array[int] = []
	game.finished.connect(func(s: int) -> void: scores.append(s))
	var problem: String = ""

	# Real run
	game.practice = false
	game.play(0.3, MinigameSettings.Mode.STANDARD, 909, "Thermometer")
	var real_title: String = game._title_label.text
	game.advance(0.8)
	game.press()
	game.advance(BenchGame.SETTLE_S + 0.05)
	game.advance(0.7)
	game.press()
	var real_result: String = game._hint_label.text
	game.advance(BenchGame.RESULT_S + 0.05)

	# Practice run with identical seed and inputs
	game.practice = true
	game.play(0.3, MinigameSettings.Mode.STANDARD, 909, "Thermometer")
	var practice_title: String = game._title_label.text
	var practice_hint: String = game._hint_label.text
	game.advance(0.8)
	game.press()
	game.advance(BenchGame.SETTLE_S + 0.05)
	game.advance(0.7)
	game.press()
	var practice_result: String = game._hint_label.text
	game.advance(BenchGame.RESULT_S + 0.05)

	if scores.size() != 2 or scores[0] != scores[1]:
		problem = "FixedPoints practice score must equal real score: %s" % [scores]
	elif real_title.contains("PRACTICE") or not practice_title.begins_with("PRACTICE: "):
		problem = "FixedPoints title mismatch: real=%s practice=%s" % [real_title, practice_title]
	elif not practice_hint.to_lower().contains("no score"):
		problem = "FixedPoints practice hint must mention no score: %s" % practice_hint
	elif real_result.contains("practice") or not practice_result.to_upper().contains("PRACTICE") or not practice_result.contains("(practice, no score)"):
		problem = "FixedPoints practice result mismatch: %s" % practice_result

	root.remove_child(game)
	game.free()
	return problem


func test_practice_mode_changes_text_only_for_torque_to_spec() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var game: TorqueToSpec = TORQUE_SCENE.instantiate()
	root.add_child(game)
	var scores: Array[int] = []
	game.finished.connect(func(s: int) -> void: scores.append(s))
	var problem: String = ""

	# Real run
	game.practice = false
	game.play(0.2, MinigameSettings.Mode.STANDARD, 4242, "Wheels")
	var real_title: String = (game.get_node("Panel/Content/TitleRow/Title") as Label).text
	for i: int in TorqueToSpec.NUTS:
		game.hold(true)
		game.advance(0.9)
		game.hold(false)
		if i < TorqueToSpec.NUTS - 1:
			game.advance(TorqueToSpec.SET_S + 0.05)
	var real_result: String = (game.get_node("%HintLabel") as Label).text
	game.advance(TorqueToSpec.RESULT_S + 0.05)

	# Practice run with identical seed and inputs
	game.practice = true
	game.play(0.2, MinigameSettings.Mode.STANDARD, 4242, "Wheels")
	var practice_title: String = (game.get_node("Panel/Content/TitleRow/Title") as Label).text
	var practice_hint: String = (game.get_node("%HintLabel") as Label).text
	for i: int in TorqueToSpec.NUTS:
		game.hold(true)
		game.advance(0.9)
		game.hold(false)
		if i < TorqueToSpec.NUTS - 1:
			game.advance(TorqueToSpec.SET_S + 0.05)
	var practice_result: String = (game.get_node("%HintLabel") as Label).text
	game.advance(TorqueToSpec.RESULT_S + 0.05)

	if scores.size() != 2 or scores[0] != scores[1]:
		problem = "TorqueToSpec practice score must equal real score: %s" % [scores]
	elif real_title.contains("PRACTICE") or not practice_title.begins_with("PRACTICE: "):
		problem = "TorqueToSpec title mismatch: real=%s practice=%s" % [real_title, practice_title]
	elif not practice_hint.to_lower().contains("no score"):
		problem = "TorqueToSpec practice hint must mention no score: %s" % practice_hint
	elif real_result.contains("practice") or not practice_result.to_upper().contains("PRACTICE") or not practice_result.contains("(practice, no score)"):
		problem = "TorqueToSpec practice result mismatch: %s" % practice_result

	root.remove_child(game)
	game.free()
	return problem


func test_bench_call_site_plays_twice_first_then_once() -> String:
	var kept_path: String = _with_fresh_settings()
	var kept_log: Array[Dictionary] = GameState.cal_log
	var none: Array[Dictionary] = []
	GameState.cal_log = none
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var bench: CalBenchUI = BENCH_SCENE.instantiate()
	root.add_child(bench)
	bench.open(GameState.STEERING_ID)
	var game: SetTheZero = bench.get_node("%ZeroGame")
	var problem: String = ""

	# First play on a fresh machine: practice swing first, then real round.
	var first_scores: Array[int] = []
	var on_finish := func(s: int) -> void: first_scores.append(s)
	game.finished.connect(on_finish)
	bench._on_calibrate_pressed()
	if not game.is_playing() or not game.practice:
		problem = "First call must start in practice mode."
	# Skipping practice skips only practice and opens the real round.
	game.skip()
	if problem == "" and (not game.is_playing() or game.practice or not GameState.cal_log.is_empty()):
		problem = "Skipping practice must open the real round without calibrating yet."
	if problem == "" and not MinigameSettings.practiced(MinigameScore.SET_THE_ZERO):
		problem = "Finishing practice must mark the game practiced."
	game.call("_finish", 96)
	if problem == "" and (first_scores.size() != 2 or GameState.cal_log.size() != 1):
		problem = "First call must play twice (practice + real) and calibrate once: plays=%d log=%d" % [first_scores.size(), GameState.cal_log.size()]

	# Second play (already practiced): plays once only.
	var empty_again: Array[Dictionary] = []
	GameState.cal_log = empty_again
	bench.open(GameState.STEERING_ID)
	var second_scores: Array[int] = []
	game.finished.disconnect(on_finish)
	game.finished.connect(func(s: int) -> void: second_scores.append(s))
	bench._on_calibrate_pressed()
	if problem == "" and (not game.is_playing() or game.practice):
		problem = "Second call must go straight to the real round (not practice)."
	game.call("_finish", 92)
	if problem == "" and (second_scores.size() != 1 or GameState.cal_log.size() != 1):
		problem = "Second call must play once and calibrate once: plays=%d log=%d" % [second_scores.size(), GameState.cal_log.size()]

	bench.close()
	root.remove_child(bench)
	bench.free()
	GameState.cal_log = kept_log
	_restore_settings(kept_path)
	return problem
