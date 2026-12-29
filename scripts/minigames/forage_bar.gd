class_name ForageBar
extends RefCounted

const LEVELS: Dictionary = {"brush": 1, "lift": 8, "dig": 18, "glow": 30}
const BEATS: Dictionary = {"brush": [0.95, 0.95, 0.95], "lift": [3.0],
	"dig": [1.05, 1.05, 1.05, 1.05], "glow": [1.2, 1.2, 1.2], "lucky": [1.1, 1.25, 1.85]}
## The odd find rests this long before each of its steps. The clock waits; the host allows for it.
const STEP_PAUSE_MS: int = 350
const SURPRISES: Array[String] = [
	"A beetle in a tiny hat walks off.", "A pebble squeaks.", "A note says “not here.”",
	"That stone looks like Chet.", "A pet stops for a sniff.", "A seed sticks to your nose.",
	"A very small footprint fits on your thumb.", "Two bugs race to the same shoe."]
static var _seed: int
static var _day: int = -1
static var _odd: Array[String] = []


# About one odd find every two days: a pearl on 1 morning in 20, another kind on 9 in 20.
# A pearl keeps its draw across dawn, and never comes two mornings running.
static func lucky(world_seed: int, day: int, id: String, early: bool = false) -> bool:
	var morning: int = day + int(early and id.begins_with("dew_"))
	if morning != _day or world_seed != _seed:
		_day = morning
		_seed = world_seed
		_odd = []
		if posmod(morning + hash(world_seed), 20) == 0:
			_odd.append("dew_%d" % (hash([world_seed, morning, "pearl"]) % 3))
		var count: int = int(hash([world_seed, morning, "lucky"]) % 100 < 45)
		var ranked: Array[String] = []
		for kind: String in Forage.KINDS:
			if kind not in ["list", "print", "dew"]:
				for i: int in Forage.KINDS[kind].spots:
					ranked.append("%s_%d" % [kind, i])
		ranked.sort_custom(func(a: String, b: String) -> bool:
			return hash(["odd", world_seed, morning, a]) < hash(["odd", world_seed, morning, b]))
		_odd.append_array(ranked.slice(0, count))
	return id in _odd


static func choose(world_seed: int, day: int, id: String, level: int, play: bool = false, early: bool = false) -> String:
	if lucky(world_seed, day, id, early):
		return "lucky"
	var style: String
	match id.get_slice("_", 0):
		"stone", "tin", "pebble", "packet":
			if hash([world_seed, day, id, "dust"]) % 4 != 0:
				return "pick"
			style = "brush"
		"salt", "frost", "dew": style = "lift"
		"ore", "heap": style = "dig"
		"star": style = "glow"
		_: return "pick"
	var need: int = LEVELS[style]
	return style if level >= need and (play or level < need + 10) else "pick"


static func length_ms(style: String, mode: int) -> int:
	var seconds: float = 0
	for beat: float in BEATS.get(style, []):
		seconds += beat
	return 0 if mode == MinigameSettings.Mode.OFF else roundi(1000 * seconds / MinigameSettings.speed_factor(mode))


static func deadline(style: String, mode: int, guest: bool = false) -> int:
	return 3000 if mode == MinigameSettings.Mode.OFF else length_ms(style, mode) + _allowance(style, mode, guest) + 2000


## The host starts the clock before the guest gets the ticket.
static func _allowance(style: String, mode: int, guest: bool) -> int:
	return pause_ms(style, mode) + (maxi(CoopSession.answer_timeout_ms, 0) if guest and mode != MinigameSettings.Mode.OFF else 0)


static func pause_ms(style: String, mode: int) -> int:
	return STEP_PAUSE_MS * BEATS.lucky.size() if style == "lucky" and mode != MinigameSettings.Mode.OFF else 0


## Host: whether a round of `ms` is as long as its beats, the odd find's pauses on top.
static func in_time(style: String, ms: int, mode: int, guest: bool = false) -> bool:
	var paused: int = clampi(ms - length_ms(style, mode), 0, _allowance(style, mode, guest))
	return MiningBar.beats_in_time(BEATS.get(style, []), ms - paused, mode)


var style: String
var pace: float
var width: float
var index: int = 0
var elapsed: float = 0
var marker: float = 0
var target: float = 0
var side: int = 0
var dug: Array[int] = []
var scores: Array[float] = []
var finished: bool = false
var pressing: bool = false
var _inside: float = 0


func _init(kind: String, mode: int = 0) -> void:
	style = kind
	pace = MinigameSettings.speed_factor(mode)
	width = (0.118 if style == "lucky" else 0.15) * MinigameSettings.sweet_factor(mode)
	_reset()


func task() -> String:
	return ["brush", "dig", "lift"][mini(index, 2)] if style == "lucky" else style


func duration() -> float:
	return BEATS[style][index]


func _reset() -> void:
	pressing = false
	_inside = 0
	marker = 0.5 if task() == "lift" else 0.0
	target = {"brush": 0.68, "dig": 0.54, "lift": 0.5, "glow": 0.58}[task()]
	if style == "dig":
		select(side)


func select(choice: int, direction: int = 1) -> void:
	if pressing or scores.size() > index:
		return
	side = posmod(choice, 4)
	while side in dug:
		side = posmod(side + direction, 4)
	target = 0.31 + side * 0.15


func accuracy() -> float:
	var gap: float = absf(marker - target) / width
	return 1.0 - 0.25 * gap * gap if gap <= 1 else 0.0


func step(delta: float, held: bool, press: bool = false, release: bool = false) -> void:
	if finished:
		return
	if scores.size() == index:
		if press and task() == "glow":
			scores.append(accuracy())
		elif task() in ["brush", "dig"]:
			pressing = pressing or press
			if pressing and release:
				scores.append(accuracy())
	var left: float = delta * pace
	while left > 0 and not finished:
		var dt: float = minf(left, 1.0 / 60)
		left -= dt
		elapsed += dt
		match task():
			"lift":
				target = 0.5 + 0.23 * sin(elapsed * 2.1)
				marker = clampf(marker + dt * (0.75 if held else -0.75), 0, 1)
				_inside += accuracy() * dt
			"glow":
				marker = elapsed / duration()
			_:
				if pressing and scores.size() == index:
					marker = minf(1.0, marker + dt * (1.2 if task() == "dig" else 1.5))
		if elapsed >= duration():
			if scores.size() == index:
				scores.append(minf(1, _inside / duration()) if task() == "lift" else 0.0)
			if style == "dig":
				dug.append(side)
			elapsed -= duration()
			index += 1
			finished = index == BEATS[style].size()
			if not finished:
				_reset()


func result() -> int:
	var total: float = 0
	for score: float in scores:
		total += score
	return roundi(1000 * total / scores.size()) if finished else 0
