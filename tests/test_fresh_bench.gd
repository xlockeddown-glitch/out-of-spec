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
			var before: float = zero.needle()
			zero.advance(1.0 / 60)
			if zero._time < 0.26:
				continue
			if (before * zero.needle() <= 0 if careful else zero.needle() > zero._view() * 0.9):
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
				var good: float = _sample(game, level, mode, true)
				var bad: float = _sample(game, level, mode, false)
				print(id, " ", mode, " ", level, " ", good, " ", bad)
				if absf(good - old[0]) > 0.001 or absf(bad - old[1]) > 0.001:
					problem = "Original motion or scoring changed for " + id
		game.free()
	return problem
