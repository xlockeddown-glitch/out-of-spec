class_name MoonMeetings
extends RefCounted
## The animals one meets on the moons. They are met like those on the farm (Meetings, GameState.animals_met), but
## each has a small game: the moon mouse's hop is timed, and the snow weasel is found again after it dug.
## What a try is like comes from the farm's seed, the day and the turn, so the host and the player who asks
## work out the same one. The words and the numbers are in data/animals.json.

const KINDS: Dictionary[String, Dictionary] = {
	"moon_mouse": {"place": Shuttle.OWN},
	"snow_weasel": {"place": Shuttle.OUTER_MOONS},
}
const MOST_TURNS: int = 999
const HOLES: int = 3
## Turns of one day are this far apart in the deal, so the second one is not tomorrow's. No deal's length is a multiple.
const TURN_STEP: int = 3


static func words(kind: String) -> Dictionary:
	return DataManager.get_value(&"animals", "meetings/" + kind)


## Which of `count` tries this day has. All of them come up once before any comes again, and never two days running.
static func deal(world_seed: int, kind: String, day: int, count: int) -> int:
	var block := floori(float(day) / count)
	var order := _shuffled(world_seed, kind, block, count)
	if count > 2 and order[0] == _shuffled(world_seed, kind, block - 1, count)[-1]:
		order[0] = order[1]
		order[1] = _shuffled(world_seed, kind, block, count)[0]
	return order[posmod(day, count)]


static func _shuffled(world_seed: int, kind: String, block: int, count: int) -> Array[int]:
	var bag: Array = range(count)
	var roll := ZoneDepth.stream(world_seed, kind + "_deal", 0, block)
	var order: Array[int] = []
	for i: int in count:
		order.append(bag.pop_at(ZoneDepth.draw(roll, i, bag.size())))
	return order


## Turn `turn` of the day: { "kind", "id", "line", "answer" } and what the animal does until then.
static func plan(world_seed: int, kind: String, day: int, turn: int) -> Dictionary:
	var tries: Array = words(kind).tries
	var which := posmod(deal(world_seed, kind, day, tries.size()) + turn * TURN_STEP, tries.size())
	var spec: Dictionary = tries[which]
	var roll := ZoneDepth.stream(world_seed, kind, turn, day)
	var made := {"kind": kind, "id": spec.id, "line": spec.line}
	if kind == "moon_mouse":
		made.answer = _between(roll, 0, spec.seconds)
		made.wait_ms = _between(roll, 1, words(kind).wait_s)
		return made
	# Every hole it goes to is one of the other two. Now and then it goes there by way of the middle,
	# but never when there are two of them: they would meet there, and nobody could tell which is which.
	var at := ZoneDepth.draw(roll, 0, HOLES)
	var path: Array[int] = [at]
	var bends: Array[bool] = [false]
	for i: int in int(spec.moves[0]) + ZoneDepth.draw(roll, 1, int(spec.moves[1]) - int(spec.moves[0]) + 1):
		at = (at + 1 + ZoneDepth.draw(roll, 10 + i, HOLES - 1)) % HOLES
		path.append(at)
		bends.append(spec.get("bends", true) and ZoneDepth.draw(roll, 30 + i, int(words(kind).bend_one_in)) == 0)
	made.path = path
	made.bends = bends
	made.beat_s = float(spec.beat_s)
	made.answer = at
	return made


## A number of milliseconds between two of seconds, in hundredths.
static func _between(roll: int, tag: int, span: Array) -> int:
	var low := roundi(float(span[0]) * 100.0)
	return 10 * (low + ZoneDepth.draw(roll, tag, roundi(float(span[1]) * 100.0) - low + 1))


## Whether `answer` is right, and what is said to it: { "good", "line" }.
static func reply(made: Dictionary, answer: int) -> Dictionary:
	var say := words(made.kind)
	if made.kind != "moon_mouse":
		var found: bool = answer == made.answer
		return {"good": found, "line": made.line if found else say.empty}
	var off: int = answer - made.answer
	var good: bool = absi(off) <= roundi(float(say.good_s) * 1000.0)
	var line: String = say.read + " " + made.line if good else (say.early if off < 0 else say.late)
	return {"good": good, "line": line.format({
		"read": SP811.number(answer / 1000.0, 1), "time": SP811.number(made.answer / 1000.0, 1),
		"mars": SP811.number(made.answer / 1000.0 * MoonGravity.OWN_FALL_MPS2 / MoonGravity.MARS_FALL_MPS2, 1),
	})}


## What the first one to meet it today is given. Your own moon has nothing to carry home.
static func gift(world_seed: int, kind: String, day: int) -> String:
	if KINDS[kind].place == Shuttle.OWN:
		return ""
	return ["stone", "seed_stock"][ZoneDepth.draw(ZoneDepth.stream(world_seed, kind + "_gift", 0, day), 0, 2)]
