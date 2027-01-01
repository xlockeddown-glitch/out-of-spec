class_name BenchMoves
extends RefCounted
## Only the local bench deals moves. The host still gets today's game and one score.

const ZERO: Array[String] = ["", "stick", "both", "warm"]
const HOLD: Array[String] = ["", "door", "friend", "pair"]
const POINTS: Array[String] = ["", "check", "return"]
const SURPRISES: Array[String] = [
	"Two paws peek over the edge.", "Dust drifts off the shelf.", "A kettle whistles down the hall.",
	"A spring rolls under the bench.", "A tiny moth checks the lamp.", "Your pencil rolls uphill.",
	"A loose nut spins to a stop.", "Something under the bench purrs."]
const LESSONS: Dictionary = {
	MinigameScore.SET_THE_ZERO: "A zero check shows what the instrument reads with no input.",
	MinigameScore.HOLD_THE_READING: "Wait for the reading to settle before you write it down.",
	MinigameScore.FIXED_POINTS: "Melting ice gives us a temperature we can check again.",
	MinigameScore.PUMP_TO_POINTS: "We check a gauge at several pressures across its range.",
	"both": "Taking the middle from both sides helps cancel play in the gears.",
	"quiet": "A seal shows if someone has opened the case since the check.",
}
static var _bag: Array[String] = []
static var _seen: Dictionary = {}


static func choices(game: String, level: int) -> Array[String]:
	var moves: Array[String] = POINTS
	if game == MinigameScore.SET_THE_ZERO:
		moves = ZERO
	elif game == MinigameScore.HOLD_THE_READING:
		moves = HOLD
	return moves.slice(0, 1 + int(level >= 8) + int(level >= 18) + int(level >= 30))


static func choose(game: String, level: int, world: int, id: String, day: int, last: String) -> String:
	var moves: Array[String] = choices(game, level)
	if moves.size() > 1:
		moves.erase(last)
	return moves[posmod(hash([world, id, day]), moves.size())]


static func quiet(world: int, id: String, day: int, player: String) -> bool:
	return posmod(hash(["quiet", world, id, day, player]), 20) == 0


## Each player's first line about a game. A practice round shows it too, and does
## not use it up: the first real round says it again.
static func lesson(game: String, player: String, practice: bool = false) -> String:
	var key: String = "%s/%s" % [player, game]
	if _seen.has(key):
		return ""
	if not practice:
		_seen[key] = true
	return LESSONS[game]


## A new or loaded farm starts the lessons again.
static func forget_lessons() -> void:
	_seen.clear()


## Marks the bench's CLOSE button. While it holds the focus, a round leaves the
## accept key and the pad's button to it.
const CLOSE_MARK: StringName = &"round_close"


static func close_has_focus(game: Control) -> bool:
	var owner: Control = game.get_viewport().gui_get_focus_owner()
	return owner != null and owner.has_meta(CLOSE_MARK)


static func surprise() -> String:
	if _bag.is_empty():
		_bag = SURPRISES.duplicate()
		_bag.shuffle()
	var line: String = _bag.pop_front()
	_bag.append(line)
	return line


## The check repeats the low point. A full return trip retraces every step.
static func route(count: int, move: String) -> Array[int]:
	var order: Array[int] = []
	for i: int in count:
		order.append(i)
	if move == "check":
		order.append(0)
	elif move == "return":
		for i: int in range(count - 2, -1, -1):
			order.append(i)
	return order
