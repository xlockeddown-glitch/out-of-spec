class_name FishingBar
extends RefCounted
## Slice 326 fishing minigame, pure logic (the Control is scripts/ui/fishing_ui.gd).
## A marker sweeps back and forth over 0..1; press while it is inside the zone.
## The result quality is the mean press quality, and the fish
## escapes only if every round missed; the special fight, if both timing steps missed. [PLACEHOLDER] numbers throughout.

const ROUNDS: int = 3
const OFF_SCORE: int = 750
const ROUND_TIME: float = 6.0
const FULL_CURVE_LEVEL: int = 30
const ZONE_BASE: float = 0.14
const ZONE_PER_LEVEL: float = 0.0035
const ZONE_EASE: float = 0.20
const ZONE_MIN: float = 0.08
const ZONE_MAX: float = 0.6

const HINT: float = 1.5
## How long the screen shows a bigger mark growing before the marker moves. Every bite's limit allows for it.
const GROW_SECONDS: float = 0.55
const SPARE_MSEC: int = 2000 + int(GROW_SECONDS * 1000.0)
const MAX_MSEC: int = int((HINT + ROUNDS * ROUND_TIME) * 1000) + SPARE_MSEC
const STYLES: Array[String] = ["steady", "double", "turner", "long", "easy", "junk"]

var style: String
var special: bool
var hint_left: float
var off: bool
var rounds: int = ROUNDS
var turn: int
var reeling: bool = false
var _held: float = 0.0
var _pace: float
var _phase: float = 0.0
var _origin: float
var _span: float
var _landing_width: float

enum Event { NONE, HIT, MISS, FINISHED }

var marker: float = 0.0
var direction: float = 1.0
var center: float = 0.5
var width: float = 0.3
var speed: float = 1.0
var round_index: int = 0
var qualities: Array[float] = []
var time_in_round: float = 0.0
var finished: bool = false
var _rng: RandomNumberGenerator


static func deadline(bite: Dictionary) -> int:
	if bite.get("mode") == MinigameSettings.Mode.OFF:
		var hint := HINT if bite.get("special", false) else 0.0
		return int((hint + ROUND_TIME) * 1000.0) + SPARE_MSEC
	if bite.get("special", false):
		return MAX_MSEC
	var count: int = 1 if bite.get("style") in ["easy", "junk", "double"] else ROUNDS
	return int(count * ROUND_TIME * 1000.0) + SPARE_MSEC


## The zone's width: wider with Fishing level, narrower for harder species (0..1).
static func zone_width(level: int, difficulty: float) -> float:
	var easy: float = 1.0 - clampf(difficulty, 0.0, 1.0)
	var start: float = 0.10 + 0.10 * easy
	var trained: float = ZONE_BASE + ZONE_PER_LEVEL * float(maxi(level, FULL_CURVE_LEVEL) - 1) + ZONE_EASE * easy
	var progress: float = clampf(float(level - 1) / (FULL_CURVE_LEVEL - 1), 0.0, 1.0)
	return clampf(lerpf(start, trained, progress), ZONE_MIN, ZONE_MAX)


static func marker_speed(difficulty: float) -> float:
	# Give the first fish a slower sweep. Keep it as the player levels up.
	return 0.9 + 1.4 * clampf(difficulty, 0.0, 1.0) - 0.15 * (1.0 - smoothstep(0.15, 0.5, difficulty))


func _init(level: int = 1, difficulty: float = 0.5, rng: RandomNumberGenerator = null,
		kind: String = "steady", rare: bool = false, mode: int = MinigameSettings.Mode.STANDARD,
		steady: int = 0, smooth: int = 0) -> void:
	_rng = rng
	if _rng == null:
		_rng = RandomNumberGenerator.new()
		_rng.randomize()
	style = "special" if rare else kind
	special = rare
	hint_left = HINT if rare else 0.0
	off = mode == MinigameSettings.Mode.OFF or style == "junk"
	turn = -1 if _rng.randi_range(0, 1) == 0 else 1
	_pace = MinigameSettings.speed_factor(mode)
	width = minf(0.94, zone_width(level, difficulty) * MinigameSettings.sweet_factor(mode) * (1.0 + steady / 100.0))
	speed = marker_speed(difficulty) * _pace * (1.0 - smooth / 100.0)
	if off or style == "easy":
		rounds = 1
		width = minf(0.98, width * 1.65)
	elif style == "double":
		rounds = 2
		# Give each smaller mark at least the same time under the needle.
		width *= 0.48
		speed *= 0.45
	elif style == "turner":
		speed *= 0.85
	if tug():
		# Tension rises more slowly than the marker. Keep a little extra time to let go.
		_landing_width = width
		width = minf(0.64, width * 0.66 / marker_speed(difficulty))  # centered at 0.68
	_new_zone()


