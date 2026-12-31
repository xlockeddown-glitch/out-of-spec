extends RefCounted

const GAMES: Array[String] = ["set_the_zero", "hold_the_reading", "fixed_points", "pump_to_points"]
const LEVELS: Array[int] = [7, 8, 18, 30]
const Click: GDScript = preload("res://tests/helpers/click.gd")
const GamesTest: GDScript = preload("res://tests/test_bench_games.gd")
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
# `old_way` plays as if the round had no move.
func _play(game: Control, trial: int, careful: bool, old_way: bool = false) -> int:
	var delay: float = float(1 + trial % 3) / 60.0
	if game is HoldTheReading:
		var hold := game as HoldTheReading
		hold.hold(true)
		for frame: int in 722:
			if hold.stage() == HoldTheReading.Stage.RESULT:
				break
			if careful and not old_way and hold.is_dozing():
				# One hold, begun after the nod.
				if hold._wake_s == 0.0:
					hold.hold(false)
				hold.hold(true)
			elif frame % (trial % 3 + 1) == 0:
				var plain: float = HoldTheReading.reading_at(hold._wander_s, hold._time / HoldTheReading.RUN_S, hold._phases)
				hold.hold(careful and (plain if old_way else hold.reading()) > hold.bracket())
			hold.advance(1.0 / 60)
		return hold._score
	if game is SetTheZero:
		var zero := game as SetTheZero
		for frame: int in 1200:
			if zero.stage() == SetTheZero.Stage.RESULT:
				break
			if old_way and zero.stage() == SetTheZero.Stage.FINE:
				return _old_zero(zero, delay)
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


# The old hands: the second press comes when the old sweep would cross zero. For
# "both" the second leg gets the same time as the first.
func _old_zero(zero: SetTheZero, delay: float) -> int:
	match zero.move:
		"stick":
			while not zero.stuck:
				zero.advance(1.0 / 60)
			zero.press()
			zero.advance((0.65 - SetTheZero.STICK_S) / zero._speed + delay)
		"both":
			# A steady hand that is early by the same time on both legs.
			for leg: int in 2:
				while zero.stage() != SetTheZero.Stage.FINE:
					zero.advance(1.0 / 60)
				zero.advance(0.35 / zero._speed)
				if leg == 0:
					zero.press()
		"warm":
			var before: float = zero.needle()
			while zero._time < 0.26 or before * zero.needle() > 0:
				before = zero.needle()
				zero.advance(1.0 / 60)
	zero.press()
	return zero._score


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


func _quiet_score(game: QuietNeedle, mode: int, trial: int, skip_point: int = -1) -> int:
	game.play(0, mode, trial)
	for frame: int in 720:
		game.advance(1.0 / 60)
		if trial >= 0 and game.stage() == BenchGame.Stage.PLAY and game._point != skip_point and game.offset_at(game._time * game._speed) >= 0:
			game.advance(float(1 + trial % 3) / 60)
			game.press()
		if game.stage() == BenchGame.Stage.RESULT:
			return game._score
	return -1


func test_quiet_timing() -> String:
	var game: QuietNeedle = QuietNeedle.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	# These trials run without audio frames. Keep them from piling up hum playbacks.
	game._hum.stream = null
	var problem: String = ""
	var rhythms: Dictionary = {}
	var pauses: int = 0
	for mode: int in 3:
		var total: int = 0
		for trial: int in 200:
			var score: int = _quiet_score(game, mode, trial)
			total += score
			if score < 75:
				problem = "Seed %d can't be won in mode %d: %d" % [trial, mode, score]
			for point: int in 3:
				game.play(0, mode, trial)
				var missed: int = _quiet_score(game, mode, trial, point)
				if game.point_scores()[point] != 0 or missed >= score:
					problem = "Step %d is free" % (point + 1)
				if trial > 20:
					break
			game.play(0, mode, trial)
			rhythms[snappedf(game._beat, 0.01)] = true
			pauses += int(game._pause > 0)
			game.skip()
		var mean: float = total / 200.0
		print("Quiet mean ", mode, " ", mean)
		for id: String in GAMES:
			for old: Array in BEFORE[id][mode]:
				if mean > old[0] or mean < 80:
					problem = "Quiet timing drifted: %.2f" % mean
		if _quiet_score(game, mode, -1) != 0:
			problem = "No press at all must lose, within twelve seconds"
	if rhythms.size() < 20 or pauses < 150 or pauses > 450:
		problem = "The rhythm does not vary: %d beats, %d pauses" % [rhythms.size(), pauses]
	game.free()
	return problem


