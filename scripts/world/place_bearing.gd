class_name PlaceBearing
extends RefCounted
## Slice 349: how far and which way a place is from someone on foot, as hint text
## ("Field cal pad: 33 m NE"). Pure maths, no nodes. Points are (x, z) in metres with
## x east and z south, so north is -z. Nothing is saved or sent.

## The eight compass words, clockwise from north.
const WORDS: Array[String] = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
## The same eight, written out for a sentence.
const LONG_WORDS: Array[String] = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
## What the tractor errand's place is called on the arrow.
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


## The compass word written out ("north-east"), or "" when they are the same point.
static func long_word(from: Vector2, to: Vector2) -> String:
	var short: String = bearing_word(from, to)
	return "" if short == "" else LONG_WORDS[WORDS.find(short)]


## "Name: 33 m NE" (SP 811: number, space, unit), or "Name: here" at the place itself.
static func line(place_name: String, from: Vector2, to: Vector2) -> String:
	var metres: int = roundi(from.distance_to(to))
	var word: String = bearing_word(from, to)
	if metres <= 0 or word == "":
		return "%s: %s" % [place_name, HERE]
	return "%s: %s m %s" % [place_name, SP811.integer(metres), word]


## The sentence added to the errand's hint in the farm's bottom hint: how far the errand place is from
## the walker, only while the host is on the way to it or picking up there. Slice 443: the arrow
## beside the phone says the same with a direction, so this shows only with SHOW THE WAY off.
## `from` is the walker's (x, z), Vector2.INF when not on foot; `pad` is the errand place.
static func errand_line(job: int, is_host: bool, from: Vector2, pad: Vector2) -> String:
	if not is_host or from == Vector2.INF or pad == Vector2.INF or GameSettings.show_the_way():
		return ""
	var away_m: float = from.distance_to(pad)
	if job > GameState.TRACTOR_JOB_PICK_UP or away_m <= GameState.TRACTOR_REACH_M:
		return ""
	return "The pad is %s m away." % SP811.integer(roundi(away_m))


## Whether the walkers' own caption steps aside: the host's errand says what to do, so how far
## the tractor is never shows beside it, nor that it needs a part once the part is in hand.
static func drops_caption(job: int, is_host: bool, caption: String) -> bool:
	if not is_host or job >= GameState.TRACTOR_JOB_DONE:
		return false
	return caption.begins_with(FarmWalkers.AWAY_PREFIX) or (caption == GameState.TRACTOR_LOCK_TEXT and job > GameState.TRACTOR_JOB_PICK_UP)
