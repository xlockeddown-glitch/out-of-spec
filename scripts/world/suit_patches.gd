class_name SuitPatches
extends RefCounted
## A move is four decimal digits (patch, turns, left, top). The low 36 bits
## describe cloth on the grid. Sizes, reach and line milestones are [PLACEHOLDER].
const REACH: float = 3.5
const AT := Vector3(-18.5, 0, 18.5)
const SHAPES: Array[String] = ["012", "016", "0178", "0127", "0167"]
const GRADES: Array[String] = ["neat", "sound", "patched"]
const TAGS: Array[String] = [
	"Pip kept emergency crumbs in both cuffs.",
	"Floss sneezed and discovered reverse gear.",
	"Nib tried to iron the knees while inside.",
	"Bo took a shortcut through a long cactus.",
	"Dot packed a spare moon. It was a pea.",
	"Crimp insisted both boots were left.",
	"Midge taught the airlock to say please.",
	"Tuft grew a radish in the radio pocket.",
	"Fig wore this to a very small eclipse.",
	"Skip bounced once and missed lunch.",
	"Peep put a bell on the quietest rock.",
	"Cuff left a sock in orbit. Still looking.",
]
static var moves: Dictionary[String, int] = {}
static var _by_piece: Array[Array] = []
static var _by_cell: Array[Array] = []
static var _today: Dictionary = {}


static func tag(world: int, count: int) -> String:
	var rank: int = ZoneDepth.stream(world, "collars", 0, 0)
	return TAGS[(rank + count * [1, 5, 7, 11][rank % 4]) % 12]


static func grade(extra: int) -> String:
	return GRADES[mini(extra, 2)]


static func cells(piece: int, turns: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var corner := Vector2i.ZERO
	for digit: String in SHAPES[piece]:
		var point := Vector2i(int(digit) % 6, int(digit) / 6)
		for step: int in turns:
			point = Vector2i(-point.y, point.x)
		result.append(point)
		corner = corner.min(point)
	for i: int in result.size():
		result[i] -= corner
	return result


static func _index() -> void:
	for i: int in 36:
		_by_cell.append([])
	for piece: int in 5:
		_by_piece.append([])
		var seen: Dictionary = {}
		for turn: int in 4:
			var shape := cells(piece, turn)
			for origin: int in 36:
				var x: int = origin % 6
				var y: int = origin / 6
				var mask: int = 0
				for p: Vector2i in shape:
					if p.x + x >= 6 or p.y + y >= 6:
						mask = 0
						break
					mask |= 1 << (origin + p.x + p.y * 6)
				if mask == 0:
					continue
				var code: String = "%d%d%d%d" % [piece, turn, x, y]
				moves[code] = mask
				if seen.has(mask):
					continue
				seen[mask] = true
				_by_piece[piece].append(mask)
				for p: Vector2i in shape:
					_by_cell[origin + p.x + p.y * 6].append(code)


static func panel(world: int, day: int, slot: int) -> Dictionary:
	if moves.is_empty():
		_index()
	if _today.get("world") != world or _today.get("day") != day:
		_today = {"world": world, "day": day}
	if not _today.has(slot):
		# Lay a guaranteed solution. Alternating sizes make consecutive days different.
		var draw: int = ZoneDepth.stream(world, "suits", slot, day)
		# Place the big cloth first. Nine disjoint corners fit, then
		# twelve bars, so earlier patches cannot block every choice.
		var pieces: Array[int] = [1 if day % 2 == 0 else 2 + draw % 3, 0]
		if slot == 1:
			pieces = [2 + draw % 3, 1, 0]
		var holes: int = 0
		for piece: int in pieces:
			var choices: Array = _by_piece[piece]
			var start: int = ZoneDepth.draw(draw, piece, choices.size())
			for i: int in choices.size():
				var mask: int = choices[(start + i) % choices.size()]
				if not (holes & mask):
					holes |= mask
					break
		if slot == 1 and day % 2 == 0:
			holes &= holes - 1
		var result: Dictionary = {"holes": holes, "fewest": 6, "solution": "", "bound": 0}
		var remaining: int = holes
		while remaining:
			remaining &= remaining - 1
			result.bound += 1
		result.bound = (result.bound + 3) / 4
		_search(result, holes, 0, "", "")
		result.make_read_only()
		_today[slot] = result
	return _today[slot]


# Every solution has to cover the first bare hole. Branch only there.
static func _search(best: Dictionary, left: int, cloth: int, used: String, proof: String) -> void:
	if left == 0:
		best.fewest = used.length()
		best.solution = proof
		return
	var bit: int = 0
	while not (left & (1 << bit)):
		bit += 1
	for code: String in _by_cell[bit]:
		var mask: int = moves[code]
		if best.fewest == best.bound or used.length() + 1 >= best.fewest:
			return
		if code[0] not in used and not (cloth & mask):
			_search(best, left & ~mask, cloth | mask, used + code[0], proof + code)


static func covered(proof: String) -> int:
	if proof.length() > 20 or proof.length() % 4 != 0:
		return -1
	var used: String = ""
	var cloth: int = 0
	for i: int in range(0, proof.length(), 4):
		var mask: int = moves.get(proof.substr(i, 4), 0)
		if mask == 0 or proof[i] in used or cloth & mask:
			return -1
		used += proof[i]
		cloth |= mask
	return cloth


# Two bits per day, newest first. Keep a month of receipts even if the clock
# goes back. Never reopen a day whose receipts could have expired.
const KEEP: int = 30
const MASK: int = (1 << (2 * KEEP)) - 1
const LIMIT: int = 1000000000
const ALREADY: String = "That suit is already sewn."
const WRONG_DAY: String = "Pick a suit from today's rail."


static func paid(row: Dictionary, day: int) -> int:
	var age: int = row.get("day", -1) - day
	if age < 0:
		return 0
	return 3 if age >= KEEP else (row.paid >> (2 * age)) & 3


static func record(row: Dictionary, day: int, slot: int, neat: bool) -> Dictionary:
	var latest: int = maxi(day, row.get("day", day))
	var gap: int = latest - row.get("day", day)
	var bits: int = 0 if gap >= KEEP else (int(row.get("paid", 0)) << (2 * gap)) & MASK
	return {"day": latest, "paid": bits | (1 << (2 * (latest - day) + slot)),
		"count": row.get("count", 0) + 1, "neat": row.get("neat", 0) + int(neat)}


static func valid(rows: Dictionary, total: int, players: Array) -> bool:
	if rows.size() > GameState.MAX_KNOWN_GUESTS + 1 or total < 0 or total > LIMIT or rows.is_typed():
		return false
	for who: Variant in rows:
		var r: Variant = rows[who]
		if not who is String or who not in players or not r is Dictionary or r.size() != 4:
			return false
		for key: String in ["day", "paid", "count", "neat"]:
			if not r.get(key) is int or r[key] < 0:
				return false
		if r.day > LIMIT or r.paid > MASK or (r.paid & 3) == 0 or r.neat > r.count or r.count > total:
			return false
		var receipts: int = 0
		for bit: int in 2 * KEEP:
			if r.paid & (1 << bit):
				if bit / 2 > r.day:
					return false
				receipts += 1
		if r.count < receipts or r.count > receipts + 2 * maxi(0, r.day + 1 - KEEP):
			return false
		total -= r.count
	return true
