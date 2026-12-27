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


func _bite(change: Dictionary = {}) -> Dictionary:
	return {"level": 1, "style": "steady", "special": false, "difficulty": 0.5, "steady": 0}.merged(change, true)


## A panel as the bank opens it, with this bite on the line.
func _panel(bite: Dictionary, mode: int = STANDARD) -> FishingUI:
	var ui: FishingUI = FishingUI.open_fishing((Engine.get_main_loop() as SceneTree).root, "farm_tank")
	ui.set_process(false)
	ui._begin(bite, mode)
	return ui


## One cast that is seen and closed. True when its mark grew.
func _cast(bite: Dictionary, mode: int = STANDARD) -> bool:
	var ui: FishingUI = _panel(bite, mode)
	var grew: bool = ui._grow_left > 0
	ui._step(0.05, false)
	ui.free()
	return grew


## Runs `body` on a new farm that no player has fished on, with effects on.
func _fresh(body: Callable) -> String:
	return await StateHelper.new()._with_state(func() -> String:
		var reduced: bool = GameSettings.reduced_effects()
		GameSettings.set_reduced_effects(false)
		GameState.new_farm()
		FishingUI._forget_seen()
		var why: String = await body.call()
		FishingUI._forget_seen()
		GameSettings.set_reduced_effects(reduced)
		return why)


func test_growth_is_shown_before_the_marker_moves() -> String:
	return await _fresh(func() -> String:
		for still: bool in [false, true]:
			GameSettings.set_reduced_effects(still)
			FishingUI._forget_seen()
			var bite: Dictionary = _bite()
			if _cast(bite):
				return "The first cast had nothing to grow from."
			var old: float = FishingBar.new(1, 0.5).width
			for upgrade: Dictionary in [{"level": 10}, {"steady": 20}]:
				# Closed, upgraded at the bench or by a catch, and opened again.
				bite.merge(upgrade, true)
				var ui: FishingUI = _panel(bite)
				var goal: float = ui._bar.width
				var why: String = ""
				var expected: String = "Bar size: %s %%   Fishing 10, rod +%d %%" % [SP811.number(goal * 100.0, 1), bite.steady]
				if not ui._size_line.visible or ui._size_line.text != expected or goal <= old:
					why = "Misleading size: " + ui._size_line.text
				if still:
					if ui._grow_left != 0 or not is_equal_approx(ui._shown_width(), goal):
						why = "Growth moved with reduced effects."
				else:
					if not is_equal_approx(ui._shown_width(), old) or ui._grow_left <= 0 or ui._grow_left >= 1:
						why = "A new panel did not start at the old size."
					ui._step(0.25, false)
					if ui._shown_width() <= old or ui._shown_width() >= goal:
						why = "No ease between widths."
					ui._step(0.4, false)
					if ui._bar.marker != 0 or ui._bar.time_in_round != 0 or ui._bar.round_index != 0 or not is_equal_approx(ui._shown_width(), goal):
						why = "The marker or round ran during growth."
				ui._step(0.05, false)
				if ui._bar.marker <= 0:
					why = "The marker never started."
				# Casting again in the same panel shows nothing twice.
				ui._begin(bite, STANDARD)
				if ui._grow_left != 0:
					why = "The same growth played twice."
				ui.free()
				if why != "":
					return why
				old = goal
			if _cast(_bite({"level": 10, "steady": 20, "difficulty": 0.15})):
				return "An easier fish counted as an upgrade."
		return "")


