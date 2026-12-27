extends RefCounted

const SHAPES := ["Round tower", "Square keep", "Star"]
const FINDS := ["Smooth pebble", "Tiny shell fossil", "Shy sand crab"]
const FLAGS := ["Pennant", "Square", "Fork", "Diamond", "Cross", "Heart"]
const HELP := ["Wall", "Tower"]
const LIMIT := 1000000000


static func surprise(world: int, day: int, slot: int) -> int:
	var roll := ZoneDepth.stream(world, "castle", slot, day)
	return ZoneDepth.draw(roll, 1, 3) if ZoneDepth.draw(roll, 0, 10) == 0 else -1


static func _number(value: Variant, top: int) -> bool:
	return value is int and value >= 0 and value <= top


static func _table(value: Variant, limit: int) -> bool:
	return value is Dictionary and not value.is_typed() and value.size() <= limit


static func _player(who: Variant, guests: Array) -> bool:
	return who is String and who.length() <= 26 and (who == GameState.HOST_PLAYER_ID or who in guests)


static func stamps(parts: Variant) -> bool:
	return parts is String and parts.length() == 3 and parts.replace("0", "").replace("1", "").replace("2", "") == ""


static func valid(book: Variant, guests: Array, day: int) -> bool:
	if not _table(book, 3):
		return false
	if book.is_empty():
		return true
	if not _table(book.get("plots"), 4) or not _table(book.get("players"), GameState.MAX_KNOWN_GUESTS + 1):
		return false
	if not book.get("turns") is PackedInt32Array or book.turns.size() != 4:
		return false
	for turn: int in book.turns:
		if not _number(turn, LIMIT):
			return false
	for who: Variant in book.players:
		# Last paid day, XP today and nine sticker bits.
		var tally: Variant = book.players[who]
		if not _player(who, guests) or not tally is PackedInt32Array or tally.size() != 3:
			return false
		if not _number(tally[0], day) or not _number(tally[1], 3) or not _number(tally[2], 511):
			return false
	for slot: Variant in book.plots:
		var row: Variant = book.plots[slot]
		if not _number(slot, 3) or not _table(row, 8) or not _player(row.get("maker"), guests):
			return false
		if not _number(row.get("born"), day) or not _number(row.get("through"), day) or not _number(row.get("age"), 2):
			return false
		var span: int = row.through - row.born
		if row.through != day or row.age < span or row.age > 2 * span:
			return false
		if not _number(row.get("shape"), 2) or not stamps(row.get("parts")) or not _number(row.get("flag"), 5):
			return false
		if not _table(row.get("friends"), 3):
			return false
		for friend: Variant in row.friends:
			if not _player(friend, guests) or friend == row.maker or not _number(row.friends[friend], 11):
				return false
	return true


static func forget(farm: Node, who: String) -> void:
	var book: Dictionary = farm.sand_castles
	if book.is_empty():
		return
	var changed: bool = book.players.erase(who)
	for slot: int in book.plots.keys():
		var row: Dictionary = book.plots[slot]
		if row.maker == who:
			book.plots.erase(slot)
			changed = true
		elif row.friends.erase(who):
			changed = true
	if changed:
		farm.castles_changed.emit()


static func dawn(farm: Node, day: int, rough: bool) -> void:
	var plots: Dictionary = farm.sand_castles.get("plots", {})
	var changed := false
	for slot: int in plots.keys():
		var row: Dictionary = plots[slot]
		if day <= row.through:
			continue
		row.age += day - row.through + int(rough)
		row.through = day
		if row.age >= 3:
			plots.erase(slot)
		changed = true
	if changed:
		if rough:
			farm.post_phone("The weather gave the sand castles an extra day of rest.")
		farm.castles_changed.emit()


# Sweep 1 m samples over the whole 6 m square on the reachable side. The first
# shelf rises 0.14 m at most. The other shelves follow the river into its lake.
const SITES := [Vector2(-44,-22), Vector2(-59,75), Vector2(-56,70), Vector2(-62,78)]
const HALF := 3.0
static var _seed: int
static var _sites: Array[Vector2] = []


static func site(farm: Node) -> Vector2:
	if not Terrain.river_cut:
		return Vector2.INF
	if _seed != farm.world_seed or _sites.is_empty():
		_seed = farm.world_seed
		_sites.clear()
		var anchors := FarmEdges.anchors(_seed, [])
		var poles := EnvScatter.reserved_cells(_seed)
		for at: Vector2 in SITES:
			var box := Rect2(at, Vector2.ZERO).grow(HALF + 2)
			if anchors.any(func(p: Dictionary) -> bool: return box.intersects(Rect2(p.at - p.half * 1.2, p.half * 2.4))):
				continue
			if not poles.keys().any(func(c: Vector2i) -> bool: return box.intersects(Rect2(Vector2(c * 2), Vector2.ONE * 2))):
				_sites.append(at)
	for at: Vector2 in _sites:
		var clear := true
		for cell: Vector2i in cells(at):
			if farm.dug.has(cell) or farm.forage_covered(Vector2(cell * 2) + Vector2.ONE):
				clear = false
				break
		if clear:
			return at
	return Vector2.INF


# Include adjoining cells sharing a height sample. Only hide decorative rolls
# after placement so their neighbors keep their original positions.
static func cells(at: Vector2, extra: float = 0.1) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	if at.is_finite():
		SurfaceScatter._mark_box(out, at, Vector2.ONE * (HALF + extra))
	return out


static func clearing() -> Dictionary[Vector2i, bool]:
	return cells(site(GameState), 2.0)


static func by_sand(at: Vector2) -> bool:
	for center: Vector2 in SITES:
		if Rect2(center, Vector2.ZERO).grow(HALF + 2 + Forage.RADIUS_M).has_point(at):
			return true
	return false
