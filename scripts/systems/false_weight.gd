class_name FalseWeight
extends RefCounted

const TABLE := Vector3(18, 0, 2)
const REACH: float = 3.0
const LIMIT: int = 20
const EXTRA_SET_SOLVES: int = 30
const DIGITS: String = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_"
const SAVED: String = "Already saved."
const LINES: Array[String] = [
	"Somebody polished it every day for forty years.",
	"It is chocolate in foil.",
	"The last owner had it hollowed out for a spare key.",
	"A spider moved in. Then the piano arrived.",
	"The stamp says BRASS. The bite marks say cheese.",
	"Somebody filled the dent with a smaller weight.",
	"It came from a set of very convincing fridge magnets.",
	"The handle unscrews. Inside is a tiny apology.",
	"It was a doorstop until the door won.",
	"A prospector struck gold and needed somewhere to hide it.",
	"The apprentice cast this one in the shape of the mould.",
	"It came back from the laundry with a sock inside.",
]

# A negative number means light. One bit per weight on each pan.
var possible: Array[int] = []
var marks: Array[int] = []
var proof: String = ""
var hidden: int
var kind: int

# The extra set steps by 7, so the easy set's answer names its weight only one day in nine.
static func answer(world: int, day: int, which: int) -> int:
	var roll: int = (ZoneDepth.stream(world, "false_weight", which, 0) + day * (7 if which == 2 else 5)) % (16 if which == 1 else 9)
	return -1 - roll if roll < 8 or which != 1 else roll - 7

static func daily(farm: Node, who: String) -> int:
	var solved: int = row(farm.false_weights, who).count
	return 3 if solved >= EXTRA_SET_SOLVES or farm.skill_perk("extra_weight", who) > 0 else 2

# Both ends rule out the same true weights. Keep the answer and both
# original sets independent of the number of hints and extra sets.
static func puzzle(farm: Node, who: String, day: int, which: int) -> FalseWeight:
	var game := FalseWeight.new(which, answer(farm.world_seed, day, which))
	var keep: int = roundi(game.marks.size() * farm.skill_perk("weight_hint", who))
	var others: Array = range(1, game.marks.size() + 1)
	others.erase(absi(game.hidden))
	var roll: int = ZoneDepth.stream(farm.world_seed, "weight_hint", which, day)
	for i: int in game.marks.size() - keep:
		var number: int = others.pop_at(ZoneDepth.draw(roll, i, others.size()))
		game.marks[number - 1] = 0
		game.possible.erase(-number)
		game.possible.erase(number)
	return game

static func story(world: int, ordinal: int) -> String:
	return LINES[(ZoneDepth.stream(world, "brass", 0, 0) + ordinal * 5) % 12]

func _init(which: int, secret: int) -> void:
	kind = which
	hidden = secret
	for number: int in range(1, 9 if kind == 1 else 10):
		possible.append(-number)
		if kind == 1:
			possible.append(number)
		marks.append(3 if kind == 1 else 1)

static func tip(secret: int, left: int, right: int) -> int:
	var bit: int = 1 << (absi(secret) - 1)
	return signi(secret) * (int(bool(left & bit)) - int(bool(right & bit)))

static func encode(left: int, right: int) -> String:
	var bits: int = left | (right << 9)
	return DIGITS[bits & 63] + DIGITS[(bits >> 6) & 63] + DIGITS[bits >> 12]

func count() -> int:
	return marks.size() - marks.count(0)

func weigh(left: int, right: int) -> bool:
	if left <= 0 or right <= 0 or (left & right) or (left | right) >= 1 << marks.size():
		return false
	if String.num_int64(left, 2).count("1") != String.num_int64(right, 2).count("1"):
		return false
	var before: int = possible.size()
	var result: int = tip(hidden, left, right)
	marks.fill(0)
	for candidate: int in possible.duplicate():
		if tip(candidate, left, right) != result:
			possible.erase(candidate)
		else:
			marks[absi(candidate) - 1] |= 1 if candidate < 0 else 2
	# Keep six even if wasted (already "found"), then only strict reductions.
	# At least one answer remains, and the first weighing removes at least two.
	if proof.length() < 18 or before > possible.size():
		proof += encode(left, right)
	return true