func test_zero_moves() -> String:
	var zero := _game(GAMES[0]) as SetTheZero
	var problem: String = ""
	zero.move = "warm"
	zero.play(0, 0, 91)
	zero.advance(0.4)
	zero.press()
	zero.advance(0.5)
	zero.advance(0.35)
	zero._needle = 0.0
	zero.press()
	if zero.target == 0 or zero._score >= 100:
		problem = "The old center still wins"
	# Freed lightly, freed by a hard knock, and left to come free, then stopped at zero.
	zero.move = "stick"
	var scores: Array[int] = []
	var paces: Array[float] = []
	for wait: float in [0.1, 0.6, 1.1]:
		zero.play(0, 0, 91)
		zero.advance(0.4)
		zero.press()
		zero.advance(0.5)
		zero.advance(0.3)
		var at: float = zero.needle()
		if not zero.stuck or zero._stage_label.text != "TAP THE GLASS LIGHTLY":
			problem = "Missed the marked stop"
		zero.advance(wait)
		if wait < 1.0:
			if zero.needle() != at:
				problem = "The stuck needle moved"
			zero.press()
		if zero.stuck or zero._score >= 0:
			problem = "The needle is not free"
		zero.advance(0.3)
		if absf(zero.needle() - at) < 0.001:
			problem = "Came free where it stuck"
		zero._needle = 0.0
		zero.press()
		scores.append(zero._score)
		paces.append(zero._fine_period)
	if scores != [100, 100 - SetTheZero.KNOCK_COST, 100] or paces[0] <= paces[1] or paces[1] != paces[2] or paces[0] > SetTheZero.FINE_PERIOD_S:
		problem = "Tap, knock and wait: %s at %s" % [scores, paces]
	zero.free()
	return problem


# The same press times in both legs: what cancels is timing, not a wrong reading.
func test_equal_times_in_both_legs_do_not_cancel() -> String:
	var zero := _game(GAMES[0]) as SetTheZero
	zero.move = "both"
	var problem: String = ""
	var early: int = 0
	var far: float = 0.0
	var phases: Dictionary = {}
	for motion_seed: int in 200:
		for at: float in [0.3, 0.4, 0.9, 1.05]:
			zero.play(0, 0, motion_seed)
			zero._coarse_stop = 0.5
			zero._begin(SetTheZero.Stage.FINE)
			zero.advance(at)
			var first: float = zero.needle()
			zero.press()
			zero.advance(at)
			var second: float = zero.needle()
			zero.press()
			far += maxf(absf(first), absf(second)) / 800
			if zero._score != SetTheZero.both_score(0.5, first, second, zero.sweet_half()):
				problem = "The round does not use the legs"
			# One lucky leg and one miss are worth 60, as in two ordinary rounds.
			if zero._score > 60:
				problem = "Seed %d: %.3f and %.3f scored %d" % [motion_seed, first, second, zero._score]
			early = maxi(early, zero._score)
		phases["%.3f %.3f" % [zero._return_phase, zero._return_period]] = true
		zero.skip()
	print("Equal times, best score ", early, ", mean error ", far)
	if phases.size() < 190:
		problem = "The way back does not follow the seed"
	# Two big opposite errors, and two good readings.
	if SetTheZero.both_score(0.5, -0.3, 0.3, 0.03) > 25 or SetTheZero.both_score(0.5, -0.01, 0.01, 0.03) < 95:
		problem = "The legs' own errors do not count"
	# Never better than the same two stops in ordinary rounds.
	for first: float in [-0.12, -0.06, -0.03, 0.0, 0.03, 0.06, 0.12]:
		for second: float in [-0.12, -0.06, -0.03, 0.0, 0.03, 0.06, 0.12]:
			var plain: float = (SetTheZero.score(0.5, first, 0.03) + SetTheZero.score(0.5, second, 0.03)) / 2.0
			if SetTheZero.both_score(0.5, first, second, 0.03) > plain:
				problem = "%.2f and %.2f beat two ordinary stops" % [first, second]
	zero.free()
	return problem


