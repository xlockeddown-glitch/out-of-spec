extends RefCounted

const AT := Vector2(4.55, -4.45)
const REACH := 2.0
const VERB := "Play the chimes"
const SAVED := "Already saved for today."
const NEW_DAY := "A new day! Come hear the new tunes."
# [PLACEHOLDER] Lengths, pay and additions to the corner.
const LENGTHS := [4, 5, 7]
const STEPS := [1, 5, 12, 24, 40]
const TITLES := ["Waltz for a Left Boot", "The Turnip's Farewell", "Peas on Parade",
	"A Tuba in the Tub", "Gravy Goes North", "The Bashful Ladle", "Wiggle Your Elbows",
	"Soup in Boots", "A Jig for Jam", "The Snoring Spoon", "Two Hats Late",
	"Pickle Polka", "Pardon My Parsnip", "Where Is My Knee?", "The Great Sock Escape"]

# Count performances so even someone who misses days gets the whole programme.
static func title(world_seed: int, count: int) -> String:
	var roll := ZoneDepth.stream(world_seed, "programme", 0, 0)
	var stride: int = [1, 2, 4, 7, 8, 11, 13, 14][ZoneDepth.draw(roll, 0, 8)]
	return TITLES[(ZoneDepth.draw(roll, 1, 15) + stride * count) % 15]

# Work backwards from the landing note, moving one or two places on a pentatonic scale.
static func tune(world_seed: int, day: int, slot: int) -> String:
	var roll := ZoneDepth.stream(world_seed, "chimes", slot, day)
	var note := 1 + 2 * ZoneDepth.draw(roll, 0, 2)
	var notes := str(note)
	for i: int in range(1, LENGTHS[slot]):
		var choices: Array[int] = []
		for step: int in [-2, -1, 1, 2]:
			if note + step in range(1, 6):
				choices.append(note + step)
		note = choices[ZoneDepth.draw(roll, i, choices.size())]
		notes = str(note) + notes
	return notes

# If the clock goes back, offer free play until it catches up.
static func mask(row: Dictionary, day: int) -> int:
	var last: int = row.get("day", -1)
	return 7 if last > day else row.mask if last == day else 0

static func valid(book: Variant, guests: Dictionary) -> bool:
	if not book is Dictionary or book.is_typed():
		return false
	if book.is_empty():
		return true
	if book.size() != 2 or not book.get("total") is int or book.total < 1 or book.total > 1000000000:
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
		for key: String in ["day", "mask", "count", "sets"]:
			if not row.get(key) is int or row[key] < 0 or row[key] > 1000000000:
				return false
		if row.mask < 1 or row.mask > 7:
			return false
		var previous: int = row.count - [0, 1, 1, 2, 1, 2, 2, 3][row.mask]
		var full: int = row.sets - int(row.mask == 7)
		if full < 0 or previous < 3 * full or previous > 2 * row.day + full:
			return false
		remaining -= row.count
	return remaining >= 0
