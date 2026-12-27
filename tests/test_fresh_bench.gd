extends RefCounted

const GAMES: Array[String] = ["set_the_zero", "hold_the_reading", "fixed_points", "pump_to_points"]
const LEVELS: Array[int] = [7, 8, 18, 30]
const Click: GDScript = preload("res://tests/helpers/click.gd")
const Layout: GDScript = preload("res://tests/test_text_size.gd")


# Means on the original games, in Standard, Relaxed and Sharp order.
const BEFORE: Dictionary = {
	"set_the_zero": [
		[[98.611, 0.0], [98.611, 0.0], [98.722, 0.0], [98.722, 0.0]],
		[[99.333, 0.0], [99.333, 0.0], [99.389, 3.667], [99.5, 14.167]],
		[[97.833, 0.0], [97.944, 0.0], [97.944, 0.0], [98.167, 0.0]],
	],
	"hold_the_reading": [
		[[100.0, 3.5], [100.0, 3.5], [100.0, 3.5], [100.0, 3.5]],
		[[100.0, 7.556], [100.0, 7.556], [100.0, 7.556], [100.0, 7.556]],
		[[99.556, 2.5], [99.556, 2.5], [99.556, 2.5], [99.556, 2.5]],
	],
	"fixed_points": [
		[[98.056, 1.278], [98.111, 3.167], [98.278, 14.167], [98.5, 23.278]],
		[[99.111, 36.111], [99.111, 37.944], [99.222, 46.056], [99.333, 52.278]],
		[[96.611, 0.0], [96.722, 0.0], [97.222, 0.0], [97.556, 0.0]],
	],
	"pump_to_points": [
		[[99.167, 0.0], [99.5, 0.0], [98.444, 0.0], [98.389, 0.0]],
		[[99.611, 0.0], [99.5, 0.0], [99.0, 0.0], [99.389, 0.0]],
		[[98.5, 0.0], [98.111, 0.0], [97.944, 0.0], [98.333, 0.0]],
	],
}


func test_unlocks_and_visit() -> String:
	for id: String in GAMES:
		var last: String = "new"
		for level: int in range(1, 100):
			var open: Array[String] = BenchMoves.choices(id, level)
			var count: int = 1 + int(level >= 8) + int(level >= 18) + int(level >= 30 and id in MinigameScore.BENCH_GAMES)
			if open.size() != count or open[0] != "":
				return "Wrong moves at %d for %s" % [level, id]
			for day: int in 20:
				var move: String = BenchMoves.choose(id, level, 789, "probe", day, last)
				if move not in open or (count > 1 and move == last) or move != BenchMoves.choose(id, level, 789, "probe", day, last):
					return "Locked, repeated or unstable move " + move
				last = move
	if BenchMoves.route(3, "check") != [0, 1, 2, 0] or BenchMoves.route(3, "return") != [0, 1, 2, 1, 0]:
		return "Wrong return trip"
	return ""


func test_quiet_odds() -> String:
	var hits: int = 0
	for world: int in 50:
		for day: int in 200:
			for player: String in ["one", "two", "three", "four"]:
				var quiet: bool = BenchMoves.quiet(world, "hygrometer", day, player)
				if quiet != BenchMoves.quiet(world, "hygrometer", day, player):
					return "A second look rerolled the round"
				hits += int(quiet)
	print("Quiet Needle ", hits, " of 40000")
	return "" if absi(hits - 2000) < 150 else "Quiet Needle odds changed"


func test_surprises() -> String:
	var seen: Array[String] = []
	for i: int in 8:
		var line: String = BenchMoves.surprise()
		if line in seen or line.is_empty():
			return "Repeated surprise"
		seen.append(line)
	return ""