# Each move must pay less when it is played as if it were not there.
func test_each_move_changes_the_score() -> String:
	var problem: String = ""
	for id: String in GAMES.slice(0, 2):
		var game: Control = _game(id)
		for move: String in BenchMoves.choices(id, 30).slice(1):
			game.set("move", move)
			var now: int = 0
			var old: int = 0
			for trial: int in 40:
				game.call("play", 0.0, 0, trial)
				now += _play(game, trial, true)
				game.call("skip")
				game.call("play", 0.0, 0, trial)
				old += _play(game, trial, true, true)
				game.call("skip")
			print("Old way ", id, " ", move, " ", now / 40.0, " ", old / 40.0)
			if old > now - 40:
				problem = "%s %s: %.1f, the old way %.1f" % [id, move, now / 40.0, old / 40.0]
		game.free()
	return problem


func test_every_round_can_be_won() -> String:
	var problem: String = ""
	for id: String in GAMES:
		var game: Control = _game(id)
		for move: String in BenchMoves.choices(id, 30):
			game.set("move", move)
			var worst: int = 100
			for motion_seed: int in 210:
				game.call("play", 0.0, motion_seed % 3, motion_seed)
				worst = mini(worst, _play(game, motion_seed, true))
				game.call("skip")
			print("Worst ", id, " ", move, " ", worst)
			if worst < 75:
				problem = "%s %s has a round worth only %d" % [id, move, worst]
		game.free()
	return problem


# The repeat is read on the side of the first reading, then on the other side.
func test_check_offsets_through_the_real_round() -> String:
	var problem: String = ""
	for id: String in ["fixed_points", "pump_to_points"]:
		var game := _game(id) as BenchGame
		game.move = "check"
		var scores: Array[int] = []
		for last_side: float in [1.0, -1.0]:
			game.play(0, 0, 797)
			while game.stage() != BenchGame.Stage.RESULT:
				if game.stage() != BenchGame.Stage.PLAY:
					game.advance(1.0 / 60)
					continue
				var side: float = 0.9 if game._point == 0 else last_side * 0.9 if game._point == game.point_count() - 1 else 0.0
				if game is FixedPoints and side != 0:
					side = 2.0 if game._point == 0 else last_side * 0.5
				if game is PumpToPoints:
					var pump := game as PumpToPoints
					pump._pressure = pump.target() + side * pump.band() + PumpToPoints.LEAK_PER_S / 60
					pump.advance(1.0 / 60)
				else:
					var fixed := game as FixedPoints
					fixed.advance(1.0 / 960)
					if fixed._time > 0.26 and absf(fixed.reading() - side * fixed.sweet_half()) < 0.004:
						fixed.press()
			scores.append(game.point_scores().back())
			game.skip()
		print("Repeat ", id, " ", scores)
		if scores[0] < 96 or scores[1] > (96 if game is PumpToPoints else 94):
			problem = "%s: the repeat scored %s" % [id, scores]
		game.free()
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
			if first:
				# The mouse leaves with the key still down.
				game._mouse_hold(true)
				game.notification(Node.NOTIFICATION_WM_MOUSE_EXIT)
				if not game.is_held():
					problem = "The mouse took the key along"
			else:
				game.notification(Node.NOTIFICATION_WM_MOUSE_EXIT)
				if game.is_held():
					problem = "Held by a mouse that left"
				game._mouse_hold(true)
			game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			if game.is_held():
				problem = "Held after focus loss"
		game.advance(4)
		if move == "friend" and game.band() != base:
			problem = "The friend made the round easier"
		if move == "door" and not "OPENING" in game._stage_label.text:
			problem = "No warning before the draft"
		var high: float = game.reading()
		var high_plain: float = HoldTheReading.reading_at(game._wander_s, game._time / 12, game._phases)
		var high_label: String = game._stage_label.text
		if move == "pair" and not "HIGH" in high_label:
			problem = "The pair does not say which half it is"
		game.advance(2.05)
		var plain: float = HoldTheReading.reading_at(game._wander_s, game._time / 12, game._phases)
		if move == "pair" and "HIGH" in high_label and high <= high_plain:
			problem = "The first half of the pair is not high"
		if (move == "door" and game.reading() <= plain) or (move == "pair" and game.reading() >= plain):
			problem = "Reading ignored " + move
		game.skip()
	game.free()
	return problem