func test_only_a_shown_bar_uses_up_the_growth() -> String:
	return await _fresh(func() -> String:
		_cast(_bite())
		if _cast(_bite({"steady": 10, "style": "junk"})) or _cast(_bite({"steady": 10}), MinigameSettings.Mode.OFF):
			return "Growth without a mark."
		if not _cast(_bite({"steady": 10})):
			return "Junk or Off used up the growth."
		if _cast(_bite({"steady": 10})):
			return "The growth played twice."
		# A mark at its cap in both sizes shows nothing either.
		var capped: Dictionary = {"style": "easy", "difficulty": 0.0, "level": 99}
		_cast(_bite(capped.merged({"steady": 20})), MinigameSettings.Mode.RELAXED)
		if _cast(_bite(capped.merged({"steady": 30})), MinigameSettings.Mode.RELAXED):
			return "A capped mark grew."
		return "" if _cast(_bite({"level": 99, "steady": 30})) else "A capped mark used up the growth.")


func test_a_special_fight_hints_and_then_grows() -> String:
	return await _fresh(func() -> String:
		_cast(_bite())
		var rare: Dictionary = _bite({"steady": 20, "special": true})
		var ui: FishingUI = _panel(rare)
		ui._step(1.0, false)
		var waits: bool = ui._bar.hint_left > 0 and is_equal_approx(ui._grow_left, FishingBar.GROW_SECONDS)
		ui.free()
		if not waits:
			return "The mark grew under the hint."
		# Closed during the hint: that growth was never seen.
		ui = _panel(rare)
		ui._step(1.5, false)
		var why: String = ""
		if ui._bar.hint_left > 0 or not is_equal_approx(ui._grow_left, FishingBar.GROW_SECONDS):
			why = "No growth after the hint."
		ui._step(0.3, true)
		if ui._grow_left <= 0 or ui._bar.reeling:
			why = "The fight did not wait for the mark."
		ui._step(0.3, false)
		ui._step(0.1, false)
		if not ui._bar.reeling:
			why = "The early press did not start the reel."
		ui.free()
		return why)


func test_a_press_or_hold_during_growth_counts() -> String:
	return await _fresh(func() -> String:
		for hold: bool in [false, true]:
			FishingUI._forget_seen()
			_cast(_bite())
			var ui: FishingUI = _panel(_bite({"level": 10, "style": "long"}))
			ui._skip_input = false
			var why: String = ""
			# The player's own path: one press event, and the release of a tap right after it.
			ui._pressed = true
			ui._process(0.2)
			ui._released = not hold
			ui._process(0.2)
			if ui._bar.reeling or ui._bar.time_in_round != 0:
				why = "The reel ran during growth."
			ui._process(0.2)
			ui._process(0.1)
			ui._process(0.3)
			if not ui._bar.reeling or ui._bar.round_index != 0:
				why = "The %s was dropped." % ("hold" if hold else "tap")
			if hold:
				ui._released = true
				ui._process(0.1)
				if ui._bar.round_index != 1:
					why = "Letting go did not stop the reel."
			ui.free()
			if why != "":
				return why
		_cast(_bite())
		var next: FishingUI = _panel(_bite({"level": 20, "style": "long"}))
		next._step(0.2, true)
		next._begin(_bite({"level": 20, "style": "long"}), STANDARD)
		next._step(0.02, false)
		var carried: bool = next._bar.reeling
		next.free()
		return "A press went over to the next cast." if carried else "")


func test_a_press_during_growth_never_costs_a_sweep() -> String:
	return await _fresh(func() -> String:
		for style: String in ["steady", "easy", "turner", "double"]:
			FishingUI._forget_seen()
			_cast(_bite())
			var ui: FishingUI = _panel(_bite({"level": 10, "style": style}))
			ui._skip_input = false
			for i: int in 6:
				ui._pressed = true
				ui._process(0.1)
			var why: String = "" if ui._grow_left == 0 and ui._bar.marker == 0 else "The mark did not grow first."
			for i: int in 3:
				ui._process(0.016)
			if ui._bar.round_index != 0 or ui._bar.finished or ui._bar.marker <= 0:
				why = "An early press ended the first round of " + style
			# The same mark can still be hit with a new press.
			for i: int in 300:
				if ui._bar.press_quality() > 0.3:
					break
				ui._process(0.01)
			ui._pressed = true
			ui._process(0.001)
			if ui._bar.qualities.size() != 1 or ui._bar.qualities[0] <= 0:
				why = "No fresh press on " + style
			ui.free()
			if why != "":
				return why
		return "")


