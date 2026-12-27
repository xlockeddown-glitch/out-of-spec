class_name MiningBar
extends RefCounted
## Each beat has its own clock. An early press spends the swing but cannot rush the next one.
const STYLES: Array[String] = ["steady", "crack", "rhythm", "pry", "special"]
const LEANS: Dictionary = {"ore": ["steady", "crack"], "crystal": ["rhythm", "crack"], "ice": ["pry", "steady"]}
const BEATS: Dictionary = {
	"steady": [1.55, 1.55, 1.55], "crack": [1.6, 1.6, 1.6],
	"rhythm": [1.2, 1.2, 1.05, 1.05], "pry": [4.6], "special": [1.7, 1.6, 1.9],
}
const OFF_SCORE: int = 750
const SURPRISES: Array[String] = [
	"Knock, knock. The rock knocks back.", "A fossil! It looks just like a bolt.",
	"One stone fits your hand exactly.", "A puff of dust. You sneeze twice.",
	"A tiny cave with room for one pea.", "That pebble has a little brother.",
	"A stripe runs all the way around it.", "One chip lands right in your pocket.",
]
const NOTES: Dictionary = {"ore": "A bright bead tucked into a plain rock.",
	"ice": "A little star in the ice. All six points came out together.",
	"crystal": "Inside the crystal was a smaller crystal. I stopped there."}

var style: String
var pace: float
var window: float
var index: int = 0
var elapsed: float = 0.0
var leaning: bool = false
var finished: bool = false
var scores: Array[float] = []
var spots: Array[float] = [0.2, 0.5, 0.8]


static func special(world_seed: int, day: int, node: Dictionary) -> bool:
	return node.kind != "green" and hash([world_seed, day, node.id]) % 100 < 6


static func styles(level: int) -> Array[String]:
	return STYLES.slice(0, 1 + int(level >= 5) + int(level >= 10) + int(level >= 15))


static func choose(node: Dictionary, level: int, shines: bool, memory: Dictionary) -> String:
	if shines:
		return "special"
	if level >= node.min_level + 10:
		return "plain"
	return pick_style(styles(level), LEANS[node.kind], memory)


static func pick_style(open: Array[String], lean: Array, memory: Dictionary) -> String:
	if open.size() > 1 and memory.get("run", 0) >= 2:
		open.erase(memory.last)
	for preferred: String in lean:
		if preferred in open:
			open.append(preferred)
			open.append(preferred)
	var picked: String = open.pick_random()
	memory.run = int(memory.get("run", 0)) + 1 if memory.get("last") == picked else 1
	memory.last = picked
	return picked


static func surprise(memory: Dictionary, lines: Array[String] = SURPRISES) -> String:
	var bag: Array = memory.get_or_add("bag", [])
	if bag.is_empty():
		bag.append_array(lines)
		bag.shuffle()
	return bag.pop_back()


static func in_time(style_id: String, ms: int, mode: int) -> bool:
	return beats_in_time(BEATS.get(style_id, []), ms, mode, style_id == "pry", style_id == "plain")


static func beats_in_time(beats: Array, ms: int, mode: int, pry: bool = false, plain: bool = false) -> bool:
	if plain or mode == MinigameSettings.Mode.OFF:
		return ms >= 0 and ms <= 3000
	if beats.is_empty():
		return false
	var seconds: float = 0
	for beat: float in beats:
		seconds += beat
	# Allow for frame rounding, a short wait before leaning and the round trip.
	var length: int = roundi(seconds * 1000 / MinigameSettings.speed_factor(mode))
	return ms >= length - 100 and ms <= length + (3200 if pry else 2000)


func _init(kind: String, mode: int = MinigameSettings.Mode.STANDARD) -> void:
	style = kind
	pace = MinigameSettings.speed_factor(mode)
	window = (0.32 if style == "special" else 0.4) * MinigameSettings.sweet_factor(mode)
	spots.shuffle()


func duration() -> float:
	return BEATS[style][index]


func target() -> float:
	if style == "rhythm":
		return duration() - 0.32
	return duration() * (0.78 if style == "pry" else 0.72)


func gap() -> float:
	return target() - elapsed


func step(delta: float, press: bool, release: bool = false) -> void:
	if finished:
		return
	if style == "pry" and not leaning:
		elapsed += delta
		if press or elapsed >= 1.2:
			elapsed = 0
			leaning = true
		return
	elapsed += delta * pace
	if scores.size() == index and (press or (leaning and release and elapsed >= 0.22)):
		scores.append(maxf(0, 1.0 - absf(gap()) * 2.0 / window))
	while not finished and elapsed >= duration():
		if scores.size() == index:
			scores.append(0.0)
		elapsed -= duration()
		index += 1
		finished = index == BEATS[style].size()


func result() -> int:
	var total: float = 0
	for score: float in scores:
		total += score
	return roundi(1000.0 * total / scores.size()) if finished else 0
