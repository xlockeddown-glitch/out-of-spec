class_name VegBasket
extends RefCounted

const WAIT := 180
const LATER := "This turn is over. Open the basket again."
const NAMES := ["Turnip", "Carrot", "Peas", "Squash", "Radish"]
# Each letter is one whole vegetable. Four columns, three or four rows.
const SMALL := ["AAABCCCBDDDB", "AABBACCBDDCC", "AABCADBCADBC"]
const BENT := ["AABBACBBDCCCDDEE", "AAABCCABCDDBEEDD", "ABBBACCBADCCDDEE"]
const BIG := ["AAAAABBCDDBCDDBC", "AAABAABBCCCBDDCC"]
const LEGS := ["AAABACABDCCBDDEE"]

static func turn(shape: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var bottom := 0
	for p: Vector2i in shape:
		bottom = maxi(bottom, p.y)
	for p: Vector2i in shape:
		out.append(Vector2i(bottom - p.y, p.x))
	return out

static func deal(world: int, day: int, slot: int, level: int) -> Dictionary:
	var seed_value := ZoneDepth.stream(world, "basket", slot, day)
	var roll := ZoneDepth.draw(seed_value, 0, 100)
	var rarity := "legendary"
	for tier: String in MugCall.TIERS:
		roll -= int(Fishing.rarity_weight(tier))
		if roll < 0:
			rarity = tier
			break
	var deck := SMALL if level < 10 else BENT
	if rarity == "rare":
		deck = BIG
	elif rarity == "legendary":
		deck = LEGS
	var layout: String = deck[ZoneDepth.draw(seed_value, 1, deck.size())]
	var pieces: Array[Dictionary] = []
	for i: int in NAMES.size():
		var shape: Array[Vector2i] = []
		var origin := Vector2i(4, 4)
		for j: int in layout.length():
			if layout[j] == "ABCDE"[i]:
				var cell := Vector2i(j % 4, j / 4)
				origin = origin.min(cell)
				shape.append(cell)
		if shape.is_empty():
			continue
		for j: int in shape.size():
			shape[j] -= origin
		var spins: Array[Array] = [shape]
		for j: int in 3:
			spins.append(turn(spins.back()))
		var home := ZoneDepth.draw(seed_value, i + 2, 4)
		var faces: Array[Array] = []
		for j: int in 4:
			faces.append(spins[posmod(j - home, 4)])
		pieces.insert(ZoneDepth.draw(seed_value, i + 7, i + 1),
			{"kind": i, "faces": faces, "home": home * 16 + origin.x + 4 * origin.y})
	return {"pieces": pieces, "rows": layout.length() / 4, "rarity": rarity}

# Six bits per vegetable. The low four name the corner, the top two its turn.
static func mask(row: Dictionary, index: int, move: int) -> int:
	var bits := 0
	for offset: Vector2i in row.pieces[index].faces[move / 16]:
		var p := Vector2i(move % 4, move % 16 / 4) + offset
		if p.x >= 4 or p.y >= row.rows:
			return 0
		bits |= 1 << (p.y * 4 + p.x)
	return bits

static func accepts(row: Dictionary, mode: int, answer: int) -> bool:
	if mode == MinigameSettings.Mode.OFF:
		return answer == 0
	if answer <= 0:
		return false
	var used := 0
	for i: int in range(row.pieces.size() - 1, -1, -1):
		var bits := mask(row, i, answer & 63)
		if not bits or used & bits:
			return false
		used |= bits
		answer >>= 6
	# A leading one preserves moves at the top left, even when they are zero.
	return answer == 1 and used == (1 << (4 * row.rows)) - 1

# Try the original cut first. After a different good fit, find a way to
# finish from here. A hint never points into a dead end.
static func hint(row: Dictionary, index: int, used: int, stuck: Dictionary) -> int:
	if index == row.pieces.size():
		return 0
	if used in stuck:
		return -1
	var tried := {}
	for step: int in 64:
		var move: int = (row.pieces[index].home + step) % 64
		var bits := mask(row, index, move)
		if not bits or bits & used or bits in tried:
			continue
		tried[bits] = true
		if hint(row, index + 1, used | bits, stuck) >= 0:
			return move
	stuck[used] = true
	return -1