func _game(id: String) -> Control:
	var game: Control = (load("res://ui/minigames/%s.tscn" % id) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	return game


# Watch at 60 Hz. Stop just after crossing, with one to three more frames of delay.
# A careless hand reads at the edge, lets go or forgets to pump.
func _play(game: Control, trial: int, careful: bool) -> int:
	var delay: float = float(1 + trial % 3) / 60.0
	if game is HoldTheReading:
		var hold := game as HoldTheReading
		hold.hold(true)
		for frame: int in 722:
			if hold.stage() == HoldTheReading.Stage.RESULT:
				break
			if frame % (trial % 3 + 1) == 0:
				hold.hold(careful and hold.reading() > hold.bracket())
			hold.advance(1.0 / 60)
		return hold._score
	if game is SetTheZero:
		var zero := game as SetTheZero
		for frame: int in 1200:
			if zero.stage() == SetTheZero.Stage.RESULT:
				break
			var before: float = zero.needle() - zero.target
			zero.advance(1.0 / 60)
			if zero.stuck and careful:
				zero.press()
			if zero._time < 0.26:
				continue
			if (before * (zero.needle() - zero.target) <= 0 if careful else zero.needle() > zero._view() * 0.9):
				zero.advance(delay)
				zero.press()
		return zero._score
	var points := game as BenchGame
	for frame: int in 4200:
		if points.stage() == BenchGame.Stage.RESULT:
			break
		if game is PumpToPoints:
			var pump := game as PumpToPoints
			if careful and pump.pressure() < pump.target() - 0.02:
				pump.press()
			pump.advance(1.0 / 60)
		else:
			var fixed := game as FixedPoints
			var before: float = fixed.reading()
			fixed.advance(1.0 / 60)
			if fixed._time >= 0.26 and (before * fixed.reading() <= 0 if careful else fixed.reading() > 0.4):
				fixed.advance(delay)
				fixed.press()
	return points._score


func _sample(game: Control, level: int, mode: int, careful: bool) -> float:
	var total: int = 0
	for trial: int in 18:
		var share: float = 0.0 if game is HoldTheReading else GameState.effect_share(level)
		game.call("play", share, mode, trial + 797)
		var score: int = _play(game, trial, careful)
		game.call("skip")
		if score < 0:
			return -1000
		total += score
	return total / 18.0


func test_means() -> String:
	var problem: String = ""
	for id: String in GAMES:
		var game: Control = _game(id)
		for mode: int in 3:
			for level: int in LEVELS:
				var old: Array = BEFORE[id][mode][LEVELS.find(level)]
				var scores: Array[float] = []
				var width: float = 0.0
				for move: String in BenchMoves.choices(id, level):
					game.set("move", move)
					var good: float = _sample(game, level, mode, true)
					var bad: float = _sample(game, level, mode, false)
					scores.append(good)
					var half: float = game.call("band" if game is PumpToPoints or game is HoldTheReading else "sweet_half")
					if move == "":
						width = half
					elif half < width:
						problem = "Narrower band for " + move
					if absf(good - old[0]) > 3 or bad - old[1] > 3 or bad < 0 or (move == "" and (absf(good - old[0]) > 0.001 or absf(bad - old[1]) > 0.001)):
						problem = "%s %d %d %s %s became %.2f and %.2f" % [id, mode, level, move, old, good, bad]
						print("Drift ", problem)
				print(id, " ", mode, " ", level, " ", scores)
		game.free()
	return problem


func _quiet_score(game: QuietNeedle, mode: int, trial: int) -> int:
	game.play(0, mode, trial)
	for frame: int in 720:
		game.advance(1.0 / 60)
		if trial >= 0 and game.stage() == BenchGame.Stage.PLAY and game._point > 0 and game._time * game._speed >= QuietNeedle.BEAT:
			game.advance(float(1 + trial % 3) / 60)
			game.press()
		if game.stage() == BenchGame.Stage.RESULT:
			return game._score
	return -1


func test_quiet_timing() -> String:
	var game := QuietNeedle.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	var problem: String = ""
	for mode: int in 3:
		var total: int = 0
		for trial: int in 18:
			total += _quiet_score(game, mode, trial)
		var mean: float = total / 18.0
		print("Quiet mean ", mode, " ", mean)
		for id: String in GAMES:
			for old: Array in BEFORE[id][mode]:
				if mean > old[0] or mean < 80:
					problem = "Quiet timing drifted"
		if _quiet_score(game, mode, -1) != 33:
			problem = "No press should still finish within twelve seconds"
		game.play(0, mode, 87)
		game.advance(0.4)
		game.press()
		game.advance(3)
		if game.point_scores() != [0]:
			problem = "Touching the glass spoils the quiet"
	game.free()
	return problem


func test_zero_moves() -> String:
	var zero := _game(GAMES[0]) as SetTheZero
	var problem: String = ""
	for move: String in ["stick", "both", "warm"]:
		zero.move = move
		zero.play(0, 0, 91)
		zero.advance(0.4)
		zero.press()
		zero.advance(0.5)
		zero.advance(0.35)
		if move == "stick":
			var at: float = zero.needle()
			zero.advance(0.4)
			if not zero.stuck or zero.needle() != at:
				problem = "Missed the marked stop"
			zero.advance(0.6)
			if zero.stuck or zero._score >= 0:
				problem = "Waiting must cost only time"
		elif move == "both":
			var first: float = zero.needle()
			zero.press()
			zero.advance(0.52)
			var last: float = zero.needle()
			zero.press()
			if first >= 0 or last <= 0 or zero._score != SetTheZero.score(zero._coarse_stop, (first + last) / 2, zero.sweet_half()):
				problem = "Lost the midpoint"
		else:
			zero._needle = 0.0
			zero.press()
			if zero.target == 0 or zero._score >= 100:
				problem = "The old center still wins"
		zero.skip()
	zero.free()
	return problem


func test_hold_moves_and_two_inputs() -> String:
	var game := _game(GAMES[1]) as HoldTheReading
	var problem: String = ""
	var event := InputEventAction.new()
	event.action = &"ui_accept"
	for move: String in ["door", "friend", "pair"]:
		game.move = move
		game.play(0, 0, 797)
		var base: float = game.band()
		for first: bool in [false, true]:
			event.pressed = true
			game._input(event)
			game._mouse_hold(true)
			if first:
				game._mouse_hold(false)
			else:
				event.pressed = false
				game._input(event)
			if not game.is_held():
				problem = "One release dropped the other hold"
			game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			if game.is_held():
				problem = "Held after focus loss"
		game.advance(4)
		if move == "friend" and game.band() <= base:
			problem = "Bracket did not breathe"
		if move == "door" and not "OPENING" in game._stage_label.text:
			problem = "No warning before the draft"
		game.advance(2.05)
		var plain: float = HoldTheReading.reading_at(game._wander_s, game._time / 12, game._phases)
		if (move == "door" and game.reading() <= plain) or (move == "pair" and game.reading() >= plain):
			problem = "Reading ignored " + move
		game._bracket = plain - base * 1.04 if move == "friend" else plain
		if move == "friend" and not game.is_inside():
			problem = "Wider band did not count"
		game.skip()
	game.free()
	return problem


func test_return_trip_changes_the_score() -> String:
	var problem: String = ""
	for id: String in ["fixed_points", "pump_to_points"]:
		var game := _game(id) as BenchGame
		for move: String in ["check", "return"]:
			game.move = move
			game.play(0, 0, 797)
			for i: int in game.point_count():
				var last: bool = i == game.point_count() - 1
				if last and not game.route[i] == 0:
					problem = "No return to the low point"
				game._read_point(0 if last and move == "return" else 100, 0.4 if last else 0.0, 0.03)
				if not last:
					game.advance(0.6)
			if game._score >= 100 or game._score <= 0:
				problem = "A missed repeat did not count"
			game.skip()
		game.free()
	return problem


const BenchTest: GDScript = preload("res://tests/test_bench_glitches.gd")


func _prepare() -> void:
	MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
	MinigameSettings.set_careful(true)
	GameState.player_skill_xp[GameState.local_player_id] = {"calibration": GameState.xp_for_level(30)}
	for id: String in GAMES:
		MinigameSettings.mark_practiced(id)


func _day(quiet: bool) -> void:
	for day: int in range(1, 500):
		if BenchMoves.quiet(GameState.world_seed, "hygrometer", day, GameState.local_player_id) == quiet:
			GameClock.elapsed_days = day - 0.6
			return


func test_interrupted_bench_and_missed_quiet_round() -> String:
	return await BenchTest.new()._at_bench(_prepare, func(bench: CalBenchUI) -> String:
		_day(true)
		var count: int = GameState.cal_log.size()
		for result: bool in [false, true]:
			for loaded: bool in [false, true]:
				bench.open()
				if "Quiet" in bench._game_name_label.text:
					return "Today gave away the round"
				bench._on_calibrate_pressed()
				var game: QuietNeedle = bench._quiet
				if not game.visible:
					return "Rare draw changed on reopening"
				if result:
					for i: int in 110:
						if game.stage() != BenchGame.Stage.RESULT:
							game.advance(0.1)
				var old: float = GameClock.elapsed_days
				GameClock.elapsed_days += 1
				bench._on_time_advanced()
				if not game.visible or (game.stage() == BenchGame.Stage.RESULT) != result:
					return "New day replaced the open round"
				GameClock.elapsed_days = old
				if loaded:
					GameState.farm_loaded.emit()
				else:
					bench.close()
				if bench.visible or bench._game_is_up() or GameState.cal_log.size() != count:
					return "Closing the sheet spent a calibration"
		bench.open()
		bench._on_calibrate_pressed()
		var start: float = GameClock.elapsed_days
		var minutes: float = GameState.hygrometer.bench_minutes * GameState.skill_factor("bench_time", GameState.local_player_id)
		for i: int in 110:
			if bench._quiet.stage() != BenchGame.Stage.RESULT:
				bench._quiet.advance(0.1)
		bench._quiet.skip()
		if GameState.cal_log.size() != count + 1 or not is_equal_approx((GameClock.elapsed_days - start) * 1440, minutes):
			return "Missed quiet round lost the calibration or changed its time"
		return "" if "Hold score 33" in bench._result_label.text else "The result did not stand")


func test_large_phone_pause_fault_and_real_close() -> String:
	return await BenchTest.new()._at_bench(_prepare, func(bench: CalBenchUI) -> String:
		_day(false)
		GameState.suspect_units[GameState.hygrometer.calibrated_by] = 1
		var root: Window = bench.get_tree().root
		var scale: float = root.content_scale_factor
		var size: Vector2i = root.content_scale_size
		root.content_scale_factor = 1.25
		root.content_scale_size = Vector2i(1280, 720)
		var hud: FieldPhoneHUD = Layout.HudScene.instantiate()
		root.add_child(hud)
		root.move_child(bench, -1)
		bench.open()
		var count: int = GameState.cal_log.size()
		bench._on_calibrate_pressed()
		var hold: HoldTheReading = bench._hold_game
		await Layout.new()._frames()
		var why: String = Layout.new()._outside(hold)
		if not hold.visible or not "suspect" in bench._aside.text:
			why = "A game hid the suspect standard"
		var key := InputEventKey.new()
		key.pressed = true
		key.keycode = KEY_SPACE
		root.push_input(key, true)
		if not hold.is_held():
			why = "Key missed"
		var paused: bool = GameClock.paused
		GameClock.paused = true
		hold.advance(1)
		GameClock.paused = paused
		if hold._time > 0:
			why = "Time ran while paused"
		Click.on(bench._round_close)
		key.pressed = false
		root.push_input(key, true)
		if bench.visible or hold.is_held() or GameState.cal_log.size() != count:
			why += " CLOSE missed or charged while holding"
		hud.free()
		root.content_scale_factor = scale
		root.content_scale_size = size
		return why)


func test_result_pause_reduced_effects_and_streak() -> String:
	return await BenchTest.new()._at_bench(_prepare, func(bench: CalBenchUI) -> String:
		_day(false)
		for score: int in [80, 95, 96, 60]:
			bench._on_calibrate_pressed()
			var hold: HoldTheReading = bench._hold_game
			hold._score = score
			hold._begin(HoldTheReading.Stage.RESULT)
			bench._process(0.1)
			var fx: Control = bench._result
			if not fx.visible or (score == 96) != (bench._result.lamps >= 3):
				return "Wrong lights for %d" % score
			var paused: bool = GameClock.paused
			GameClock.paused = true
			var at: float = bench._result.progress
			bench._process(0.3)
			GameClock.paused = paused
			if bench._result.progress != at:
				return "Paused result moved"
			GameSettings.set_reduced_effects(true)
			bench._process(0.01)
			if bench._result.progress != 1.0:
				return "Result still moving"
			GameSettings.set_reduced_effects(false)
			hold.skip()
			bench._on_row_picked(bench._ids.find("hygrometer"))
		if bench._streak != 0:
			return "Good did not end the streak"
		bench.open()
		return "" if bench._streak == 0 else "Saved streak")
