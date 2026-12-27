extends RefCounted

const GameStateScript := preload("res://scripts/autoload/GameState.gd")
const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")
const STANDARD: int = MinigameSettings.Mode.STANDARD
const MODES: Array[int] = [STANDARD, MinigameSettings.Mode.RELAXED, MinigameSettings.Mode.SHARP, MinigameSettings.Mode.OFF]


func test_first_ten_levels_and_the_trained_curve() -> String:
	for row: Array in [[0.15, 0.19], [0.50, 0.15], [0.90, 0.11]]:
		var difficulty: float = row[0]
		var last: float = FishingBar.zone_width(1, difficulty)
		if absf(last - row[1]) > 0.01:
			return "First zone at %s is %s." % [difficulty, last]
		for level: int in range(2, 11):
			var width: float = FishingBar.zone_width(level, difficulty)
			if width - last < 0.004:
				return "No visible growth at Fishing %d." % level
			last = width
	for step: int in 21:
		var difficulty: float = step / 20.0
		for level: int in range(30, 100):
			var old: float = minf(0.6, 0.14 + 0.0035 * (level - 1) + 0.2 * (1 - difficulty))
			var width: float = FishingBar.zone_width(level, difficulty)
			if width < old - 0.00001 or width > 0.6 or (level == 30 and width > old + 0.01):
				return "Trained zone at %d and %s is %s, was %s." % [level, difficulty, width, old]
	var first := FishingBar.new(1, 0.15)
	if first.window_time() < 0.18 or FishingBar.new(1, 0.15, null, "easy").width > 0.512:
		return "Check the first sweep and the one-tap mark."
	return ""


func test_old_saved_scores_give_each_new_bonus() -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm._set_up_farm(809)
	var who: String = GameState.HOST_PLAYER_ID
	var book: Dictionary = farm.farm_to_dict()
	var why: String = ""
	for rank: int in 4:
		var score: int = [59, 60, 80, 95][rank]
		book.fishing_poles = {who: {"kind": "own", "color": "fern", "parts": {"rod": score, "drag": score, "rings": score}}}
		if farm.farm_from_dict(book) != "":
			why = "Could not load the old pole."
			break
		var boost: Vector3i = Fishing.bonuses(farm.fishing_poles[who])
		if boost != Vector3i(10, 4, 2) * rank or not FishingUI.valid_bonus({"steady": boost.x, "smooth": boost.y}):
			why = "Wrong percentages for the saved score %d." % score
		var bar := FishingBar.new(1, 0.5, null, "steady", false, STANDARD, boost.x, boost.y)
		if not is_equal_approx(bar.width, 0.15 * (1 + rank * 0.1)) or not is_equal_approx(bar.speed, 1.6 * (1 - rank * 0.04)):
			why = "The bar ignored rank %d." % rank
	farm.free()
	return why


func test_no_upgrade_shortens_a_window() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = 809
	for style: String in FishingBar.STYLES + ["special"]:
		for difficulty: float in [0.0, 0.15, 0.5, 0.75, 0.97, 1.0]:
			for mode: int in MODES:
				var previous: Array[float] = [0.0, 0.0, 0.0, 0.0]
				for level: int in range(1, 100):
					var last: float = 0.0
					for rank: int in 4:
						var bar := FishingBar.new(level, difficulty, rng, style, style == "special", mode, rank * 10, rank * 4)
						var window: float = bar.tightest_window()
						if window < previous[rank] or window < last:
							return "%s mode %d got harder at %d, rank %d." % [style, mode, level, rank]
						if bar.width > (0.98 if bar.off or style == "easy" else 0.94) or bar.width < 0.0:
							return "Lost the cap on " + style
						if not bar.off and (bar.center - bar.width / 2 < -0.00001 or bar.center + bar.width / 2 > 1.00001):
							return "Mark off the track in " + style
						last = window
						previous[rank] = window
		if style != "junk":
			var base := FishingBar.new(10, 0.5, rng, style, style == "special")
			var wide := FishingBar.new(10, 0.5, rng, style, style == "special", MinigameSettings.Mode.RELAXED)
			var narrow := FishingBar.new(10, 0.5, rng, style, style == "special", MinigameSettings.Mode.SHARP)
			if wide.width <= base.width or narrow.width >= base.width:
				return "Settings do not change " + style
	return ""


func test_growth_is_shown_before_the_marker_moves() -> String:
	return await StateHelper.new()._with_state(func() -> String:
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		var reduced: bool = GameSettings.reduced_effects()
		var why: String = ""
		for still: bool in [false, true]:
			GameSettings.set_reduced_effects(still)
			var ui: FishingUI = FishingUI.open_fishing(root, "farm_tank")
			ui.set_process(false)
			var bite: Dictionary = {"level": 1, "style": "steady", "special": false, "difficulty": 0.5, "steady": 0}
			ui._begin(bite, STANDARD)
			if ui._grow_left != 0:
				why = "The first cast remembered another screen."
			for upgrade: Dictionary in [{"level": 10}, {"steady": 20}]:
				var old: float = ui._bar.width
				bite.merge(upgrade, true)
				ui._begin(bite, STANDARD)
				var goal: float = ui._bar.width
				var expected: String = "Bar size: %s %%   Fishing 10, rod +%d %%" % [SP811.number(goal * 100.0, 1), bite.steady]
				if not ui._size_line.visible or ui._size_line.text != expected or goal <= old:
					why = "Misleading size: " + ui._size_line.text
				if still:
					if ui._grow_left != 0 or not is_equal_approx(ui._shown_width(), goal):
						why = "Growth moved with reduced effects."
				else:
					if not is_equal_approx(ui._shown_width(), old) or ui._grow_left >= 1:
						why = "Growth did not start at the old size."
					ui._step(0.25, true)
					if ui._shown_width() <= old or ui._shown_width() >= goal:
						why = "No ease between widths."
					ui._step(0.4, false)
					if ui._bar.marker != 0 or ui._bar.time_in_round != 0 or ui._bar.round_index != 0 or not is_equal_approx(ui._shown_width(), goal):
						why = "The marker or round ran during growth."
				ui._step(0.05, false)
				if ui._bar.marker <= 0:
					why = "The marker never started."
			bite.difficulty = 0.15
			ui._begin(bite, STANDARD)
			if ui._grow_left != 0:
				why = "An easier fish counted as an upgrade."
			ui.free()
		GameSettings.set_reduced_effects(reduced)
		return why)
