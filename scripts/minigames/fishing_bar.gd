class_name FishingBar
extends RefCounted
## Slice 326 fishing minigame, pure logic (the Control is scripts/ui/fishing_ui.gd).
## A marker sweeps back and forth over 0..1; press while it is inside the zone.
## Three rounds; the result quality is the mean press quality, and the fish
## escapes only if every round missed. [PLACEHOLDER] numbers throughout.

const ROUNDS: int = 3
const ROUND_TIME: float = 6.0
const ZONE_BASE: float = 0.14
const ZONE_PER_LEVEL: float = 0.0035
const ZONE_EASE: float = 0.20
const ZONE_MIN: float = 0.08
const ZONE_MAX: float = 0.6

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


## The zone's width: wider with Fishing level, narrower for harder species (0..1).
static func zone_width(level: int, difficulty: float) -> float:
	return clampf(ZONE_BASE + ZONE_PER_LEVEL * float(level - 1) + ZONE_EASE * (1.0 - clampf(difficulty, 0.0, 1.0)), ZONE_MIN, ZONE_MAX)


static func marker_speed(difficulty: float) -> float:
	return 0.9 + 1.4 * clampf(difficulty, 0.0, 1.0)


func _init(level: int = 1, difficulty: float = 0.5, rng: RandomNumberGenerator = null) -> void:
	_rng = rng
	if _rng == null:
		_rng = RandomNumberGenerator.new()
		_rng.randomize()
	width = zone_width(level, difficulty)
	speed = marker_speed(difficulty)
	_new_zone()


func _new_zone() -> void:
	center = _rng.randf_range(width * 0.5, 1.0 - width * 0.5)
	time_in_round = 0.0


## Quality of a press at the marker's place: 1 in the zone's middle, 0 outside it.
func press_quality() -> float:
	return clampf(1.0 - absf(marker - center) / (width * 0.5), 0.0, 1.0)


## Advances by `delta` seconds; `press` is true on the frame the button goes down.
func step(delta: float, press: bool) -> Event:
	if finished:
		return Event.NONE
	marker += direction * speed * delta
	# Bounce as often as needed, so a large delta cannot overshoot past the far edge.
	while marker > 1.0 or marker < 0.0:
		if marker > 1.0:
			marker = 2.0 - marker
			direction = -1.0
		else:
			marker = -marker
			direction = 1.0
	marker = clampf(marker, 0.0, 1.0)
	time_in_round += delta
	var scored: bool = false
	var quality: float = 0.0
	if press:
		quality = press_quality()
		scored = true
	elif time_in_round >= ROUND_TIME:
		scored = true
	if not scored:
		return Event.NONE
	qualities.append(quality)
	round_index += 1
	if round_index >= ROUNDS:
		finished = true
		return Event.FINISHED
	_new_zone()
	return Event.HIT if quality > 0.0 else Event.MISS


## { caught, quality }: caught unless every round missed; quality is the mean (0..1).
func result() -> Dictionary:
	var total: float = 0.0
	for q: float in qualities:
		total += q
	var mean: float = total / float(ROUNDS)
	return { "caught": total > 0.0, "quality": mean }
