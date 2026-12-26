class_name EchoHoles
extends RefCounted

const CELL := Vector2i(2, 3)
const LEDGES := [2, 3, 4]
const CHALK := [1, 5, 12, 24, 40]
const ALREADY := "Already charted today."
const OTHER_DAY := "Those echoes are from another day."
const LIMIT := 1000000000
const ANSWERS := [
	"...sorry, wrong cave.", "...who's hoo?", "...we've got one, thanks.",
	"...mind the soup.", "...your echo is on hold.", "...can I keep this one?",
	"...shh. The rocks just hatched.", "...no, YOU hang up.", "...that tickled.",
	"...two sugars, please.", "...is the lid off?", "...send down a sock.",
	"...I'm in the bath.", "...try the next volcano.", "...can you hear me chewing?"]
var right: int
var strip: Array[Vector2i] = []
var drawings: Array[Array] = []

func _init(world: int, day: int, which: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = ZoneDepth.stream(world, "echo", which, day)
	right = rng.randi_range(0, 3)
	# One ledge per pair of steps. Its other step is always free.
	for i: int in LEDGES[which]:
		strip.append(Vector2i(2 * i + rng.randi_range(1, 2), rng.randi_range(0, 1)))
	var depth: int = rng.randi_range(0, strip.size() - 1)
	var width: int = rng.randi_range(0, strip.size() - 1)
	for i: int in 4:
		var drawing := strip.duplicate()
		if (i ^ right) & 1:
			drawing[depth].x += 1 if drawing[depth].x % 2 else -1
		if (i ^ right) & 2:
			drawing[width].y = 1 - drawing[width].y
		drawings.append(drawing)

func clue(pick: int) -> String:
	for i: int in strip.size():
		var ledge: Vector2i = drawings[pick][i]
		if ledge != strip[i]:
			var word: String = "softer" if ledge.y == 0 else "louder"
			if ledge.x != strip[i].x:
				word = "sooner" if ledge.x < strip[i].x else "later"
			return "The %s ledge would answer %s." % [["first", "second", "third", "fourth"][i], word]
	return ""

static func answer(world: int, index: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = ZoneDepth.stream(world, "answers", 0, 0)
	var order := ANSWERS.duplicate()
	for i: int in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: String = order[j]
		order[j] = order[i]
		order[i] = swap
	return order[posmod(index, ANSWERS.size())]

static func site() -> Vector3:
	return WalkArea.get_area(LavaCrawl.ID).cell_to_world(CELL)

static func near(at: Vector3, slack: float = 0.0) -> bool:
	var gap := at - site()
	return gap.is_finite() and gap.z >= -1 and gap.length() <= WalkArea.REACH_M + slack

static func valid(rows: Variant, total: Variant, guests: Array) -> bool:
	if not total is int or total < 0 or total > LIMIT or not rows is Dictionary or rows.is_typed() or rows.size() > GameState.MAX_KNOWN_GUESTS + 1:
		return false
	var left: int = total
	for who: Variant in rows:
		if not who is String or (who != GameState.HOST_PLAYER_ID and who not in guests):
			return false
		var row: Variant = rows[who]
		if not row is Dictionary or row.size() != 4:
			return false
		for key: String in ["day", "mask", "total", "full"]:
			if not row.get(key) is int or row[key] < 0 or row[key] > LIMIT:
				return false
		if row.mask < 1 or row.mask > 7:
			return false
		var paid: int = (row.mask & 1) + ((row.mask >> 1) & 1) + (row.mask >> 2)
		var previous: int = row.full - int(paid == 3)
		var partial: int = row.total - paid - 3 * previous
		if previous < 0 or partial < 0 or partial > 2 * (row.day - previous):
			return false
		left -= row.total
	return left >= 0
