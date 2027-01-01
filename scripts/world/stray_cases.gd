class_name StrayCases
extends RefCounted

const AT := Vector3(-8, 0, 16)
const REACH := 3.0
const SIZES: Array[int] = [5, 7]
const STEPS: Array[int] = [1, 5, 12, 24, 40]
const LIMIT := 55
const MAX_COUNT := 1000000000
const SIGN := "Lost on the way to Mars years ago. Nobody has a key. Help return them! A note inside may say who to write to."
const THINGS: Array[String] = [
	"A snow globe of a town where it never snows. They must have missed home.",
	"One very long sock. They were still learning when to stop.",
	"A trophy for coming fourth. Their dad made it.",
	"A tiny teapot. They took tea with a mouse.",
	"A toy rocket. They gave the window seat to a pea.",
	"A spare birthday. They packed candles for anyone who missed theirs.",
	"A pressed daisy. They saved the one the goat missed.",
	"A rubber duck. They listed it as next of kin.",
	"A paper crown. They let the shortest cousin be monarch.",
	"A jar of buttons. They kept a spare for every friend.",
	"A woolly scarf. They knitted it for a cold telescope.",
	"A little bell. They taught the cat to call them for supper.",
]

var order: Array[int]
var up: Array[int] = []
var ruled: Array[int] = []
var presses := ""
var count := 0

static func near(at: Vector3, slack: float = 0.0) -> bool:
	return at.is_finite() and Vector2(at.x - AT.x, at.z - AT.z).length() <= REACH + slack

# Read a permutation by rank. 37 is coprime to both factorials, so consecutive days always differ.
static func pins(world: int, day: int, which: int) -> Array[int]:
	var rank: int = ZoneDepth.stream(world, "luggage", which, 0) + day * 37
	var left: Array = range(SIZES[which])
	var out: Array[int] = []
	while not left.is_empty():
		var index: int = rank % left.size()
		rank /= left.size()
		out.append(left.pop_at(index))
	return out

# The first five are the shelf pieces. Use a separate seed so the shelf never hints at a lock.
static func packed(world: int, opened: int) -> int:
	var slot := opened % THINGS.size()
	var stream := ZoneDepth.stream(world, "packed", 0, 0)
	return pins(stream, 0, 0)[slot] if slot < 5 else 5 + pins(stream, 0, 1)[slot - 5]

static func inside(world: int, opened: int) -> String:
	return THINGS[packed(world, opened)]

# The larger half after a miss has floor(n/2) candidates. Tidy allows twice the misses.
static func grade(n: int, used: int, allowance: float = 1.0) -> String:
	var clean := 0
	for remaining: int in range(1, n + 1):
		var choices := remaining
		while choices > 0:
			clean += 1
			choices >>= 1
	return "clean" if used <= roundi(clean * allowance) else ("tidy" if used <= roundi((2 * clean - n) * allowance) else "open")

func press(pin: int) -> String:
	if up.size() == order.size() or pin < 0 or pin >= order.size():
		return ""
	count += 1
	var next: int = order[up.size()]
	# Reserve one slot per unset pin. Beyond tidy, extra misses cannot affect the result.
	if pin == next or presses.length() < LIMIT - (order.size() - up.size()):
		presses += str(pin)
	if pin == next:
		up.append(pin)
		ruled.clear()
		return "Click!"
	for i: int in order.size():
		if (i <= pin if next > pin else i >= pin) and i not in up and i not in ruled:
			ruled.append(i)
	return "Try to the right." if next > pin else "Try to the left."

func replay(sequence: String) -> bool:
	if sequence.length() > LIMIT:
		return false
	for digit: String in sequence:
		if press(digit.unicode_at(0) - 48).is_empty():
			return false
	return up.size() == order.size()

static func mask(row: Dictionary, day: int) -> int:
	return row.mask if row.get("day") == day else 0

static func valid(book: Variant, guests: Dictionary) -> bool:
	if not book is Dictionary or book.is_typed():
		return false
	# The long jump and the seesaw are kept in here too. MoonPlay checks its own part.
	book = book.duplicate()
	book.erase(MoonPlay.KEY)
	if book.is_empty():
		return true
	if book.size() != 2 or not book.get("total") is int or book.total < 1 or book.total > MAX_COUNT:
		return false
	if not book.get("players") is Dictionary or book.players.is_typed() or book.players.size() > GameState.MAX_KNOWN_GUESTS + 1:
		return false
	var remaining: int = book.total
	for id: Variant in book.players:
		if not id is String or (id != GameState.HOST_PLAYER_ID and id not in guests.values()):
			return false
		var row: Variant = book.players[id]
		if not row is Dictionary or row.is_typed() or row.size() != 4:
			return false
		for key: String in ["opened", "clean", "day", "mask"]:
			if not row.get(key) is int or row[key] < 0 or row[key] > MAX_COUNT:
				return false
		if row.mask < 1 or row.mask > 3 or row.opened < (2 if row.mask == 3 else 1) or row.clean > row.opened:
			return false
		remaining -= row.opened
	return remaining >= 0
