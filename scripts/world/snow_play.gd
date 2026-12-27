class_name SnowPlay
extends RefCounted

# Half-meter samples east and west of the bank. Here the rise is 0.40 m
# across the square and the gap to the bank and its rover lane is 4 m.
const CENTER := Vector2(40, -106)
const PATCH := Rect2(CENTER - Vector2.ONE * 4, Vector2.ONE * 8)
const RADIUS := 0.94
const STANDS := [CENTER + Vector2(-2.4, -3), CENTER + Vector2(0, -3), CENTER + Vector2(2.4, -3)]
const PARTS := [["Tall", "Round", "Tiny"], ["None", "Bucket", "Flower pot", "Knit cap"],
	["Smile", "Surprised", "Sleepy"], ["Twigs", "Spanners", "None"]]
const FINDS := ["Angel", "Hands", "Tall", "Round", "Tiny", "Lean", "Bird"]
const FULL := "The patch is full until morning."
const NEAR := "Walk a little closer."

const KEEP := "Leave the soft snow for snow angels."
static var _clear: Dictionary[Vector2i, bool] = {}

static func cells() -> Dictionary[Vector2i, bool]:
	if _clear.is_empty():
		SurfaceScatter._mark_box(_clear, CENTER, Vector2.ONE * 5.999)
	return _clear

static func reserved(cell: Vector2i) -> bool:
	return PATCH.has_point(Vector2(cell * Terrain.CELL_M))

static func covers(at: Vector2, extra: float) -> bool:
	return at.distance_to(at.clamp(PATCH.position, PATCH.end)) < extra + 2.0

static func design(style: String) -> bool:
	var words := style.split("/")
	if words.size() != 4:
		return false
	for i: int in 4:
		if words[i] not in PARTS[i]:
			return false
	return true

static func valid(book: Variant, players: Array, day: int) -> bool:
	if not book is Dictionary or book.size() > GameState.MAX_KNOWN_GUESTS + 1:
		return false
	var stands: Array = []
	var marks: Array[Vector2] = []
	for who: Variant in book:
		var row: Variant = book[who]
		if not who is String or who not in players or not row is Dictionary or row.size() != 5 \
				or not row.get("day") is int or row.day < 0 or row.day > day \
				or not row.get("built") is int or row.built < 0 or row.built > 1000000 \
				or not row.get("found") is Array or row.found.size() > FINDS.size() \
				or not row.get("angels") is Array or row.angels.size() > 3 \
				or not row.get("friends") is Array or row.friends.size() > 3:
			return false
		for item: Variant in row.found:
			if not item is String or item not in FINDS or row.found.count(item) != 1:
				return false
		for a: Variant in row.angels:
			if not a is Dictionary or a.size() != 3 or not a.get("at") is Vector2 or not a.at.is_finite() \
					or not PATCH.grow(-RADIUS).has_point(a.at) or not a.get("yaw") is float or not is_finite(a.yaw) \
					or not a.get("seat") is int or a.seat not in [0, 1, 2, 3] or marks.size() >= 12:
				return false
			for other: Vector2 in marks + STANDS:
				if other.distance_to(a.at) < (1.8 if other in STANDS else RADIUS * 2):
					return false
			marks.append(a.at)
		for b: Variant in row.friends:
			if not b is Dictionary or b.size() != 6 or not b.get("slot") is int or b.slot not in [0, 1, 2] or b.slot in stands \
					or not b.get("day") is int or b.day < 0 or b.day > row.day or not b.get("style") is String or not design(b.style) \
					or not b.get("lean") is bool or not b.get("bird") is bool or not b.get("number") is int or b.number < 1 or b.number > 1000000:
				return false
			stands.append(b.slot)
	return true

static func thaw(book: Dictionary, day: int) -> void:
	for row: Dictionary in book.values():
		if day != row.day:
			row.day = day
			row.built = 0
			row.angels.clear()
		row.friends = row.friends.filter(func(b: Dictionary) -> bool: return day - b.day in range(5))

static func friend(book: Dictionary, slot: int) -> Dictionary:
	for who: String in book:
		for b: Dictionary in book[who].friends:
			if b.slot == slot:
				return b.merged({"who": who})
	return {}

static func heart(a: Dictionary, b: Dictionary) -> Vector2:
	for side: int in [-1, 1]:
		var hand: Vector2 = a.at + Vector2(side * 0.9, 0.12).rotated(-a.yaw)
		for other: int in [-1, 1]:
			var near: Vector2 = b.at + Vector2(other * 0.9, 0.12).rotated(-b.yaw)
			if hand.distance_to(near) < 0.39:
				return (hand + near) * 0.5
	return Vector2.INF

static func open(farm: Node, at: Vector2) -> bool:
	for x: int in [-1, 1]:
		for z: int in [-1, 1]:
			if not OldShapes.open(farm, at + Vector2(x, z) * RADIUS):
				return false
	return true

static func problem(book: Dictionary, who: String, at: Vector2) -> String:
	var total := 0
	for owner: String in book:
		var marks: Array = book[owner].angels
		total += marks.size()
		if total >= 12 or (who == owner and marks.size() == 3):
			return FULL
	for row: Dictionary in book.values():
		for a: Dictionary in row.angels:
			if a.at.distance_to(at) < RADIUS * 2:
				return "Too close to another angel."
	for stand: Vector2 in STANDS:
		if stand.distance_to(at) < 1.8:
			return "Too close to a snow stand."
	return "" if PATCH.grow(-RADIUS).has_point(at) else "Step farther into the snow."

static func here(farm: Node, who: String, at: Vector2, angel: bool) -> bool:
	var walkers: Node = farm._walkers()
	return walkers.on_farm(who) and who not in walkers.rolling and who not in farm._beds().in_bed \
		and walkers.is_pose(walkers.out[who]) and ClaimCase.foot_of(farm, who).distance_to(at) <= (0.08 if angel else 1.6)

static func note(row: Dictionary, item: String) -> void:
	if item not in row.found:
		row.found.append(item)

static func finish(farm: Node, who: String, turn: Dictionary, hits: int) -> void:
	var book: Dictionary = farm.snow_play
	var row: Dictionary = book.get_or_add(who, {"day": turn.day, "found": [], "angels": [], "friends": [], "built": 0})
	if turn.slot == -1:
		var a := {"at": turn.at, "yaw": turn.yaw, "seat": maxi(0, farm.players_present().find(who)) % 4}
		note(row, "Angel")
		for other: String in book:
			if who != other:
				for b: Dictionary in book[other].angels:
					if heart(a, b).is_finite():
						note(row, "Hands")
						note(book[other], "Hands")
		row.angels.append(a)
		if row.angels.size() == 1:
			farm._award_xp("snow_angel", who)
	else:
		row.built += 1
		var bird := ZoneDepth.stream(farm.world_seed, "snow" + who, row.built, turn.day) % 12 == 0
		row.friends.append({"day": turn.day, "slot": turn.slot, "style": turn.style, "lean": hits < 2, "bird": bird, "number": row.built})
		note(row, turn.style.get_slice("/", 0))
		if hits < 2:
			note(row, "Lean")
		if bird:
			note(row, "Bird")
		if row.built == 1:
			farm._award_xp("snow_friend", who)
	farm.snow_play_changed.emit()
