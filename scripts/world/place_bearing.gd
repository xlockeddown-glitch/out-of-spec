class_name PlaceBearing
extends RefCounted
## Slice 349: how far and which way a place is from someone on foot, as hint text
## ("Field cal pad: 33 m NE"). Pure maths, no nodes. Points are (x, z) in metres with
## x east and z south, so north is -z. Nothing is saved or sent.

## The eight compass words, clockwise from north.
const WORDS: Array[String] = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
## What the tractor errand's place is called at the start of the hint's line.
const ERRAND_LABEL: String = "Field cal pad"
## Text after the name when the place is less than half a metre away.
const HERE: String = "here"


## The compass word for the way from `from` to `to`, or "" when they are the same point.
static func bearing_word(from: Vector2, to: Vector2) -> String:
	var way: Vector2 = to - from
	if way.is_zero_approx():
		return ""
	# Clockwise from north: east is +x, north is -z.
	var turn: float = atan2(way.x, -way.y)
	return WORDS[posmod(roundi(turn / (PI / 4.0)), WORDS.size())]


## "Name: 33 m NE" (SP 811: number, space, unit), or "Name: here" at the place itself.
static func line(place_name: String, from: Vector2, to: Vector2) -> String:
	var metres: int = roundi(from.distance_to(to))
	var word: String = bearing_word(from, to)
	if metres <= 0 or word == "":
		return "%s: %s" % [place_name, HERE]
	return "%s: %s m %s" % [place_name, SP811.integer(metres), word]


## The errand's extra hint line for the farm's bottom hint: where the errand place is
## from the walker, only while the host's tractor job is on its run or pick-up step and
## this player (the host) is on foot. `from` is the walker's (x, z), Vector2.INF when
## not on foot; `pad` is the errand place, Vector2.INF when unknown. "" otherwise.
static func errand_line(job: int, is_host: bool, from: Vector2, pad: Vector2) -> String:
	if not is_host or from == Vector2.INF or pad == Vector2.INF:
		return ""
	if job != GameState.TRACTOR_JOB_RUN and job != GameState.TRACTOR_JOB_PICK_UP:
		return ""
	return line(ERRAND_LABEL, from, pad)


## Whether the walker's rover-distance caption should be dropped: the errand line
## already gives a distance, and the hint never prints two.
static func drops_caption(errand: String, caption: String) -> bool:
	return errand != "" and caption.begins_with(FarmWalkers.AWAY_PREFIX)