func proves(named: int, text: String) -> bool:
	if text.length() > LIMIT * 3 or text.length() % 3:
		return false
	for i: int in range(0, text.length(), 3):
		var bits: int = 0
		for j: int in 3:
			var digit: int = DIGITS.find(text[i+j])
			if digit < 0:
				return false
			bits |= digit << (6*j)
		if not weigh(bits & 511, bits >> 9):
			return false
	return count() == 1 and named == absi(possible[0])

func grade() -> String:
	var extra: int = proof.length() / 3 - 2 - int(kind == 1)
	return "neat" if extra <= 0 else ("sound" if extra <= 2 else "found")

# Columns of the two easy rows give all nine pairs of outcomes. The hard
# columns are nonzero and distinct even up to reversal (heavy vs light).
static func plan(secret: int, which: int) -> String:
	var game := FalseWeight.new(which, secret)
	for pair: Array in ([[7, 56], [73, 146]] if which != 1 else [[80, 160], [38, 88], [193, 26]]):
		game.weigh(pair[0], pair[1])
		if game.count() == 1:
			break
	return game.proof

static func row(book: Dictionary, who: String) -> Dictionary:
	return book.get("rows", {}).get(who, {"day": -1, "count": 0, "neat": 0, "today": []})

static func receipt(record: Dictionary, day: int, which: int) -> int:
	if record.day == day:
		for i: int in record.today.size():
			if record.today[i].begins_with(str(which)):
				return i
	return -1

static func valid(book: Variant) -> bool:
	if not book is Dictionary:
		return false
	if book.is_empty():
		return true
	if book.size() != 2 or not book.get("total") is int or book.total < 1 or book.total > 1000000000:
		return false
	if not book.get("rows") is Dictionary or book.rows.size() > GameState.MAX_KNOWN_GUESTS + 1:
		return false
	var accounted: int = 0
	for who: Variant in book.rows:
		if not who is String or who.length() > 24 or not who.begins_with("player_"):
			return false
		var suffix: String = who.substr(7)
		if not suffix.is_valid_int() or suffix.to_int() < 1 or str(suffix.to_int()) != suffix:
			return false
		var r: Variant = book.rows[who]
		if not r is Dictionary or r.size() != 4 or not r.get("day") is int or r.day < 0 or r.day > 1000000000:
			return false
		if not r.get("count") is int or r.count < 1 or r.count > book.total or not r.get("neat") is int:
			return false
		if not r.get("today") is Array or r.today.size() not in [1, 2, 3] or r.count > 3 * r.day + r.today.size():
			return false
		var neat: int = 0
		var kinds: Array[String] = ["0", "1", "2"]
		for stamp: Variant in r.today:
			if not stamp is String or stamp.length() < 2 or stamp.length() > 6 or stamp[0] not in kinds or stamp.substr(1) not in ["neat", "sound", "found"]:
				return false
			kinds.erase(stamp[0])
			neat += int(stamp.substr(1) == "neat")
		if r.neat < neat or r.count - r.neat < r.today.size() - neat:
			return false
		accounted += r.count
	return accounted <= book.total

# Test the proposed book before committing, including after a clock rewind.
static func record(book: Dictionary, who: String, day: int, which: int, rating: String) -> Dictionary:
	var r: Dictionary = row(book, who)
	if day < r.day:
		return {}
	var stamps: Array = []
	if day == r.day:
		stamps.append_array(r.today)
	stamps.append(str(which) + rating)
	var rows: Dictionary = {}
	rows.merge(book.get("rows", {}))
	rows[who] = {"day": day, "count": r.count + 1, "neat": r.neat + int(rating == "neat"), "today": stamps}
	var next: Dictionary = {"total": book.get("total", 0) + 1, "rows": rows}
	return next if valid(next) else {}