func _key(code: Key, down: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	return event


func _pad(button: JoyButton, down: bool) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = down
	return event


func test_two_keys_and_a_pad_hold_by_themselves() -> String:
	var game := _game(GAMES[1]) as HoldTheReading
	var problem: String = ""
	game.play(0, 0, 797)
	var downs: Array[InputEvent] = [_key(KEY_SPACE, true), _key(KEY_ENTER, true), _pad(JOY_BUTTON_A, true)]
	var ups: Array[InputEvent] = [_key(KEY_SPACE, false), _key(KEY_ENTER, false), _pad(JOY_BUTTON_A, false)]
	for event: InputEvent in downs:
		game._input(event)
	for i: int in 3:
		game._input(ups[i])
		if game.is_held() != (i < 2):
			problem = "Release %d dropped the others, or none let go" % i
	# The same key twice counts once, and a repeat never starts a new press.
	game._input(downs[0])
	var echo: InputEventKey = _key(KEY_SPACE, true)
	echo.echo = true
	game.advance(3)
	game._input(echo)
	if game.is_held():
		problem = "A held key pressed again"
	game.free()
	return problem


func test_a_friend_nods_off() -> String:
	var game := _game(GAMES[1]) as HoldTheReading
	game.move = "friend"
	var problem: String = ""
	var nods: Dictionary = {}
	for motion_seed: int in 200:
		game.play(0, 0, motion_seed)
		nods[snappedf(game._doze_at, 0.1)] = true
		var base: float = game.band()
		game.hold(true)
		game.advance(game._doze_at - 0.5)
		if not "NODDING" in game._stage_label.text or not is_equal_approx(game.band(), base):
			problem = "No warning, or the friend changed the band"
		# This hold began before the nod: it wakes nobody.
		game.hold(false)
		game.hold(true)
		game.advance(1.2)
		if not game.is_dozing() or not is_equal_approx(game.band(), base) or not "ASLEEP" in game._stage_label.text:
			problem = "The old hold woke the friend"
		game.hold(false)
		game.hold(true)
		game.advance(0.2)
		if not game.is_dozing():
			problem = "A tap woke the friend"
		game.advance(0.2)
		if game.is_dozing() or not is_equal_approx(game.band(), base):
			problem = "One longer hold did not wake the friend"
		game.skip()
	if nods.size() < 15:
		problem = "The nod is always at the same time"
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


func _day(quiet: bool, after: int = 0) -> void:
	for day: int in range(after + 1, after + 500):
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
		if not "score 0" in bench._result_label.text:
			return "The result did not stand: " + bench._result_label.text
		# Once a day: the same instrument is calibrated, so the next round is an ordinary one.
		bench.open()
		bench._on_calibrate_pressed()
		return "The quiet round came twice" if bench._playing == bench._quiet or not bench._game_is_up() else "")


func _first_press(game: Control) -> void:
	if game is HoldTheReading:
		(game as HoldTheReading).hold(true)
		return
	game.call("advance", 0.4)
	game.call("press")


func _to_result(game: Control) -> void:
	game.set("_score", 70)
	if game is BenchGame:
		game.set("_stage", BenchGame.Stage.RESULT)
		game.set("_time", 0.0)
	else:
		game.call("_begin", SetTheZero.Stage.RESULT if game is SetTheZero else HoldTheReading.Stage.RESULT)


# Instrument and game; "" is the quiet round.
const ROUNDS: Array[Array] = [["hygrometer", ""], ["hygrometer", "hold_the_reading"], ["terrarium_thermometer", "fixed_points"], ["dome_pressure", "pump_to_points"], ["dome_pressure", "set_the_zero"]]


# The next day after `after` when `id` gets `game`. The clock goes there.
func _day_of(id: String, game: String, after: int) -> int:
	for day: int in range(after + 1, after + 500):
		var quiet: bool = BenchMoves.quiet(GameState.world_seed, id, day, GameState.local_player_id)
		if quiet == (game == "") and (quiet or MinigameScore.bench_game(GameState, id, day) == game):
			GameClock.elapsed_days = day - 0.6
			return day
	return -1


