class_name CookingBar
extends RefCounted
## Only the style crosses the wire. The cook's own screen deals the ticket and the marks.
const BEATS: Dictionary = {"stir": [4.5], "season": [1.6, 1.6, 1.6], "flip": [1.6, 1.6, 1.6],
	"simmer": [5.0], "special": [1.8, 1.15, 0.88, 0.88, 0.88]}
const SHAKERS: Array[String] = ["Circle Salt", "Box Spice", "Star Herb"]
const SURPRISES: Array[String] = [
	"A carrot looks just like Chet. Nice hat.", "A square bubble pops into eight little cubes.",
	"The spoon rings a perfect A.", "A pet sits down to watch.", "Two peas trade places.",
	"A noodle ties itself in a bow.", "The lid rattles.", "A tiny cloud rains back into the pot."]
const OFF_SCORE: int = MiningBar.OFF_SCORE

var style: String
var pace: float
var width: float
var index: int = 0
var elapsed: float = 0
var marker: float = 0.5
var target: float = 0.5
var ticket: Array[int] = [0, 1, 2]
var spots: Array[float] = [0.32, 0.55, 0.76]
var scores: Array[float] = []
var finished: bool = false
var _inside: float = 0
var _cooling: float = 0
var boiled: bool = false


static func styles(level: int) -> Array[String]:
	var all: Array[String] = ["stir", "season", "flip", "simmer"]
	return all.slice(0, 1 + int(level >= 8) + int(level >= 20) + int(level >= 35))


static func choose(r: Dictionary, level: int, memory: Dictionary) -> String:
	var lean: Array[String] = []
	var tags: Array = r.tags + [r.tier]
	for tag: String in tags:
		match tag:
			"soup", "stew": lean.append_array(["stir", "simmer"])
			"fish", "toast": lean.append("flip")
			"salad", "greens", "sauce", "pickled": lean.append("season")
	return MiningBar.pick_style(styles(level), lean, memory)


## Spread the six starter dishes over seventeen days, never more than three days apart.
static func special(world_seed: int, day: int, id: String) -> bool:
	var slot: int = Cooking.recipe_ids().find(id)
	if slot >= 0 and slot < 6:
		return posmod(day + hash(world_seed), 17) == [0, 9, 6, 12, 3, 15][slot]
	return hash([world_seed, day, id]) % 100 < 6


static func in_time(kind: String, ms: int, mode: int) -> bool:
	return BEATS.has(kind) and mode in MinigameSettings.Mode.values() and MiningBar.beats_in_time(BEATS[kind], ms, mode)


func _init(kind: String, mode: int = MinigameSettings.Mode.STANDARD) -> void:
	style = kind
	pace = MinigameSettings.speed_factor(mode)
	width = (0.105 if kind == "special" else 0.14) * MinigameSettings.sweet_factor(mode)
	ticket.shuffle()
	spots.shuffle()
	_move(0, false)


func task() -> String:
	return (["stir", "flip", "plate", "plate", "plate"][mini(index, 4)] if style == "special" else style)


func duration() -> float:
	return BEATS[style][index]


func _move(dt: float, held: bool) -> void:
	match task():
		"stir":
			target = 0.5 + sin(elapsed * 2.2) * 0.26
			marker = clampf(marker + dt * (0.8 if held else -0.8), 0, 1)
		"simmer":
			target = 0.59
			_cooling = maxf(0, _cooling - dt)
			marker = clampf(marker + dt * (-0.85 if _cooling > 0 else 0.37), 0, 1)
			boiled = boiled or marker >= 1
		"season":
			target = 0.5
			marker = elapsed / duration()
		_:
			target = spots[index - 2] if task() == "plate" else spots[index]
			marker = elapsed / duration()


func band() -> float:
	return width * 1.5 if style == "season" else width


## A tap spends this beat. Holding only moves the spoon. Integrate in short steps at low frame rates.
func step(delta: float, held: bool, tap: int = -1) -> void:
	if finished:
		return
	if tap >= 0 and scores.size() == index:
		if style == "simmer":
			_cooling = 0.22
		elif task() != "stir":
			var right: bool = style != "season" or tap == ticket[index]
			var gap: float = absf(marker - target) / band()
			scores.append(1.0 - 0.24 * gap * gap if right and gap <= 1 else 0.0)
	var left: float = delta * pace
	while left > 0 and not finished:
		var dt: float = minf(left, 1.0 / 60)
		left -= dt
		elapsed += dt
		_move(dt, held)
		if absf(marker - target) <= band():
			_inside += dt * (1.0 - 0.17 * pow((marker - target) / band(), 2))
		if elapsed >= duration():
			if scores.size() == index:
				scores.append(minf(1, _inside / duration()) if task() in ["stir", "simmer"] else 0.0)
			elapsed -= duration()
			_inside = 0
			index += 1
			finished = index == BEATS[style].size()
			if not finished:
				_move(0, false)


func result() -> int:
	if not finished:
		return 0
	if style == "special":
		return roundi(1000 * (scores[0] + scores[1] + (scores[2] + scores[3] + scores[4]) / 3) / 3)
	var total: float = 0
	for score: float in scores:
		total += score
	return roundi((600 if boiled else 1000) * total / scores.size())
