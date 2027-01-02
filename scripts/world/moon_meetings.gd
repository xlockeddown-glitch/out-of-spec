class_name MoonMeetings
extends RefCounted
## The animals one meets on the moons, at the belt, at the two stations over Mars and in three rooms. They are met like those on the farm (Meetings,
## GameState.animals_met), but each has a small game: the moon mouse's hop is timed, the snow weasel is found again
## after it dug, the station cat is lured down with a toy, the brick tortoise gets its bricks back in order, the
## slipper hedgehog is followed without a noise, the garden mole is found in the hill that shakes, the station hamster's seeds are counted, and the cargo raccoon's lamps
## are touched in its order. The water bear is thawed with a lamp, and one counts the knocks of the crab in the crate.
## What a try is like comes from the farm's seed, the day and the turn, so the host and the player who asks
## work out the same one. The words and the numbers are in data/animals.json.

## "place" is the moon it lives on, and "area" the room.
const KINDS: Dictionary[String, Dictionary] = {
	"moon_mouse": {"place": Shuttle.OWN},
	"snow_weasel": {"place": Shuttle.OUTER_MOONS},
	"station_cat": {"place": Shuttle.BELT},
	"station_hamster": {"place": Shuttle.PHOBOS},
	"cargo_raccoon": {"place": Shuttle.DEIMOS},
	"brick_tortoise": {"area": Hairbreadth.ID},
	"slipper_hedgehog": {"area": QuietHouse.ID},
	"garden_mole": {"area": WinterGarden.ID},
	"water_bear": {"place": Shuttle.PHOBOS},
	"crate_crab": {"place": Shuttle.DEIMOS},
}
const MOST_TURNS: int = 999
const HOLES: int = 3
## The different bricks the tortoise has.
const BRICKS: int = 4
## Where the hedgehog can sit: three places at the back of the room and three in front of them.
const CORNERS: int = 6
## The hills of the garden mole.
const MOLE_HILLS: int = 4
## The cards with a number on them, and the raccoon's lamps.
const CARDS: int = 3
const LAMPS: int = 3
## The water bear's legs come out two at a time.
const WATER_BEAR_PAIRS: int = 4
const KNOCK_PAUSES: int = 7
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
	match kind:
		"station_cat":
			return _cat_plan(made, spec, roll)
		"brick_tortoise":
			return _tortoise_plan(made, spec, roll)
		"slipper_hedgehog":
			return _hedgehog_plan(made, roll)
		"garden_mole":
			return _mole_plan(made, roll)
		"station_hamster":
			return _hamster_plan(made, spec, roll)
		"cargo_raccoon":
			return _raccoon_plan(made, spec, roll)
		"water_bear":
			return _bear_plan(made, roll)
		"crate_crab":
			return _crab_plan(made, spec, roll)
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


## The cat comes down by `path`, pipe by pipe to the floor (0). Before each jump it watches the toy for a while, and
## sometimes it ducks without meaning it. The answer is how many jumps it made.
static func _cat_plan(made: Dictionary, spec: Dictionary, roll: int) -> Dictionary:
	var path: Array[int] = []
	var waits: Array[int] = []
	var feints: Array[bool] = []
	path.assign(spec.path)
	for i: int in path.size() - 1:
		waits.append(_between(roll, 1 + i, words(made.kind).wait_s))
		feints.append(ZoneDepth.draw(roll, 20 + i, int(words(made.kind).feint_one_in)) == 0)
	made.path = path
	made.waits = waits
	made.feints = feints
	made.answer = path.size() - 1
	return made


## The order of the bricks from the head to the tail, and which of them falls where.
static func _tortoise_plan(made: Dictionary, spec: Dictionary, roll: int) -> Dictionary:
	var order: Array[int] = []
	var falls: Array[int] = []
	var bag: Array = range(BRICKS)
	for i: int in int(spec.bricks):
		order.append(bag.pop_at(ZoneDepth.draw(roll, i, bag.size())))
	var spots: Array = range(order.size())
	for i: int in order.size():
		falls.append(spots.pop_at(ZoneDepth.draw(roll, 10 + i, spots.size())))
	made.order = order
	made.falls = falls
	made.answer = order_code(order)
	return made


## An order of bricks or lamps as one number.
static func order_code(order: Array[int]) -> int:
	var code := 0
	for which: int in order:
		code = code * (BRICKS + 1) + which + 1
	return code


## The corners it goes to, one after the other, enough for every stop and every fright. The next one is
## always on the other side of the room, so there is some way to go. The answer says that somebody got to it.
static func _hedgehog_plan(made: Dictionary, roll: int) -> Dictionary:
	var at := ZoneDepth.draw(roll, 0, CORNERS)
	var path: Array[int] = [at]
	for i: int in int(words(made.kind).frights) + int(words(made.kind).stops) - 1:
		var others: Array[int] = []
		for corner: int in CORNERS:
			if corner / 3 != at / 3 and corner % 3 != at % 3:
				others.append(corner)
		at = others[ZoneDepth.draw(roll, 1 + i, others.size())]
		path.append(at)
	made.path = path
	made.answer = 1
	return made


