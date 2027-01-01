extends RefCounted
## Only the finished log travels. Both ends draw the same faults from the farm seed.

const AT := Vector2(-15.25, -6.0)
const REACH := 2.0
const STEPS := [1, 5, 12, 24, 40]
const DAILY := 3
const SIZE := 16
const LIMIT := 60
const GAPS := "abcdefghijklmno"
const SWAPS := "0123456789pqrstu"
const GONE := "That string isn't in the box."
const NEW_DAY := "Fresh strings today. Come pick one!"
const VERB := "Mend a lamp string"

var dead: Array[int]
var faults: int
var touches: int = 0
var low: int = 0
var high: int = SIZE
var history: String = ""
var message: String = "Power starts on the left. Try the middle gap."

static func daily(farm: Node, who: String) -> int:
	return DAILY + int(farm.skill_perk("extra_strings", who))

static func draw(world_seed: int, day: int, slot: int) -> Array[int]:
	var roll := ZoneDepth.stream(world_seed, "lamps", slot, day)
	var first := ZoneDepth.draw(roll, 0, SIZE)
	# Alternate the first string's parity, so consecutive boxes always differ.
	if slot == 0:
		first = (first & 14) + ((world_seed ^ day) & 1)
	var result: Array[int] = [first]
	if slot == 1 + ZoneDepth.draw(ZoneDepth.stream(world_seed, "double", 0, day), 0, 2):
		result.append((first + 1 + ZoneDepth.draw(roll, 1, SIZE - 1)) % SIZE)
		result.sort()
	return result

func _init(broken: Array[int]) -> void:
	dead = broken.duplicate()
	faults = dead.size()

func neat_limit(tidy_neat: bool, spare: int = 0) -> int:
	return (6 if tidy_neat else 4) * faults + spare

func grade(tidy_neat: bool = false, spare: int = 0) -> String:
	return "neat" if touches <= neat_limit(tidy_neat, spare) else "tidy" if touches <= 6 * faults else "done"

# A capital records power. Replaying the reading checks both position and answer.
func touch(gap: int) -> void:
	var live := gap <= dead[0]
	if live:
		low = maxi(low, gap)
	else:
		high = mini(high, gap)
	message = "Power reaches here" if live else "No power here"
	_record(GAPS[gap - 1].to_upper() if live else GAPS[gap - 1])
	touches += 1

func swap(index: int) -> void:
	if index not in dead:
		touches += 1
		message = "Still dark. Check lamps %d to %d." % [low + 1, high] if high > low + 1 else "The marks point to lamp %d." % high
	else:
		dead.erase(index)
		# Downstream readings expire when the first break is bridged.
		if dead.is_empty() or index < dead[0]:
			low = index + 1
			high = SIZE
		message = "One fixed. Test again for the other."
	_record(SWAPS[index])

func _record(code: String) -> void:
	# After the grade bottoms out, discard an old probe or miss, never a repair.
	if history.length() == LIMIT:
		for i: int in history.length():
			if history[i] in GAPS or history[i] in GAPS.to_upper() or history.count(history[i]) > 1:
				history = history.erase(history.rfind(history[i]), 1)
				break
	history += code

func replay(actions: String) -> bool:
	if actions.length() > LIMIT:
		return false
	for code: String in actions:
		if dead.is_empty():
			return false
		var index := SWAPS.find(code)
		if index >= 0:
			swap(index)
		elif code in GAPS or code in GAPS.to_upper():
			touch(GAPS.find(code.to_lower()) + 1)
			if history[-1] != code:
				return false
		else:
			return false
	return dead.is_empty()

static func today(book: Dictionary, who: String, day: int) -> int:
	var row: Dictionary = book.get("players", {}).get(who, {})
	return row.mask if row.get("day") == day else 0

## Without the row of a player this farm forgets. Their strings stay up, so the total stays.
static func without(book: Dictionary, who: String) -> Dictionary:
	if not book.get("players", {}).has(who):
		return book
	var players: Dictionary = book.players.duplicate()
	players.erase(who)
	return {"total": book.total, "players": players}

## The total may be more than the rows add up to: a forgotten player's strings still count.
static func valid(book: Dictionary) -> bool:
	if book.is_empty():
		return true
	if book.size() != 2 or not book.get("total") is int or not book.get("players") is Dictionary or book.players.size() > GameState.MAX_KNOWN_GUESTS + 1:
		return false
	var sum: int = 0
	for who: Variant in book.players:
		if not who is String or who.length() > 16 or who != "player_%d" % who.trim_prefix("player_").to_int() or who.trim_prefix("player_").to_int() < 1:
			return false
		var row: Variant = book.players[who]
		if not row is Dictionary or row.size() != 4:
			return false
		for key: String in ["day", "mask", "count", "neat"]:
			if not row.get(key) is int or row[key] < 0 or row[key] > 1000000000:
				return false
		if row.mask < 1 or row.mask > 31 or row.count < String.num_int64(row.mask, 2).count("1") or row.neat > row.count:
			return false
		sum += row.count
	return book.total > 0 and sum <= book.total and book.total <= 1000000000
