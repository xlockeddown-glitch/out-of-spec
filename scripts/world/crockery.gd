class_name Crockery
extends RefCounted

# All three cells are already reserved for the ruin. Old books can still have builds here.
const SITES: Array[Vector2] = [Vector2(83, 15), Vector2(83, 5), Vector2(85, 15)]
const REACH: float = 3.0
const REFUSED: String = "The mend wasn't saved."
const FRESH: String = "Fresh earth, fresh pieces. Come back for another go."
const GRADES: Array[String] = ["clean", "good", "held together"]
const PAY: Array[int] = [4, 3, 2]
const PIECES: int = 6
const LIMIT: int = 64
const MAX_COUNT: int = 1000000
# Rim, shoulder, belly and foot radii. The broken profiles and the turned pots share them.
const WARE: Dictionary = {
	"Mug": [Vector4(76, 75, 73, 58), "The pilot may have used it. The handle leans left."],
	"Plate": [Vector4(100, 94, 78, 52), "The cook seems to have tested a knife on it."],
	"Jug": [Vector4(46, 34, 80, 49), "The gardener may have watered one plant very well."],
	"Bowl": [Vector4(97, 91, 74, 40), "The cook may have had seconds in mind."],
	"Teapot": [Vector4(50, 75, 85, 44), "The quartermaster may have counted the leaves."],
	"Vase": [Vector4(55, 28, 76, 36), "The botanist may have kept one weed."],
	"Beaker": [Vector4(72, 67, 60, 47), "The chemist may have labelled it on the wrong side."],
	"Saucer": [Vector4(95, 90, 65, 42), "The pilot may have kept loose screws here."],
	"Creamer": [Vector4(61, 49, 68, 37), "The cook seems to have expected a cow."],
	"Crock": [Vector4(79, 74, 91, 68), "The medic may have hidden biscuits here."],
	"Cup": [Vector4(86, 80, 66, 32), "The surveyor may have measured tea by eye."],
	"Flask": [Vector4(30, 25, 84, 45), "The engineer may have brought soup to work."],
}

static func pair(world: int, day: int) -> Array:
	var first: int = posmod(ZoneDepth.stream(world, "crockery", 0, 0) + 2 * day, WARE.size())
	return [WARE.keys()[first], WARE.keys()[(first + 1) % WARE.size()]]

static func site(farm: Node) -> Vector2:
	if farm.tray_site == Vector2.ZERO:
		farm.tray_site = Vector2.INF
		for at: Vector2 in SITES:
			if Terrain.cell_at(at) not in farm.dug and not farm.forage_covered(at):
				farm.tray_site = at
				break
	return farm.tray_site

static func near(farm: Node, who: String) -> bool:
	var walkers: Node = farm._walkers()
	return farm.place_of(who) == ZonePresence.FARM and walkers.is_out_on_farm(who) and who not in farm._beds().in_bed \
		and not walkers.is_riding(who) and not walkers.is_in_area(who) \
		and ClaimCase.foot_of(farm, who).distance_to(site(farm)) <= REACH

static func turn(item: String, piece: int) -> int:
	return 1 + ZoneDepth.stream(746, item, piece, 0) % 3

# One code point packs a piece, quarter turn and destination within the guest text limit.
static func move(piece: int, rotation: int, place: int) -> String:
	return String.chr(256 + (piece * 4 + rotation) * PIECES + place)

static func grade(misses: int) -> int:
	return 0 if misses <= 1 else (1 if misses <= 3 else 2)

static func replay(item: String, moves: String) -> int:
	if moves.length() > LIMIT:
		return -1
	var fixed: Array[int] = []
	for i: int in moves.length():
		var code: int = moves.unicode_at(i) - 256
		var piece: int = code / (4 * PIECES)
		var place: int = code % PIECES
		if code < 0 or piece >= PIECES or piece in fixed or place in fixed:
			return -1
		if place == piece and code / PIECES % 4 == turn(item, piece):
			fixed.append(piece)
	return grade(moves.length() - PIECES) if fixed.size() == PIECES else -1

static func paid(book: Dictionary, who: String, day: int) -> Dictionary:
	return book.done.get(who, {}) if book.get("day") == day else {}

static func valid(book: Variant, world: int, players: Array) -> bool:
	if not book is Dictionary:
		return false
	if book.is_empty():
		return true
	if book.size() != 4 or not book.get("shelf") is Array or not book.get("counts") is Dictionary \
			or not book.get("done") is Dictionary or not book.get("day") is int or book.day < 1 or book.day > MAX_COUNT:
		return false
	if book.shelf.size() > WARE.size() or book.counts.size() > 65 or book.done.size() > book.counts.size():
		return false
	for item: Variant in book.shelf:
		if not item is String or not WARE.has(item) or book.shelf.count(item) != 1:
			return false
	for who: Variant in book.counts:
		var count: Variant = book.counts[who]
		if not who is String or who not in players or not count is int or count < 1 or count > MAX_COUNT:
			return false
	for who: Variant in book.done:
		var row: Variant = book.done[who]
		if not book.counts.has(who) or not row is Dictionary or row.size() > mini(2, book.counts[who]):
			return false
		for item: Variant in row:
			if not item is String or item not in book.shelf or item not in pair(world, book.day) or not row[item] is int or row[item] not in [0, 1, 2]:
				return false
	return true