func tug() -> bool:
	return not off and (style == "long" or (special and round_index == 0))


func steering() -> bool:
	return not off and special and round_index == 1


func turning_soon() -> bool:
	return style == "turner" and not off and fposmod(_phase + PI / 2.0, PI) > PI - 0.7


func _new_zone() -> void:
	time_in_round = 0.0
	reeling = false
	if tug():
		center = 0.68
		marker = 0.0
	elif style == "double":
		center = 0.25 + 0.5 * round_index
	elif style == "turner":
		_span = minf(0.11, (1.0 - width) * 0.5)
		_origin = _rng.randf_range(width * 0.5 + _span, 1.0 - width * 0.5 - _span)
		center = _origin + _span * sin(_phase)
	else:
		center = _rng.randf_range(width * 0.5, 1.0 - width * 0.5)


func press_quality() -> float:
	return clampf(1.0 - absf(marker - center) / (width * 0.5), 0.0, 1.0)


func step(delta: float, press: bool, release: bool = false, way: int = 0) -> Event:
	if finished:
		return Event.NONE
	if hint_left > 0.0:
		hint_left = maxf(0.0, hint_left - delta)
		return Event.NONE
	time_in_round += delta
	if time_in_round >= ROUND_TIME:
		return _score(0.0)
	if off:
		return _score(OFF_SCORE / 1000.0) if press else Event.NONE
	if steering():
		return _score(1.0 if way == turn else 0.0) if way != 0 else Event.NONE
	if tug():
		if reeling:
			_held += delta
			marker = minf(1.0, marker + delta * 0.55 * _pace)
			# Quick taps latch the reel. A held button stops on release.
			if press or (release and _held >= 0.22) or marker >= 1.0:
				return _score(press_quality())
		elif press:
			_held = 0.0
			reeling = true
		return Event.NONE
	if style == "turner":
		_phase += delta * 1.8 * _pace
		center = _origin + _span * sin(_phase)
	marker += direction * speed * delta
	if style == "double" and marker >= 0.5 * (round_index + 1):
		marker = minf(1.0, marker)
		return _score(0.0)
	while marker > 1.0 or marker < 0.0:
		if marker > 1.0:
			marker = 2.0 - marker
			direction = -1.0
		else:
			marker = -marker
			direction = 1.0
	return _score(press_quality()) if press else Event.NONE


func _score(quality: float) -> Event:
	if tug() and special:
		width = _landing_width
	qualities.append(quality)
	round_index += 1
	if round_index >= rounds:
		finished = true
		return Event.FINISHED
	_new_zone()
	return Event.HIT if quality > 0.0 else Event.MISS


## Seconds the needle stays inside the zone of the current step. For tuning and tests.
func window_time() -> float:
	return width / (0.55 * _pace if tug() else speed)


## The tightest timing step of the whole fight, in the same seconds.
func tightest_window() -> float:
	if special and not off:
		return minf(width / (0.55 * _pace), _landing_width / speed)
	return window_time()


func result() -> Dictionary:
	if special and not off:
		# Tire it and land it are the timing steps: miss both and it is gone.
		# Turning it the wrong way costs a quarter of the quality, never the catch.
		var timing: float = 0.0
		var steered: bool = false
		for i: int in qualities.size():
			if i == 1:
				steered = qualities[i] > 0.0
			else:
				timing += qualities[i]
		return { "caught": timing > 0.0, "quality": timing / 2.0 * (1.0 if steered else 0.75) }
	var total: float = 0.0
	for q: float in qualities:
		total += q
	return { "caught": total > 0.0, "quality": total / float(rounds) }
