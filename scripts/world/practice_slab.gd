class_name PracticeSlab
extends RefCounted

enum { JUG, EDGE, SLOPER }
const START := Vector3i(0, 1, -1)
const BELL := 18
const LIMIT := 192
const FLAGS := [1, 6, 15, 30, 50]
const GRADES := ["got there", "good", "smooth"]
const SITE := Vector3(3, 0, 19)
static var _today: Dictionary[String, Array] = {}
var points: Array[Vector2] = []
var kinds: Array[int] = []
var near: Array[Array] = []
var reach: float
var shortest: String = ""

static func route(world: int, day: int, which: int) -> PracticeSlab:
	var key: String = "%d/%d" % [world, day]
	if not _today.has(key):
		_today.clear()
		_today[key] = [null, null]
	if _today[key][which] == null:
		_today[key][which] = PracticeSlab.new(world, day, which)
	return _today[key][which]

func _init(world: int, day: int, hard: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = ZoneDepth.stream(world, "slab", hard, day)
	reach = 1.24 if hard else 1.59
	for i: int in BELL:
		points.append(Vector2(i % 3, 6 - i / 3) + Vector2(rng.randf_range(-0.06, 0.06), 0))
		kinds.append(rng.randi_range(JUG, SLOPER))
	kinds[0] = JUG
	kinds[1] = JUG
	# Leave a continuous line of positive holds. On the narrow reach it turns twice.
	var side: int = 1 if rng.randi() % 2 else -1
	var lane: int = 1
	var gap: int = rng.randi_range(2, 4)
	for row: int in range(1, 6):
		if hard:
			for col: int in 3:
				kinds[row * 3 + col] = SLOPER
			if absi(row - gap) == 1:
				kinds[row * 3 + 1] = EDGE
			lane = 1 + side if absi(row - gap) <= 1 else 1
		else:
			lane = clampi(lane + rng.randi_range(-1, 1), 0, 2)
		kinds[row * 3 + lane] = rng.randi_range(JUG, EDGE)
	if not hard:
		kinds[7] = EDGE
	kinds[2] = SLOPER
	points.append(Vector2(1, 0))
	kinds.append(JUG)
	for a: Vector2 in points:
		var neighbors: Array[int] = []
		for b: int in points.size():
			if a != points[b] and a.distance_to(points[b]) <= reach:
				neighbors.append(b)
		near.append(neighbors)
	shortest = _solve()

# z names the hand that has already rested on an edge through another move.
func reason(s: Vector3i, hand: int, to: int) -> String:
	var anchor: int = s[1 - hand]
	if to == s.x or to == s.y:
		return "That hold is taken."
	if s.z == 1 - hand:
		return "Move your %s hand off the edge." % ("left" if s.z == 0 else "right")
	if to not in near[anchor]:
		return "Out of reach."
	if (kinds[to] == SLOPER and kinds[anchor] != JUG) or (kinds[anchor] == SLOPER and kinds[to] != JUG):
		return "A sloper needs a jug."
	return ""

func step(s: Vector3i, hand: int, to: int) -> Vector3i:
	s[hand] = to
	s.z = 1 - hand if kinds[s[1 - hand]] == EDGE else -1
	return s

func options(s: Vector3i) -> Array[int]:
	var moves: Array[int] = []
	for hand: int in 2:
		for to: int in near[s[1 - hand]]:
			if reason(s, hand, to) == "":
				moves.append(2 * to + hand)
	return moves

func _solve() -> String:
	var paths: Dictionary[Vector3i, String] = {START: ""}
	var queue: Array[Vector3i] = [START]
	var head: int = 0
	while head < queue.size():
		var s: Vector3i = queue[head]
		head += 1
		for move: int in options(s):
			var next := step(s, move % 2, move / 2)
			if not paths.has(next):
				paths[next] = paths[s] + String.chr(65 + move)
				if move / 2 == BELL:
					return paths[next]
				queue.append(next)
	return ""

func grade(count: int) -> int:
	var extra: int = count - shortest.length()
	return 2 if extra <= 2 else (1 if extra <= 6 else 0)

# Three base-39 digits per Unicode scalar, padded with zeros. No surrogate code points.
static func pack(path: String) -> String:
	var text: String = ""
	for i: int in range(0, path.length(), 3):
		var n: int = 0
		for j: int in 3:
			n = n * 39 + (path.unicode_at(i + j) - 64 if i + j < path.length() else 0)
		text += String.chr(0x10000 + n)
	return text

func replay(text: String) -> int:
	if text.length() > LIMIT / 3:
		return -1
	var s := START
	var count: int = 0
	for i: int in text.length():
		var n: int = text.unicode_at(i) - 0x10000
		for place: int in [1521, 39, 1]:
			var move: int = n / place - 1
			n %= place
			if move < 0 or move > 37 or reason(s, move % 2, move / 2) != "":
				return -1
			count += 1
			if move / 2 == BELL:
				return grade(count) if n == 0 and i == text.length() - 1 else -1
			s = step(s, move % 2, move / 2)
	return -1

static func flags(total: int) -> int:
	return FLAGS.filter(func(n: int) -> bool: return total >= n).size()

const MAX_COUNT := 1000000000
const NAMES := ["easy", "hard"]
const ALREADY := "Already climbed today."

static func today(row: Dictionary, day: int) -> Dictionary:
	if row.get("day") == day:
		return row
	return {"day": day, "easy": 0, "hard": 0, "total": row.get("total", 0), "smooth": row.get("smooth", 0)}

static func valid(rows: Variant, total: Variant, guests: Array) -> bool:
	if not total is int or total < 0 or total > MAX_COUNT or not rows is Dictionary or rows.size() > GameState.MAX_KNOWN_GUESTS + 1:
		return false
	var left: int = total
	for who: Variant in rows:
		if not who is String or (who != GameState.HOST_PLAYER_ID and who not in guests):
			return false
		var row: Variant = rows[who]
		if not row is Dictionary or row.size() != 5:
			return false
		for key: String in ["day", "easy", "hard", "total", "smooth"]:
			if not row.get(key) is int or row[key] < 0 or row[key] > (3 if key in NAMES else MAX_COUNT):
				return false
		var paid: int = int(row.easy > 0) + int(row.hard > 0)
		var best: int = int(row.easy == 3) + int(row.hard == 3)
		if paid == 0 or row.smooth < best or row.total - row.smooth < paid - best:
			return false
		left -= row.total
	# A forgotten climber leaves their flags behind.
	return left >= 0

static func count(n: int, word: String) -> String:
	return "%s %s%s" % [SP811.integer(n), word, "" if n == 1 else "s"]

static func in_reach(at: Vector3) -> bool:
	return at.is_finite() and (at - SITE).slide(Vector3.UP).length() <= PhobosHub.REACH_M
