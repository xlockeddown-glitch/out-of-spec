class_name TamingBar
extends RefCounted

const SECONDS: Dictionary = {"hen": 12.0, "rabbit": 12.0, "goat": 12.0, "cobalt_sentinel": 14.0,
	"play": 5.0, "rare": 7.0, "pat": 0.0}
const SURPRISES: Array[String] = [
	"Your boot gets a pat back.", "A pebble for you. Just looking, please.",
	"Someone found the squeak in your sleeve.", "You get to keep the fur.",
	"A sneeze! A pause. A much smaller sneeze.", "Your shadow gets a sniff too.",
	"One lap around your feet. You win by standing still.", "Your glove makes a good pillow.",
]


static func rare(world: int, day: int, who: String, species: String) -> bool:
	return hash([world, day, who, species]) % 20 == 0


static func duration_ms(style: String, mode: int) -> int:
	return 0 if mode == MinigameSettings.Mode.OFF else roundi(SECONDS[style] * 1000 / MinigameSettings.speed_factor(mode))


static func here(farm: Node, who: String, play: Dictionary) -> bool:
	if farm.place_of(who) != play.place or farm._walkers().is_riding(who) or not farm.pet_home_allowed(who):
		return false
	if play.activity == "tame":
		return farm.tame_problem(play.species, who, true) == ""
	var at: Variant = farm.standing_at(who)
	return farm.active_pet(who) == play.species and (play.place == ZonePresence.DOME or (
		at is Vector3 and Vector2(at.x, at.z).distance_to(play.at) <= WildAnimals.INTERACT_REACH_M))


static func expired(play: Dictionary) -> bool:
	var allowed: int = 12000
	if play.begun:
		var round_ms: int = duration_ms(play.style, play.mode)
		# With no round to play, the page waits for the first step's answer, up to 10 s, before it finishes.
		allowed = round_ms + 3500 if round_ms > 0 else 15000
		# A guest asked to wait still needs a round trip for the reply and the retry.
		allowed += int(play.get("retry_ms", 0))
	return Time.get_ticks_msec() - play.started > allowed


const TURNS: Dictionary = {"hen": [2.0, 3.4, 5.8, 7.0, 9.4, 10.7],
	"goat": [1.9, 3.0, 5.0, 6.6, 8.0, 10.4]}
var style: String
var rich: bool
var pace: float
var width: float
var elapsed: float = 0
var marker: float = 0.5
var target: float = 0.5
var step_id: int = 0
var back: float = 0
var pattern: Array[int] = [0, 1, 0, 1, 0, 1, 1]
var hits: Array[bool] = []
var finished: bool = false
var _inside: float = 0
var _off: bool


func _init(kind: String, mode: int, extra: bool = false) -> void:
	style = kind
	rich = extra
	pace = MinigameSettings.speed_factor(mode)
	var sweet: float = MinigameSettings.sweet_factor(mode)
	width = (0.085 if style == "rare" else 0.115) * sweet
	if style == "rabbit":
		# She never stops moving, so her band changes half as much with the setting.
		width = 0.138 * lerpf(1, sweet, 0.5)
	_off = mode == MinigameSettings.Mode.OFF
	pattern.shuffle()
	_move(0, false)


func thump() -> bool:
	return rich and style == "rabbit" and elapsed >= 6 and elapsed < 7.5


func showing() -> bool:
	return style == "cobalt_sentinel" and (elapsed < 3 or (elapsed >= 6 and elapsed < 10))


func signal_index() -> int:
	return step_id - (0 if step_id < 3 else (3 if step_id < 10 else 7))


func _move(dt: float, held: bool) -> void:
	match style:
		"hen", "goat":
			while step_id < 6 and elapsed >= TURNS[style][step_id]:
				step_id += 1
			target = 0.74 if step_id % 2 == 0 else 0.26
			if style == "hen":
				marker = 0.74 if held else 0.26
			else:
				# Pulling through a tug takes the sleeve to the end, and slack comes back slowly.
				var tug: bool = held and target < 0.5
				marker = move_toward(marker, 1.0 if tug else (0.74 if held else 0.26),
					dt * (2.0 if tug else (6.0 if held else 3.0)))
		"rabbit":
			if thump():
				return
			target = 0.5 + 0.23 * sin(1.4 * elapsed)
			marker = clampf(marker + dt * (0.6 if held else -0.48), 0, 1)
			back = maxf(0, back - dt)
			if marker > target + width and back == 0:
				back = 0.52
		"cobalt_sentinel":
			step_id = mini(13, int(elapsed))
			marker = fmod(elapsed, 1)
		"play", "rare":
			var beat: float = 2.5 if style == "play" else 2.0
			var clock: float = elapsed if style == "play" else elapsed - 1
			step_id = floori(clock / beat)
			marker = maxf(0, fmod(clock, beat) / beat)
			target = [0.64, 0.42, 0.72][clampi(step_id, 0, 2)]


## One answer per signal or throw. Holding the key only works for the continuous games.
func step(delta: float, held: bool, tap: int = -1) -> void:
	if finished:
		return
	if _off:
		finished = tap >= 0
		return
	if thump() and tap >= 0 and hits.is_empty():
		hits.append(true)
	var left: float = delta * pace
	while left > 0 and not finished:
		var dt: float = minf(left, 1.0 / 60)
		left -= dt
		var answer: int = -1
		if style == "cobalt_sentinel" and not showing():
			answer = signal_index()
		elif style in ["play", "rare"]:
			answer = step_id
		if answer >= 0 and hits.size() == answer and tap >= 0:
			hits.append(tap == pattern[answer] if style == "cobalt_sentinel" else absf(marker - target) <= width)
		tap = -1
		var previous: int = step_id
		if thump():
			_inside += dt if not hits.is_empty() else 0
		elif absf(marker - target) <= width:
			_inside += dt
		elapsed += dt
		finished = elapsed >= SECONDS[style] - 0.00001
		_move(dt, held)
		if answer >= 0 and hits.size() == answer and (step_id != previous or finished):
			hits.append(false)


func result() -> int:
	if _off or style == "pat":
		return MiningBar.OFF_SCORE
	if style in ["play", "rare", "cobalt_sentinel"]:
		return roundi(1000.0 * hits.count(true) / (7 if style == "cobalt_sentinel" else (3 if style == "rare" else 2)))
	return mini(1000, roundi(1000 * _inside / SECONDS[style]))