## The hills it goes to, one after the other, enough for every knock and every miss. The answer says that somebody
## knocked often enough.
static func _mole_plan(made: Dictionary, roll: int) -> Dictionary:
	var at := ZoneDepth.draw(roll, 0, MOLE_HILLS)
	var path: Array[int] = [at]
	for i: int in int(words(made.kind).pops) + int(words(made.kind).misses) - 1:
		at = (at + 1 + ZoneDepth.draw(roll, 1 + i, MOLE_HILLS - 1)) % MOLE_HILLS
		path.append(at)
	made.path = path
	made.answer = 1
	return made


## What goes into its cheeks, seed by seed or two at once, and -1 where one slips out again. The cards have the right
## number and the two next to it, the lowest first.
static func _hamster_plan(made: Dictionary, spec: Dictionary, roll: int) -> Dictionary:
	var puts: Array[int] = []
	var times := int(spec.puts[0]) + ZoneDepth.draw(roll, 0, int(spec.puts[1]) - int(spec.puts[0]) + 1)
	var pair := ZoneDepth.draw(roll, 1, times)
	for i: int in times:
		puts.append(2 if spec.get("pairs", false) and (i == pair or ZoneDepth.draw(roll, 10 + i, int(words(made.kind).pair_one_in)) == 0) else 1)
	if spec.get("drops", false):
		puts.insert(2 + ZoneDepth.draw(roll, 2, times - 2), -1)
	var total := 0
	for put: int in puts:
		total += put
	var cards: Array[int] = []
	var low := total - ZoneDepth.draw(roll, 3, CARDS)
	for i: int in CARDS:
		cards.append(low + i)
	made.puts = puts
	made.cards = cards
	made.beat_s = float(spec.beat_s)
	made.answer = total
	return made


## The lamps it touches, one after the other. Only a try that says so has the same one two times running.
static func _raccoon_plan(made: Dictionary, spec: Dictionary, roll: int) -> Dictionary:
	var order: Array[int] = [ZoneDepth.draw(roll, 0, LAMPS)]
	var count := int(spec.lamps[0]) + ZoneDepth.draw(roll, 1, int(spec.lamps[1]) - int(spec.lamps[0]) + 1)
	var again := 1 + ZoneDepth.draw(roll, 2, count - 1) if spec.get("twice", false) else -1
	for i: int in range(1, count):
		order.append(order[-1] if i == again else (order[-1] + 1 + ZoneDepth.draw(roll, 10 + i, LAMPS - 1)) % LAMPS)
	made.order = order
	made.beat_s = float(spec.beat_s)
	made.answer = order_code(order)
	return made


## After which pairs of legs it shivers and gets colder again. The answer says that all of them are out.
static func _bear_plan(made: Dictionary, roll: int) -> Dictionary:
	var shivers: Array[bool] = []
	for i: int in WATER_BEAR_PAIRS:
		shivers.append(ZoneDepth.draw(roll, 1 + i, int(words(made.kind).shiver_one_in)) == 0)
	made.shivers = shivers
	made.answer = 1
	return made


## How often it knocks in each round, never as often as in the one before, and after which knocks it takes a little
## longer. The answer is the rounds as the digits of one number.
static func _crab_plan(made: Dictionary, spec: Dictionary, roll: int) -> Dictionary:
	var rounds: Array[int] = []
	var pauses: Array[bool] = []
	made.answer = 0
	for i: int in spec.knocks.size():
		var counts: Array = range(int(spec.knocks[i][0]), int(spec.knocks[i][1]) + 1)
		if i > 0:
			counts.erase(rounds[-1])
		rounds.append(counts[ZoneDepth.draw(roll, 1 + i, counts.size())])
		made.answer = made.answer * 10 + rounds[-1]
	for i: int in KNOCK_PAUSES:
		pauses.append(ZoneDepth.draw(roll, 20 + i, int(words(made.kind).pause_one_in)) == 0)
	made.rounds = rounds
	made.pauses = pauses
	return made


## A number of milliseconds between two of seconds, in hundredths.
static func _between(roll: int, tag: int, span: Array) -> int:
	var low := roundi(float(span[0]) * 100.0)
	return 10 * (low + ZoneDepth.draw(roll, tag, roundi(float(span[1]) * 100.0) - low + 1))


## Whether `answer` is right, and what is said to it: { "good", "line" }.
static func reply(made: Dictionary, answer: int, shown_ms: int = -1) -> Dictionary:
	var say := words(made.kind)
	if made.kind != "moon_mouse":
		var found: bool = answer == made.answer
		return {"good": found, "line": made.line if found else say.empty}
	var off: int = answer - made.answer
	var good: bool = absi(off) <= roundi(float(say.good_s) * 1000.0)
	var line: String = say.read + " " + made.line if good else (say.early if off < 0 else say.late)
	return {"good": good, "line": line.format({
		"read": SP811.number((shown_ms if shown_ms >= 0 else answer) / 1000.0, 1), "time": SP811.number(made.answer / 1000.0, 1),
		"mars": SP811.number(made.answer / 1000.0 * MoonGravity.OWN_FALL_MPS2 / MoonGravity.MARS_FALL_MPS2, 1),
	})}


## What the first one to meet it today is given. Your own moon has nothing to carry home.
static func gift(world_seed: int, kind: String, day: int) -> String:
	if kind == "moon_mouse":
		return ""
	return ["stone", "seed_stock"][ZoneDepth.draw(ZoneDepth.stream(world_seed, kind + "_gift", 0, day), 0, 2)]