# Esc, B, SKIP and CLOSE, before the first press, after it and at the result, in
# quiet and ordinary rounds.
func test_leaving_at_each_stage() -> String:
	return await BenchTest.new()._at_bench(_prepare, func(bench: CalBenchUI) -> String:
		var root: Window = bench.get_tree().root
		var day: int = 0
		var seen: Dictionary = {}
		GamesTest.new()._own_the_standards()
		for round_no: int in ROUNDS.size():
			var id: String = ROUNDS[round_no][0]
			for way: String in ["esc", "b", "skip", "close"]:
				for stage: int in 3:
					var where: String = "Round %d, %s at stage %d: " % [round_no, way, stage]
					day = _day_of(id, ROUNDS[round_no][1], day)
					bench.open(id)
					bench._glitch_layer.web_id = ""
					bench._on_calibrate_pressed()
					var game: Control = bench._playing
					if (game == bench._quiet) != (round_no == 0) or not game.visible or (round_no > 0 and game.get_meta(&"game_id") != ROUNDS[round_no][1]):
						return where + "wrong round"
					seen[game] = true
					if stage > 0:
						_first_press(game)
						if not game.get("touched"):
							return where + "the first press did not count"
					if stage == 2:
						_to_result(game)
					bench._process(0.01)
					await bench.get_tree().process_frame
					bench._round_opened_ms -= 1000
					if (bench._round_close.text == "CLOSE") != (stage != 1):
						return where + "CLOSE says " + bench._round_close.text
					var count: int = GameState.cal_log.size()
					var motion_seed: int = bench._motion_seed(id)
					match way:
						"esc":
							root.push_input(_key(KEY_ESCAPE, true), true)
							root.push_input(_key(KEY_ESCAPE, false), true)
						"b":
							root.push_input(_pad(JOY_BUTTON_B, true), true)
							root.push_input(_pad(JOY_BUTTON_B, false), true)
						"skip":
							Click.on(game.get("_skip_button"))
						"close":
							Click.on(bench._round_close)
					var free: bool = way == "close" and stage == 0
					if game.visible or bench.visible == free or GameState.cal_log.size() != count + int(not free):
						return where + "left wrongly, %d records more" % (GameState.cal_log.size() - count)
					if (bench._motion_seed(id) == motion_seed) != free:
						return where + "the seed is wrong"
					if not free and (("score 70" in bench._result_label.text) != (stage == 2) or (stage < 2 and "score" in bench._result_label.text)):
						return where + "the score is wrong"
					bench.close()
		return "" if seen.size() == ROUNDS.size() else "Too few games were seen: %d" % seen.size())


func test_leaving_does_not_reroll() -> String:
	return await BenchTest.new()._at_bench(_prepare, func(bench: CalBenchUI) -> String:
		_day(false)
		var rounds: Array = []
		for i: int in 4:
			bench.open()
			# The last move dealt must not change it either.
			bench._last_move = ["new", "stick", "door", "pair"][i]
			bench._on_calibrate_pressed()
			var game: Control = bench._playing
			rounds.append([game, game.get("move"), game.get("_phase"), game.get("_phases"), game.get("_doze_at")])
			if i > 0 and rounds[i] != rounds[0]:
				return "Coming back changed the round: %s, then %s" % [rounds[0], rounds[i]]
			await Layout.new()._frames(2)
			# A second click right after CALIBRATE leaves nothing.
			bench._round_opened_ms = Time.get_ticks_msec()
			Click.on(bench._round_close)
			if not bench._game_is_up():
				return "CLOSE took a double click"
			bench._round_opened_ms -= 1000
			Click.on(bench._round_close)
			if bench.visible:
				return "CLOSE did not leave"
		var seeds: Dictionary = {}
		var player: String = GameState.local_player_id
		seeds[bench._motion_seed("hygrometer")] = true
		seeds[bench._motion_seed("caliper")] = true
		GameState.local_player_id = "someone_else"
		seeds[bench._motion_seed("hygrometer")] = true
		GameState.local_player_id = player
		GameClock.elapsed_days += 1
		seeds[bench._motion_seed("hygrometer")] = true
		return "" if seeds.size() == 4 else "The seed misses the instrument, the player or the day")