## A guest opens the log or the bag while the host is still answering the cast: the bar starts behind it.
func test_growth_behind_a_page_is_kept_for_the_next_cast() -> String:
	var remote: Callable = FarmCommands.remote
	var why: String = await _fresh(func() -> String:
		var tree: SceneTree = Engine.get_main_loop()
		for page_name: String in ["log", "bag"]:
			for peek: bool in [false, true]:
				var case: String = "%s, closed %s: " % [page_name, "midway" if peek else "late"]
				FishingUI._forget_seen()
				_cast(_bite())
				var line: Dictionary = {"waits": true}
				FarmCommands.remote = func(action: StringName, _arguments: Array) -> Variant:
					if action != &"fish_bite":
						return FarmCommands.refusal(action, "")
					while line.waits:
						await tree.process_frame
					return _bite({"ok": true, "hot": false, "smooth": 0, "level": 10})
				FarmCommands.guest = true
				var ui: FishingUI = FishingUI.open_fishing(tree.root, "farm_tank")
				ui.set_process(false)
				ui._watch_spot = false
				if page_name == "log":
					ui._open_log()
				else:
					ui._go_to(FishingUI.open_bag(tree.root))
				var page: FishingUI = ui._over
				var early: bool = ui._playing
				line.waits = false
				for i: int in 3:
					await tree.process_frame
				FarmCommands.guest = false
				var problem: String = ""
				if early or not ui._playing or ui._grow_left <= 0 or not is_instance_valid(page):
					problem = "The bite did not land behind the page."
				else:
					ui._process(0.3)
					if not peek:
						ui._process(0.3)
						ui._process(0.1)
						if ui._bar.time_in_round <= 0:
							problem = "The time stood still."
					page.close()
					for i: int in 2:
						await tree.process_frame
					if ui._over != null:
						problem = "The page stayed."
					ui._process(0.05)
				ui.free()
				if problem == "" and _cast(_bite({"level": 10})) == peek:
					problem = "Growth the player saw came back." if peek else "Growth nobody saw was used up."
				if problem != "":
					return case + problem
		return "")
	FarmCommands.remote = remote
	return why


func test_the_limit_allows_for_the_growth() -> String:
	for row: Array in [["easy", 6.0], ["double", 6.0], ["steady", 18.0], ["turner", 18.0], ["long", 18.0], ["special", 19.5]]:
		var rare: bool = row[0] == "special"
		var spare: float = FishingBar.deadline({"style": "steady" if rare else row[0], "special": rare}) / 1000.0 - row[1]
		if not is_equal_approx(spare, 2.0 + FishingBar.GROW_SECONDS):
			return "%s leaves %s s for the growth and the lag." % [row[0], spare]
	return ""


func test_each_farm_and_player_has_its_own_last_bar() -> String:
	return await _fresh(func() -> String:
		var me: String = GameState.local_player_id
		_cast(_bite())
		GameState.local_player_id = "guest_809"
		var other: bool = _cast(_bite({"level": 10}))
		GameState.local_player_id = me
		if other or not _cast(_bite({"level": 10})):
			return "Players share one last bar."
		# Another farm has its own, without a load that forgets them all.
		_cast(_bite())
		var world: int = GameState.world_seed
		GameState.world_seed = world + 1
		other = _cast(_bite({"level": 10}))
		GameState.world_seed = world
		if other or not _cast(_bite({"level": 10})):
			return "Farms share one last bar."
		var saved: Dictionary = GameState.farm_to_dict()
		var problem: String = GameState.farm_from_dict(saved)
		if problem != "" or not FishingUI._seen.is_empty():
			return "A loaded farm kept the last bar. " + problem
		return "" if not _cast(_bite({"level": 20})) else "The first cast on a loaded farm grew.")
