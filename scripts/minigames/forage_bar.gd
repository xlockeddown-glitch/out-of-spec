class_name ForageBar
extends RefCounted

const LEVELS: Dictionary = {"brush": 1, "lift": 8, "dig": 18, "glow": 30}
const BEATS: Dictionary = {"brush": [0.95, 0.95, 0.95], "lift": [3.0],
	"dig": [1.05, 1.05, 1.05, 1.05], "glow": [1.2, 1.2, 1.2], "lucky": [1.1, 1.25, 1.85]}
const SURPRISES: Array[String] = [
	"A beetle in a tiny hat walks off.", "A pebble squeaks.", "A note says “not here.”",
	"That stone looks like Chet.", "A pet stops for a sniff.", "A seed sticks to your nose.",
	"A very small footprint fits on your thumb.", "Two bugs race to the same shoe."]
static var _seed: int
static var _day: int = -1
static var _odd: Array[String] = []


# A pearl keeps its draw across dawn. Leave a slot for either morning of this farm day.
static func lucky(world_seed: int, day: int, id: String, early: bool = false) -> bool:
	var morning: int = day + int(early and id.begins_with("dew_"))
	if morning != _day or world_seed != _seed:
		_day = morning
		_seed = world_seed
		_odd = []
		var pearl: int = posmod(morning + hash(world_seed), 7)
		if pearl == 0:
			_odd.append("dew_%d" % (hash([world_seed, morning, "pearl"]) % 3))
		var draw: int = hash([world_seed, morning, "lucky"]) % 100
		var count: int = int(draw < 83) + int(draw < 72 and pearl not in [0, 6])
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


static func deadline(style: String, mode: int) -> int:
	return 3000 if mode == MinigameSettings.Mode.OFF else length_ms(style, mode) + 2000