func test_close_with_a_controller() -> String:
	return await BenchTest.new()._at_bench(_prepare, func(bench: CalBenchUI) -> String:
		var root: Window = bench.get_tree().root
		for quiet: bool in [false, true]:
			_day(quiet)
			bench.open()
			bench._on_calibrate_pressed()
			var game: Control = bench._playing
			await bench.get_tree().process_frame
			if root.gui_get_focus_owner() != game:
				return "The round is not the first focus"
			for button: JoyButton in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT]:
				root.push_input(_pad(button, true), true)
				root.push_input(_pad(button, false), true)
			if root.gui_get_focus_owner() != bench._round_close:
				return "The D-pad does not reach CLOSE"
			bench._round_opened_ms -= 1000
			var count: int = GameState.cal_log.size()
			root.push_input(_pad(JOY_BUTTON_A, true), true)
			root.push_input(_pad(JOY_BUTTON_A, false), true)
			if bench.visible or GameState.cal_log.size() != count or game.get("touched"):
				return "A on CLOSE went to the round"
		return "")


## Once a round has been touched, a nudge of the stick or an arrow leaves the focus.
func test_a_nudge_does_not_reach_close() -> String:
	var problem: String = await _nudge(false)
	if problem == "":
		problem = await _nudge(true)
	return problem if problem != "" else await _nudge(false, true)


func _nudge(quiet: bool, practice: bool = false) -> String:
	return await BenchTest.new()._at_bench(_prepare, func(bench: CalBenchUI) -> String:
		var root: Window = bench.get_tree().root
		_day(quiet)
		bench.open()
		bench._on_calibrate_pressed()
		var game: Control = bench._playing
		await bench.get_tree().process_frame
		if game.get("touched") or (game is QuietNeedle) != quiet:
			return "The wrong round began"
		# On CLOSE before the first press; the round takes the focus back.
		bench._round_close.grab_focus()
		game.set("practice", practice)
		game.set("touched", true)
		bench._process(0.0)
		if root.gui_get_focus_owner() != game:
			return "The touched round did not take the focus back"
		if practice:
			root.push_input(_pad(JOY_BUTTON_DPAD_DOWN, true), true)
			root.push_input(_pad(JOY_BUTTON_DPAD_DOWN, false), true)
			return "" if root.gui_get_focus_owner() == bench._round_close else "A controller can't reach the practice swing's CLOSE"
		for button: JoyButton in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			root.push_input(_pad(button, true), true)
			root.push_input(_pad(button, false), true)
			if root.gui_get_focus_owner() != game:
				return "A nudge went to CLOSE"
		game.call("skip")
		return "")


## A quiet step that ran out counts as a started round: CLOSE says so, and leaving
## calibrates without a score instead of keeping the round for another try.
func test_close_after_a_missed_quiet_step() -> String:
	return await BenchTest.new()._at_bench(_prepare, func(bench: CalBenchUI) -> String:
		_day(true)
		bench.open()
		bench._on_calibrate_pressed()
		var game: QuietNeedle = bench._quiet
		if not game.visible or game.touched:
			return "No fresh quiet round"
		var point: int = game._point
		for i: int in 110:
			if game._point == point and game.stage() != BenchGame.Stage.RESULT:
				game.advance(0.05)
		if not game.touched or game._score >= 0:
			return "A missed step did not start the round"
		bench._show_close()
		if bench._round_close.text != "CLOSE, NO SCORE":
			return "CLOSE does not say what it does"
		var count: int = GameState.cal_log.size()
		bench._round_opened_ms -= 1000
		bench._close_round()
		if GameState.cal_log.size() != count + 1:
			return "Leaving kept the missed round"
		return "")


func test_lessons() -> String:
	return await BenchTest.new()._at_bench(_prepare, func(bench: CalBenchUI) -> String:
		_day(false)
		DirAccess.remove_absolute(MinigameSettings.path)
		MinigameSettings._file = null
		_prepare_unpracticed()
		BenchMoves.forget_lessons()
		bench.open()
		bench._on_calibrate_pressed()
		var game: Control = bench._playing
		var id: String = game.get_meta(&"game_id")
		var line: String = BenchMoves.LESSONS[id]
		if not game.get("practice") or not line in bench._aside.text or not bench._aside.visible:
			return "The practice round has no lesson"
		_first_press(game)
		bench._show_close()
		if bench._round_close.text != "CLOSE":
			return "Practice must always be free to leave"
		_to_result(game)
		game.call("skip")
		if game.get("practice") or not bench._game_is_up() or not line in bench._aside.text:
			return "The first real round has no lesson"
		bench._round_opened_ms -= 1000
		bench._close_round()
		bench.open()
		bench._on_calibrate_pressed()
		if line in bench._aside.text:
			return "The lesson came a third time"
		bench.close()
		if BenchMoves.lesson(id, "someone_else") != line:
			return "Another player's lesson was used up"
		GameState.farm_loaded.emit()
		if BenchMoves.lesson(id, GameState.local_player_id) != line:
			return "A loaded farm has no lessons"
		# The tip for both sides stays for the second leg. A round left before that step
		# has not shown it.
		var zero: SetTheZero = bench._zero_game
		zero.practice = false
		zero.move = "both"
		zero.play(0, 0, 5)
		zero.advance(0.4)
		zero.press()
		zero.skip()
		zero.play(0, 0, 5)
		zero.advance(0.4)
		zero.press()
		zero.advance(0.5)
		for leg: int in 2:
			if not BenchMoves.LESSONS["both"] in zero._hint_label.text:
				return "No tip on leg %d" % (leg + 1)
			zero.advance(0.4)
			zero.press()
		zero.skip()
		return "")


func _prepare_unpracticed() -> void:
	MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
	MinigameSettings.set_careful(true)


# The page is what a window holds at text size 1.25. A test window may stay 1920
# wide, so the content is scaled up until the page has the size.
func test_all_rounds_fit() -> String:
	return await BenchTest.new()._at_bench(_prepare, func(bench: CalBenchUI) -> String:
		var root: Window = bench.get_tree().root
		var scale: float = root.content_scale_factor
		var phone: FieldPhoneHUD = Layout.HudScene.instantiate()
		root.add_child(phone)
		root.move_child(bench, -1)
		var why: String = ""
		_day(false)
		GameState.suspect_units[GameState.hygrometer.calibrated_by] = 1
		for page: Vector2 in [Vector2(1024, 576), Vector2(1280, 720)]:
			root.content_scale_factor = scale
			root.content_scale_factor = root.get_visible_rect().size.x * scale / page.x
			await Layout.new()._frames()
			if (root.get_visible_rect().size - page).length() > 2:
				why = "The page is %s" % root.get_visible_rect().size
			bench.open()
			for pair: Array in [[bench._zero_game, GAMES[0]], [bench._hold_game, GAMES[1]], [bench._fixed_game, GAMES[2]], [bench._pump_game, GAMES[3]], [bench._quiet, GAMES[0]]]:
				var game: Control = pair[0]
				var moves: Array[String] = [""]
				if game != bench._quiet:
					moves = BenchMoves.choices(pair[1], 30)
				for move: String in moves:
					# With the longest lines: the first lesson and a doubtful standard.
					BenchMoves.forget_lessons()
					if game != bench._quiet:
						game.set("move", move)
					bench._start_round(game, pair[1], 0.0, 0, 6, "Hygrometer HYG-01")
					for step: int in 5:
						bench._process(0.01)
						await Layout.new()._frames(2)
						var out: String = Layout.new()._outside(game)
						if out != "":
							why = "%s %s step %d at %s: %s" % [game.name, move, step, page, out]
						if step == 3:
							_to_result(game)
						elif game is HoldTheReading:
							(game as HoldTheReading).hold(true)
							game.call("advance", 2.8)
							(game as HoldTheReading).hold(false)
						else:
							_first_press(game)
							game.call("advance", 0.5)
					game.call("skip")
		phone.free()
		root.content_scale_factor = scale
		return why)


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
		bench._process(0.01)
		await Layout.new()._frames()
		bench._round_opened_ms -= 1000
		if bench._round_close.text != "CLOSE, NO SCORE":
			why += " CLOSE does not say what it does now"
		Click.on(bench._round_close)
		key.pressed = false
		root.push_input(key, true)
		if hold.visible or hold.is_held() or GameState.cal_log.size() != count + 1 or "score" in bench._result_label.text:
			why += " CLOSE after the first press must calibrate without a score"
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
